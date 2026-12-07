/// Sound effect types mapped to bundled original CC0 WAV chimes.
enum SfxType { tap, correct, wrong, celebrate, levelUp }

/// Abstract offline Text-to-Speech interface (mockable in tests).
abstract class TtsService {
  Future<void> speak(
    String text, {
    String languageCode = 'en-US',
    double rate = 0.5,
  });

  Future<void> speakSlow(String text, {String languageCode = 'en-US'}) =>
      speak(text, languageCode: languageCode, rate: 0.32);

  Future<void> stop();
  Future<void> setDefaultRate(double rate);
  double get defaultRate;
}

/// Abstract SFX playback interface (mockable in tests).
abstract class SfxService {
  bool get enabled;
  set enabled(bool value);
  Future<void> play(SfxType type);
}

/// Result of a speech recognition session.
class SpeechCaptureResult {
  const SpeechCaptureResult({
    required this.recognizedText,
    required this.permissionDenied,
    required this.unavailable,
  });

  final String recognizedText;
  final bool permissionDenied;
  final bool unavailable;
}

/// Abstract on-device speech recognition interface (mockable in tests).
abstract class SpeechService {
  Future<bool> initialize();
  Future<void> startListening({
    required void Function(String partialOrFinalText, bool isFinal) onResult,
    required void Function(bool permissionDenied) onError,
    String localeId = 'en_US',
  });
  Future<void> stopListening();
  bool get isListening;
}
