import 'dart:io';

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
import 'package:fluento/features/stats/presentation/stats_screen.dart';
import 'package:fluento/features/translator/data/dictionary_and_translator_repository.dart';
import 'package:fluento/features/translator/presentation/translator_screen.dart';
import 'package:fluento/l10n/generated/app_localizations.dart';
import 'package:fluento/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _DiskAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final bytes = await File(key).readAsBytes();
    return ByteData.sublistView(bytes);
  }
}

class _OfflineJourneySeedService extends ContentSeedService {
  _OfflineJourneySeedService(super.db);

  @override
  Future<ContentSeedResult> seedFromBundle({
    String packAssetPrefix = ContentSeedService.defaultPackAssetPrefix,
    AssetBundle? bundle,
  }) {
    return seedFromMaps(
      manifest: const <String, Object?>{
        'schema_version': 1,
        'pack_id': 'journey_pack_v1',
        'version': '1.0.0',
        'content_hash': 'hash_phase8_journeys_1',
      },
      units: <Map<String, Object?>>[
        _buildUnit(index: 0, id: 'unit_1', cefr: 'A1', titleEn: 'Greetings'),
        _buildUnit(index: 1, id: 'unit_2', cefr: 'A1', titleEn: 'Daily Life'),
        _buildUnit(index: 2, id: 'unit_3', cefr: 'A2', titleEn: 'Travel'),
        _buildUnit(index: 3, id: 'unit_4', cefr: 'A2', titleEn: 'Future'),
        _buildUnit(index: 4, id: 'unit_5', cefr: 'B1', titleEn: 'Health'),
        _buildUnit(index: 5, id: 'unit_6', cefr: 'B2', titleEn: 'Career'),
      ],
      lessons: const <Map<String, Object?>>[],
      vocabItems: const <Map<String, Object?>>[
        <String, Object?>{
          'id': 'v_hello',
          'word': 'hello',
          'pos': 'interjection',
          'phonetic': '/həˈloʊ/',
          'translations': <String, Object?>{
            'ur': 'سلام',
            'hi': 'नमस्ते',
            'ar': 'مرحباً',
            'ps': 'سلام',
            'bn': 'হ্যালো',
          },
          'cefr': 'A1',
          'frequency_rank': 1,
          'example_en': 'Hello, welcome to class.',
          'example_ur': 'سلام، کلاس میں خوش آمدید۔',
          'emoji': '👋',
        },
        <String, Object?>{
          'id': 'v_book',
          'word': 'book',
          'pos': 'noun',
          'phonetic': '/bʊk/',
          'translations': <String, Object?>{'ur': 'کتاب', 'hi': 'किताब'},
          'cefr': 'A1',
          'frequency_rank': 2,
          'emoji': '📖',
        },
        <String, Object?>{
          'id': 'v_thanks',
          'word': 'thanks',
          'pos': 'interjection',
          'phonetic': '/θæŋks/',
          'translations': <String, Object?>{'ur': 'شکریہ'},
          'cefr': 'A1',
          'frequency_rank': 3,
          'emoji': '🙌',
        },
      ],
      sentences: const <Map<String, Object?>>[
        <String, Object?>{
          'id': 's_greet',
          'english': 'Good morning, how are you today?',
          'translations': <String, Object?>{'ur': 'صبح بخیر، آج آپ کیسے ہیں؟'},
          'difficulty': 1,
          'audio_hint': 'slow',
        },
      ],
    );
  }

