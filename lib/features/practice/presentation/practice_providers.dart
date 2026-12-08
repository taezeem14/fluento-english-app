import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:equatable/equatable.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/daos/content_dao.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/features/gamification/domain/league_simulator.dart';
import 'package:fluento/features/gamification/domain/streak_engine.dart';
import 'package:fluento/features/gamification/presentation/gamification_providers.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/practice/domain/srs_scheduler.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Mastery tier for a vocabulary item in [WordsCollectionScreen].
enum VocabMasteryStatus { isNew, learning, familiar, mastered }

/// Joined vocabulary item + optional [SrsCard] + computed memory strength.
final class VocabCollectionEntry extends Equatable {
  const VocabCollectionEntry({
    required this.vocab,
    required this.strength,
    required this.isDue,
    required this.mastery,
    this.srsCard,
  });

  final VocabItem vocab;
  final SrsCard? srsCard;
  final double strength;
  final bool isDue;
  final VocabMasteryStatus mastery;

  bool get isLearned => srsCard != null;

  @override
  List<Object?> get props => <Object?>[
    vocab,
    srsCard,
    strength,
    isDue,
    mastery,
  ];
}

/// Example sentence resolved for a [VocabItem].
final class VocabExampleSentence extends Equatable {
  const VocabExampleSentence({
    required this.english,
    required this.translationsMap,
  });

  final String english;
  final Map<String, Object?> translationsMap;

  String resolveTranslation(String langCode) {
    return L10nMap.resolveMap(
      Map<String, dynamic>.from(translationsMap),
      langCode,
    );
  }

  @override
  List<Object?> get props => <Object?>[english, translationsMap];
}

/// Streams all [SrsCard]s currently due for review for the active profile.
final StreamProvider<List<SrsCard>> dueSrsCardsProvider =
    StreamProvider<List<SrsCard>>((ref) {
      final profile = ref.watch(activeProfileProvider).valueOrNull;
      if (profile == null) {
        return Stream<List<SrsCard>>.value(const <SrsCard>[]);
      }
      // Small grace buffer ensures cards created "now" appear immediately
      // without pulling tomorrow's scheduled cards (+1 day).
      final asOf = ref
          .watch(gamificationClockProvider)()
          .toUtc()
          .add(const Duration(seconds: 10));
      return ref.watch(srsDaoProvider).watchDueCards(profile.id, asOf);
    });

/// Streams all [SrsCard]s for the active learner profile.
final StreamProvider<List<SrsCard>> allSrsCardsProvider =
    StreamProvider<List<SrsCard>>((ref) {
      final profile = ref.watch(activeProfileProvider).valueOrNull;
      if (profile == null) {
        return Stream<List<SrsCard>>.value(const <SrsCard>[]);
      }
      return ref.watch(srsDaoProvider).watchCardsForProfile(profile.id);
    });

/// Streams all seeded [VocabItem]s ordered by frequency rank.
final StreamProvider<List<VocabItem>> vocabItemsStreamProvider =
    StreamProvider<List<VocabItem>>((ref) {
      return ref.watch(contentDaoProvider).watchVocabItems();
    });

/// Joins [VocabItems] with [SrsCards] and computes SM-2 memory strength via
/// [SrsScheduler.strengthPercent].
final Provider<AsyncValue<List<VocabCollectionEntry>>> vocabCollectionProvider =
    Provider<AsyncValue<List<VocabCollectionEntry>>>((ref) {
      final vocabAsync = ref.watch(vocabItemsStreamProvider);
      final cardsAsync = ref.watch(allSrsCardsProvider);
      final nowUtc = ref.watch(gamificationClockProvider)().toUtc();
      const scheduler = SrsScheduler();

      return vocabAsync.whenData((vocabList) {
        final cards = cardsAsync.valueOrNull ?? const <SrsCard>[];
        final cardByVocabId = <String, SrsCard>{
          for (final card in cards)
            if (card.itemType == 'vocab') card.itemId: card,
        };

        return <VocabCollectionEntry>[
          for (final item in vocabList)
            _buildVocabEntry(
              item: item,
              card: cardByVocabId[item.id],
              nowUtc: nowUtc,
              scheduler: scheduler,
            ),
        ];
      });
    });

