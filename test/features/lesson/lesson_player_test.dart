import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/content_seed_service.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/lesson/presentation/lesson_player_screen.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Future<AppDatabase> _seedTestDatabase({
  int initialHearts = 5,
  int initialGems = 60,
}) async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final seeder = ContentSeedService(db);

  await seeder.seedFromMaps(
    manifest: const <String, Object?>{
      'schema_version': 1,
      'pack_id': 'lesson_test_pack',
      'version': '1.0.0',
      'content_hash': 'hash_lesson_player_test',
    },
    units: <Map<String, Object?>>[
      <String, Object?>{
        'id': 'unit_1',
        'order_index': 0,
        'cefr': 'A1',
        'accent_hex': '#1CB0F6',
        'title': <String, Object?>{'en': 'Unit 1', 'ur': 'یونٹ 1'},
        'skills': <Map<String, Object?>>[
          <String, Object?>{
            'id': 'u1_s1',
            'order_index': 0,
            'icon': 'handshake',
            'title': <String, Object?>{'en': 'Greetings', 'ur': 'سلام'},
            'lessons': <Map<String, Object?>>[
              <String, Object?>{
                'id': 'u1_s1_l1',
                'order_index': 0,
                'title': <String, Object?>{'en': 'Lesson 1', 'ur': 'سبق 1'},
                'grammar_note': <String, Object?>{
                  'en': 'English uses SVO order.',
                  'ur': 'انگریزی میں فاعل، فعل، مفعول ترتیب ہوتی ہے۔',
                },
                'exercises': <Map<String, Object?>>[
                  <String, Object?>{
                    'id': 'ex_1',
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
                        <String, Object?>{'id': 'opt_1', 'text': 'goodbye'},
                      ],
                      'correct_option_id': 'opt_correct',
                    },
                    'explanation': <String, Object?>{
                      'en': 'Hello means سلام.',
                      'ur': 'hello کا مطلب سلام ہے۔',
                    },
                  },
                  <String, Object?>{
                    'id': 'ex_2',
                    'order_index': 1,
                    'type': 'flashcard',
                    'prompt': <String, Object?>{
                      'en': 'Flip & rate',
                      'ur': 'کارڈ پلٹیں',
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
                    'id': 'ex_3',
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
              <String, Object?>{
                'id': 'u1_s1_l2',
                'order_index': 1,
                'title': <String, Object?>{'en': 'Lesson 2', 'ur': 'سبق 2'},
                'exercises': <Map<String, Object?>>[],
              },
            ],
          },
        ],
      },
    ],
    lessons: const <Map<String, Object?>>[],
  );

  await db.profileDao.createProfile(
    ProfilesCompanion.insert(
      id: 'prof_test',
      name: 'Zara',
      nativeLanguage: const Value('ur'),
      uiLanguage: const Value('en'),
      onboardingComplete: const Value(true),
    ),
    initialGems: initialGems,
    setAsActive: true,
  );
  if (initialHearts != 5) {
    await db.gamificationDao.upsertHeartsState(
      HeartsStateCompanion.insert(
        profileId: 'prof_test',
        hearts: Value(initialHearts),
        maxHearts: const Value(5),
      ),
    );
  }

  return db;
}

Widget _buildHarness({
  required AppDatabase db,
  required NoopTtsService tts,
  required NoopSfxService sfx,
  required FakeSpeechService speech,
}) {
  return ProviderScope(
    overrides: <Override>[
      appDatabaseProvider.overrideWithValue(db),
      ttsServiceProvider.overrideWithValue(tts),
      sfxServiceProvider.overrideWithValue(sfx),
      speechServiceProvider.overrideWithValue(speech),
      activeProfileIdProvider.overrideWith((ref) => 'prof_test'),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      home: const LessonPlayerScreen(lessonId: 'u1_s1_l1'),
    ),
  );
}

Future<void> _flush(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
}

void main() {
  testWidgets(
    'LessonPlayerScreen handles mistake re-queue, Why?, local issue report, '
    'snapshot restoration, completion, and DB persistence',
    (tester) async {
      final db = await _seedTestDatabase();
      final tts = NoopTtsService();
      final sfx = NoopSfxService();
      final speech = FakeSpeechService(permissionDenied: true);

      await tester.pumpWidget(
        _buildHarness(db: db, tts: tts, sfx: sfx, speech: speech),
      );
      await _flush(tester);

      // Verify initial 5 hearts & exercise 1 loaded
      expect(find.text('5'), findsOneWidget);
      expect(find.text('سلام'), findsOneWidget);

      // Submit WRONG answer on ex_1
      await tester.tap(find.byKey(const Key('mc_option_opt_1')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('lesson_check_button')));
      await _flush(tester);

      expect(sfx.played, contains(SfxType.wrong));
      expect(find.text('Correct solution:'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);

      // Expand "Why?" grammar explanation
      await tester.tap(find.text('Why?'));
      await _flush(tester);
      expect(
        find.text('انگریزی میں فاعل، فعل، مفعول ترتیب ہوتی ہے۔'),
        findsOneWidget,
      );

      // Submit local issue report
      await tester.tap(find.byIcon(Icons.flag_outlined));
      await _flush(tester);
      await tester.enterText(
        find.byKey(const Key('report_issue_note_field')),
        'Audio clarity note',
      );
      await tester.tap(find.byKey(const Key('report_issue_submit_button')));
      await _flush(tester);

      final reports = await db.progressDao.getIssueReports(
        profileId: 'prof_test',
      );
      expect(reports, hasLength(1));
      expect(reports.first.note, 'Audio clarity note');
      expect(reports.first.exerciseId, 'ex_1');
      expect(find.byKey(const Key('issue_reported_banner')), findsOneWidget);

      // Continue to ex_2 (flashcard)
      await tester.tap(find.text('CONTINUE'));
      await _flush(tester);

      expect(find.text('thanks'), findsOneWidget);

      // Verify snapshot saved mid-lesson at index 1 with ex_1 re-queued at end
      final savedSession = await db.progressDao.getActiveLessonSession(
        'prof_test',
      );
      expect(savedSession, isNotNull);
      final snapshot = LessonSessionSnapshot.tryFromJsonString(
        savedSession!.stateJson,
      );
      expect(snapshot?.currentIndex, 1);
      expect(snapshot?.mistakesMade, 1);
      expect(snapshot?.queueExerciseIds, <String>[
        'ex_1',
        'ex_2',
        'ex_3',
        'ex_1',
      ]);

      // Simulate app kill / rebuild: mount a brand-new ProviderScope & screen
      await tester.pumpWidget(const SizedBox.shrink());
      await _flush(tester);

      await tester.pumpWidget(
        _buildHarness(db: db, tts: tts, sfx: sfx, speech: speech),
      );
      await _flush(tester);

      // Restored directly at ex_2 (flashcard 'thanks') with 4 hearts!
      expect(find.text('thanks'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);

      // Complete ex_2 flashcard (flip + rate Good=4)
      await tester.tap(find.byKey(const Key('flashcard_flip_surface')));
      await _flush(tester);
      await tester.tap(find.byKey(const Key('flashcard_grade_4')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('lesson_check_button')));
      await _flush(tester);
      await tester.tap(find.text('CONTINUE'));
      await _flush(tester);

      // Complete ex_3 speaking via zero-penalty Skip
      expect(find.text('Good morning.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('speaking_skip_button')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('lesson_check_button')));
      await _flush(tester);
      expect(find.text('Skipped safely — no heart lost'), findsOneWidget);
      await tester.tap(find.text('CONTINUE'));
      await _flush(tester);

      // Now we are on the re-queued ex_1! Answer correctly ('hello')
      expect(find.text('سلام'), findsOneWidget);
      await tester.tap(find.byKey(const Key('mc_option_opt_correct')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('lesson_check_button')));
      await _flush(tester);
      expect(sfx.played.last, SfxType.correct);

      // Continue -> completes lesson!
      await tester.tap(find.text('CONTINUE'));
      await _flush(tester);

      expect(find.byKey(const Key('lesson_completed_view')), findsOneWidget);
      expect(find.text('Lesson Complete!'), findsOneWidget);
      expect(sfx.played, contains(SfxType.celebrate));

      // Tap learned vocab item to hear TTS
      final learnedVocabTile = find.byKey(const Key('learned_vocab_thanks'));
      await tester.scrollUntilVisible(
        learnedVocabTile,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(learnedVocabTile);
      await tester.pump();
      expect(tts.spokenTexts, contains('thanks'));

      // Verify DB persistence: XP event, LessonProgress, SRS, Streak, Achievement, cleared session
      final progress = await db.progressDao.getLessonProgress(
        'prof_test',
        'u1_s1_l1',
      );
      expect(progress?.status, 'completed');
      expect(progress?.crowns, 1);

      final nextLessonProgress = await db.progressDao.getLessonProgress(
        'prof_test',
        'u1_s1_l2',
      );
      expect(nextLessonProgress?.status, 'available');

      final totalXp = await db.gamificationDao.getTotalXp('prof_test');
      expect(totalXp, greaterThan(0));

      final unlocked = await db.gamificationDao.getAchievementsUnlocked(
        'prof_test',
      );
      expect(unlocked.map((a) => a.achievementId), contains('lessons_1'));

      final clearedSession = await db.progressDao.getActiveLessonSession(
        'prof_test',
      );
      expect(clearedSession, isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await _flush(tester);
      await db.close();
    },
  );

  testWidgets(
    'Out of hearts overlay lets learner refill full with 50 gems and resume',
    (tester) async {
      final db = await _seedTestDatabase(initialHearts: 1);
      final tts = NoopTtsService();
      final sfx = NoopSfxService();
      final speech = FakeSpeechService();

      await tester.pumpWidget(
        _buildHarness(db: db, tts: tts, sfx: sfx, speech: speech),
      );
      await _flush(tester);

      // Wrong answer drops hearts from 1 -> 0
      await tester.tap(find.byKey(const Key('mc_option_opt_1')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('lesson_check_button')));
      await _flush(tester);
      await tester.tap(find.text('CONTINUE'));
      await _flush(tester);

      expect(find.byKey(const Key('out_of_hearts_overlay')), findsOneWidget);
      expect(
        find.byKey(const Key('out_of_hearts_practice_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('out_of_hearts_gems_button')),
        findsOneWidget,
      );

      // Refill Full (50 Gems)
      await tester.tap(find.byKey(const Key('out_of_hearts_gems_button')));
      await _flush(tester);

      expect(find.byKey(const Key('out_of_hearts_overlay')), findsNothing);
      expect(find.text('5'), findsOneWidget);

      final wallet = await db.gamificationDao.getGemsWallet('prof_test');
      expect(wallet?.balance, 10);

      await tester.pumpWidget(const SizedBox.shrink());
      await _flush(tester);
      await db.close();
    },
  );
}
