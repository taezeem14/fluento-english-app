import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpDate;
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fluento/core/audio/neural_tts_stub.dart'
    if (dart.library.io) 'package:fluento/core/audio/neural_tts_io.dart'
    as platform;
import 'package:http/http.dart' as http;

/// Curated natural neural voice options surfaced in Fluento Audio Settings.
enum FluentoTtsVoice {
  enEmma(
    voiceId: 'en-US-EmmaMultilingualNeural',
    label: 'Emma (US Warm)',
    locale: 'en-US',
  ),
  enAndrew(
    voiceId: 'en-US-AndrewMultilingualNeural',
    label: 'Andrew (US Clear)',
    locale: 'en-US',
  ),
  enAria(
    voiceId: 'en-US-AriaNeural',
    label: 'Aria (US Expressive)',
    locale: 'en-US',
  ),
  enSonia(
    voiceId: 'en-GB-SoniaNeural',
    label: 'Sonia (UK Crisp)',
    locale: 'en-GB',
  );

  const FluentoTtsVoice({
    required this.voiceId,
    required this.label,
    required this.locale,
  });

  final String voiceId;
  final String label;
  final String locale;

  static FluentoTtsVoice fromVoiceId(String voiceId) {
    for (final v in values) {
      if (v.voiceId == voiceId) {
        return v;
      }
    }
    return enEmma;
  }
}

/// Abstract neural TTS synthesizer (Edge WebSocket + Cloud MP3 fallback).
abstract class NeuralTtsClient {
  Future<Uint8List?> synthesize({
    required String text,
    required String languageCode,
    required String voiceId,
    required double rate,
  });
}

/// Synthesizes high-clarity neural speech using Microsoft Edge ReadAloud
/// WebSocket first and Google Cloud MP3 TTS (`translate.googleapis.com`) as a
/// reliable zero-key HTTP MP3 fallback.
class EdgeAndCloudTtsClient implements NeuralTtsClient {
  EdgeAndCloudTtsClient({http.Client? httpClient})
    : _httpClient = httpClient ?? http.Client();

  static const String _trustedClientToken = '6A5AA1D4EAFF4E9FB37E23D68491D6F4';
  static const String _chromiumFullVersion = '143.0.3650.75';
  static const String _secMsGecVersion = '1-$_chromiumFullVersion';
  static const int _winEpochOffsetSeconds = 11644473600;

  final http.Client _httpClient;
  double _clockSkewSeconds = 0;
  bool _clockSynced = false;

  /// Resolves the best neural voice identifier for [languageCode].
  static String voiceForLanguage(
    String languageCode, {
    String preferredEnglishVoice = 'en-US-EmmaMultilingualNeural',
  }) {
    final normalized = languageCode.trim().toLowerCase();
    final base = normalized.split(RegExp('[-_]')).first;
    switch (base) {
      case 'ur':
        return 'ur-PK-UzmaNeural';
      case 'hi':
        return 'hi-IN-SwaraNeural';
      case 'ar':
        return 'ar-SA-ZariyahNeural';
      case 'ps':
        return 'ps-AF-LatifaNeural';
      case 'bn':
        return 'bn-BD-NabanitaNeural';
      case 'en':
      default:
        if (normalized == 'en-gb' &&
            preferredEnglishVoice == 'en-US-EmmaMultilingualNeural') {
          return 'en-GB-SoniaNeural';
        }
        return preferredEnglishVoice;
    }
  }

  /// Generates Microsoft's `Sec-MS-GEC` SHA-256 token aligned to 5-minute windows.
  static String generateSecMsGec({
    required DateTime utcNow,
    double clockSkewSeconds = 0,
  }) {
    final unix = utcNow.millisecondsSinceEpoch / 1000.0 + clockSkewSeconds;
    var ticks = unix + _winEpochOffsetSeconds;
    ticks -= ticks % 300;
    final fileTime = (ticks * 10000000).round();
    final input = '$fileTime$_trustedClientToken';
    return sha256.convert(ascii.encode(input)).toString().toUpperCase();
  }

