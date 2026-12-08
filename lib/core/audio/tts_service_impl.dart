import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:crypto/crypto.dart';
import 'package:fluento/core/audio/audio_contracts.dart';
import 'package:fluento/core/audio/neural_tts_client.dart';
import 'package:fluento/core/logging/app_logger.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path/path.dart' as p;

/// Minimum supported speech rate for offline TTS playback.
const double minTtsRate = 0.25;

/// Maximum supported speech rate for offline TTS playback.
const double maxTtsRate = 1;

/// Default normal speech rate for offline TTS playback.
const double defaultTtsRate = 0.5;

/// Slow speech rate used by [TtsService.speakSlow] for learner clarity.
const double slowTtsRate = 0.32;

double _clampTtsRate(double rate) => rate.clamp(minTtsRate, maxTtsRate);

/// Offline-first [TtsService] backed by the `flutter_tts` plugin.
///
/// Instantiates [FlutterTts] lazily and swallows platform / missing-plugin
/// failures so headless tests, desktop, and web builds never crash.
class FlutterTtsService implements TtsService {
  FlutterTtsService({
    FlutterTts? tts,
    FlutterTts Function()? ttsFactory,
    double defaultRate = defaultTtsRate,
    AppLogger? logger,
  }) : _tts = tts,
       _ttsFactory = ttsFactory ?? FlutterTts.new,
       _defaultRate = _clampTtsRate(defaultRate),
       _logger = logger;

  FlutterTts? _tts;
  final FlutterTts Function() _ttsFactory;
  final AppLogger? _logger;
  final Map<String, Map<String, String>> _selectedVoices =
      <String, Map<String, String>>{};
  final Set<String> _voiceLookupAttempted = <String>{};
  double _defaultRate;

  @override
  double get defaultRate => _defaultRate;

  FlutterTts _ensureTts() => _tts ??= _ttsFactory();

  @override
  Future<void> setDefaultRate(double rate) async {
    _defaultRate = _clampTtsRate(rate);
    await _runSafely('setDefaultRate', () async {
      await _ensureTts().setSpeechRate(_defaultRate);
    });
  }

  @override
  Future<void> speak(
    String text, {
    String languageCode = 'en-US',
    double? rate,
  }) async {
    if (text.trim().isEmpty) {
      return;
    }
    final effectiveRate = _clampTtsRate(rate ?? _defaultRate);
    await _runSafely('speak', () async {
      final tts = _ensureTts();
      await tts.stop();
      await tts.setLanguage(languageCode);
      await _applyBestSystemVoice(tts, languageCode);
      await tts.setPitch(1.02);
      await tts.setSpeechRate(effectiveRate);
      await tts.speak(text);
    });
  }

  Future<void> _applyBestSystemVoice(FlutterTts tts, String langCode) async {
    final normalized = langCode.trim().toLowerCase();
    final cached = _selectedVoices[normalized];
    if (cached != null) {
      try {
        await tts.setVoice(cached);
      } on Object {
        // Ignore voice selection errors on unsupported devices.
      }
      return;
    }
    if (_voiceLookupAttempted.contains(normalized)) {
      return;
    }
    _voiceLookupAttempted.add(normalized);
    try {
      final raw = await tts.getVoices;
      if (raw is! List) {
        return;
      }
      final base = normalized.split(RegExp('[-_]')).first;
      Map<String, String>? bestVoice;
      var bestScore = -1;
      for (final item in raw) {
        if (item is! Map) {
          continue;
        }
        final name = (item['name'] ?? '').toString();
        final locale = (item['locale'] ?? '').toString();
        if (name.isEmpty || locale.isEmpty) {
          continue;
        }
        final locNorm = locale.toLowerCase();
        if (!locNorm.startsWith(base)) {
          continue;
        }
        final lowerName = name.toLowerCase();
        var score = 0;
        if (locNorm == normalized.replaceAll('_', '-')) {
          score += 20;
        }
        if (lowerName.contains('neural') ||
            lowerName.contains('natural') ||
            lowerName.contains('wavenet')) {
          score += 40;
        }
        if (lowerName.contains('network') || lowerName.contains('enhanced')) {
          score += 25;
        }
        if (lowerName.contains('aria') ||
            lowerName.contains('emma') ||
            lowerName.contains('andrew') ||
            lowerName.contains('jenny') ||
            lowerName.contains('sonia') ||
            lowerName.contains('samantha') ||
            lowerName.contains('ava')) {
          score += 30;
        }
        if (lowerName.contains('espeak')) {
          score -= 50;
        }
        if (score > bestScore) {
          bestScore = score;
          bestVoice = <String, String>{'name': name, 'locale': locale};
        }
      }
      if (bestVoice != null && bestScore > 0) {
        _selectedVoices[normalized] = bestVoice;
        await tts.setVoice(bestVoice);
      }
    } on Object {
      // Headless tests & unsupported platforms silently skip voice enumeration.
    }
  }