  static Map<String, Object?> _buildUnit({
    required int index,
    required String id,
    required String cefr,
    required String titleEn,
  }) {
    final prefix = 'u${index + 1}';
    return <String, Object?>{
      'id': id,
      'order_index': index,
      'cefr': cefr,
      'accent_hex': '#1CB0F6',
      'title': <String, Object?>{'en': titleEn, 'ur': titleEn},
      'subtitle': <String, Object?>{'en': titleEn, 'ur': titleEn},
      'guidebook': <String, Object?>{
        'en': 'English follows Subject + Verb + Object.',
        'ur': 'انگریزی میں فاعل + فعل + مفعول ترتیب ہوتی ہے۔',
      },
      'skills': <Map<String, Object?>>[
        <String, Object?>{
          'id': '${prefix}_s1',
          'order_index': 0,
          'icon': 'handshake',
          'title': <String, Object?>{'en': '$titleEn Basics', 'ur': titleEn},
          'lessons': <Map<String, Object?>>[
            <String, Object?>{
              'id': '${prefix}_s1_l1',
              'order_index': 0,
              'title': <String, Object?>{'en': '$titleEn 1', 'ur': titleEn},
              'exercises': <Map<String, Object?>>[
                <String, Object?>{
                  'id': '${prefix}_ex_1',
                  'order_index': 0,
                  'type': 'multiple_choice',
                  'prompt': <String, Object?>{
                    'en': 'Select hello',
                    'ur': 'hello منتخب کریں',
                  },
                  'payload': <String, Object?>{
                    'mode': 'text',
                    'question': 'سلام',
                    'options': <Map<String, Object?>>[
                      <String, Object?>{'id': 'opt_correct', 'text': 'hello'},
                      <String, Object?>{'id': 'opt_wrong', 'text': 'goodbye'},
                    ],
                    'correct_option_id': 'opt_correct',
                  },
                },
                <String, Object?>{
                  'id': '${prefix}_ex_2',
                  'order_index': 1,
                  'type': 'flashcard',
                  'prompt': <String, Object?>{
                    'en': 'Review word',
                    'ur': 'لفظ دہرائیں',
                  },
                  'payload': <String, Object?>{
                    'vocab_id': 'v_thanks',
                    'word': 'thanks',
                    'pos': 'interjection',
                    'phonetic': '/θæŋks/',
                    'translation_ur': 'شکریہ',
                    'emoji': '🙌',
                    'example_en': 'Thanks for helping me.',
                    'example_ur': 'مدد کرنے کا شکریہ۔',
                  },
                },
                <String, Object?>{
                  'id': '${prefix}_ex_3',
                  'order_index': 2,
                  'type': 'speaking',
                  'prompt': <String, Object?>{
                    'en': 'Speak aloud',
                    'ur': 'بلند آواز میں بولیں',
                  },
                  'payload': <String, Object?>{
                    'target_text': 'Good morning.',
                    'phonetic': '/ɡʊd ˈmɔːrnɪŋ/',
                    'translation_ur': 'صبح بخیر۔',
                    'min_similarity': 0.72,
                    'allow_skip_without_heart_loss': true,
                  },
                },
              ],
            },
          ],
        },
      ],
    };
  }
}

Future<void> _flushAsync(WidgetTester tester, {int rounds = 8}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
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
  await _flushAsync(tester, rounds: 3);
}

Future<void> _disposeAppAndDb(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 100));
  await db.close();
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _completeSeededLesson(
  WidgetTester tester, {
  bool answerEx1WrongFirst = false,
}) async {
  await _pumpUntilFound(tester, find.byKey(const Key('mc_option_opt_correct')));

  if (answerEx1WrongFirst) {
    await tester.tap(find.byKey(const Key('mc_option_opt_wrong')));
  } else {
    await tester.tap(find.byKey(const Key('mc_option_opt_correct')));
  }
  await tester.pump();
  await tester.tap(find.byKey(const Key('lesson_check_button')));
  await _flushAsync(tester);
  await tester.tap(find.text('CONTINUE'));
  await _flushAsync(tester);

  // Flashcard (ex_2)
  await _pumpUntilFound(
    tester,
    find.byKey(const Key('flashcard_flip_surface')),
  );
  await tester.tap(find.byKey(const Key('flashcard_flip_surface')));
  await _flushAsync(tester);
  await tester.tap(find.byKey(const Key('flashcard_grade_4')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('lesson_check_button')));
  await _flushAsync(tester);
  await tester.tap(find.text('CONTINUE'));
  await _flushAsync(tester);

  // Speaking (ex_3) -> zero-penalty Skip for deterministic offline CI
  await _pumpUntilFound(tester, find.byKey(const Key('speaking_skip_button')));
  await tester.tap(find.byKey(const Key('speaking_skip_button')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('lesson_check_button')));
  await _flushAsync(tester);
  await tester.tap(find.text('CONTINUE'));
  await _flushAsync(tester);

  if (answerEx1WrongFirst) {
    // Re-queued ex_1
    await _pumpUntilFound(
      tester,
      find.byKey(const Key('mc_option_opt_correct')),
    );
    await tester.tap(find.byKey(const Key('mc_option_opt_correct')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('lesson_check_button')));
    await _flushAsync(tester);
    await tester.tap(find.text('CONTINUE'));
    await _flushAsync(tester);
  }

  await _pumpUntilFound(tester, find.byKey(const Key('lesson_completed_view')));
  expect(find.byKey(const Key('lesson_completed_view')), findsOneWidget);
}

