import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/backup_service.dart';
import 'package:fluento/core/database/content_seed_service.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/logging/app_logger.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryAssetBundle extends CachingAssetBundle {
  _MemoryAssetBundle(this._assets);

  final Map<String, String> _assets;

  @override
  Future<ByteData> load(String key) async {
    final content = _assets[key];
    if (content == null) {
      throw StateError('Asset not found: $key');
    }
    final bytes = Uint8List.fromList(utf8.encode(content));
    return ByteData.sublistView(bytes);
  }

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    final content = _assets[key];
    if (content == null) {
      throw StateError('Asset not found: $key');
    }
    return content;
  }
}

Map<String, Object?> _sampleManifest({
  int schemaVersion = 1,
  String contentHash = 'abcdef0123456789abcdef0123456789',
  String version = '1.0.0',
}) {
  return <String, Object?>{
    'schema_version': schemaVersion,
    'pack_id': 'core_en_ur_v1',
    'version': version,
    'content_hash': contentHash,
    'title': <String, Object?>{'en': 'Core English', 'ur': 'بنیادی انگریزی'},
    'source_languages': <String>['ur'],
    'target_language': 'en',
  };
}

List<Map<String, Object?>> _sampleUnits() {
  return <Map<String, Object?>>[
    <String, Object?>{
      'id': 'u1',
      'order_index': 0,
      'cefr': 'A1',
      'title': <String, Object?>{'en': 'Greetings', 'ur': 'سلام دعا'},
      'subtitle': <String, Object?>{
        'en': 'Hello & basics',
        'ur': 'بنیادی تعارف',
      },
      'guidebook': <String, Object?>{'en': 'Use Hello politely.'},
      'accent_color_hex': '#1CB0F6',
    },
  ];
}

List<Map<String, Object?>> _sampleSkills() {
  return <Map<String, Object?>>[
    <String, Object?>{
      'id': 'u1_s1',
      'unit_id': 'u1',
      'order_index': 0,
      'title': <String, Object?>{'en': 'Hello', 'ur': 'سلام'},
      'icon_name': 'waving_hand',
    },
  ];
}

List<Map<String, Object?>> _sampleLessons() {
  return <Map<String, Object?>>[
    <String, Object?>{
      'id': 'u1_s1_l1',
      'unit_id': 'u1',
      'skill_id': 'u1_s1',
      'order_index': 0,
      'title': <String, Object?>{'en': 'Say Hello', 'ur': 'سلام کہیں'},
      'objectives': <String>['Greet someone', 'Introduce yourself'],
      'grammar_note': <String, Object?>{'en': 'Use "I am" with your name.'},
      'xp_reward': 15,
      'exercises': <Map<String, Object?>>[
        <String, Object?>{
          'id': 'ex_1',
          'order_index': 0,
          'type': 'multiple_choice',
          'prompt': <String, Object?>{
            'en': 'Select "Hello"',
            'ur': 'سلام منتخب کریں',
          },
          'payload': <String, Object?>{
            'options': <String>['Hello', 'Goodbye', 'Water'],
            'answer': 'Hello',
          },
          'hints': <String>['Used when meeting someone'],
          'explanation': <String, Object?>{'ur': 'Hello کا مطلب سلام ہے'},
          'difficulty': 1,
          'tags': <String>['greetings'],
        },
        <String, Object?>{
          'id': 'ex_2',
          'order_index': 1,
          'type': 'word_bank',
          'prompt': <String, Object?>{'en': 'Translate: میرا نام علی ہے'},
          'payload': <String, Object?>{
            'tokens': <String>['My', 'name', 'is', 'Ali'],
            'answer': 'My name is Ali',
          },
          'difficulty': 1,
          'tags': <String>['intro'],
        },
      ],
    },
  ];
}