  @override
  Future<void> speakSlow(String text, {String languageCode = 'en-US'}) {
    return speak(text, languageCode: languageCode, rate: slowTtsRate);
  }

  @override
  Future<void> stop() async {
    final tts = _tts;
    if (tts == null) {
      return;
    }
    await _runSafely('stop', () async {
      await tts.stop();
    });
  }

  Future<void> _runSafely(
    String operation,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on MissingPluginException catch (error) {
      _logger?.warning(
        'TTS $operation skipped: plugin unavailable',
        tag: 'TTS',
        error: error,
      );
    } on PlatformException catch (error) {
      _logger?.warning(
        'TTS $operation failed on platform',
        tag: 'TTS',
        error: error,
      );
    } on Object catch (error) {
      _logger?.warning(
        'TTS $operation failed unexpectedly',
        tag: 'TTS',
        error: error,
      );
    }
  }
}

/// Recorded utterance entry captured by [NoopTtsService] in tests.
class RecordedTtsCall {
  const RecordedTtsCall({
    required this.text,
    required this.languageCode,
    required this.rate,
  });

  final String text;
  final String languageCode;
  final double rate;
}

/// No-op [TtsService] for headless tests and platforms without TTS support.
///
/// Records every spoken utterance in [spokenTexts] and [calls].
class NoopTtsService implements TtsService {
  NoopTtsService({double defaultRate = defaultTtsRate})
    : _defaultRate = _clampTtsRate(defaultRate);

  double _defaultRate;
  int _stopCount = 0;
  final List<String> _spokenTexts = <String>[];
  final List<RecordedTtsCall> _calls = <RecordedTtsCall>[];

  /// Ordered list of spoken texts recorded by [speak] and [speakSlow].
  List<String> get spokenTexts => List<String>.unmodifiable(_spokenTexts);

  /// Detailed utterance records including language code and clamped rate.
  List<RecordedTtsCall> get calls => List<RecordedTtsCall>.unmodifiable(_calls);

  /// Number of times [stop] was invoked.
  int get stopCount => _stopCount;

  @override
  double get defaultRate => _defaultRate;

  @override
  Future<void> setDefaultRate(double rate) async {
    _defaultRate = _clampTtsRate(rate);
  }

  @override
  Future<void> speak(
    String text, {
    String languageCode = 'en-US',
    double? rate,
  }) async {
    if (text.trim().isEmpty) {
      return;
    }
    final effectiveRate = _clampTtsRate(rate ?? _defaultRate);
    _spokenTexts.add(text);
    _calls.add(
      RecordedTtsCall(
        text: text,
        languageCode: languageCode,
        rate: effectiveRate,
      ),
    );
  }

  @override
  Future<void> speakSlow(String text, {String languageCode = 'en-US'}) {
    return speak(text, languageCode: languageCode, rate: slowTtsRate);
  }

  @override
  Future<void> stop() async {
    _stopCount++;
  }

  /// Clears all recorded utterances and counters.
  void clear() {
    _spokenTexts.clear();
    _calls.clear();
    _stopCount = 0;
  }
}