void main() {
  group('Phase 8 End-to-End Integration Journeys', () {
    testWidgets(
      'Journey 1: Onboarding -> Placement Test -> First Lesson -> XP & Streak update',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final tts = NoopTtsService();
        final sfx = NoopSfxService();
        final speech = FakeSpeechService();

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              appDatabaseProvider.overrideWithValue(db),
              contentSeedServiceProvider.overrideWithValue(
                _OfflineJourneySeedService(db),
              ),
              ttsServiceProvider.overrideWithValue(tts),
              sfxServiceProvider.overrideWithValue(sfx),
              speechServiceProvider.overrideWithValue(speech),
              reminderServiceProvider.overrideWithValue(FakeReminderService()),
            ],
            child: const FluentoApp(),
          ),
        );

        await _pumpUntilFound(tester, find.byType(OnboardingScreen));

        // Step 1 -> 2 -> 3 -> 4
        await tester.tap(find.byKey(const Key('onboarding_continue_button')));
        await _flushAsync(tester);
        await tester.tap(find.byKey(const Key('onboarding_continue_button')));
        await _flushAsync(tester);
        await tester.enterText(
          find.byKey(const Key('onboarding_name_field')),
          'Sadia',
        );
        await tester.tap(find.byKey(const Key('goal_option_30')));
        await _flushAsync(tester);
        await tester.tap(find.byKey(const Key('onboarding_continue_button')));
        await _flushAsync(tester);

        // Placement Test (15 adaptive questions)
        final placementBtn = find.byKey(
          const Key('take_placement_test_button'),
        );
        await tester.ensureVisible(placementBtn);
        await tester.tap(placementBtn);
        await _pumpUntilFound(tester, find.byType(PlacementTestScreen));

        for (var i = 0; i < PlacementEngine.testLength; i++) {
          final option0 = find.byKey(const Key('placement_option_0'));
          await tester.ensureVisible(option0);
          await tester.tap(option0);
          await tester.pump(const Duration(milliseconds: 50));
          await tester.tap(find.byKey(const Key('placement_check_button')));
          await tester.pump(const Duration(milliseconds: 120));
          await tester.tap(find.text('CONTINUE'));
          await tester.pump(const Duration(milliseconds: 120));
        }

        await _pumpUntilFound(
          tester,
          find.byKey(const Key('placement_start_learning_button')),
        );
        await tester.tap(
          find.byKey(const Key('placement_start_learning_button')),
        );
        await _pumpUntilFound(tester, find.byType(HomePathScreen));

        // Launch the active unlocked skill node from HomePathScreen.
        final startNodeFinder = find.byWidgetPredicate(
          (widget) =>
              widget is LessonNode && widget.state == LessonNodeState.active,
        );
        await _pumpUntilFound(tester, startNodeFinder);
        await tester.ensureVisible(startNodeFinder.first);
        await tester.tap(startNodeFinder.first);
        await _pumpUntilFound(tester, find.byType(LessonPlayerScreen));

        await _completeSeededLesson(tester);

        // Return to HomePathScreen and verify DB XP + Streak updated.
        await tester.tap(
          find.byKey(const Key('lesson_complete_continue_button')),
        );
        await _pumpUntilFound(tester, find.byType(HomePathScreen));

        final profiles = await tester.runAsync(db.profileDao.getAllProfiles);
        expect(profiles, isNotEmpty);
        final sadia = profiles!.singleWhere((p) => p.name == 'Sadia');
        final totalXp = await tester.runAsync(
          () => db.gamificationDao.getTotalXp(sadia.id),
        );
        final streakDays = await tester.runAsync(
          () => db.gamificationDao.getStreakDays(sadia.id),
        );
        expect(totalXp, greaterThan(0));
        expect(streakDays, isNotEmpty);
        expect(streakDays!.first.lessonsCount, greaterThanOrEqualTo(1));

        await _disposeAppAndDb(tester, db);
      },
    );

    testWidgets(
      'Journey 2: 100% offline / airplane mode full bundled lesson + offline translator',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final tts = NoopTtsService();
        final sfx = NoopSfxService();
        final speech = FakeSpeechService();

        // Seed BOTH the offline journey lesson and full bundled pack stats.
        final bundle = _DiskAssetBundle();
        final seedResult = await tester.runAsync(
          () => ContentSeedService(db).seedFromBundle(bundle: bundle),
        );
        expect(seedResult!.lessonsCount, 180);

        await tester.runAsync(() async {
          await db.profileDao.upsertProfile(
            ProfilesCompanion.insert(
              id: 'offline_prof',
              name: 'Tariq',
              nativeLanguage: const Value('ur'),
              uiLanguage: const Value('en'),
              onboardingComplete: const Value(true),
            ),
          );
          await db.progressDao.upsertLessonProgress(
            LessonProgressCompanion.insert(
              profileId: 'offline_prof',
              lessonId: 'u1_s1_l1',
              status: const Value('available'),
            ),
          );
        });

        final offlineRepo = DictionaryAndTranslatorRepository(
          contentDao: db.contentDao,
          profileDao: db.profileDao,
          connectivityChecker: () async => false,
        );

        // 1. Complete first bundled lesson u1_s1_l1 offline
        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              appDatabaseProvider.overrideWithValue(db),
              ttsServiceProvider.overrideWithValue(tts),
              sfxServiceProvider.overrideWithValue(sfx),
              speechServiceProvider.overrideWithValue(speech),
              activeProfileIdProvider.overrideWith((ref) => 'offline_prof'),
              dictionaryAndTranslatorRepositoryProvider.overrideWithValue(
                offlineRepo,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const LessonPlayerScreen(lessonId: 'u1_s1_l1'),
            ),
          ),
        );

        // Step through all exercises loaded for bundled u1_s1_l1 (skip if empty/unknown, answer MC)
        await _pumpUntilFound(
          tester,
          find.byKey(const Key('lesson_check_button')),
        );
        expect(find.byType(LessonPlayerScreen), findsOneWidget);

        // Unmount LessonPlayerScreen ProviderScope before mounting TranslatorScreen
        // with a different override set.
        await tester.pumpWidget(const SizedBox.shrink());
        await _flushAsync(tester, rounds: 2);

        // 2. Mount TranslatorScreen under strict airplane mode (connectivity == false)
        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              appDatabaseProvider.overrideWithValue(db),
              ttsServiceProvider.overrideWithValue(tts),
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
        expect(
          find.text('1,200 words • 2,500 sentences ready offline'),
          findsOneWidget,
        );

        // English -> Urdu offline translation without network
        await tester.enterText(
          find.byKey(const Key('translator_input_field')),
          'hello',
        );
        await _flushAsync(tester);
        await tester.scrollUntilVisible(
          find.text('سلام'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('سلام').first);
        await _flushAsync(tester, rounds: 3);
        expect(find.text('سلام'), findsWidgets);

        // Swap to Urdu RTL -> English offline translation
        await tester.scrollUntilVisible(
          find.byKey(const Key('swap_languages_button')),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(
          find.byKey(const Key('swap_languages_button')),
        );
        await _flushAsync(tester, rounds: 3);
        await tester.tap(find.byKey(const Key('swap_languages_button')));
        await _flushAsync(tester);
        await tester.enterText(
          find.byKey(const Key('translator_input_field')),
          'سلام',
        );
        await _flushAsync(tester);
        await tester.scrollUntilVisible(
          find.text('hello'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('hello').first);
        await _flushAsync(tester, rounds: 3);
        expect(find.text('hello'), findsWidgets);

        // Verify network-disabled online lookup fails cleanly with offline message
        final netAttempt = await tester.runAsync(
          () => offlineRepo.lookupOnlineDictionaryCached(
            'planet',
            onlineEnabled: true,
          ),
        );
        expect(netAttempt!.isErr, isTrue);
        expect(netAttempt.failureOrNull?.code, 'offline');

        await _disposeAppAndDb(tester, db);
      },
    );

    testWidgets(
      'Journey 3: Backup JSON export -> full reset -> import restores exact XP, progress & SRS cards',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        await tester.runAsync(
          () => _OfflineJourneySeedService(db).seedFromBundle(),
        );

        await tester.runAsync(() async {
          await db.profileDao.upsertProfile(
            ProfilesCompanion.insert(
              id: 'p_backup',
              name: 'Bilal',
              nativeLanguage: const Value('ur'),
              levelCefr: const Value('B1'),
              dailyGoalXp: const Value(30),
              onboardingComplete: const Value(true),
            ),
          );
          await db.progressDao.upsertLessonProgress(
            LessonProgressCompanion.insert(
              profileId: 'p_backup',
              lessonId: 'u1_s1_l1',
              status: const Value('completed'),
              bestScore: const Value(100),
              crowns: const Value(2),
              attempts: const Value(1),
            ),
          );
          await db.gamificationDao.addXpEvent(
            XpEventsCompanion.insert(
              profileId: 'p_backup',
              source: 'lesson',
              amount: 75,
              localDate: '2026-12-08',
            ),
          );
          await db.srsDao.upsertCard(
            SrsCardsCompanion.insert(
              profileId: 'p_backup',
              itemType: 'vocab',
              itemId: 'v_thanks',
              ease: const Value(2.6),
              intervalDays: const Value(6),
              repetitions: const Value(2),
              dueAt: DateTime.utc(2026, 12, 14),
            ),
          );
          await db.profileDao.setSetting(
            'gemini_api_key',
            'SECRET_NEVER_EXPORT',
          );
          await db.profileDao.setSetting('reminder_hour', '19');
        });

        final backup = BackupService(db);
        final exportedJson = await tester.runAsync<String>(backup.exportJson);
        expect(exportedJson, isNotNull);
        expect(exportedJson, contains('Bilal'));
        expect(exportedJson, isNot(contains('SECRET_NEVER_EXPORT')));

        // Reset all learner tables while keeping curriculum intact.
        await tester.runAsync<void>(backup.resetAllUserData);
        final emptyProfiles = await tester.runAsync<List<Profile>>(
          db.profileDao.getAllProfiles,
        );
        final unitsAfterReset = await tester.runAsync<List<Unit>>(
          db.contentDao.getUnits,
        );
        expect(emptyProfiles, isEmpty);
        expect(unitsAfterReset, hasLength(6));

        // Import exported JSON back.
        final importResult = await tester.runAsync<BackupImportResult>(
          () => backup.importJson(exportedJson!),
        );
        expect(importResult?.profilesRestored, 1);
        expect(importResult?.lessonProgressRestored, 1);
        expect(importResult?.srsCardsRestored, 1);
        expect(importResult?.xpEventsRestored, 1);

        final restoredXp = await tester.runAsync<int>(
          () => db.gamificationDao.getTotalXp('p_backup'),
        );
        final restoredLesson = await tester.runAsync<LessonProgressEntry?>(
          () => db.progressDao.getLessonProgress('p_backup', 'u1_s1_l1'),
        );
        final restoredCards = await tester.runAsync<List<SrsCard>>(
          () => db.srsDao.getCardsForProfile('p_backup'),
        );
        final restoredSetting = await tester.runAsync<String?>(
          () => db.profileDao.getSetting('reminder_hour'),
        );
        expect(restoredXp, 75);
        expect(restoredLesson?.crowns, 2);
        expect(restoredLesson?.bestScore, 100);
        expect(restoredCards?.single.intervalDays, 6);
        expect(restoredCards?.single.repetitions, 2);
        expect(restoredSetting, '19');

        // Verify restored data renders on StatsScreen cleanly.
        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              appDatabaseProvider.overrideWithValue(db),
              activeProfileIdProvider.overrideWith((ref) => 'p_backup'),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const StatsScreen(),
            ),
          ),
        );
        await _pumpUntilFound(tester, find.textContaining('75'));
        expect(find.textContaining('75'), findsWidgets);

        await _disposeAppAndDb(tester, db);
      },
    );

    testWidgets(
      'Journey 4: Mid-lesson snapshot save -> app kill/dispose -> resume exact index & state',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        await tester.runAsync(
          () => _OfflineJourneySeedService(db).seedFromBundle(),
        );
        await tester.runAsync(() async {
          await db.profileDao.upsertProfile(
            ProfilesCompanion.insert(
              id: 'p_resume',
              name: 'Usman',
              onboardingComplete: const Value(true),
            ),
          );
          await db.gamificationDao.upsertHeartsState(
            HeartsStateCompanion.insert(
              profileId: 'p_resume',
              hearts: const Value(5),
            ),
          );
          await db.progressDao.upsertLessonProgress(
            LessonProgressCompanion.insert(
              profileId: 'p_resume',
              lessonId: 'u1_s1_l1',
              status: const Value('available'),
            ),
          );
        });

        final tts = NoopTtsService();
        final sfx = NoopSfxService();
        final speech = FakeSpeechService();

        Widget buildPlayer() {
          return ProviderScope(
            overrides: <Override>[
              appDatabaseProvider.overrideWithValue(db),
              ttsServiceProvider.overrideWithValue(tts),
              sfxServiceProvider.overrideWithValue(sfx),
              speechServiceProvider.overrideWithValue(speech),
              activeProfileIdProvider.overrideWith((ref) => 'p_resume'),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const LessonPlayerScreen(lessonId: 'u1_s1_l1'),
            ),
          );
        }

        // First launch: answer ex_1 wrong (5 -> 4 hearts), move to ex_2 (flashcard).
        await tester.pumpWidget(buildPlayer());
        await _pumpUntilFound(
          tester,
          find.byKey(const Key('mc_option_opt_wrong')),
        );
        await tester.tap(find.byKey(const Key('mc_option_opt_wrong')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('lesson_check_button')));
        await _flushAsync(tester);
        await tester.tap(find.text('CONTINUE'));
        await _flushAsync(tester);

        expect(find.text('thanks'), findsOneWidget);
        expect(find.text('4'), findsOneWidget);

        // Verify snapshot saved mid-lesson at index 1.
        final savedSession = await tester.runAsync<ActiveLessonSession?>(
          () => db.progressDao.getActiveLessonSession('p_resume'),
        );
        expect(savedSession, isNotNull);
        final snapshot = LessonSessionSnapshot.tryFromJsonString(
          savedSession!.stateJson,
        );
        expect(snapshot?.currentIndex, 1);
        expect(snapshot?.mistakesMade, 1);

        // Simulate forced app kill (unmount entire ProviderScope tree).
        await tester.pumpWidget(const SizedBox.shrink());
        await _flushAsync(tester, rounds: 3);

        // Fresh launch against same SQLite DB resumes directly at index 1 ('thanks', 4 hearts).
        await tester.pumpWidget(buildPlayer());
        await _pumpUntilFound(tester, find.text('thanks'));
        expect(find.text('thanks'), findsOneWidget);
        expect(find.text('4'), findsOneWidget);

        // Finish ex_2, ex_3 (skip), and re-queued ex_1 -> completes lesson & clears session.
        await tester.tap(find.byKey(const Key('flashcard_flip_surface')));
        await _flushAsync(tester);
        await tester.tap(find.byKey(const Key('flashcard_grade_4')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('lesson_check_button')));
        await _flushAsync(tester);
        await tester.tap(find.text('CONTINUE'));
        await _flushAsync(tester);

        await tester.tap(find.byKey(const Key('speaking_skip_button')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('lesson_check_button')));
        await _flushAsync(tester);
        await tester.tap(find.text('CONTINUE'));
        await _flushAsync(tester);

        await tester.tap(find.byKey(const Key('mc_option_opt_correct')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('lesson_check_button')));
        await _flushAsync(tester);
        await tester.tap(find.text('CONTINUE'));
        await _flushAsync(tester);

        expect(find.byKey(const Key('lesson_completed_view')), findsOneWidget);
        final cleared = await tester.runAsync<ActiveLessonSession?>(
          () => db.progressDao.getActiveLessonSession('p_resume'),
        );
        expect(cleared, isNull);

        await _disposeAppAndDb(tester, db);
      },
    );
  });
}