VocabCollectionEntry _buildVocabEntry({
  required VocabItem item,
  required SrsCard? card,
  required DateTime nowUtc,
  required SrsScheduler scheduler,
}) {
  if (card == null) {
    return VocabCollectionEntry(
      vocab: item,
      strength: 0,
      isDue: false,
      mastery: VocabMasteryStatus.isNew,
    );
  }
  final cardState = SrsCardState(
    easeFactor: card.ease,
    intervalDays: card.intervalDays,
    repetitions: card.repetitions,
    lapses: card.lapses,
    dueAtUtc: card.dueAt.toUtc(),
  );
  final strength = scheduler.strengthPercent(cardState, nowUtc);
  final isDue = !cardState.dueAtUtc.isAfter(nowUtc);
  final VocabMasteryStatus mastery;
  if (card.repetitions >= 3 && strength >= 0.75) {
    mastery = VocabMasteryStatus.mastered;
  } else if (card.repetitions >= 1 && strength >= 0.4) {
    mastery = VocabMasteryStatus.familiar;
  } else {
    mastery = VocabMasteryStatus.learning;
  }
  return VocabCollectionEntry(
    vocab: item,
    srsCard: card,
    strength: strength,
    isDue: isDue,
    mastery: mastery,
  );
}

/// Streams recent exercise attempts for the active learner profile.
final StreamProvider<List<ExerciseAttempt>> recentAttemptsStreamProvider =
    StreamProvider<List<ExerciseAttempt>>((ref) {
      final profile = ref.watch(activeProfileProvider).valueOrNull;
      if (profile == null) {
        return Stream<List<ExerciseAttempt>>.value(const <ExerciseAttempt>[]);
      }
      return ref
          .watch(progressDaoProvider)
          .watchRecentAttempts(profile.id, limit: 120);
    });

/// Loads recent mistaken exercises for the Mistakes Review drill.
final FutureProvider<List<LessonExerciseItem>> mistakeExercisesProvider =
    FutureProvider<List<LessonExerciseItem>>((ref) async {
      final profile = ref.watch(activeProfileProvider).valueOrNull;
      if (profile == null) {
        return const <LessonExerciseItem>[];
      }
      final attempts =
          ref.watch(recentAttemptsStreamProvider).valueOrNull ??
          await ref.read(progressDaoProvider).getMistakenAttempts(profile.id);
      final contentDao = ref.read(contentDaoProvider);

      final seenIds = <String>{};
      final items = <LessonExerciseItem>[];
      for (final attempt in attempts) {
        if (attempt.correct || !seenIds.add(attempt.exerciseId)) {
          continue;
        }
        final row = await contentDao.getExerciseById(attempt.exerciseId);
        if (row != null) {
          items.add(LessonExerciseItem.fromExercise(row));
          if (items.length >= 10) {
            break;
          }
        }
      }
      return items;
    });

/// Computes a 7-day SRS due count forecast using [SrsScheduler.forecastDueCounts].
final Provider<AsyncValue<Map<int, int>>> srsForecastProvider =
    Provider<AsyncValue<Map<int, int>>>((ref) {
      final cardsAsync = ref.watch(allSrsCardsProvider);
      final nowUtc = ref.watch(gamificationClockProvider)().toUtc();
      const scheduler = SrsScheduler();

      return cardsAsync.whenData((cards) {
        final states = <SrsCardState>[
          for (final c in cards)
            SrsCardState(
              easeFactor: c.ease,
              intervalDays: c.intervalDays,
              repetitions: c.repetitions,
              lapses: c.lapses,
              dueAtUtc: c.dueAt.toUtc(),
            ),
        ];
        return scheduler.forecastDueCounts(states, nowUtc);
      });
    });

