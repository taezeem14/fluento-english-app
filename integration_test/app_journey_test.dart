import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/backup_service.dart';
import 'package:fluento/core/database/content_seed_service.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/notifications/reminder_service.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/home/presentation/home_path_screen.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/lesson/presentation/lesson_player_screen.dart';
import 'package:fluento/features/onboarding/domain/placement_engine.dart';
import 'package:fluento/features/onboarding/presentation/onboarding_screen.dart';
import 'package:fluento/features/onboarding/presentation/placement_test_screen.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:fluento/features/translator/data/dictionary_and_translator_repository.dart';
import 'package:fluento/features/translator/presentation/translator_screen.dart';
import 'package:fluento/l10n/generated/app_localizations.dart';
import 'package:fluento/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

Future<void> _flush(WidgetTester tester, {int rounds = 6}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  int maxRounds = 50,
}) async {
  for (var i = 0; i < maxRounds && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  await _flush(tester, rounds: 3);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Fluento Device Integration Journeys', () {
    testWidgets(
      '1 & 2: Onboarding + Placement + 100% Offline Bundle Lesson & Translator',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);

        await tester.runAsync<void>(
          () => ContentSeedService(db).seedFromBundle(),
        );

        final offlineRepo = DictionaryAndTranslatorRepository(
          contentDao: db.contentDao,
          profileDao: db.profileDao,
          connectivityChecker: () async => false,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              appDatabaseProvider.overrideWithValue(db),
              ttsServiceProvider.overrideWithValue(NoopTtsService()),
              sfxServiceProvider.overrideWithValue(NoopSfxService()),
              speechServiceProvider.overrideWithValue(FakeSpeechService()),
              reminderServiceProvider.overrideWithValue(FakeReminderService()),
              dictionaryAndTranslatorRepositoryProvider.overrideWithValue(
                offlineRepo,
              ),
            ],
            child: const FluentoApp(),
          ),
        );

        await _pumpUntilFound(tester, find.byType(OnboardingScreen));

        await tester.tap(find.byKey(const Key('onboarding_continue_button')));
        await _flush(tester);
        await tester.tap(find.byKey(const Key('onboarding_continue_button')));
        await _flush(tester);
        await tester.enterText(
          find.byKey(const Key('onboarding_name_field')),
          'Sadia',
        );
        await tester.tap(find.byKey(const Key('onboarding_continue_button')));
        await _flush(tester);

        await tester.tap(find.byKey(const Key('take_placement_test_button')));
        await _pumpUntilFound(tester, find.byType(PlacementTestScreen));

        for (var i = 0; i < PlacementEngine.testLength; i++) {
          await tester.tap(find.byKey(const Key('placement_option_0')));
          await tester.pump(const Duration(milliseconds: 50));
          await tester.tap(find.byKey(const Key('placement_check_button')));
          await tester.pump(const Duration(milliseconds: 100));
          await tester.tap(find.text('CONTINUE'));
          await tester.pump(const Duration(milliseconds: 100));
        }

        await _pumpUntilFound(
          tester,
          find.byKey(const Key('placement_start_learning_button')),
        );
        await tester.tap(
          find.byKey(const Key('placement_start_learning_button')),
        );
        await _pumpUntilFound(tester, find.byType(HomePathScreen));

        // Unmount FluentoApp ProviderScope cleanly before mounting TranslatorScreen.
        await tester.pumpWidget(const SizedBox.shrink());
        await _flush(tester, rounds: 2);

        // Verify offline Translator works completely offline on device.
        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              appDatabaseProvider.overrideWithValue(db),
              ttsServiceProvider.overrideWithValue(NoopTtsService()),
              dictionaryAndTranslatorRepositoryProvider.overrideWithValue(
                offlineRepo,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const TranslatorScreen(),
            ),
          ),
        );
        await _pumpUntilFound(tester, find.textContaining('ready offline'));
        await tester.enterText(
          find.byKey(const Key('translator_input_field')),
          'hello',
        );
        await _flush(tester);
        await tester.scrollUntilVisible(
          find.text('سلام'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('سلام'), findsWidgets);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 100));
      },
    );

    testWidgets(
      '3 & 4: Backup Export -> Reset -> Import AND Mid-Lesson Snapshot Resume',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);

        await tester.runAsync<void>(
          () => ContentSeedService(db).seedFromBundle(),
        );
        await tester.runAsync<void>(() async {
          await db.profileDao.upsertProfile(
            ProfilesCompanion.insert(
              id: 'p_dev',
              name: 'Bilal',
              levelCefr: const Value('A2'),
              onboardingComplete: const Value(true),
            ),
          );
          await db.gamificationDao.addXpEvent(
            XpEventsCompanion.insert(
              profileId: 'p_dev',
              source: 'lesson',
              amount: 60,
              localDate: '2026-12-08',
            ),
          );
        });

        final backup = BackupService(db);
        final json = await tester.runAsync<String>(backup.exportJson);
        await tester.runAsync<void>(backup.resetAllUserData);
        final restored = await tester.runAsync<BackupImportResult>(
          () => backup.importJson(json!),
        );
        expect(restored?.xpEventsRestored, 1);

        await tester.runAsync<void>(() async {
          await db.progressDao.saveActiveLessonSession(
            ActiveLessonSessionsCompanion.insert(
              profileId: 'p_dev',
              lessonId: 'u1_s1_l1',
              stateJson: const LessonSessionSnapshot(
                lessonId: 'u1_s1_l1',
                queueExerciseIds: <String>[
                  'u1_s1_l1_ex1',
                  'u1_s1_l1_ex2',
                  'u1_s1_l1_ex3',
                ],
                currentIndex: 1,
                initialTotal: 3,
                currentCombo: 0,
                maxCombo: 0,
                correctFirstTry: 0,
                totalAnswered: 1,
                mistakesMade: 1,
                elapsedSeconds: 18,
                learnedVocabWords: <LearnedVocabEntry>[],
              ).toJsonString(),
            ),
          );
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              appDatabaseProvider.overrideWithValue(db),
              ttsServiceProvider.overrideWithValue(NoopTtsService()),
              sfxServiceProvider.overrideWithValue(NoopSfxService()),
              speechServiceProvider.overrideWithValue(FakeSpeechService()),
              activeProfileIdProvider.overrideWith((ref) => 'p_dev'),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const LessonPlayerScreen(lessonId: 'u1_s1_l1'),
            ),
          ),
        );

        await _pumpUntilFound(
          tester,
          find.byKey(const Key('lesson_close_button')),
        );
        expect(find.byKey(const Key('lesson_close_button')), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 100));
      },
    );
  });
}
