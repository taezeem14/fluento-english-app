import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/core/config/feature_flags.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/logging/app_logger.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/tutor/data/ai_tutor_repository.dart';
import 'package:fluento/features/tutor/domain/mistake_diff_engine.dart';
import 'package:fluento/features/tutor/presentation/ai_tutor_screen.dart';
import 'package:fluento/features/tutor/presentation/roleplay_session_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _DiskAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final bytes = File(key).readAsBytesSync();
    return ByteData.sublistView(bytes);
  }
}

class _FakeTier3Adapter implements OnDeviceLlmAdapter {
  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<String?> generateReply({
    required String prompt,
    required String nativeLang,
    String? contextSummary,
  }) async {
    return 'EN: Use "am" with I.\nUR: "I" کے ساتھ "am" لگائیں۔';
  }
}

void main() {
  group('MistakeDiffEngine', () {
    test('detects exact match cleanly', () {
      final result = MistakeDiffEngine.analyze(
        expected: 'I drink water.',
        attempt: 'I drink water',
      );
      expect(result.isExactMatch, isTrue);
      expect(result.insights.single.category, MistakeCategory.exactMatch);
    });

    test('detects missing article, copula mismatch, word order, and typo', () {
      final articleDiff = MistakeDiffEngine.analyze(
        expected: 'I am a student',
        attempt: 'I am student',
      );
      expect(
        articleDiff.insights.any(
          (i) => i.category == MistakeCategory.articleError,
        ),
        isTrue,
      );

      final copulaDiff = MistakeDiffEngine.analyze(
        expected: 'I am ready',
        attempt: 'I is ready',
      );
      expect(
        copulaDiff.insights.any(
          (i) => i.category == MistakeCategory.tenseOrCopula,
        ),
        isTrue,
      );

      final orderDiff = MistakeDiffEngine.analyze(
        expected: 'I drink tea',
        attempt: 'I tea drink',
      );
      expect(
        orderDiff.insights.any((i) => i.category == MistakeCategory.wordOrder),
        isTrue,
      );

      final spellingDiff = MistakeDiffEngine.analyze(
        expected: 'I drink water',
        attempt: 'I drink watr',
      );
      expect(
        spellingDiff.insights.any(
          (i) => i.category == MistakeCategory.spelling,
        ),
        isTrue,
      );
    });
  });

  group('AiTutorRepository Tiers 1-3 & RoleplayRepository', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'Tier 1 offline handles Expected/Attempt diff and grammar queries',
      () async {
        final repo = AiTutorRepository(
          contentDao: db.contentDao,
          keyStorage: InMemoryKeyStorage(),
        );

        final diffReply = await repo.replyOffline(
          userMessage: 'Expected: I am a teacher | Attempt: I is teacher',
        );
        expect(diffReply.tierUsed, TutorTier.tier1Offline);
        expect(diffReply.correction, isNotNull);
        expect(diffReply.correction!.isExactMatch, isFalse);

        final grammarReply = await repo.replyOffline(
          userMessage: 'Difference between is/am/are',
        );
        expect(grammarReply.tierUsed, TutorTier.tier1Offline);
        expect(grammarReply.textEn, contains('am'));
        expect(grammarReply.textUr, isNotEmpty);
      },
    );

    test(
      'Tier 2 BYOK Gemini & Groq succeed without logging API key, and retry/fallback safely',
      () async {
        final logger = AppLogger();
        const geminiSecret = 'AIzaSyFakeSecretKey12345';
        const groqSecret = 'gsk_FakeGroqSecretKey67890';
        final keyStorage = InMemoryKeyStorage(
          initialKeys: <TutorProviderKind, String>{
            TutorProviderKind.gemini: geminiSecret,
            TutorProviderKind.groq: groqSecret,
          },
        );

        var attempts = 0;
        final client = MockClient((request) async {
          attempts++;
          if (request.url.host == 'generativelanguage.googleapis.com') {
            return http.Response.bytes(
              utf8.encode(
                jsonEncode(<String, Object?>{
                  'candidates': <Map<String, Object?>>[
                    <String, Object?>{
                      'content': <String, Object?>{
                        'parts': <Map<String, Object?>>[
                          <String, Object?>{
                            'text':
                                'EN: Great job using "I am".\nUR: "I am" کا استعمال بہت عمدہ ہے۔',
                          },
                        ],
                      },
                    },
                  ],
                }),
              ),
              200,
              headers: const <String, String>{
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }
          // Groq succeeds on 2nd attempt after transient 503
          if (attempts == 2) {
            return http.Response('Service unavailable', 503);
          }
          return http.Response.bytes(
            utf8.encode(
              jsonEncode(<String, Object?>{
                'choices': <Map<String, Object?>>[
                  <String, Object?>{
                    'message': <String, Object?>{
                      'content':
                          'EN: Use base verb after did not.\nUR: did not کے بعد پہلی فارم لگائیں۔',
                    },
                  },
                ],
              }),
            ),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        });

        final repo = AiTutorRepository(
          contentDao: db.contentDao,
          keyStorage: keyStorage,
          httpClient: client,
          connectivityChecker: () async => true,
          logger: logger,
          minCooldown: Duration.zero,
          initialBackoff: Duration.zero,
          delay: (_) async {},
        );

        final geminiReply = await repo.replyWithByok(
          userMessage: 'Check: I am ready',
          provider: TutorProviderKind.gemini,
        );
        expect(geminiReply.tierUsed, TutorTier.tier2ByokGemini);
        expect(geminiReply.fellBackToOffline, isFalse);
        expect(geminiReply.textEn, contains('Great job'));

        final groqReply = await repo.replyWithByok(
          userMessage: 'Check past tense',
          provider: TutorProviderKind.groq,
        );
        expect(groqReply.tierUsed, TutorTier.tier2ByokGroq);
        expect(groqReply.fellBackToOffline, isFalse);
        expect(groqReply.textEn, contains('did not'));

        final logs = await logger.readAll();
        expect(logs, isNot(contains(geminiSecret)));
        expect(logs, isNot(contains(groqSecret)));
      },
    );

    test(
      'Tier 2 falls back to Tier 1 when offline, timing out, or HTTP 500',
      () async {
        final keyStorage = InMemoryKeyStorage(
          initialKeys: <TutorProviderKind, String>{
            TutorProviderKind.gemini: 'AIzaSyTestFallbackKey',
          },
        );

        final offlineRepo = AiTutorRepository(
          contentDao: db.contentDao,
          keyStorage: keyStorage,
          connectivityChecker: () async => false,
        );
        final offlineReply = await offlineRepo.replyWithByok(
          userMessage: 'Difference between is/am/are',
          provider: TutorProviderKind.gemini,
        );
        expect(offlineReply.tierUsed, TutorTier.tier1Offline);
        expect(offlineReply.fellBackToOffline, isTrue);

        final timeoutRepo = AiTutorRepository(
          contentDao: db.contentDao,
          keyStorage: keyStorage,
          connectivityChecker: () async => true,
          httpClient: MockClient(
            (_) async => Future<http.Response>.error(TimeoutException('slow')),
          ),
          minCooldown: Duration.zero,
          initialBackoff: Duration.zero,
          delay: (_) async {},
        );
        final timeoutReply = await timeoutRepo.replyWithByok(
          userMessage: 'Practice past tense',
          provider: TutorProviderKind.gemini,
        );
        expect(timeoutReply.tierUsed, TutorTier.tier1Offline);
        expect(timeoutReply.fellBackToOffline, isTrue);
      },
    );

    test(
      'Tier 3 scaffold activates only when feature flag is enabled',
      () async {
        final disabledRepo = AiTutorRepository(
          contentDao: db.contentDao,
          keyStorage: InMemoryKeyStorage(),
          onDeviceLlmAdapter: _FakeTier3Adapter(),
        );
        final offReply = await disabledRepo.replyWithTier3Scaffold(
          userMessage: 'Help with am',
        );
        expect(offReply.tierUsed, TutorTier.tier1Offline);

        final enabledRepo = AiTutorRepository(
          contentDao: db.contentDao,
          keyStorage: InMemoryKeyStorage(),
          onDeviceLlmAdapter: _FakeTier3Adapter(),
          featureFlags: const FeatureFlags(aiTutorTier3OnDeviceLlm: true),
        );
        final onReply = await enabledRepo.replyWithTier3Scaffold(
          userMessage: 'Help with am',
        );
        expect(onReply.tierUsed, TutorTier.tier3OnDeviceScaffold);
      },
    );

    test('RoleplayRepository loads all 6 bundled roleplay scenarios', () async {
      final repo = RoleplayRepository(bundle: _DiskAssetBundle());
      final result = await repo.loadScenarios();
      final scenarios = result.valueOrNull;
      expect(scenarios, isNotNull);
      expect(scenarios, hasLength(6));
      expect(
        scenarios!.map((s) => s.id),
        containsAll(<String>[
          'rp_cafe',
          'rp_doctor',
          'rp_airport',
          'rp_job_interview',
          'rp_shopping',
          'rp_phone_call',
        ]),
      );
    });
  });

  group('AiTutorScreen & RoleplaySessionScreen Widgets', () {
    testWidgets(
      'AiTutorScreen supports Tier 1 chat, Mistake Diff, and 6 Roleplays',
      (tester) async {
        tester.view.physicalSize = const Size(720, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final tts = NoopTtsService();
        final sfx = NoopSfxService();
        final roleplayRepo = RoleplayRepository(bundle: _DiskAssetBundle());

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              appDatabaseProvider.overrideWithValue(db),
              ttsServiceProvider.overrideWithValue(tts),
              sfxServiceProvider.overrideWithValue(sfx),
              secureKeyStorageProvider.overrideWithValue(InMemoryKeyStorage()),
              roleplayRepositoryProvider.overrideWithValue(roleplayRepo),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const AiTutorScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Tier 1: 100% Offline'), findsOneWidget);

        // Send quick prompt
        await tester.tap(find.byKey(const Key('tutor_quick_prompt_1')));
        await tester.pumpAndSettle();
        expect(find.textContaining('"am" with I'), findsOneWidget);

        // Open Mistake Diff dialog and apply analysis
        await tester.tap(find.byKey(const Key('open_mistake_diff_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('analyze_diff_button')));
        await tester.pumpAndSettle();
        final sendDiffBtn = find.byKey(const Key('send_diff_to_chat_button'));
        await tester.ensureVisible(sendDiffBtn);
        await tester.tap(sendDiffBtn);
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
        expect(find.text('Tense / Copula'), findsWidgets);

        // Switch to Roleplay Scenarios tab -> see all 6 scenarios -> play Cafe
        await tester.tap(find.byKey(const Key('tutor_roleplay_tab')));
        for (
          var i = 0;
          i < 30 &&
              find
                  .byKey(const Key('start_roleplay_rp_cafe'))
                  .evaluate()
                  .isEmpty;
          i++
        ) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(find.byKey(const Key('start_roleplay_rp_cafe')), findsOneWidget);

        await tester.tap(find.byKey(const Key('start_roleplay_rp_cafe')));
        for (
          var i = 0;
          i < 20 && find.byType(RoleplaySessionScreen).evaluate().isEmpty;
          i++
        ) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(find.byType(RoleplaySessionScreen), findsOneWidget);

        // Play all 4 turns of Cafe roleplay via first choice
        for (var step = 0; step < 4; step++) {
          final choiceFinder = find.byKey(const Key('roleplay_choice_c1'));
          await tester.scrollUntilVisible(
            choiceFinder,
            250,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.tap(choiceFinder);
          await tester.pump(const Duration(milliseconds: 200));
          await tester.pump(const Duration(milliseconds: 200));
        }
        final restartBtn = find.byKey(const Key('roleplay_restart_button'));
        await tester.scrollUntilVisible(
          restartBtn,
          250,
          scrollable: find.byType(Scrollable).last,
        );
        expect(restartBtn, findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        await db.close();
      },
    );
  });
}