/// Neural-first [TtsService] combining Edge Neural TTS / Cloud MP3 synthesis,
/// persistent offline disk caching, `audioplayers` playback, and automatic
/// fallback to [FlutterTtsService] when offline or unsupported.
class HybridNeuralTtsService implements TtsService {
  HybridNeuralTtsService({
    NeuralTtsClient? neuralClient,
    TtsService? fallbackTts,
    AudioPlayer? player,
    AudioPlayer Function()? playerFactory,
    Future<String?> Function()? cacheDirResolver,
    double defaultRate = defaultTtsRate,
    this.neuralEnabled = true,
    this.preferredVoiceId = 'en-US-EmmaMultilingualNeural',
    AppLogger? logger,
  }) : _neuralClient = neuralClient ?? EdgeAndCloudTtsClient(),
       _fallbackTts =
           fallbackTts ?? FlutterTtsService(defaultRate: defaultRate),
       _player = player,
       _playerFactory = playerFactory ?? AudioPlayer.new,
       _cacheDirResolver = cacheDirResolver ?? TtsDiskCache.resolveDirPath,
       _defaultRate = _clampTtsRate(defaultRate),
       _logger = logger;

  final NeuralTtsClient _neuralClient;
  final TtsService _fallbackTts;
  AudioPlayer? _player;
  final AudioPlayer Function() _playerFactory;
  final Future<String?> Function() _cacheDirResolver;
  final AppLogger? _logger;
  final Map<String, Uint8List> _memoryCache = <String, Uint8List>{};
  final Map<String, Future<Uint8List?>> _inFlight =
      <String, Future<Uint8List?>>{};
  String? _resolvedCacheDir;
  double _defaultRate;
  bool neuralEnabled;
  String preferredVoiceId;

  @override
  double get defaultRate => _defaultRate;

  @override
  Future<void> setDefaultRate(double rate) async {
    _defaultRate = _clampTtsRate(rate);
    await _fallbackTts.setDefaultRate(_defaultRate);
  }

  AudioPlayer _ensurePlayer() => _player ??= _playerFactory();

  String _voiceFor(String languageCode) {
    return EdgeAndCloudTtsClient.voiceForLanguage(
      languageCode,
      preferredEnglishVoice: preferredVoiceId,
    );
  }

  String _cacheKey({
    required String text,
    required String languageCode,
    required String voiceId,
    required double rate,
  }) {
    final speedBucket = rate < 0.42 ? 'slow' : 'norm';
    final raw = '$voiceId|$languageCode|$speedBucket|${text.trim()}';
    return sha256.convert(utf8.encode(raw)).toString();
  }

  Future<String?> _getCacheDir() async {
    return _resolvedCacheDir ??= await _cacheDirResolver();
  }

  Future<Uint8List?> _getOrSynthesizeBytes({
    required String text,
    required String languageCode,
    required double rate,
    bool allowNetwork = true,
  }) async {
    final voiceId = _voiceFor(languageCode);
    final key = _cacheKey(
      text: text,
      languageCode: languageCode,
      voiceId: voiceId,
      rate: rate,
    );

    final memHit = _memoryCache[key];
    if (memHit != null && memHit.length > 128) {
      return memHit;
    }

    final cacheDir = await _getCacheDir();
    final diskPath = cacheDir != null ? p.join(cacheDir, '$key.mp3') : null;
    if (diskPath != null) {
      final diskHit = await TtsDiskCache.readFile(diskPath);
      if (diskHit != null && diskHit.length > 128) {
        _rememberInMemory(key, diskHit);
        return diskHit;
      }
    }

    if (!allowNetwork || !neuralEnabled) {
      return null;
    }

    final pending = _inFlight[key];
    if (pending != null) {
      return pending;
    }

    final future = () async {
      try {
        final bytes = await _neuralClient.synthesize(
          text: text,
          languageCode: languageCode,
          voiceId: voiceId,
          rate: rate,
        );
        if (bytes != null && bytes.length > 128) {
          _rememberInMemory(key, bytes);
          if (diskPath != null) {
            await TtsDiskCache.writeFile(diskPath, bytes);
          }
          return bytes;
        }
        return null;
      } on Object catch (error) {
        _logger?.warning(
          'Neural TTS synthesis failed; falling back to device speech',
          tag: 'TTS',
          error: error,
        );
        return null;
      } finally {
        unawaited(_inFlight.remove(key));
      }
    }();

    _inFlight[key] = future;
    return future;
  }

