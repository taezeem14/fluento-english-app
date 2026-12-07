import 'dart:async';

import 'package:fluento/core/audio/audio_contracts.dart';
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

/// User preference controlling default offline TTS speech rate (default `0.5`).
final StateProvider<double> ttsRateProvider = StateProvider<double>(
  (ref) => defaultTtsRate,
);

/// Provides the offline [TtsService], synchronized with [ttsRateProvider].
final Provider<TtsService> ttsServiceProvider = Provider<TtsService>((ref) {
  final service = FlutterTtsService(defaultRate: ref.read(ttsRateProvider));
  ref.listen<double>(ttsRateProvider, (_, nextRate) {
    unawaited(service.setDefaultRate(nextRate));
  });
  ref.onDispose(() {
    unawaited(service.stop());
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