/// Resolves example sentences attached to a [VocabItem] via `exampleIdsJson`.
Future<List<VocabExampleSentence>> resolveExamplesForVocab(
  ContentDao contentDao,
  VocabItem vocab,
) async {
  final results = <VocabExampleSentence>[];
  final inlineMap = L10nMap.decodeJsonObject(vocab.exampleIdsJson);
  if (inlineMap.isNotEmpty) {
    final en = (inlineMap['en'] ?? '').toString().trim();
    if (en.isNotEmpty) {
      results.add(
        VocabExampleSentence(english: en, translationsMap: inlineMap),
      );
      return results;
    }
  }

  final rawList = L10nMap.decodeJsonList(vocab.exampleIdsJson);
  final ids = <String>[
    for (final entry in rawList)
      if (entry is String && entry.trim().isNotEmpty) entry.trim(),
  ];
  if (ids.isNotEmpty) {
    final sentences = await contentDao.getSentencesByIds(ids);
    for (final s in sentences) {
      results.add(
        VocabExampleSentence(
          english: s.english,
          translationsMap: L10nMap.decodeJsonObject(s.translationsJson),
        ),
      );
    }
  }

  return results;
}

/// Builds a [LessonExerciseItem] flashcard from a Drift [VocabItem] and
/// optional resolved example sentence.
LessonExerciseItem buildFlashcardItemFromVocab(
  VocabItem vocab, {
  String nativeLanguageCode = 'ur',
  VocabExampleSentence? example,
}) {
  final nativeTranslation = L10nMap.resolve(
    vocab.translationsJson,
    nativeLanguageCode,
  );
  final inlineMap = L10nMap.decodeJsonObject(vocab.exampleIdsJson);
  final exampleEn =
      example?.english ?? (inlineMap['en'] ?? '').toString().trim();
  final exampleUr =
      example?.resolveTranslation(nativeLanguageCode) ??
      L10nMap.resolveMap(
        Map<String, dynamic>.from(inlineMap),
        nativeLanguageCode,
      );

  return LessonExerciseItem(
    id: 'srs_vocab_${vocab.id}',
    lessonId: vocab.unitId ?? 'practice',
    orderIndex: 0,
    type: ExerciseType.flashcard,
    promptMap: const <String, Object?>{
      'en': 'Flip the card, listen, and rate your recall',
      'ur': 'کارڈ پلٹیں، تلفظ سنیں اور اپنی یادداشت کی جانچ کریں',
    },
    payloadMap: <String, Object?>{
      'vocab_id': vocab.id,
      'word': vocab.word,
      'pos': vocab.pos,
      'phonetic': vocab.phonetic,
      'translation_ur': nativeTranslation,
      'emoji': vocab.imageAsset ?? '',
      'example_en': exampleEn,
      'example_ur': exampleUr,
    },
  );
}

/// Provides [PracticeActions] for SM-2 card reviews and practice drill rewards.
final Provider<PracticeActions> practiceActionsProvider =
    Provider<PracticeActions>((ref) {
      return PracticeActions(ref);
    });

/// Controller encapsulating SM-2 card scheduling and practice session rewards.
class PracticeActions {
  PracticeActions(this._ref);

  final Ref _ref;

  static const SrsScheduler _scheduler = SrsScheduler();
  static const LeagueSimulator _leagueSimulator = LeagueSimulator();

  Future<String?> _resolveProfileId() async {
    final syncId =
        _ref.read(activeProfileProvider).valueOrNull?.id ??
        _ref.read(activeProfileIdProvider);
    if (syncId != null) {
      return syncId;
    }
    return _ref.read(profileDaoProvider).getActiveProfileId();
  }

  /// Applies an SM-2 review with [quality] (`0..5`) to `(itemType, itemId)` in
  /// Drift `SrsCards` and returns the updated [SrsCardState].
  Future<SrsCardState?> reviewSrsCard(
    String itemType,
    String itemId,
    int quality,
  ) async {
    final profileId = await _resolveProfileId();
    if (profileId == null) {
      return null;
    }

    final srsDao = _ref.read(srsDaoProvider);
    final nowUtc = _ref.read(gamificationClockProvider)().toUtc();
    final existing = await srsDao.getCard(profileId, itemType, itemId);

    final current = existing == null
        ? _scheduler.initialCard(nowUtc)
        : SrsCardState(
            easeFactor: existing.ease,
            intervalDays: existing.intervalDays,
            repetitions: existing.repetitions,
            lapses: existing.lapses,
            dueAtUtc: existing.dueAt.toUtc(),
          );

    final next = _scheduler.review(current, quality: quality, nowUtc: nowUtc);
    await srsDao.upsertCard(
      SrsCardsCompanion.insert(
        profileId: profileId,
        itemType: itemType,
        itemId: itemId,
        ease: Value(next.easeFactor),
        intervalDays: Value(next.intervalDays),
        repetitions: Value(next.repetitions),
        dueAt: next.dueAtUtc,
        lapses: Value(next.lapses),
        lastReviewedAt: Value(nowUtc),
      ),
    );
    return next;
  }