  void _rememberInMemory(String key, Uint8List bytes) {
    if (_memoryCache.length >= 64) {
      _memoryCache.remove(_memoryCache.keys.first);
    }
    _memoryCache[key] = bytes;
  }

  Future<bool> _playCachedOrSynthesized({
    required String text,
    required String languageCode,
    required double rate,
  }) async {
    final bytes = await _getOrSynthesizeBytes(
      text: text,
      languageCode: languageCode,
      rate: rate,
    );
    if (bytes == null || bytes.length <= 128) {
      return false;
    }

    final voiceId = _voiceFor(languageCode);
    final key = _cacheKey(
      text: text,
      languageCode: languageCode,
      voiceId: voiceId,
      rate: rate,
    );
    final cacheDir = await _getCacheDir();
    final diskPath = cacheDir != null ? p.join(cacheDir, '$key.mp3') : null;

    try {
      final player = _ensurePlayer();
      await player.stop();
      if (!kIsWeb && diskPath != null) {
        final diskBytes = await TtsDiskCache.readFile(diskPath);
        if (diskBytes != null) {
          await player.play(DeviceFileSource(diskPath));
          return true;
        }
      }
      await player.play(BytesSource(bytes, mimeType: 'audio/mpeg'));
      return true;
    } on Object catch (error) {
      _logger?.warning(
        'AudioPlayer neural TTS playback failed; falling back to FlutterTts',
        tag: 'TTS',
        error: error,
      );
      return false;
    }
  }

  /// Pre-caches up to 8 utterances quietly in the background for offline use.
  Future<void> prefetch(
    List<String> texts, {
    String languageCode = 'en-US',
  }) async {
    if (!neuralEnabled) {
      return;
    }
    final unique = <String>{
      for (final t in texts)
        if (t.trim().isNotEmpty) t.trim(),
    }.take(8);
    for (final line in unique) {
      await _getOrSynthesizeBytes(
        text: line,
        languageCode: languageCode,
        rate: _defaultRate,
      );
    }
  }

  /// Returns the number of MP3 voice clips currently cached offline.
  Future<int> cachedClipCount() async {
    final dir = await _getCacheDir();
    if (dir == null) {
      return _memoryCache.length;
    }
    return TtsDiskCache.countFiles(dir);
  }

  /// Clears both memory and disk cached neural voice MP3 clips.
  Future<void> clearCache() async {
    _memoryCache.clear();
    final dir = await _getCacheDir();
    if (dir != null) {
      await TtsDiskCache.clearDir(dir);
    }
  }

  @override
  Future<void> speak(
    String text, {
    String languageCode = 'en-US',
    double? rate,
  }) async {
    if (text.trim().isEmpty) {
      return;
    }
    final effectiveRate = _clampTtsRate(rate ?? _defaultRate);
    await _fallbackTts.stop();

    final playedNeural = await _playCachedOrSynthesized(
      text: text,
      languageCode: languageCode,
      rate: effectiveRate,
    );
    if (!playedNeural) {
      await _fallbackTts.speak(
        text,
        languageCode: languageCode,
        rate: effectiveRate,
      );
    }
  }

  @override
  Future<void> speakSlow(String text, {String languageCode = 'en-US'}) {
    return speak(text, languageCode: languageCode, rate: slowTtsRate);
  }

  @override
  Future<void> stop() async {
    try {
      await _player?.stop();
    } on Object {
      // Ignore player stop errors.
    }
    await _fallbackTts.stop();
  }

  /// Releases owned audio resources cleanly when the provider disposes.
  Future<void> dispose() async {
    await stop();
    try {
      await _player?.dispose();
    } on Object {
      // Ignore player dispose errors.
    }
  }
}
