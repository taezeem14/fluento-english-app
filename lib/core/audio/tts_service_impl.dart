import 'package:fluento/core/audio/audio_contracts.dart';
import 'package:fluento/core/logging/app_logger.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';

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
      await tts.setSpeechRate(effectiveRate);
      await tts.speak(text);
    });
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
