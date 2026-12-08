import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/content_seed_service.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/gamification/domain/achievements_catalog.dart';
import 'package:fluento/features/gamification/domain/league_simulator.dart';
import 'package:fluento/features/gamification/domain/streak_engine.dart';
import 'package:fluento/features/gamification/presentation/achievements_screen.dart';
import 'package:fluento/features/gamification/presentation/gamification_providers.dart';
import 'package:fluento/features/gamification/presentation/league_screen.dart';
import 'package:fluento/features/gamification/presentation/quests_screen.dart';
import 'package:fluento/features/gamification/presentation/shop_screen.dart';
import 'package:fluento/features/practice/presentation/practice_hub_screen.dart';
import 'package:fluento/features/practice/presentation/srs_review_screen.dart';
import 'package:fluento/features/practice/presentation/word_detail_screen.dart';
import 'package:fluento/features/practice/presentation/words_collection_screen.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestHarness {
  _TestHarness._({
    required this.db,
    required this.tts,
    required this.sfx,
    required this.speech,
    required this.profileId,
  });

  final AppDatabase db;
  final NoopTtsService tts;
  final NoopSfxService sfx;
  final FakeSpeechService speech;
  final String profileId;

  static Future<_TestHarness> create({
    int initialGems = 500,
    int initialHearts = 5,
    DateTime? clockNow,
  }) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final seeder = ContentSeedService(db);
    await seeder.seedFromMaps(
      manifest: const <String, Object?>{
        'schema_version': 1,
        'pack_id': 'test_pack_p4',
        'version': '1.0.0',
        'content_hash': 'hash_p4_tests',
      },
      units: <Map<String, Object?>>[
        <String, Object?>{
          'id': 'unit_1',
          'order_index': 0,
          'cefr': 'A1',
          'title': const <String, Object?>{'en': 'Greetings', 'ur': 'سلام'},
          'skills': <Map<String, Object?>>[
            <String, Object?>{
              'id': 'u1_s1',
              'order_index': 0,
              'title': const <String, Object?>{'en': 'Basics', 'ur': 'بنیاد'},
              'lessons': <Map<String, Object?>>[
                <String, Object?>{
                  'id': 'u1_s1_l1',
                  'order_index': 0,
                  'title': const <String, Object?>{
                    'en': 'Lesson 1',
                    'ur': 'سبق 1',
                  },
                  'exercises': <Map<String, Object?>>[
                    <String, Object?>{
                      'id': 'ex_listen_1',
                      'order_index': 0,
                      'type': 'listening',
                      'prompt': const <String, Object?>{
                        'en': 'Listen and type',
                        'ur': 'سنیں اور لکھیں',
                      },
                      'payload': const <String, Object?>{
                        'audio_text': 'Good morning',
                        'accepted_answers': <String>['Good morning'],
                        'word_bank_tokens': <String>[
                          'Good',
                          'morning',
                          'night',
                        ],
                      },
                    },
                    <String, Object?>{
                      'id': 'ex_speak_1',
                      'order_index': 1,
                      'type': 'speaking',
                      'prompt': const <String, Object?>{
                        'en': 'Speak aloud',
                        'ur': 'بلند آواز میں بولیں',
                      },
                      'payload': const <String, Object?>{
                        'target_text': 'Hello friend',
                        'phonetic': '/həˈloʊ frɛnd/',
                        'translation_ur': 'سلام دوست',
                        'min_similarity': 0.7,
                      },
                    },
                  ],
                },
              ],
            },
          ],
        },
      ],
      lessons: const <Map<String, Object?>>[],
      vocabItems: const <Map<String, Object?>>[
        <String, Object?>{
          'id': 'v_1',
          'word': 'hello',
          'pos': 'interjection',
          'phonetic': '/həˈloʊ/',
          'translations': <String, Object?>{
            'ur': 'سلام',
            'hi': 'नमस्ते',
            'ar': 'مرحباً',
          },
          'cefr': 'A1',
          'frequency_rank': 1,
          'unit_id': 'unit_1',
          'emoji': '👋',
          'example_en': 'Hello, nice to meet you!',
          'example_ur': 'سلام، آپ سے مل کر خوشی ہوئی!',
        },
        <String, Object?>{
          'id': 'v_2',
          'word': 'journey',
          'pos': 'noun',
          'phonetic': '/ˈdʒɜːrni/',
          'translations': <String, Object?>{'ur': 'سفر', 'hi': 'यात्रा'},
          'cefr': 'A2',
          'frequency_rank': 45,
          'unit_id': 'unit_1',
          'emoji': '🧭',
          'example_en': 'Our journey starts today.',
          'example_ur': 'ہمارا سفر آج شروع ہوتا ہے۔',
        },
      ],
    );

    const profileId = 'prof_p4_test';
    await db.profileDao.createProfile(
      ProfilesCompanion.insert(
        id: profileId,
        name: 'Ayesha',
        onboardingComplete: const Value(true),
      ),
      initialHearts: initialHearts,
      initialGems: initialGems,
      setAsActive: true,
    );

    return _TestHarness._(
      db: db,
      tts: NoopTtsService(),
      sfx: NoopSfxService(),
      speech: FakeSpeechService(
        cannedResults: const <String>['Hello friend'],
        autoEmitOnStart: true,
      ),
      profileId: profileId,
    );
  }

  Future<void> pumpScreen(
    WidgetTester tester,
    Widget child, {
    DateTime? fixedNow,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          appDatabaseProvider.overrideWithValue(db),
          ttsServiceProvider.overrideWithValue(tts),
          sfxServiceProvider.overrideWithValue(sfx),
          speechServiceProvider.overrideWithValue(speech),
          activeProfileIdProvider.overrideWith((ref) => profileId),
          if (fixedNow != null)
            gamificationClockProvider.overrideWithValue(() => fixedNow),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: child),
      ),
    );
    await flushAsync(tester);
  }

  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
    await db.close();
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> flushAsync(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  testWidgets(
    'ShopScreen buys Streak Freeze (deducts gems & updates count) and buys & '
    'equips Bolt outfit',
    (tester) async {
      final harness = await _TestHarness.create();
      await harness.pumpScreen(tester, const ShopScreen());

      expect(find.byType(ShopScreen), findsOneWidget);
      expect(find.text('0 / 2 equipped'), findsOneWidget);

      // Buy 1 Streak Freeze (200 gems -> 300 left, 1/2 equipped)
      final buyFreezeBtn = find.byKey(const Key('shop_buy_freeze_button'));
      await tester.ensureVisible(buyFreezeBtn);
      await tester.tap(buyFreezeBtn);
      await flushAsync(tester);

      final walletAfterFreeze = await harness.db.gamificationDao.getGemsWallet(
        harness.profileId,
      );
      expect(walletAfterFreeze?.balance, 300);
      expect(walletAfterFreeze?.freezesAvailable, 1);
      expect(find.text('1 / 2 equipped'), findsOneWidget);

      // Buy & Equip Scholar Bolt outfit (150 gems -> 150 left)
      final scholarAction = find.byKey(const Key('outfit_action_scholar'));
      await tester.scrollUntilVisible(
        scholarAction,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(scholarAction);
      await tester.pump();
      await tester.tap(scholarAction);
      await flushAsync(tester);

      final walletAfterOutfit = await harness.db.gamificationDao.getGemsWallet(
        harness.profileId,
      );
      expect(walletAfterOutfit?.balance, 150);
      expect(walletAfterOutfit?.ownedOutfitsJson, contains('scholar'));

      // Now Equip Scholar outfit
      await tester.tap(find.byKey(const Key('outfit_action_scholar')));
      await flushAsync(tester);

      final updatedProfile = await harness.db.profileDao.getProfile(
        harness.profileId,
      );
      expect(updatedProfile?.mascotOutfit, 'scholar');
      expect(find.text('EQUIPPED'), findsOneWidget);

      await harness.dispose(tester);
    },
  );

  testWidgets(
    'QuestsScreen renders 3 daily quests and claims completed quest reward',
    (tester) async {
      final fixedNow = DateTime(2026, 6, 15, 10);
      final harness = await _TestHarness.create(
        initialGems: 50,
        clockNow: fixedNow,
      );
      await harness.pumpScreen(
        tester,
        const QuestsScreen(),
        fixedNow: fixedNow,
      );

      final todayKey = StreakEngine.formatLocalDate(fixedNow);
      final seededQuests = await harness.db.gamificationDao.getQuestsForDate(
        todayKey,
      );
      expect(seededQuests, hasLength(3));

      final firstQuest = seededQuests.first;
      expect(find.byKey(Key('quest_card_${firstQuest.id}')), findsOneWidget);

      // Mark first quest as completed in DB
      await harness.db.gamificationDao.upsertQuestProgress(
        QuestProgressCompanion.insert(
          profileId: harness.profileId,
          questId: firstQuest.id,
          progress: Value(firstQuest.target),
        ),
      );
      await flushAsync(tester);

      final claimBtn = find.byKey(Key('quest_claim_${firstQuest.id}'));
      await tester.ensureVisible(claimBtn);
      await tester.tap(claimBtn);
      await flushAsync(tester);

      final wallet = await harness.db.gamificationDao.getGemsWallet(
        harness.profileId,
      );
      expect(wallet?.balance, 50 + firstQuest.gemReward);
      expect(find.text('CLAIMED'), findsOneWidget);

      await harness.dispose(tester);
    },
  );

  testWidgets(
    'LeagueScreen renders 30 participants with Promotion and Demotion zones',
    (tester) async {
      final fixedNow = DateTime(2026, 6, 17, 14);
      final harness = await _TestHarness.create(clockNow: fixedNow);
      const simulator = LeagueSimulator();
      final weekId = simulator.weekIdForDate(fixedNow);

      // Seed Silver tier (index 1) so both Top 10 Promotion & Bottom 5 Demotion
      // zones appear simultaneously.
      await harness.db.gamificationDao.upsertLeagueState(
        LeagueStateCompanion.insert(
          profileId: harness.profileId,
          weekId: weekId,
          tierIndex: const Value(1),
          weeklyXp: const Value(150),
        ),
      );

      await harness.pumpScreen(
        tester,
        const LeagueScreen(),
        fixedNow: fixedNow,
      );

      expect(find.text('Silver League'), findsOneWidget);
      expect(find.byKey(const Key('league_zone_promotion')), findsOneWidget);
      expect(find.text('Top 10 Promote'), findsOneWidget);
      expect(find.text('Bottom 5 Demote'), findsOneWidget);

      final rivals = await harness.db.gamificationDao.getLeagueRivals(
        harness.profileId,
        weekId,
      );
      expect(rivals, hasLength(29));

      // Scroll to bottom to verify Rank 30 and Demotion Zone are rendered.
      await tester.scrollUntilVisible(
        find.byKey(const Key('league_zone_demotion')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const Key('league_zone_demotion')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('league_row_30')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const Key('league_row_30')), findsOneWidget);

      await harness.dispose(tester);
    },
  );

  testWidgets(
    'AchievementsScreen renders 47 achievements and filters by category',
    (tester) async {
      final harness = await _TestHarness.create();
      await harness.pumpScreen(tester, const AchievementsScreen());

      expect(AchievementsCatalog.all, hasLength(47));
      expect(find.text('0 / 47'), findsOneWidget);
      expect(
        find.byKey(const Key('achievement_card_streak_3')),
        findsOneWidget,
      );

      // Filter by Vocab category -> streak_3 disappears, vocab_10 appears.
      final vocabChip = find.byKey(const Key('achievement_filter_vocab'));
      await tester.ensureVisible(vocabChip);
      await tester.tap(vocabChip);
      await flushAsync(tester);

      expect(find.byKey(const Key('achievement_card_streak_3')), findsNothing);
      expect(
        find.byKey(const Key('achievement_card_vocab_10')),
        findsOneWidget,
      );

      await harness.dispose(tester);
    },
  );

  testWidgets(
    'PracticeHubScreen opens SrsReviewScreen which flips flashcard and '
    'updates SM-2 interval in Drift',
    (tester) async {
      final fixedNow = DateTime(2026, 6, 15, 10);
      final harness = await _TestHarness.create(clockNow: fixedNow);

      // Seed 1 due vocab SRS card
      await harness.db.srsDao.upsertCard(
        SrsCardsCompanion.insert(
          profileId: harness.profileId,
          itemType: 'vocab',
          itemId: 'v_1',
          dueAt: fixedNow.toUtc().subtract(const Duration(minutes: 5)),
        ),
      );

      await harness.pumpScreen(
        tester,
        const PracticeHubScreen(),
        fixedNow: fixedNow,
      );

      expect(find.text('1 cards due for review right now'), findsOneWidget);
      final forecastCard = find.byKey(const Key('practice_srs_forecast_card'));
      await tester.scrollUntilVisible(
        forecastCard,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(forecastCard, findsOneWidget);

      // Scroll back to top & tap Start Review -> opens SrsReviewScreen
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 600));
      await flushAsync(tester);
      final startBtn = find.byKey(
        const Key('practice_start_smart_review_button'),
      );
      await tester.tap(startBtn);
      await flushAsync(tester);

      expect(find.byType(SrsReviewScreen), findsOneWidget);
      expect(find.text('hello'), findsOneWidget);

      // Flip card -> reveals Urdu meaning & rating buttons
      await tester.tap(find.byKey(const Key('flashcard_flip_surface')));
      await tester.pumpAndSettle();
      expect(find.text('سلام'), findsOneWidget);

      // Rate as Easy (5) -> updates SM-2 interval in Drift immediately
      await tester.tap(find.byKey(const Key('flashcard_grade_5')));
      await flushAsync(tester);

      final updatedCard = await harness.db.srsDao.getCard(
        harness.profileId,
        'vocab',
        'v_1',
      );
      expect(updatedCard, isNotNull);
      expect(updatedCard!.repetitions, 1);
      expect(updatedCard.intervalDays, 1);
      expect(updatedCard.dueAt.isAfter(fixedNow.toUtc()), isTrue);

      // Tap FINISH -> completion screen -> DONE
      await tester.tap(find.byKey(const Key('srs_continue_button')));
      await flushAsync(tester);
      expect(find.text('Smart Review Complete!'), findsOneWidget);

      await tester.tap(find.byKey(const Key('srs_done_button')));
      await flushAsync(tester);
      expect(find.byType(PracticeHubScreen), findsOneWidget);

      await harness.dispose(tester);
    },
  );

  testWidgets(
    'WordsCollectionScreen searches, plays TTS, and opens WordDetailScreen',
    (tester) async {
      final harness = await _TestHarness.create();
      await harness.pumpScreen(tester, const WordsCollectionScreen());

      expect(find.text('hello'), findsOneWidget);
      expect(find.text('journey'), findsOneWidget);

      // Search for 'hello' -> filters out 'journey'
      await tester.enterText(
        find.byKey(const Key('words_search_field')),
        'hello',
      );
      await flushAsync(tester);

      expect(
        find.descendant(
          of: find.byKey(const Key('vocab_row_v_1')),
          matching: find.text('hello'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('vocab_row_v_2')), findsNothing);

      // Tap TTS button on list row
      await tester.tap(find.byKey(const Key('vocab_tts_v_1')));
      await flushAsync(tester);
      expect(harness.tts.spokenTexts, contains('hello'));

      // Tap row to navigate to WordDetailScreen
      await tester.tap(find.byKey(const Key('vocab_row_v_1')));
      await flushAsync(tester);

      expect(find.byType(WordDetailScreen), findsOneWidget);
      expect(find.text('/həˈloʊ/'), findsOneWidget);
      expect(find.text('Hello, nice to meet you!'), findsOneWidget);

      // Tap slow TTS on WordDetailScreen
      await tester.tap(find.byKey(const Key('tts_play_slow_button')).first);
      await flushAsync(tester);
      expect(
        harness.tts.calls.any((c) => c.text == 'hello' && c.rate < 0.4),
        isTrue,
      );

      // Tap Mark Reviewed -> updates Drift SrsCards
      final markBtn = find.byKey(const Key('word_mark_reviewed_button'));
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await flushAsync(tester);
      await tester.ensureVisible(markBtn);
      await tester.pump();
      await tester.tap(markBtn);
      await flushAsync(tester);

      final card = await harness.db.srsDao.getCard(
        harness.profileId,
        'vocab',
        'v_1',
      );
      expect(card, isNotNull);
      expect(card!.repetitions, 1);

      await harness.dispose(tester);
    },
  );
}