  static String _randomHex(int bytesLen) {
    final rng = Random.secure();
    final buf = StringBuffer();
    for (var i = 0; i < bytesLen; i++) {
      buf.write(rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buf.toString();
  }

  static String _edgeDateString(DateTime utcNow) {
    const weekdays = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final w = weekdays[utcNow.weekday - 1];
    final m = months[utcNow.month - 1];
    final d = utcNow.day.toString().padLeft(2, '0');
    final hh = utcNow.hour.toString().padLeft(2, '0');
    final mm = utcNow.minute.toString().padLeft(2, '0');
    final ss = utcNow.second.toString().padLeft(2, '0');
    return '$w $m $d ${utcNow.year} $hh:$mm:$ss GMT+0000 (Coordinated Universal Time)';
  }

  static String _escapeXml(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  static String _rateToProsody(double rate) {
    // Fluento default rate is 0.50 (normal) and 0.32 (slow).
    final pct = (((rate - 0.50) / 0.50) * 85).round().clamp(-45, 50);
    return pct >= 0 ? '+$pct%' : '$pct%';
  }

  Future<void> _ensureClockSynced() async {
    if (_clockSynced) {
      return;
    }
    _clockSynced = true;
    try {
      final resp = await _httpClient
          .head(
            Uri.parse('https://api.dictionaryapi.dev/api/v2/entries/en/hello'),
          )
          .timeout(const Duration(seconds: 3));
      final dateHdr = resp.headers['date'];
      if (dateHdr != null && dateHdr.isNotEmpty) {
        final serverUtc = HttpDate.parse(dateHdr).toUtc();
        _clockSkewSeconds =
            serverUtc.difference(DateTime.now().toUtc()).inMilliseconds /
            1000.0;
      }
    } on Object {
      // Leave clock skew at 0 when offline.
    }
  }

  @override
  Future<Uint8List?> synthesize({
    required String text,
    required String languageCode,
    required String voiceId,
    required double rate,
  }) async {
    final cleaned = text.trim();
    if (cleaned.isEmpty) {
      return null;
    }

    await _ensureClockSynced();
    final nowUtc = DateTime.now().toUtc();
    final connId = _randomHex(16);
    final reqId = _randomHex(16);
    final secMsGec = generateSecMsGec(
      utcNow: nowUtc,
      clockSkewSeconds: _clockSkewSeconds,
    );
    final wssUrl =
        'wss://speech.platform.bing.com/consumer/speech/synthesize/readaloud/edge/v1'
        '?TrustedClientToken=$_trustedClientToken'
        '&ConnectionId=$connId'
        '&Sec-MS-GEC=$secMsGec'
        '&Sec-MS-GEC-Version=$_secMsGecVersion';

    final muid = _randomHex(16).toUpperCase();
    final headers = <String, dynamic>{
      'Pragma': 'no-cache',
      'Cache-Control': 'no-cache',
      'Origin': 'chrome-extension://jdiccldimpdaibmpdkjnbmckianbfold',
      'Sec-WebSocket-Version': '13',
      'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
          '(KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36 Edg/143.0.0.0',
      'Accept-Language': 'en-US,en;q=0.9',
      'Cookie': 'muid=$muid;',
    };

    final ts = _edgeDateString(nowUtc);
    final configFrame =
        'X-Timestamp:$ts\r\n'
        'Content-Type:application/json; charset=utf-8\r\n'
        'Path:speech.config\r\n\r\n'
        '{"context":{"synthesis":{"audio":{"metadataoptions":{'
        '"sentenceBoundaryEnabled":"true","wordBoundaryEnabled":"false"},'
        '"outputFormat":"audio-24khz-48kbitrate-mono-mp3"}}}}\r\n';

    final prosodyRate = _rateToProsody(rate);
    final ssml =
        "<speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xml:lang='en-US'>"
        "<voice name='$voiceId'>"
        "<prosody pitch='+0Hz' rate='$prosodyRate' volume='+0%'>"
        '${_escapeXml(cleaned)}'
        '</prosody></voice></speak>';
    final ssmlFrame =
        'X-RequestId:$reqId\r\n'
        'Content-Type:application/ssml+xml\r\n'
        'X-Timestamp:${ts}Z\r\n'
        'Path:ssml\r\n\r\n'
        '$ssml';

    final edgeBytes = await platform.edgeSynthesize(
      wssUrl: wssUrl,
      headers: headers,
      configFrame: configFrame,
      ssmlFrame: ssmlFrame,
    );
    if (edgeBytes != null && edgeBytes.length > 128) {
      return edgeBytes;
    }

    // Reliable zero-key HTTP MP3 fallback via Google Cloud TTS endpoint.
    return _synthesizeGoogleHttpMp3(
      text: cleaned,
      languageCode: languageCode,
      rate: rate,
    );
  }

  Future<Uint8List?> _synthesizeGoogleHttpMp3({
    required String text,
    required String languageCode,
    required double rate,
  }) async {
    final tl = _googleTtsLangFor(languageCode);
    final ttsSpeed = rate < 0.42 ? '0.68' : '1';
    final chunks = _splitForHttpTts(text);
    final builder = BytesBuilder(copy: false);

    for (final chunk in chunks) {
      try {
        final uri = Uri.https('translate.googleapis.com', '/translate_tts', {
          'ie': 'UTF-8',
          'q': chunk,
          'tl': tl,
          'client': 'gtx',
          'ttsspeed': ttsSpeed,
        });
        final resp = await _httpClient
            .get(uri, headers: const {'User-Agent': 'Mozilla/5.0'})
            .timeout(const Duration(seconds: 5));
        if (resp.statusCode != 200 || resp.bodyBytes.length <= 128) {
          return null;
        }
        builder.add(resp.bodyBytes);
      } on Object {
        return null;
      }
    }

    return builder.length > 128 ? builder.toBytes() : null;
  }

  static String _googleTtsLangFor(String languageCode) {
    final normalized = languageCode.trim().toLowerCase();
    if (normalized == 'en-gb' || normalized == 'en_gb') {
      return 'en-GB';
    }
    final base = normalized.split(RegExp('[-_]')).first;
    switch (base) {
      case 'ur':
      case 'hi':
      case 'ar':
      case 'bn':
      case 'ps':
      case 'en':
        return base;
      default:
        return 'en';
    }
  }

  static List<String> _splitForHttpTts(String text, {int maxLen = 180}) {
    if (text.length <= maxLen) {
      return <String>[text];
    }
    final words = text.split(RegExp(r'\s+'));
    final chunks = <String>[];
    final current = StringBuffer();
    for (final word in words) {
      if (current.isNotEmpty && current.length + 1 + word.length > maxLen) {
        chunks.add(current.toString());
        current.clear();
      }
      if (current.isNotEmpty) {
        current.write(' ');
      }
      current.write(word);
    }
    if (current.isNotEmpty) {
      chunks.add(current.toString());
    }
    return chunks;
  }
}

/// Platform-safe disk MP3 cache operations re-exported cleanly for [TtsService].
abstract final class TtsDiskCache {
  static Future<String?> resolveDirPath() => platform.defaultTtsCacheDirPath();

  static Future<Uint8List?> readFile(String path) =>
      platform.readCachedAudioFile(path);

  static Future<void> writeFile(String path, Uint8List bytes) =>
      platform.writeCachedAudioFile(path, bytes);

  static Future<void> clearDir(String dirPath) =>
      platform.clearCachedAudioDir(dirPath);

  static Future<int> countFiles(String dirPath) =>
      platform.countCachedAudioFiles(dirPath);
}