  /// Awards practice XP, updates weekly league XP, and advances daily quests
  /// after completing a Smart Review or focused drill session.
  Future<void> recordPracticeSessionCompletion({
    required int xpEarned,
    int flashcardsReviewed = 0,
    int listeningPassed = 0,
    int speakingPassed = 0,
    int perfectAnswers = 0,
  }) async {
    final profileId = await _resolveProfileId();
    if (profileId == null) {
      return;
    }

    final gamificationDao = _ref.read(gamificationDaoProvider);
    final nowLocal = _ref.read(gamificationClockProvider)();
    final nowUtc = nowLocal.toUtc();
    final todayKey = StreakEngine.formatLocalDate(nowLocal);

    if (xpEarned > 0) {
      await gamificationDao.addXpEvent(
        XpEventsCompanion.insert(
          profileId: profileId,
          source: 'practice',
          amount: xpEarned,
          localDate: todayKey,
          earnedAt: Value(nowUtc),
        ),
      );

      final streakRows = await gamificationDao.getStreakDays(profileId);
      StreakDay? todayRow;
      for (final row in streakRows) {
        if (row.localDate == todayKey) {
          todayRow = row;
          break;
        }
      }
      await gamificationDao.upsertStreakDay(
        StreakDaysCompanion.insert(
          profileId: profileId,
          localDate: todayKey,
          xpEarned: Value((todayRow?.xpEarned ?? 0) + xpEarned),
          lessonsCount: Value(todayRow?.lessonsCount ?? 0),
          usedFreeze: Value(todayRow?.usedFreeze ?? false),
        ),
      );

      final currentWeekId = _leagueSimulator.weekIdForDate(nowLocal);
      final league = await gamificationDao.getLeagueState(profileId);
      final nextWeeklyXp = league != null && league.weekId == currentWeekId
          ? league.weeklyXp + xpEarned
          : xpEarned;
      await gamificationDao.upsertLeagueState(
        LeagueStateCompanion.insert(
          profileId: profileId,
          weekId: currentWeekId,
          tierIndex: Value(league?.tierIndex ?? 0),
          weeklyXp: Value(nextWeeklyXp),
          lastResultJson: league?.lastResultJson != null
              ? Value(league!.lastResultJson)
              : const Value.absent(),
        ),
      );
    }

    await ensureDailyQuestsSeeded(gamificationDao, todayKey);
    final todaysQuests = await gamificationDao.getQuestsForDate(todayKey);
    final progressRows = await gamificationDao.getQuestProgressForProfile(
      profileId,
    );
    final progressById = <String, QuestProgressEntry>{
      for (final p in progressRows) p.questId: p,
    };

    for (final quest in todaysQuests) {
      final prev = progressById[quest.id];
      final prevVal = prev?.progress ?? 0;
      final nextVal = switch (quest.type) {
        'earnXp' => prevVal + xpEarned,
        'reviewFlashcards' => prevVal + flashcardsReviewed,
        'listeningDrills' => prevVal + listeningPassed,
        'practiceSpeaking' => prevVal + speakingPassed,
        'perfectAnswers' => prevVal + perfectAnswers,
        _ => prevVal,
      };
      final clamped = math.min(quest.target, nextVal);
      if (clamped != prevVal || prev == null) {
        await gamificationDao.upsertQuestProgress(
          QuestProgressCompanion.insert(
            profileId: profileId,
            questId: quest.id,
            progress: Value(clamped),
            claimed: Value(prev?.claimed ?? false),
            updatedAt: Value(nowUtc),
          ),
        );
      }
    }
  }
}