List<Map<String, Object?>> _sampleVocab() {
  return <Map<String, Object?>>[
    <String, Object?>{
      'id': 'v_hello',
      'word': 'hello',
      'pos': 'interjection',
      'phonetic': '/həˈloʊ/',
      'translations': <String, Object?>{'ur': 'سلام', 'hi': 'नमस्ते'},
      'example_ids': <String>['s_1'],
      'cefr': 'A1',
      'frequency_rank': 12,
      'unit_id': 'u1',
    },
    <String, Object?>{
      'id': 'v_water',
      'word': 'water',
      'pos': 'noun',
      'phonetic': '/ˈwɔːtər/',
      'translations': <String, Object?>{'ur': 'پانی'},
      'example_ids': <String>['s_2'],
      'cefr': 'A1',
      'frequency_rank': 45,
      'unit_id': 'u1',
    },
  ];
}

List<Map<String, Object?>> _sampleSentences() {
  return <Map<String, Object?>>[
    <String, Object?>{
      'id': 's_1',
      'english': 'Hello, how are you?',
      'translations': <String, Object?>{'ur': 'سلام، آپ کیسے ہیں؟'},
      'audio_hint': 'slow_clear',
      'difficulty': 1,
      'tags': <String>['greetings'],
    },
    <String, Object?>{
      'id': 's_2',
      'english': 'Please give me water.',
      'translations': <String, Object?>{'ur': 'براہ کرم مجھے پانی دیں۔'},
      'difficulty': 1,
      'tags': <String>['basics'],
    },
  ];
}

