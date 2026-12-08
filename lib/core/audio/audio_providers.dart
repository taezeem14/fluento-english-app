import 'dart:async';

import 'package:fluento/core/audio/audio_contracts.dart';
import 'package:fluento/core/audio/neural_tts_client.dart';
import 'package:fluento/core/audio/sfx_service_impl.dart';
import 'package:fluento/core/audio/speech_service_impl.dart';
import 'package:fluento/core/audio/tts_service_impl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// User preference toggling UI/lesson sound effects (default `true`).
final StateProvider<bool> soundEnabledProvider = StateProvider<bool>(
  (ref) => true,
);

/// User preference toggling tactile haptic feedback (default `true`).
final StateProvider<bool> hapticsEnabledProvider = StateProvider<bool>(
  (ref) => true,
);

/// User preference controlling default TTS speech rate (default `0.5`).
final StateProvider<double> ttsRateProvider = StateProvider<double>(
  (ref) => defaultTtsRate,
);

/// User preference toggling natural Edge/Cloud Neural TTS + MP3 disk caching
/// with automatic offline fallback to device speech (default `true`).
final StateProvider<bool> edgeTtsEnabledProvider = StateProvider<bool>(
  (ref) => true,
);

/// Preferred English neural voice identifier from [FluentoTtsVoice].
final StateProvider<String> ttsVoiceIdProvider = StateProvider<String>(
  (ref) => FluentoTtsVoice.enEmma.voiceId,
);

/// Provides the hybrid neural+cached [TtsService], synchronized with
/// [ttsRateProvider], [edgeTtsEnabledProvider], and [ttsVoiceIdProvider].
final Provider<TtsService> ttsServiceProvider = Provider<TtsService>((ref) {
  final service = HybridNeuralTtsService(
    defaultRate: ref.read(ttsRateProvider),
    neuralEnabled: ref.read(edgeTtsEnabledProvider),
    preferredVoiceId: ref.read(ttsVoiceIdProvider),
  );
  ref.listen<double>(ttsRateProvider, (_, nextRate) {
    unawaited(service.setDefaultRate(nextRate));
  });
  ref.listen<bool>(edgeTtsEnabledProvider, (_, enabled) {
    service.neuralEnabled = enabled;
  });
  ref.listen<String>(ttsVoiceIdProvider, (_, voiceId) {
    service.preferredVoiceId = voiceId;
  });
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});

/// Provides the bundled-chime [SfxService], synchronized with
/// [soundEnabledProvider].
final Provider<SfxService> sfxServiceProvider = Provider<SfxService>((ref) {
  final service = AudioPlayersSfxService(
    enabled: ref.read(soundEnabledProvider),
  );
  ref.listen<bool>(soundEnabledProvider, (_, nextEnabled) {
    service.enabled = nextEnabled;
  });
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});

/// Provides the on-device [SpeechService].
final Provider<SpeechService> speechServiceProvider = Provider<SpeechService>((
  ref,
) {
  final service = DeviceSpeechService();
  ref.onDispose(() {
    unawaited(service.stopListening());
  });
  return service;
});
