import 'dart:io';

import 'package:fluento/core/audio/audio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NoopTtsService', () {
    test(
      'records spoken texts for speak and speakSlow with clamped rates',
      () async {
        final tts = NoopTtsService();
        expect(tts.defaultRate, 0.5);

        await tts.speak('Hello world');
        await tts.speakSlow('Good morning', languageCode: 'en-GB');
        await tts.speak('Too fast', rate: 5);
        await tts.speak('Too slow', rate: 0.01);
        await tts.speak('   ');

        expect(tts.spokenTexts, <String>[
          'Hello world',
          'Good morning',
          'Too fast',
          'Too slow',
        ]);
        expect(tts.calls, hasLength(4));
        expect(tts.calls[0].languageCode, 'en-US');
        expect(tts.calls[0].rate, 0.5);
        expect(tts.calls[1].languageCode, 'en-GB');
        expect(tts.calls[1].rate, 0.32);
        expect(tts.calls[2].rate, 1);
        expect(tts.calls[3].rate, 0.25);
      },
    );

    test('clamps defaultRate and tracks stop and clear', () async {
      final tts = NoopTtsService(defaultRate: 2.5);
      expect(tts.defaultRate, 1);

      await tts.setDefaultRate(0.1);
      expect(tts.defaultRate, 0.25);

      await tts.setDefaultRate(0.75);
      expect(tts.defaultRate, 0.75);

      await tts.speak('Rate test');
      expect(tts.calls.single.rate, 0.75);

      await tts.stop();
      expect(tts.stopCount, 1);

      tts.clear();
      expect(tts.spokenTexts, isEmpty);
      expect(tts.calls, isEmpty);
      expect(tts.stopCount, 0);
    });
  });

  group('FlutterTtsService', () {
    test(
      'clamps defaultRate and swallows missing plugin errors safely',
      () async {
        var factoryCalls = 0;
        final tts = FlutterTtsService(
          defaultRate: 0.1,
          ttsFactory: () {
            factoryCalls++;
            throw MissingPluginException('No TTS plugin in test environment');
          },
        );

        expect(tts.defaultRate, 0.25);
        expect(factoryCalls, 0);

        // Blank text should short-circuit before touching the plugin.
        await tts.speak('   ');
        expect(factoryCalls, 0);

        await expectLater(tts.speak('Assalam o Alaikum'), completes);
        await expectLater(tts.speakSlow('Thank you'), completes);
        await expectLater(tts.setDefaultRate(1.5), completes);
        await expectLater(tts.stop(), completes);

        expect(tts.defaultRate, 1);
        expect(factoryCalls, greaterThan(0));
      },
    );
  });

  group('NoopSfxService', () {
    test('records played cues only when enabled', () async {
      final sfx = NoopSfxService();
      expect(sfx.enabled, isTrue);

      await sfx.play(SfxType.tap);
      await sfx.play(SfxType.correct);

      sfx.enabled = false;
      await sfx.play(SfxType.wrong);

      sfx.enabled = true;
      await sfx.play(SfxType.celebrate);

      expect(sfx.played, <SfxType>[
        SfxType.tap,
        SfxType.correct,
        SfxType.celebrate,
      ]);

      sfx.clear();
      expect(sfx.played, isEmpty);
    });
  });

  group('AudioPlayersSfxService', () {
    test('maps every SfxType to its bundled CC0 wav asset path', () {
      expect(
        AudioPlayersSfxService.assetPathFor(SfxType.tap),
        'audio/sfx/tap.wav',
      );
      expect(
        AudioPlayersSfxService.assetPathFor(SfxType.correct),
        'audio/sfx/correct.wav',
      );
      expect(
        AudioPlayersSfxService.assetPathFor(SfxType.wrong),
        'audio/sfx/wrong.wav',
      );
      expect(
        AudioPlayersSfxService.assetPathFor(SfxType.celebrate),
        'audio/sfx/celebrate.wav',
      );
      expect(
        AudioPlayersSfxService.assetPathFor(SfxType.levelUp),
        'audio/sfx/level_up.wav',
      );

      expect(
        AudioPlayersSfxService.assetPaths.keys,
        containsAll(SfxType.values),
      );
      for (final type in SfxType.values) {
        final relativePath = AudioPlayersSfxService.assetPathFor(type);
        expect(AudioPlayersSfxService.assetPaths[type], relativePath);
        expect(File('assets/$relativePath').existsSync(), isTrue);
      }
    });

    test('does not touch AudioPlayer when disabled', () async {
      var factoryCalls = 0;
      final sfx = AudioPlayersSfxService(
        enabled: false,
        playerFactory: () {
          factoryCalls++;
          throw MissingPluginException('Should not be invoked when disabled');
        },
      );

      expect(sfx.enabled, isFalse);
      await sfx.play(SfxType.tap);
      await sfx.play(SfxType.correct);
      expect(factoryCalls, 0);

      await expectLater(sfx.dispose(), completes);
    });

    test('gracefully ignores missing plugin errors when enabled', () async {
      var factoryCalls = 0;
      final sfx = AudioPlayersSfxService(
        playerFactory: () {
          factoryCalls++;
          throw MissingPluginException('No audioplayers plugin in unit test');
        },
      );

      await expectLater(sfx.play(SfxType.levelUp), completes);
      // Once MissingPluginException is observed, subsequent plays short-circuit.
      await expectLater(sfx.play(SfxType.celebrate), completes);
      expect(factoryCalls, 1);

      await expectLater(sfx.dispose(), completes);
    });
  });

  group('FakeSpeechService', () {
    test('supports manual partial/final results and stopListening', () async {
      final speech = FakeSpeechService();
      expect(await speech.initialize(), isTrue);
      expect(speech.initializeCalls, 1);
      expect(speech.isListening, isFalse);

      final captured = <(String, bool)>[];
      final errors = <bool>[];

      await speech.startListening(
        localeId: 'en_GB',
        onResult: (text, isFinal) => captured.add((text, isFinal)),
        onError: errors.add,
      );

      expect(speech.isListening, isTrue);
      expect(speech.startCalls, 1);
      expect(speech.lastLocaleId, 'en_GB');

      speech.emitResult('hello');
      expect(speech.isListening, isTrue);

      speech.emitResult('hello world', isFinal: true);
      expect(speech.isListening, isFalse);
      expect(captured, <(String, bool)>[
        ('hello', false),
        ('hello world', true),
      ]);
      expect(errors, isEmpty);

      await speech.stopListening();
      expect(speech.stopCalls, 1);
    });

    test('auto-emits canned results when autoEmitOnStart is true', () async {
      final speech = FakeSpeechService(
        cannedResults: <String>['good', 'good morning'],
        autoEmitOnStart: true,
      );

      final captured = <(String, bool)>[];
      await speech.startListening(
        onResult: (text, isFinal) => captured.add((text, isFinal)),
        onError: (_) => fail('onError should not be called'),
      );

      expect(captured, <(String, bool)>[
        ('good', false),
        ('good morning', true),
      ]);
      expect(speech.isListening, isFalse);
    });

    test(
      'invokes onError(true) when permission denied or unavailable',
      () async {
        final deniedSpeech = FakeSpeechService(permissionDenied: true);
        expect(await deniedSpeech.initialize(), isFalse);

        var deniedCallbackValue = false;
        await deniedSpeech.startListening(
          onResult: (_, _) => fail('onResult should not be called'),
          onError: (permissionDenied) => deniedCallbackValue = permissionDenied,
        );

        expect(deniedCallbackValue, isTrue);
        expect(deniedSpeech.isListening, isFalse);

        final activeSpeech = FakeSpeechService();
        bool? manualError;
        await activeSpeech.startListening(
          onResult: (_, _) {},
          onError: (permissionDenied) => manualError = permissionDenied,
        );
        activeSpeech.emitError();
        expect(manualError, isFalse);
        expect(activeSpeech.isListening, isFalse);
      },
    );
  });

  group('DeviceSpeechService', () {
    test('handles missing plugin gracefully and calls onError(true)', () async {
      final speech = DeviceSpeechService(
        speechFactory: () =>
            throw MissingPluginException('No speech plugin in headless test'),
      );

      expect(await speech.initialize(), isFalse);
      expect(speech.isListening, isFalse);

      bool? errorPermissionDenied;
      await expectLater(
        speech.startListening(
          onResult: (_, _) => fail('Should not emit results when unavailable'),
          onError: (denied) => errorPermissionDenied = denied,
        ),
        completes,
      );
      expect(errorPermissionDenied, isTrue);
      expect(speech.isListening, isFalse);
      await expectLater(speech.stopListening(), completes);
    });
  });

  group('Audio Riverpod providers', () {
    test('expose expected defaults and synchronize state providers', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(soundEnabledProvider), isTrue);
      expect(container.read(hapticsEnabledProvider), isTrue);
      expect(container.read(ttsRateProvider), 0.5);

      final tts = container.read(ttsServiceProvider);
      final sfx = container.read(sfxServiceProvider);
      final speech = container.read(speechServiceProvider);

      expect(tts, isA<HybridNeuralTtsService>());
      expect(sfx, isA<AudioPlayersSfxService>());
      expect(speech, isA<DeviceSpeechService>());

      expect(tts.defaultRate, 0.5);
      expect(sfx.enabled, isTrue);

      container.read(soundEnabledProvider.notifier).state = false;
      expect(sfx.enabled, isFalse);

      container.read(soundEnabledProvider.notifier).state = true;
      expect(sfx.enabled, isTrue);

      container.read(ttsRateProvider.notifier).state = 0.8;
      expect(tts.defaultRate, 0.8);

      container.read(ttsRateProvider.notifier).state = 0.05;
      expect(tts.defaultRate, 0.25);

      container.read(hapticsEnabledProvider.notifier).state = false;
      expect(container.read(hapticsEnabledProvider), isFalse);
    });

    test('can be overridden cleanly with Noop and Fake test doubles', () async {
      final noopTts = NoopTtsService();
      final noopSfx = NoopSfxService();
      final fakeSpeech = FakeSpeechService(
        cannedResults: <String>['water'],
        autoEmitOnStart: true,
      );

      final container = ProviderContainer(
        overrides: <Override>[
          ttsServiceProvider.overrideWithValue(noopTts),
          sfxServiceProvider.overrideWithValue(noopSfx),
          speechServiceProvider.overrideWithValue(fakeSpeech),
        ],
      );
      addTearDown(container.dispose);

      await container.read(ttsServiceProvider).speak('water');
      await container.read(sfxServiceProvider).play(SfxType.correct);

      String? recognized;
      await container
          .read(speechServiceProvider)
          .startListening(
            onResult: (text, isFinal) {
              if (isFinal) {
                recognized = text;
              }
            },
            onError: (_) => fail('Unexpected speech error'),
          );

      expect(noopTts.spokenTexts, <String>['water']);
      expect(noopSfx.played, <SfxType>[SfxType.correct]);
      expect(recognized, 'water');
    });
  });

  group('EdgeAndCloudTtsClient & HybridNeuralTtsService', () {
    test(
      'maps languages to curated Edge neural voices and computes Sec-MS-GEC',
      () {
        expect(
          EdgeAndCloudTtsClient.voiceForLanguage('ur-PK'),
          'ur-PK-UzmaNeural',
        );
        expect(
          EdgeAndCloudTtsClient.voiceForLanguage('hi-IN'),
          'hi-IN-SwaraNeural',
        );
        expect(
          EdgeAndCloudTtsClient.voiceForLanguage('ar-SA'),
          'ar-SA-ZariyahNeural',
        );
        expect(
          EdgeAndCloudTtsClient.voiceForLanguage('ps-AF'),
          'ps-AF-LatifaNeural',
        );
        expect(
          EdgeAndCloudTtsClient.voiceForLanguage('bn-BD'),
          'bn-BD-NabanitaNeural',
        );
        expect(
          EdgeAndCloudTtsClient.voiceForLanguage('en-GB'),
          'en-GB-SoniaNeural',
        );

        final token = EdgeAndCloudTtsClient.generateSecMsGec(
          utcNow: DateTime.utc(2026, 12, 8, 12),
        );
        expect(token, hasLength(64));
        expect(token, matches(RegExp(r'^[0-9A-F]{64}$')));
      },
    );

    test(
      'caches synthesized MP3 offline and falls back to device TTS when unavailable',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'fluento_tts_test_',
        );
        addTearDown(() async {
          if (tempDir.existsSync()) {
            await tempDir.delete(recursive: true);
          }
        });

        var synthCalls = 0;
        final fakeClient = _FakeNeuralTtsClient((text, _, _, _) async {
          synthCalls++;
          if (text == 'offline-fail') {
            return null;
          }
          return Uint8List.fromList(List<int>.filled(256, 73));
        });
        final fallback = NoopTtsService();

        final service = HybridNeuralTtsService(
          neuralClient: fakeClient,
          fallbackTts: fallback,
          cacheDirResolver: () async => tempDir.path,
          playerFactory: () =>
              throw MissingPluginException('No audio plugin in test'),
        );

        // Prefetch warms MP3 disk cache cleanly without failing on headless tests.
        await service.prefetch(<String>['Good morning']);
        expect(synthCalls, 1);
        expect(await service.cachedClipCount(), 1);

        // Second lookup reuses cached MP3 (synthCalls stays 1) and safely falls back
        // to fallbackTts when AudioPlayer throws MissingPluginException in test env.
        await service.speak('Good morning');
        expect(synthCalls, 1);
        expect(fallback.spokenTexts, contains('Good morning'));

        // Network failure falls back cleanly without crashing.
        await service.speak('offline-fail');
        expect(synthCalls, 2);
        expect(fallback.spokenTexts, contains('offline-fail'));

        await service.clearCache();
        expect(await service.cachedClipCount(), 0);
      },
    );
  });
}

class _FakeNeuralTtsClient implements NeuralTtsClient {
  _FakeNeuralTtsClient(this._handler);

  final Future<Uint8List?> Function(
    String text,
    String languageCode,
    String voiceId,
    double rate,
  )
  _handler;

  @override
  Future<Uint8List?> synthesize({
    required String text,
    required String languageCode,
    required String voiceId,
    required double rate,
  }) => _handler(text, languageCode, voiceId, rate);
}