void main() {
  late AppDatabase db;
  late AppLogger logger;
  late ContentSeedService seeder;
  late BackupService backupService;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    logger = AppLogger();
    seeder = ContentSeedService(db, logger: logger);
    backupService = BackupService(db, logger: logger);
  });

  tearDown(() async {
    await db.close();
  });

  group('Schema & Indexes', () {
    test('enables foreign keys and creates custom indexes', () async {
      final fkRow = await db.customSelect('PRAGMA foreign_keys;').getSingle();
      expect(fkRow.read<int>('foreign_keys'), 1);

      final indexRows = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'index' "
            "AND name LIKE 'idx_%';",
          )
          .get();
      final indexNames = indexRows.map((r) => r.read<String>('name')).toSet();

      expect(
        indexNames,
        containsAll(<String>[
          'idx_units_pack_order',
          'idx_skills_unit_order',
          'idx_lessons_skill_order',
          'idx_exercises_lesson_order',
          'idx_vocab_word',
          'idx_srs_cards_profile_due',
          'idx_xp_events_profile_date',
          'idx_lesson_progress_profile_status',
        ]),
      );
    });
  });

  group('ProfileDao multi-profile CRUD', () {
    test(
      'creates multiple profiles with defaults, updates, and cascades delete',
      () async {
        await db.profileDao.createProfile(
          ProfilesCompanion.insert(id: 'p1', name: 'Ayesha'),
          initialGems: 100,
          setAsActive: true,
        );
        await db.profileDao.createProfile(
          ProfilesCompanion.insert(
            id: 'p2',
            name: 'Bilal',
            nativeLanguage: const Value('ps'),
            dailyGoalXp: const Value(50),
          ),
          initialGems: 50,
        );

        final profiles = await db.profileDao.getAllProfiles();
        expect(profiles.map((p) => p.id), containsAll(<String>['p1', 'p2']));
        expect(await db.profileDao.getActiveProfileId(), 'p1');

        final p1Hearts = await db.gamificationDao.getHeartsState('p1');
        final p1Gems = await db.gamificationDao.getGemsWallet('p1');
        expect(p1Hearts?.hearts, 5);
        expect(p1Gems?.balance, 100);

        await db.profileDao.updateProfile(
          'p1',
          const ProfilesCompanion(
            mascotOutfit: Value('astronaut'),
            onboardingComplete: Value(true),
          ),
        );
        final updated = await db.profileDao.getProfile('p1');
        expect(updated?.mascotOutfit, 'astronaut');
        expect(updated?.onboardingComplete, isTrue);

        // Delete p1 -> cascades hearts/gems and clears active_profile_id.
        await db.profileDao.deleteProfile('p1');
        expect(await db.profileDao.getProfile('p1'), isNull);
        expect(await db.gamificationDao.getHeartsState('p1'), isNull);
        expect(await db.gamificationDao.getGemsWallet('p1'), isNull);
        expect(await db.profileDao.getActiveProfileId(), isNull);

        // p2 remains untouched.
        final remaining = await db.profileDao.getProfile('p2');
        expect(remaining?.name, 'Bilal');
        expect(remaining?.nativeLanguage, 'ps');
      },
    );
  });

  group('ContentSeedService', () {
    test('seeds content idempotently and rejects bad schema_version', () async {
      final first = await seeder.seedFromMaps(
        manifest: _sampleManifest(),
        units: _sampleUnits(),
        skills: _sampleSkills(),
        lessons: _sampleLessons(),
        vocabItems: _sampleVocab(),
        sentences: _sampleSentences(),
      );
      expect(first.skipped, isFalse);
      expect(first.unitsCount, 1);
      expect(first.skillsCount, 1);
      expect(first.lessonsCount, 1);
      expect(first.exercisesCount, 2);
      expect(first.vocabCount, 2);
      expect(first.sentencesCount, 2);

      // Verify ContentDao queries.
      final units = await db.contentDao.getUnits();
      expect(units, hasLength(1));
      expect(units.first.id, 'u1');

      final exercises = await db.contentDao.getExercisesForLesson('u1_s1_l1');
      expect(exercises.map((e) => e.id), <String>['ex_1', 'ex_2']);

      final vocabSearch = await db.contentDao.getVocabItems(query: 'water');
      expect(vocabSearch.map((v) => v.word), <String>['water']);

      final sentenceLookup = await db.contentDao.getSentencesByIds(<String>[
        's_1',
      ]);
      expect(sentenceLookup.single.english, 'Hello, how are you?');

      // Second seed with identical hash is skipped.
      final second = await seeder.seedFromMaps(
        manifest: _sampleManifest(),
        units: _sampleUnits(),
        skills: _sampleSkills(),
        lessons: _sampleLessons(),
        vocabItems: _sampleVocab(),
        sentences: _sampleSentences(),
      );
      expect(second.skipped, isTrue);

      // Add learner progress, then re-seed with a new hash -> progress kept!
      await db.profileDao.createProfile(
        ProfilesCompanion.insert(id: 'p1', name: 'Sara'),
      );
      await db.progressDao.upsertLessonProgress(
        LessonProgressCompanion.insert(
          profileId: 'p1',
          lessonId: 'u1_s1_l1',
          status: const Value('completed'),
          bestScore: const Value(100),
          crowns: const Value(2),
        ),
      );

      final updated = await seeder.seedFromMaps(
        manifest: _sampleManifest(
          version: '1.0.1',
          contentHash: '99999999999999999999999999999999',
        ),
        units: _sampleUnits(),
        skills: _sampleSkills(),
        lessons: _sampleLessons(),
        vocabItems: _sampleVocab(),
        sentences: _sampleSentences(),
      );
      expect(updated.skipped, isFalse);

      final preservedProgress = await db.progressDao.getLessonProgress(
        'p1',
        'u1_s1_l1',
      );
      expect(preservedProgress?.crowns, 2);
      expect(preservedProgress?.bestScore, 100);

      // Incompatible schema version is rejected cleanly.
      await expectLater(
        seeder.seedFromMaps(
          manifest: _sampleManifest(schemaVersion: 2),
          units: _sampleUnits(),
          lessons: _sampleLessons(),
        ),
        throwsA(isA<IncompatibleContentPackException>()),
      );
    });

    test('seeds cleanly from AssetBundle and skips on repeat', () async {
      const prefix = ContentSeedService.defaultPackAssetPrefix;
      final bundle = _MemoryAssetBundle(<String, String>{
        '$prefix/manifest.json': jsonEncode(<String, Object?>{
          ..._sampleManifest(),
          'lesson_files': <String>['lessons/u1_s1_l1.json'],
        }),
        '$prefix/units.json': jsonEncode(<String, Object?>{
          'units': _sampleUnits(),
          'skills': _sampleSkills(),
        }),
        '$prefix/lessons/u1_s1_l1.json': jsonEncode(_sampleLessons().first),
        '$prefix/vocab.json': jsonEncode(<String, Object?>{
          'vocab_items': _sampleVocab(),
        }),
        '$prefix/sentences.json': jsonEncode(<String, Object?>{
          'sentences': _sampleSentences(),
        }),
      });

      final first = await seeder.seedFromBundle(bundle: bundle);
      expect(first.skipped, isFalse);
      expect(first.lessonsCount, 1);
      expect(first.exercisesCount, 2);

      final second = await seeder.seedFromBundle(bundle: bundle);
      expect(second.skipped, isTrue);
    });
  });

  group('SRS, Progress & Gamification DAOs', () {
    test('queries due SRS cards, forecasts, XP sums, and sessions', () async {
      await seeder.seedFromMaps(
        manifest: _sampleManifest(),
        units: _sampleUnits(),
        skills: _sampleSkills(),
        lessons: _sampleLessons(),
      );
      await db.profileDao.createProfile(
        ProfilesCompanion.insert(id: 'p1', name: 'Zain'),
      );

      final now = DateTime.utc(2026, 5, 10, 12);
      await db.srsDao.upsertCard(
        SrsCardsCompanion.insert(
          profileId: 'p1',
          itemType: 'vocab',
          itemId: 'v_hello',
          dueAt: now.subtract(const Duration(hours: 2)),
          intervalDays: const Value(1),
          repetitions: const Value(1),
        ),
      );
      await db.srsDao.upsertCard(
        SrsCardsCompanion.insert(
          profileId: 'p1',
          itemType: 'vocab',
          itemId: 'v_water',
          dueAt: now.add(const Duration(days: 2)),
          intervalDays: const Value(4),
          repetitions: const Value(2),
        ),
      );

      final dueNow = await db.srsDao.getDueCards('p1', now);
      expect(dueNow.map((c) => c.itemId), <String>['v_hello']);
      expect(await db.srsDao.watchDueCount('p1', now).first, 1);

      final forecast = await db.srsDao.getCardsDueBetween(
        'p1',
        now.subtract(const Duration(days: 1)),
        now.add(const Duration(days: 3)),
      );
      expect(forecast, hasLength(2));

      // Active lesson session crash-restore round-trip.
      await db.progressDao.saveActiveLessonSession(
        ActiveLessonSessionsCompanion.insert(
          profileId: 'p1',
          lessonId: 'u1_s1_l1',
          stateJson: '{"currentIndex":1,"mistakes":["ex_1"]}',
        ),
      );
      final restoredSession = await db.progressDao.getActiveLessonSession('p1');
      expect(restoredSession?.lessonId, 'u1_s1_l1');
      expect(restoredSession?.stateJson, contains('"currentIndex":1'));

      // XP aggregation & attempts.
      await db.gamificationDao.addXpEvent(
        XpEventsCompanion.insert(
          profileId: 'p1',
          source: 'lesson',
          amount: 20,
          localDate: '2026-05-10',
        ),
      );
      await db.gamificationDao.addXpEvent(
        XpEventsCompanion.insert(
          profileId: 'p1',
          source: 'bonus',
          amount: 5,
          localDate: '2026-05-10',
        ),
      );
      expect(await db.gamificationDao.getTotalXp('p1'), 25);
      expect(await db.gamificationDao.getXpForDate('p1', '2026-05-10'), 25);

      await db.progressDao.recordExerciseAttempt(
        ExerciseAttemptsCompanion.insert(
          profileId: 'p1',
          exerciseId: 'ex_1',
          lessonId: 'u1_s1_l1',
          correct: false,
          responseMs: 3100,
          mistakenTokensJson: const Value('["Goodbye"]'),
        ),
      );
      final mistakes = await db.progressDao.getMistakenAttempts('p1');
      expect(mistakes, hasLength(1));
      expect(mistakes.first.exerciseId, 'ex_1');

      await db.progressDao.reportIssue(
        IssueReportsCompanion.insert(
          profileId: 'p1',
          lessonId: 'u1_s1_l1',
          exerciseId: 'ex_1',
          note: 'Typo in Urdu hint',
        ),
      );
      final reports = await db.progressDao.getIssueReports(profileId: 'p1');
      expect(reports.single.note, 'Typo in Urdu hint');
    });
  });

  group('BackupService export -> reset -> import', () {
    test(
      'restores exact user progress, excludes secrets, and preserves content',
      () async {
        await seeder.seedFromMaps(
          manifest: _sampleManifest(),
          units: _sampleUnits(),
          skills: _sampleSkills(),
          lessons: _sampleLessons(),
          vocabItems: _sampleVocab(),
          sentences: _sampleSentences(),
        );

        final createdAt = DateTime.utc(2026, 4, 1, 9, 30);
        await db.profileDao.createProfile(
          ProfilesCompanion.insert(
            id: 'p1',
            name: 'Fatima',
            avatar: const Value('bolt_gold'),
            mascotOutfit: const Value('scholar'),
            dailyGoalXp: const Value(30),
            levelCefr: const Value('A2'),
            onboardingComplete: const Value(true),
            createdAt: Value(createdAt),
          ),
          initialHearts: 4,
          initialGems: 250,
          setAsActive: true,
        );

        await db.progressDao.upsertLessonProgress(
          LessonProgressCompanion.insert(
            profileId: 'p1',
            lessonId: 'u1_s1_l1',
            status: const Value('completed'),
            bestScore: const Value(95),
            crowns: const Value(3),
            attempts: const Value(4),
            completedAt: Value(DateTime.utc(2026, 4, 2, 10)),
          ),
        );
        await db.progressDao.recordExerciseAttempt(
          ExerciseAttemptsCompanion.insert(
            profileId: 'p1',
            exerciseId: 'ex_1',
            lessonId: 'u1_s1_l1',
            correct: true,
            responseMs: 1450,
            answeredAt: Value(DateTime.utc(2026, 4, 2, 9, 55)),
          ),
        );
        await db.srsDao.upsertCard(
          SrsCardsCompanion.insert(
            profileId: 'p1',
            itemType: 'vocab',
            itemId: 'v_hello',
            ease: const Value(2.6),
            intervalDays: const Value(6),
            repetitions: const Value(2),
            dueAt: DateTime.utc(2026, 4, 8, 10),
            lapses: const Value(1),
            lastReviewedAt: Value(DateTime.utc(2026, 4, 2, 10)),
          ),
        );
        await db.gamificationDao.addXpEvent(
          XpEventsCompanion.insert(
            profileId: 'p1',
            source: 'lesson',
            amount: 35,
            earnedAt: Value(DateTime.utc(2026, 4, 2, 10)),
            localDate: '2026-04-02',
          ),
        );
        await db.gamificationDao.upsertStreakDay(
          StreakDaysCompanion.insert(
            profileId: 'p1',
            localDate: '2026-04-02',
            xpEarned: const Value(35),
            lessonsCount: const Value(1),
            usedFreeze: const Value(false),
          ),
        );
        await db.gamificationDao.upsertQuests(<QuestsCompanion>[
          QuestsCompanion.insert(
            id: 'q_2026_04_02_1',
            localDate: '2026-04-02',
            type: 'earn_xp',
            titleJson: '{"en":"Earn 30 XP"}',
            target: 30,
            gemReward: 20,
          ),
        ]);
        await db.gamificationDao.upsertQuestProgress(
          QuestProgressCompanion.insert(
            profileId: 'p1',
            questId: 'q_2026_04_02_1',
            progress: const Value(30),
            claimed: const Value(true),
            updatedAt: Value(DateTime.utc(2026, 4, 2, 10)),
          ),
        );
        await db.gamificationDao.unlockAchievement(
          AchievementsUnlockedCompanion.insert(
            profileId: 'p1',
            achievementId: 'first_lesson',
            unlockedAt: Value(DateTime.utc(2026, 4, 2, 10)),
          ),
        );
        await db.gamificationDao.upsertLeagueState(
          LeagueStateCompanion.insert(
            profileId: 'p1',
            weekId: '2026-W14',
            tierIndex: const Value(2),
            weeklyXp: const Value(120),
          ),
        );
        await db.gamificationDao
            .replaceLeagueRivals('p1', '2026-W14', <LeagueRivalsCompanion>[
              LeagueRivalsCompanion.insert(
                profileId: 'p1',
                weekId: '2026-W14',
                rivalId: 'bot_1',
                name: 'Omar',
                avatarSeed: 7,
                baseRate: 25,
                burstSeed: 42,
              ),
            ]);
        await db.progressDao.saveActiveLessonSession(
          ActiveLessonSessionsCompanion.insert(
            profileId: 'p1',
            lessonId: 'u1_s1_l1',
            stateJson: '{"index":0}',
            updatedAt: Value(DateTime.utc(2026, 4, 2, 10, 5)),
          ),
        );
        await db.progressDao.reportIssue(
          IssueReportsCompanion.insert(
            profileId: 'p1',
            lessonId: 'u1_s1_l1',
            exerciseId: 'ex_2',
            note: 'Audio speed too fast',
            createdAt: Value(DateTime.utc(2026, 4, 2, 10, 6)),
          ),
        );

        // Store both normal and sensitive settings.
        await db.profileDao.setSetting('theme_mode', 'dark');
        await db.profileDao.setSetting(
          'gemini_api_key',
          'AIzaSySecretKeyNeverExportMe',
        );

        final exported = await backupService.exportJson();
        expect(exported, contains('"backup_version": 1'));
        expect(exported, contains('"theme_mode"'));
        expect(exported, isNot(contains('gemini_api_key')));
        expect(exported, isNot(contains('AIzaSySecretKeyNeverExportMe')));

        // Reset wipes user data while keeping content packs intact.
        await backupService.resetAllUserData();
        expect(await db.profileDao.getAllProfiles(), isEmpty);
        expect(await db.gamificationDao.getTotalXp('p1'), 0);
        expect(await db.srsDao.getCardsForProfile('p1'), isEmpty);
        expect(await db.contentDao.getUnits(), hasLength(1));
        expect(await db.contentDao.getInstalledPacks(), hasLength(1));

        // Import restores exact progress.
        final importResult = await backupService.importJson(exported);
        expect(importResult.profilesRestored, 1);
        expect(importResult.lessonProgressRestored, 1);
        expect(importResult.srsCardsRestored, 1);
        expect(importResult.xpEventsRestored, 1);

        final restoredProfile = await db.profileDao.getProfile('p1');
        expect(restoredProfile?.name, 'Fatima');
        expect(restoredProfile?.mascotOutfit, 'scholar');
        expect(restoredProfile?.levelCefr, 'A2');
        expect(restoredProfile?.createdAt.toUtc(), createdAt);

        final restoredProgress = await db.progressDao.getLessonProgress(
          'p1',
          'u1_s1_l1',
        );
        expect(restoredProgress?.status, 'completed');
        expect(restoredProgress?.bestScore, 95);
        expect(restoredProgress?.crowns, 3);

        final restoredCard = await db.srsDao.getCard('p1', 'vocab', 'v_hello');
        expect(restoredCard?.ease, closeTo(2.6, 0.0001));
        expect(restoredCard?.intervalDays, 6);
        expect(restoredCard?.lapses, 1);

        expect(await db.gamificationDao.getTotalXp('p1'), 35);
        expect(
          (await db.gamificationDao.getStreakDays('p1')).single.xpEarned,
          35,
        );
        expect((await db.gamificationDao.getHeartsState('p1'))?.hearts, 4);
        expect((await db.gamificationDao.getGemsWallet('p1'))?.balance, 250);
        expect(
          (await db.gamificationDao.getQuestProgressForProfile(
            'p1',
          )).single.claimed,
          isTrue,
        );
        expect(
          (await db.gamificationDao.getAchievementsUnlocked(
            'p1',
          )).single.achievementId,
          'first_lesson',
        );
        expect((await db.gamificationDao.getLeagueState('p1'))?.tierIndex, 2);
        expect(
          (await db.gamificationDao.getLeagueRivals(
            'p1',
            '2026-W14',
          )).single.name,
          'Omar',
        );
        expect(
          (await db.progressDao.getActiveLessonSession('p1'))?.stateJson,
          '{"index":0}',
        );
        expect(
          (await db.progressDao.getIssueReports(profileId: 'p1')).single.note,
          'Audio speed too fast',
        );
        expect(await db.profileDao.getSetting('theme_mode'), 'dark');
        expect(await db.profileDao.getSetting('gemini_api_key'), isNull);
      },
    );

    test('rejects invalid JSON and unsupported backup versions', () async {
      await expectLater(
        backupService.importJson('{not valid json'),
        throwsA(isA<BackupFormatException>()),
      );
      await expectLater(
        backupService.importJson('{"backup_version": 99, "tables": {}}'),
        throwsA(isA<BackupFormatException>()),
      );
    });
  });

  group('AppLogger', () {
    test('redacts sensitive tokens in memory mode and clears cleanly', () async {
      final headlessLogger = AppLogger();
      headlessLogger.info(
        'Calling Gemini with AIzaSyAbCdEfGhIjKlMnOpQrStUvWxYz123456',
        tag: 'AI',
      );
      headlessLogger.warning(
        'Groq key gsk_1234567890abcdef failed with '
        'Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.payload.sig',
        tag: 'AI',
      );
      headlessLogger.error(
        'Request https://example.test?api_key=super_secret_val&foo=bar failed',
        tag: 'NET',
      );

      final output = await headlessLogger.readAll();
      expect(output, isNot(contains('AIzaSy')));
      expect(output, isNot(contains('gsk_123456')));
      expect(output, isNot(contains('eyJhbGciOiJIUzI1NiJ9')));
      expect(output, isNot(contains('super_secret_val')));
      expect(output, contains('[REDACTED_KEY]'));
      expect(output, contains('Bearer [REDACTED]'));
      expect(output, contains('api_key=[REDACTED]'));
      expect(output, contains('foo=bar'));

      await headlessLogger.clear();
      expect(headlessLogger.entries, isEmpty);
      expect(await headlessLogger.readAll(), isEmpty);
    });

    test('truncates rolling fluento.log when exceeding maxFileBytes', () async {
      final tempDir = await Directory.systemTemp.createTemp('fluento_log_test');
      addTearDown(() async {
        if (tempDir.existsSync()) {
          await tempDir.delete(recursive: true);
        }
      });

      final fileLogger = AppLogger(logDirectory: tempDir, maxFileBytes: 512);

      for (var i = 0; i < 40; i++) {
        fileLogger.info('Entry #$i with padding text to trigger roll over');
      }

      final logFile = fileLogger.logFile!;
      expect(logFile.existsSync(), isTrue);
      expect(logFile.lengthSync(), lessThanOrEqualTo(512));

      final content = await fileLogger.readAll();
      expect(content, contains('Entry #39'));
      expect(content, isNot(contains('Entry #0 ')));

      await fileLogger.clear();
      expect(await fileLogger.readAll(), isEmpty);
    });
  });

  group('Database Riverpod providers', () {
    test('wires services and DAOs cleanly with test overrides', () async {
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          appLoggerProvider.overrideWithValue(logger),
        ],
      );
      addTearDown(container.dispose);

      final providerSeeder = container.read(contentSeedServiceProvider);
      final providerBackup = container.read(backupServiceProvider);
      final providerProfileDao = container.read(profileDaoProvider);

      final seeded = await providerSeeder.seedFromMaps(
        manifest: _sampleManifest(),
        units: _sampleUnits(),
        skills: _sampleSkills(),
        lessons: _sampleLessons(),
      );
      expect(seeded.skipped, isFalse);

      await providerProfileDao.createProfile(
        ProfilesCompanion.insert(id: 'rp1', name: 'Riverpod User'),
      );
      final exported = await providerBackup.exportJson();
      expect(exported, contains('Riverpod User'));
    });
  });
}
