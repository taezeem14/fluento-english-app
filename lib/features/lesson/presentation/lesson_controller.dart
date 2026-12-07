import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:equatable/equatable.dart';
import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/daos/content_dao.dart';
import 'package:fluento/core/database/daos/gamification_dao.dart';
import 'package:fluento/core/database/daos/progress_dao.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/features/gamification/domain/achievements_catalog.dart';
import 'package:fluento/features/gamification/domain/crowns_engine.dart';
import 'package:fluento/features/gamification/domain/hearts_engine.dart';
import 'package:fluento/features/gamification/domain/league_simulator.dart';
import 'package:fluento/features/gamification/domain/quests_engine.dart';
import 'package:fluento/features/gamification/domain/streak_engine.dart';
import 'package:fluento/features/gamification/domain/xp_calculator.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/practice/domain/srs_scheduler.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Lifecycle phases of an interactive lesson session.
enum LessonPhase {
  loading,
  inProgress,
  showingFeedback,
  outOfHearts,
  completed,
  error,
}

/// Sentinel wrapper allowing [LessonPlayerState.copyWith] to explicitly set
/// nullable fields to `null`.
final class _Absent {
  const _Absent();
}

const Object _absent = _Absent();

/// Immutable UI and session state for [LessonPlayerScreen].
final class LessonPlayerState extends Equatable {
  const LessonPlayerState({
    this.phase = LessonPhase.loading,
    this.lesson,
    this.exercises = const <LessonExerciseItem>[],
    this.queueIds = const <String>[],
    this.currentIndex = 0,
    this.initialTotal = 0,
    this.draftSubmission,
    this.lastSubmission,
    this.hearts = HeartsEngine.defaultMaxHearts,
    this.maxHearts = HeartsEngine.defaultMaxHearts,
    this.nextHeartIn,
    this.gems = 0,
    this.currentCombo = 0,
    this.maxCombo = 0,
    this.correctFirstTry = 0,
    this.totalAnswered = 0,
    this.mistakesMade = 0,
    this.elapsedSeconds = 0,
    this.learnedVocab = const <LearnedVocabEntry>[],
    this.xpBreakdown,
    this.newlyUnlockedAchievements = const <AchievementDef>[],
    this.streakDaysAfter = 0,
    this.errorMessage,
    this.canReportIssue = true,
    this.isUnlimitedHearts = false,
    this.missedExerciseIds = const <String>[],
    this.speakingPassedCount = 0,
    this.listeningPassedCount = 0,
    this.flashcardsReviewedCount = 0,
  });

  final LessonPhase phase;
  final Lesson? lesson;
  final List<LessonExerciseItem> exercises;
  final List<String> queueIds;
  final int currentIndex;
  final int initialTotal;
  final ExerciseSubmission? draftSubmission;
  final ExerciseSubmission? lastSubmission;
  final int hearts;
  final int maxHearts;
  final Duration? nextHeartIn;
  final int gems;
  final int currentCombo;
  final int maxCombo;
  final int correctFirstTry;
  final int totalAnswered;
  final int mistakesMade;
  final int elapsedSeconds;
  final List<LearnedVocabEntry> learnedVocab;
  final XpBreakdown? xpBreakdown;
  final List<AchievementDef> newlyUnlockedAchievements;
  final int streakDaysAfter;
  final String? errorMessage;
  final bool canReportIssue;
  final bool isUnlimitedHearts;
  final List<String> missedExerciseIds;
  final int speakingPassedCount;
  final int listeningPassedCount;
  final int flashcardsReviewedCount;

  /// Resolves the active [LessonExerciseItem] at [currentIndex], or `null` when
  /// loading or completed.
  LessonExerciseItem? get currentExercise {
    if (currentIndex < 0 || currentIndex >= queueIds.length) {
      return null;
    }
    final targetId = queueIds[currentIndex];
    for (final item in exercises) {
      if (item.id == targetId) {
        return item;
      }
    }
    return null;
  }

  /// Normalized lesson progress in `[0.0, 1.0]`, advancing only for unique
  /// exercises cleared rather than re-queued mistakes.
  double get progress {
    if (phase == LessonPhase.completed) {
      return 1;
    }
    if (initialTotal <= 0) {
      return 0;
    }
    final remaining = (queueIds.length - currentIndex).clamp(0, initialTotal);
    final cleared = initialTotal - remaining;
    return (cleared / initialTotal).clamp(0, 1).toDouble();
  }

  /// Percentage accuracy (`0..100`) based on first-try correctness.
  int get accuracyPercent {
    if (initialTotal <= 0) {
      return 100;
    }
    return ((correctFirstTry / initialTotal) * 100).round().clamp(0, 100);
  }

  /// Creates a modified copy of this state.
  LessonPlayerState copyWith({
    LessonPhase? phase,
    Object? lesson = _absent,
    List<LessonExerciseItem>? exercises,
    List<String>? queueIds,
    int? currentIndex,
    int? initialTotal,
    Object? draftSubmission = _absent,
    Object? lastSubmission = _absent,
    int? hearts,
    int? maxHearts,
    Object? nextHeartIn = _absent,
    int? gems,
    int? currentCombo,
    int? maxCombo,
    int? correctFirstTry,
    int? totalAnswered,
    int? mistakesMade,
    int? elapsedSeconds,
    List<LearnedVocabEntry>? learnedVocab,
    Object? xpBreakdown = _absent,
    List<AchievementDef>? newlyUnlockedAchievements,
    int? streakDaysAfter,
    Object? errorMessage = _absent,
    bool? canReportIssue,
    bool? isUnlimitedHearts,
    List<String>? missedExerciseIds,
    int? speakingPassedCount,
    int? listeningPassedCount,
    int? flashcardsReviewedCount,
  }) {
    return LessonPlayerState(
      phase: phase ?? this.phase,
      lesson: identical(lesson, _absent) ? this.lesson : lesson as Lesson?,
      exercises: exercises ?? this.exercises,
      queueIds: queueIds ?? this.queueIds,
      currentIndex: currentIndex ?? this.currentIndex,
      initialTotal: initialTotal ?? this.initialTotal,
      draftSubmission: identical(draftSubmission, _absent)
          ? this.draftSubmission
          : draftSubmission as ExerciseSubmission?,
      lastSubmission: identical(lastSubmission, _absent)
          ? this.lastSubmission
          : lastSubmission as ExerciseSubmission?,
      hearts: hearts ?? this.hearts,
      maxHearts: maxHearts ?? this.maxHearts,
      nextHeartIn: identical(nextHeartIn, _absent)
          ? this.nextHeartIn
          : nextHeartIn as Duration?,
      gems: gems ?? this.gems,
      currentCombo: currentCombo ?? this.currentCombo,
      maxCombo: maxCombo ?? this.maxCombo,
      correctFirstTry: correctFirstTry ?? this.correctFirstTry,
      totalAnswered: totalAnswered ?? this.totalAnswered,
      mistakesMade: mistakesMade ?? this.mistakesMade,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      learnedVocab: learnedVocab ?? this.learnedVocab,
      xpBreakdown: identical(xpBreakdown, _absent)
          ? this.xpBreakdown
          : xpBreakdown as XpBreakdown?,
      newlyUnlockedAchievements:
          newlyUnlockedAchievements ?? this.newlyUnlockedAchievements,
      streakDaysAfter: streakDaysAfter ?? this.streakDaysAfter,
      errorMessage: identical(errorMessage, _absent)
          ? this.errorMessage
          : errorMessage as String?,
      canReportIssue: canReportIssue ?? this.canReportIssue,
      isUnlimitedHearts: isUnlimitedHearts ?? this.isUnlimitedHearts,
      missedExerciseIds: missedExerciseIds ?? this.missedExerciseIds,
      speakingPassedCount: speakingPassedCount ?? this.speakingPassedCount,
      listeningPassedCount: listeningPassedCount ?? this.listeningPassedCount,
      flashcardsReviewedCount:
          flashcardsReviewedCount ?? this.flashcardsReviewedCount,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    phase,
    lesson,
    exercises,
    queueIds,
    currentIndex,
    initialTotal,
    draftSubmission,
    lastSubmission,
    hearts,
    maxHearts,
    nextHeartIn,
    gems,
    currentCombo,
    maxCombo,
    correctFirstTry,
    totalAnswered,
    mistakesMade,
    elapsedSeconds,
    learnedVocab,
    xpBreakdown,
    newlyUnlockedAchievements,
    streakDaysAfter,
    errorMessage,
    canReportIssue,
    isUnlimitedHearts,
    missedExerciseIds,
    speakingPassedCount,
    listeningPassedCount,
    flashcardsReviewedCount,
  ];
}

/// Provides a [LessonController] scoped to a specific `lessonId`.
final AutoDisposeStateNotifierProviderFamily<
  LessonController,
  LessonPlayerState,
  String
>
lessonControllerProvider = StateNotifierProvider.autoDispose
    .family<LessonController, LessonPlayerState, String>((ref, lessonId) {
      return LessonController(ref, lessonId);
    });

/// Coordinates lesson loading, session snapshot restoration, grading,
/// SRS scheduling, hearts/gems, XP, streaks, quests, and achievements.
class LessonController extends StateNotifier<LessonPlayerState> {
  LessonController(this._ref, this.lessonId)
    : super(const LessonPlayerState()) {
    unawaited(_load());
  }

  final Ref _ref;
  final String lessonId;

  static const int heartRefillGemCost = 50;
  static const int baseLessonGemReward = 5;
  static const int perfectLessonGemBonus = 5;

  static const HeartsEngine _heartsEngine = HeartsEngine();
  static const SrsScheduler _srsScheduler = SrsScheduler();
  static const XpCalculator _xpCalculator = XpCalculator();
  static const StreakEngine _streakEngine = StreakEngine();
  static const QuestsEngine _questsEngine = QuestsEngine();
  static const AchievementsCatalog _achievementsCatalog = AchievementsCatalog();
  static const LeagueSimulator _leagueSimulator = LeagueSimulator();

  String? _profileId;
  DateTime _lastRegenAtUtc = DateTime.now().toUtc();
  bool _isBusy = false;

  Future<void> _load() async {
    try {
      final contentDao = _ref.read(contentDaoProvider);
      final profileDao = _ref.read(profileDaoProvider);
      final progressDao = _ref.read(progressDaoProvider);
      final gamificationDao = _ref.read(gamificationDaoProvider);

      final lesson = await contentDao.getLessonById(lessonId);
      if (lesson == null) {
        if (!mounted) {
          return;
        }
        state = state.copyWith(
          phase: LessonPhase.error,
          errorMessage: 'Lesson "$lessonId" could not be found.',
        );
        return;
      }

      final rawExercises = await contentDao.getExercisesForLesson(lessonId);
      if (rawExercises.isEmpty) {
        if (!mounted) {
          return;
        }
        state = state.copyWith(
          phase: LessonPhase.error,
          lesson: lesson,
          errorMessage: 'This lesson has no exercises yet.',
        );
        return;
      }

      final parsedExercises = <LessonExerciseItem>[
        for (final row in rawExercises) LessonExerciseItem.fromExercise(row),
      ];
      final exerciseIdsSet = <String>{
        for (final item in parsedExercises) item.id,
      };

      var resolvedProfileId =
          _ref.read(activeProfileProvider).valueOrNull?.id ??
          _ref.read(activeProfileIdProvider);
      if (resolvedProfileId == null) {
        resolvedProfileId = await profileDao.getActiveProfileId();
        if (resolvedProfileId == null) {
          final profiles = await profileDao.getAllProfiles();
          if (profiles.isNotEmpty) {
            resolvedProfileId = profiles.first.id;
          }
        }
      }

      if (resolvedProfileId == null) {
        if (!mounted) {
          return;
        }
        state = state.copyWith(
          phase: LessonPhase.error,
          lesson: lesson,
          errorMessage: 'No active learner profile is available.',
        );
        return;
      }
      _profileId = resolvedProfileId;

      final nowUtc = DateTime.now().toUtc();
      final heartsRow = await gamificationDao.getHeartsState(resolvedProfileId);
      final rawHearts = heartsRow == null
          ? HeartsSnapshot(
              hearts: HeartsEngine.defaultMaxHearts,
              lastRegenAtUtc: nowUtc,
            )
          : HeartsSnapshot(
              hearts: heartsRow.hearts,
              maxHearts: heartsRow.maxHearts,
              lastRegenAtUtc: heartsRow.lastRegenAt.toUtc(),
              isUnlimited: heartsRow.isUnlimited,
            );
      final liveHearts = _heartsEngine.computeCurrent(rawHearts, nowUtc);
      _lastRegenAtUtc = liveHearts.lastRegenAtUtc;
      final nextHeartIn = _heartsEngine.timeUntilNextHeart(liveHearts, nowUtc);
      if (heartsRow == null || liveHearts.hearts != rawHearts.hearts) {
        await gamificationDao.upsertHeartsState(
          HeartsStateCompanion.insert(
            profileId: resolvedProfileId,
            hearts: Value(liveHearts.hearts),
            maxHearts: Value(liveHearts.maxHearts),
            lastRegenAt: Value(liveHearts.lastRegenAtUtc),
            isUnlimited: Value(liveHearts.isUnlimited),
          ),
        );
      }

      final gemsRow = await gamificationDao.getGemsWallet(resolvedProfileId);
      final gemsBalance = gemsRow?.balance ?? 0;

      var queueIds = <String>[for (final item in parsedExercises) item.id];
      var currentIndex = 0;
      var initialTotal = parsedExercises.length;
      var correctFirstTry = 0;
      var totalAnswered = 0;
      var currentCombo = 0;
      var maxCombo = 0;
      var mistakesMade = 0;
      var elapsedSeconds = 0;
      var learnedVocab = const <LearnedVocabEntry>[];
      var missedExerciseIds = const <String>[];
      var speakingPassedCount = 0;
      var listeningPassedCount = 0;
      var flashcardsReviewedCount = 0;

      final savedSession = await progressDao.getActiveLessonSession(
        resolvedProfileId,
      );
      if (savedSession != null && savedSession.lessonId == lessonId) {
        final snapshot = LessonSessionSnapshot.tryFromJsonString(
          savedSession.stateJson,
        );
        if (snapshot != null &&
            snapshot.lessonId == lessonId &&
            snapshot.currentIndex >= 0 &&
            snapshot.currentIndex < snapshot.queueExerciseIds.length &&
            snapshot.queueExerciseIds.every(exerciseIdsSet.contains)) {
          queueIds = List<String>.of(snapshot.queueExerciseIds);
          currentIndex = snapshot.currentIndex;
          initialTotal = snapshot.initialTotal > 0
              ? snapshot.initialTotal
              : parsedExercises.length;
          correctFirstTry = snapshot.correctFirstTry;
          totalAnswered = snapshot.totalAnswered;
          currentCombo = snapshot.currentCombo;
          maxCombo = snapshot.maxCombo;
          mistakesMade = snapshot.mistakesMade;
          elapsedSeconds = snapshot.elapsedSeconds;
          learnedVocab = List<LearnedVocabEntry>.of(snapshot.learnedVocabWords);
          missedExerciseIds = List<String>.of(snapshot.missedExerciseIds);
          speakingPassedCount = snapshot.speakingPassedCount;
          listeningPassedCount = snapshot.listeningPassedCount;
          flashcardsReviewedCount = snapshot.flashcardsReviewedCount;
        }
      }

      if (!mounted) {
        return;
      }

      final initialPhase = (!liveHearts.isUnlimited && liveHearts.hearts <= 0)
          ? LessonPhase.outOfHearts
          : LessonPhase.inProgress;

      state = LessonPlayerState(
        phase: initialPhase,
        lesson: lesson,
        exercises: parsedExercises,
        queueIds: queueIds,
        currentIndex: currentIndex,
        initialTotal: initialTotal,
        hearts: liveHearts.hearts,
        maxHearts: liveHearts.maxHearts,
        nextHeartIn: nextHeartIn,
        gems: gemsBalance,
        currentCombo: currentCombo,
        maxCombo: maxCombo,
        correctFirstTry: correctFirstTry,
        totalAnswered: totalAnswered,
        mistakesMade: mistakesMade,
        elapsedSeconds: elapsedSeconds,
        learnedVocab: learnedVocab,
        missedExerciseIds: missedExerciseIds,
        speakingPassedCount: speakingPassedCount,
        listeningPassedCount: listeningPassedCount,
        flashcardsReviewedCount: flashcardsReviewedCount,
        isUnlimitedHearts: liveHearts.isUnlimited,
      );
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      state = state.copyWith(
        phase: LessonPhase.error,
        errorMessage: 'Failed to load lesson: $error',
      );
    }
  }

  /// Updates the current interactive exercise submission draft.
  void updateDraft(ExerciseSubmission? draft) {
    if (state.phase != LessonPhase.inProgress) {
      return;
    }
    state = state.copyWith(draftSubmission: draft);
  }

  /// Increments the active lesson elapsed timer by [seconds].
  void tickElapsed(int seconds) {
    if (seconds <= 0) {
      return;
    }
    if (state.phase != LessonPhase.inProgress &&
        state.phase != LessonPhase.showingFeedback) {
      return;
    }
    state = state.copyWith(elapsedSeconds: state.elapsedSeconds + seconds);
  }

  /// Grades [LessonPlayerState.draftSubmission], plays audio/haptics, records
  /// attempt & SRS updates, adjusts hearts & combo, and saves the snapshot.
  Future<void> checkAnswer() async {
    if (_isBusy || state.phase != LessonPhase.inProgress) {
      return;
    }
    final submission = state.draftSubmission;
    final exercise = state.currentExercise;
    final profileId = _profileId;
    if (submission == null || exercise == null || profileId == null) {
      return;
    }

    _isBusy = true;
    try {
      final sfx = _ref.read(sfxServiceProvider);
      final hapticsEnabled = _ref.read(hapticsEnabledProvider);
      final progressDao = _ref.read(progressDaoProvider);
      final gamificationDao = _ref.read(gamificationDaoProvider);
      final srsDao = _ref.read(srsDaoProvider);

      final isCorrect = submission.isCorrect;
      final isSkipped = submission.skippedWithoutPenalty;
      final nowUtc = DateTime.now().toUtc();

      if (isCorrect) {
        unawaited(sfx.play(SfxType.correct));
        if (hapticsEnabled) {
          unawaited(HapticFeedback.lightImpact());
        }
      } else {
        unawaited(sfx.play(SfxType.wrong));
        if (hapticsEnabled) {
          unawaited(HapticFeedback.mediumImpact());
        }
      }

      await progressDao.recordExerciseAttempt(
        ExerciseAttemptsCompanion.insert(
          profileId: profileId,
          exerciseId: exercise.id,
          lessonId: lessonId,
          correct: isCorrect,
          responseMs: submission.responseMs,
          mistakenTokensJson: Value(jsonEncode(submission.mistakenTokens)),
        ),
      );

      if (!isSkipped) {
        final itemType = exercise.srsItemType;
        final itemId = exercise.srsItemId();
        final existingCard = await srsDao.getCard(profileId, itemType, itemId);
        final existingSrs = existingCard == null
            ? null
            : SrsCardState(
                easeFactor: existingCard.ease,
                intervalDays: existingCard.intervalDays,
                repetitions: existingCard.repetitions,
                lapses: existingCard.lapses,
                dueAtUtc: existingCard.dueAt.toUtc(),
              );

        final nextSrs = isCorrect
            ? _srsScheduler.review(
                existingSrs ?? _srsScheduler.initialCard(nowUtc),
                quality: submission.srsSelfGrade ?? 4,
                nowUtc: nowUtc,
              )
            : _srsScheduler.recordMistake(existingSrs, nowUtc);

        await srsDao.upsertCard(
          SrsCardsCompanion.insert(
            profileId: profileId,
            itemType: itemType,
            itemId: itemId,
            ease: Value(nextSrs.easeFactor),
            intervalDays: Value(nextSrs.intervalDays),
            repetitions: Value(nextSrs.repetitions),
            dueAt: nextSrs.dueAtUtc,
            lapses: Value(nextSrs.lapses),
            lastReviewedAt: Value(nowUtc),
          ),
        );
      }

      final nextTotalAnswered = state.totalAnswered + 1;
      var nextCombo = state.currentCombo;
      var nextMaxCombo = state.maxCombo;
      var nextCorrectFirstTry = state.correctFirstTry;
      var nextMistakes = state.mistakesMade;
      var nextQueueIds = state.queueIds;
      var nextMissedIds = state.missedExerciseIds;
      var nextHearts = state.hearts;
      var nextHeartIn = state.nextHeartIn;
      var nextSpeaking = state.speakingPassedCount;
      var nextListening = state.listeningPassedCount;
      var nextFlashcards = state.flashcardsReviewedCount;
      var nextLearnedVocab = state.learnedVocab;

      if (isCorrect) {
        if (!isSkipped) {
          nextCombo = state.currentCombo + 1;
          nextMaxCombo = math.max(state.maxCombo, nextCombo);
          if (!state.missedExerciseIds.contains(exercise.id)) {
            nextCorrectFirstTry = state.correctFirstTry + 1;
          }
          if (exercise.type == ExerciseType.speaking) {
            nextSpeaking++;
          } else if (exercise.type == ExerciseType.listening ||
              exercise.type == ExerciseType.tapHear) {
            nextListening++;
          } else if (exercise.type == ExerciseType.flashcard) {
            nextFlashcards++;
          }
        }
        nextLearnedVocab = _mergeLearnedVocab(
          state.learnedVocab,
          exercise.extractVocabEntries(),
        );
      } else {
        nextCombo = 0;
        nextMistakes = state.mistakesMade + 1;
        if (!state.missedExerciseIds.contains(exercise.id)) {
          nextMissedIds = <String>[...state.missedExerciseIds, exercise.id];
        }
        nextQueueIds = <String>[...state.queueIds, exercise.id];

        if (!isSkipped) {
          final currentSnapshot = HeartsSnapshot(
            hearts: state.hearts,
            maxHearts: state.maxHearts,
            lastRegenAtUtc: _lastRegenAtUtc,
            isUnlimited: state.isUnlimitedHearts,
          );
          final updatedHearts = _heartsEngine.loseHeart(
            currentSnapshot,
            nowUtc,
          );
          _lastRegenAtUtc = updatedHearts.lastRegenAtUtc;
          nextHearts = updatedHearts.hearts;
          nextHeartIn = _heartsEngine.timeUntilNextHeart(updatedHearts, nowUtc);
          await gamificationDao.upsertHeartsState(
            HeartsStateCompanion.insert(
              profileId: profileId,
              hearts: Value(updatedHearts.hearts),
              maxHearts: Value(updatedHearts.maxHearts),
              lastRegenAt: Value(updatedHearts.lastRegenAtUtc),
              isUnlimited: Value(updatedHearts.isUnlimited),
            ),
          );
        }
      }

      if (!mounted) {
        return;
      }

      final updatedState = state.copyWith(
        phase: LessonPhase.showingFeedback,
        draftSubmission: null,
        lastSubmission: submission,
        hearts: nextHearts,
        nextHeartIn: nextHeartIn,
        currentCombo: nextCombo,
        maxCombo: nextMaxCombo,
        correctFirstTry: nextCorrectFirstTry,
        totalAnswered: nextTotalAnswered,
        mistakesMade: nextMistakes,
        queueIds: nextQueueIds,
        missedExerciseIds: nextMissedIds,
        learnedVocab: nextLearnedVocab,
        speakingPassedCount: nextSpeaking,
        listeningPassedCount: nextListening,
        flashcardsReviewedCount: nextFlashcards,
        canReportIssue: true,
      );
      state = updatedState;

      // Persist snapshot pointing to the next exercise so restoring resumes
      // cleanly without repeating the graded item.
      await _persistSnapshot(
        updatedState,
        overrideIndex: updatedState.currentIndex + 1,
      );
    } finally {
      _isBusy = false;
    }
  }

  /// Advances to the next exercise, triggers `outOfHearts` when depleted, or
  /// completes the lesson when all queued exercises are cleared.
  Future<void> continueNext() async {
    if (_isBusy || state.phase != LessonPhase.showingFeedback) {
      return;
    }

    _isBusy = true;
    try {
      final nextIndex = state.currentIndex + 1;
      if (!state.isUnlimitedHearts && state.hearts <= 0) {
        final depletedState = state.copyWith(
          phase: LessonPhase.outOfHearts,
          currentIndex: nextIndex,
          draftSubmission: null,
          lastSubmission: null,
        );
        state = depletedState;
        await _persistSnapshot(depletedState);
        return;
      }

      if (nextIndex >= state.queueIds.length) {
        await _completeLesson();
        return;
      }

      final nextState = state.copyWith(
        phase: LessonPhase.inProgress,
        currentIndex: nextIndex,
        draftSubmission: null,
        lastSubmission: null,
        canReportIssue: true,
      );
      state = nextState;
      await _persistSnapshot(nextState);
    } finally {
      _isBusy = false;
    }
  }

  /// Spends 50 gems to refill all hearts and resume the lesson.
  Future<bool> refillHeartsWithGems() async {
    final profileId = _profileId;
    if (_isBusy || profileId == null || state.gems < heartRefillGemCost) {
      return false;
    }

    _isBusy = true;
    try {
      final gamificationDao = _ref.read(gamificationDaoProvider);
      final nowUtc = DateTime.now().toUtc();

      final wallet = await gamificationDao.getGemsWallet(profileId);
      final currentBalance = wallet?.balance ?? state.gems;
      if (currentBalance < heartRefillGemCost) {
        return false;
      }
      final nextBalance = currentBalance - heartRefillGemCost;

      await gamificationDao.upsertGemsWallet(
        GemsWalletCompanion.insert(
          profileId: profileId,
          balance: Value(nextBalance),
          ownedOutfitsJson: wallet != null
              ? Value(wallet.ownedOutfitsJson)
              : const Value.absent(),
          ownedThemesJson: wallet != null
              ? Value(wallet.ownedThemesJson)
              : const Value.absent(),
          freezesAvailable: wallet != null
              ? Value(wallet.freezesAvailable)
              : const Value.absent(),
          weekendAmulet: wallet != null
              ? Value(wallet.weekendAmulet)
              : const Value.absent(),
        ),
      );

      final refilled = _heartsEngine.refillFull(
        HeartsSnapshot(
          hearts: state.hearts,
          maxHearts: state.maxHearts,
          lastRegenAtUtc: _lastRegenAtUtc,
          isUnlimited: state.isUnlimitedHearts,
        ),
        nowUtc,
      );
      _lastRegenAtUtc = refilled.lastRegenAtUtc;

      await gamificationDao.upsertHeartsState(
        HeartsStateCompanion.insert(
          profileId: profileId,
          hearts: Value(refilled.hearts),
          maxHearts: Value(refilled.maxHearts),
          lastRegenAt: Value(refilled.lastRegenAtUtc),
          isUnlimited: Value(refilled.isUnlimited),
        ),
      );

      if (!mounted) {
        return true;
      }

      if (state.currentIndex >= state.queueIds.length) {
        state = state.copyWith(
          hearts: refilled.hearts,
          gems: nextBalance,
          nextHeartIn: null,
        );
        await _completeLesson();
        return true;
      }

      final resumed = state.copyWith(
        phase: LessonPhase.inProgress,
        hearts: refilled.hearts,
        gems: nextBalance,
        nextHeartIn: null,
      );
      state = resumed;
      await _persistSnapshot(resumed);
      return true;
    } finally {
      _isBusy = false;
    }
  }

  /// Restores 1 heart via quick practice recovery and resumes the lesson.
  Future<void> refillOneHeartByPractice() async {
    final profileId = _profileId;
    if (_isBusy || profileId == null) {
      return;
    }

    _isBusy = true;
    try {
      final gamificationDao = _ref.read(gamificationDaoProvider);
      final nowUtc = DateTime.now().toUtc();

      final restored = _heartsEngine.refillOne(
        HeartsSnapshot(
          hearts: state.hearts,
          maxHearts: state.maxHearts,
          lastRegenAtUtc: _lastRegenAtUtc,
          isUnlimited: state.isUnlimitedHearts,
        ),
        nowUtc,
      );
      _lastRegenAtUtc = restored.lastRegenAtUtc;
      final nextHeartIn = _heartsEngine.timeUntilNextHeart(restored, nowUtc);

      await gamificationDao.upsertHeartsState(
        HeartsStateCompanion.insert(
          profileId: profileId,
          hearts: Value(restored.hearts),
          maxHearts: Value(restored.maxHearts),
          lastRegenAt: Value(restored.lastRegenAtUtc),
          isUnlimited: Value(restored.isUnlimited),
        ),
      );

      if (!mounted) {
        return;
      }

      if (state.currentIndex >= state.queueIds.length) {
        state = state.copyWith(
          hearts: restored.hearts,
          nextHeartIn: nextHeartIn,
        );
        await _completeLesson();
        return;
      }

      final resumed = state.copyWith(
        phase: LessonPhase.inProgress,
        hearts: restored.hearts,
        nextHeartIn: nextHeartIn,
      );
      state = resumed;
      await _persistSnapshot(resumed);
    } finally {
      _isBusy = false;
    }
  }

  /// Saves a local issue report for the currently active/graded exercise.
  Future<void> reportCurrentIssue(String note) async {
    final profileId = _profileId;
    final exercise = state.currentExercise;
    final trimmed = note.trim();
    if (profileId == null || exercise == null || trimmed.isEmpty) {
      return;
    }

    await _ref
        .read(progressDaoProvider)
        .reportIssue(
          IssueReportsCompanion.insert(
            profileId: profileId,
            lessonId: lessonId,
            exerciseId: exercise.id,
            note: trimmed,
          ),
        );

    if (!mounted) {
      return;
    }
    state = state.copyWith(canReportIssue: false);
  }

  /// Forces an immediate persistence of the current mid-lesson snapshot.
  Future<void> saveSnapshotNow() async {
    if (state.phase == LessonPhase.loading ||
        state.phase == LessonPhase.completed ||
        state.phase == LessonPhase.error ||
        state.queueIds.isEmpty) {
      return;
    }
    await _persistSnapshot(state);
  }

  Future<void> _persistSnapshot(
    LessonPlayerState targetState, {
    int? overrideIndex,
  }) async {
    final profileId = _profileId;
    if (profileId == null || targetState.queueIds.isEmpty) {
      return;
    }
    final idx = overrideIndex ?? targetState.currentIndex;
    if (idx >= targetState.queueIds.length) {
      return;
    }

    final snapshot = LessonSessionSnapshot(
      lessonId: lessonId,
      queueExerciseIds: targetState.queueIds,
      currentIndex: idx,
      initialTotal: targetState.initialTotal,
      correctFirstTry: targetState.correctFirstTry,
      totalAnswered: targetState.totalAnswered,
      currentCombo: targetState.currentCombo,
      maxCombo: targetState.maxCombo,
      mistakesMade: targetState.mistakesMade,
      elapsedSeconds: targetState.elapsedSeconds,
      learnedVocabWords: targetState.learnedVocab,
      missedExerciseIds: targetState.missedExerciseIds,
      speakingPassedCount: targetState.speakingPassedCount,
      listeningPassedCount: targetState.listeningPassedCount,
      flashcardsReviewedCount: targetState.flashcardsReviewedCount,
    );

    await _ref
        .read(progressDaoProvider)
        .saveActiveLessonSession(
          ActiveLessonSessionsCompanion.insert(
            profileId: profileId,
            lessonId: lessonId,
            stateJson: snapshot.toJsonString(),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
  }

  Future<void> _completeLesson() async {
    final profileId = _profileId;
    final lesson = state.lesson;
    if (profileId == null || lesson == null) {
      return;
    }

    final profileDao = _ref.read(profileDaoProvider);
    final contentDao = _ref.read(contentDaoProvider);
    final progressDao = _ref.read(progressDaoProvider);
    final gamificationDao = _ref.read(gamificationDaoProvider);
    final srsDao = _ref.read(srsDaoProvider);

    final nowLocal = DateTime.now();
    final nowUtc = nowLocal.toUtc();
    final todayKey = StreakEngine.formatLocalDate(nowLocal);

    final xpBeforeToday = await gamificationDao.getXpForDate(
      profileId,
      todayKey,
    );
    final isDailyFirst = xpBeforeToday <= 0;

    final breakdown = _xpCalculator.calculateLessonXp(
      correctCount: state.correctFirstTry,
      totalCount: state.initialTotal,
      maxCombo: state.maxCombo,
      isDailyFirst: isDailyFirst,
      elapsedSeconds: state.elapsedSeconds,
    );

    await gamificationDao.addXpEvent(
      XpEventsCompanion.insert(
        profileId: profileId,
        source: 'lesson',
        amount: breakdown.totalXp,
        localDate: todayKey,
        earnedAt: Value(nowUtc),
      ),
    );

    final existingProgress = await progressDao.getLessonProgress(
      profileId,
      lessonId,
    );
    final score = state.accuracyPercent;
    final nextBestScore = math.max(existingProgress?.bestScore ?? 0, score);
    final nextCrowns = math.min(
      CrownsEngine.maxCrowns,
      math.max(1, (existingProgress?.crowns ?? 0) + 1),
    );
    final nextAttempts = (existingProgress?.attempts ?? 0) + 1;

    await progressDao.upsertLessonProgress(
      LessonProgressCompanion.insert(
        profileId: profileId,
        lessonId: lessonId,
        status: const Value('completed'),
        bestScore: Value(nextBestScore),
        crowns: Value(nextCrowns),
        attempts: Value(nextAttempts),
        completedAt: Value(existingProgress?.completedAt ?? nowUtc),
        lastPracticedAt: Value(nowUtc),
      ),
    );

    await _unlockNextCurriculumLesson(
      profileId: profileId,
      currentLesson: lesson,
      contentDao: contentDao,
      progressDao: progressDao,
    );

    final profile = await profileDao.getProfile(profileId);
    final wallet = await gamificationDao.getGemsWallet(profileId);
    final streakRows = await gamificationDao.getStreakDays(profileId);
    final xpTodayAfter = xpBeforeToday + breakdown.totalXp;

    StreakDay? todayStreakRow;
    for (final row in streakRows) {
      if (row.localDate == todayKey) {
        todayStreakRow = row;
        break;
      }
    }
    final lessonsTodayCount = (todayStreakRow?.lessonsCount ?? 0) + 1;

    final previousStreakState = _buildStreakState(
      rows: streakRows,
      nowLocal: nowLocal,
      freezesAvailable: wallet?.freezesAvailable ?? 0,
      weekendAmuletActive: wallet?.weekendAmulet ?? false,
    );

    final nextStreakState = _streakEngine.recordActivity(
      state: previousStreakState,
      todayXp: xpTodayAfter,
      dailyGoalXp: profile?.dailyGoalXp ?? 20,
      lessonsCompletedToday: lessonsTodayCount,
      nowLocal: nowLocal,
      nowUtc: nowUtc,
    );

    await gamificationDao.upsertStreakDay(
      StreakDaysCompanion.insert(
        profileId: profileId,
        localDate: todayKey,
        xpEarned: Value(xpTodayAfter),
        lessonsCount: Value(lessonsTodayCount),
        usedFreeze: Value(todayStreakRow?.usedFreeze ?? false),
      ),
    );

    final existingLeague = await gamificationDao.getLeagueState(profileId);
    final currentWeekId = _leagueSimulator.weekIdForDate(nowLocal);
    final nextWeeklyXp =
        existingLeague != null && existingLeague.weekId == currentWeekId
        ? existingLeague.weeklyXp + breakdown.totalXp
        : breakdown.totalXp;
    final currentTierIndex = existingLeague?.tierIndex ?? 0;

    await gamificationDao.upsertLeagueState(
      LeagueStateCompanion.insert(
        profileId: profileId,
        weekId: currentWeekId,
        tierIndex: Value(currentTierIndex),
        weeklyXp: Value(nextWeeklyXp),
        lastResultJson: existingLeague?.lastResultJson != null
            ? Value(existingLeague!.lastResultJson)
            : const Value.absent(),
      ),
    );

    await _updateDailyQuests(
      profileId: profileId,
      todayKey: todayKey,
      nowUtc: nowUtc,
      xpEarned: breakdown.totalXp,
      gamificationDao: gamificationDao,
    );

    final allProgress = await progressDao.getLessonProgressForProfile(
      profileId,
    );
    final completedLessonsCount = allProgress
        .where((p) => p.status == 'completed')
        .length;
    final perfectLessonsCount = allProgress
        .where((p) => p.status == 'completed' && p.bestScore >= 100)
        .length;
    var crownsTotal = 0;
    for (final entry in allProgress) {
      crownsTotal += entry.crowns;
    }

    final totalXp = await gamificationDao.getTotalXp(profileId);
    final srsCards = await srsDao.getCardsForProfile(profileId);
    final srsReviews = srsCards.where((c) => c.repetitions > 0).length;

    final stats = AchievementStats(
      currentStreak: nextStreakState.currentStreak,
      longestStreak: nextStreakState.longestStreak,
      lessonsCompleted: completedLessonsCount,
      perfectLessons: perfectLessonsCount,
      vocabLearned: state.learnedVocab.length,
      totalXp: totalXp,
      speakingPassed: state.speakingPassedCount,
      listeningPassed: state.listeningPassedCount,
      srsReviews: srsReviews,
      leagueTierIndex: currentTierIndex,
      earlyBirdSessions: nowLocal.hour < 9 ? 1 : 0,
      nightOwlSessions: nowLocal.hour >= 21 ? 1 : 0,
      crownsTotal: crownsTotal,
    );

    final unlockedRows = await gamificationDao.getAchievementsUnlocked(
      profileId,
    );
    final alreadyUnlockedIds = <String>{
      for (final row in unlockedRows) row.achievementId,
    };
    final newlyUnlocked = _achievementsCatalog.evaluateNewlyUnlocked(
      stats,
      alreadyUnlockedIds,
    );

    var achievementGems = 0;
    for (final def in newlyUnlocked) {
      achievementGems += def.gemReward;
      await gamificationDao.unlockAchievement(
        AchievementsUnlockedCompanion.insert(
          profileId: profileId,
          achievementId: def.id,
          unlockedAt: Value(nowUtc),
        ),
      );
    }

    final perfectGems = state.mistakesMade == 0 ? perfectLessonGemBonus : 0;
    final earnedGems = baseLessonGemReward + perfectGems + achievementGems;
    final nextGemsBalance = (wallet?.balance ?? state.gems) + earnedGems;

    await gamificationDao.upsertGemsWallet(
      GemsWalletCompanion.insert(
        profileId: profileId,
        balance: Value(nextGemsBalance),
        ownedOutfitsJson: wallet != null
            ? Value(wallet.ownedOutfitsJson)
            : const Value.absent(),
        ownedThemesJson: wallet != null
            ? Value(wallet.ownedThemesJson)
            : const Value.absent(),
        freezesAvailable: Value(nextStreakState.freezesAvailable),
        weekendAmulet: wallet != null
            ? Value(wallet.weekendAmulet)
            : const Value.absent(),
      ),
    );

    await progressDao.clearActiveLessonSession(profileId);
    unawaited(_ref.read(sfxServiceProvider).play(SfxType.celebrate));

    if (!mounted) {
      return;
    }

    state = state.copyWith(
      phase: LessonPhase.completed,
      draftSubmission: null,
      lastSubmission: null,
      gems: nextGemsBalance,
      xpBreakdown: breakdown,
      newlyUnlockedAchievements: newlyUnlocked,
      streakDaysAfter: nextStreakState.currentStreak,
    );
  }

  Future<void> _unlockNextCurriculumLesson({
    required String profileId,
    required Lesson currentLesson,
    required ContentDao contentDao,
    required ProgressDao progressDao,
  }) async {
    final allUnits = await contentDao.getUnits();
    final allSkills = await contentDao.getAllSkills();
    final allLessons = await contentDao.getAllLessons();

    final unitOrderById = <String, int>{
      for (final u in allUnits) u.id: u.orderIndex,
    };
    final skillOrderById = <String, int>{
      for (final s in allSkills) s.id: s.orderIndex,
    };

    final orderedLessons = List<Lesson>.of(allLessons)
      ..sort((a, b) {
        final unitCmp = (unitOrderById[a.unitId] ?? 0).compareTo(
          unitOrderById[b.unitId] ?? 0,
        );
        if (unitCmp != 0) {
          return unitCmp;
        }
        final skillCmp = (skillOrderById[a.skillId] ?? 0).compareTo(
          skillOrderById[b.skillId] ?? 0,
        );
        if (skillCmp != 0) {
          return skillCmp;
        }
        return a.orderIndex.compareTo(b.orderIndex);
      });

    final currentPos = orderedLessons.indexWhere(
      (l) => l.id == currentLesson.id,
    );
    if (currentPos < 0 || currentPos + 1 >= orderedLessons.length) {
      return;
    }

    final nextLesson = orderedLessons[currentPos + 1];
    final nextProgress = await progressDao.getLessonProgress(
      profileId,
      nextLesson.id,
    );
    if (nextProgress == null || nextProgress.status == 'locked') {
      await progressDao.upsertLessonProgress(
        LessonProgressCompanion.insert(
          profileId: profileId,
          lessonId: nextLesson.id,
          status: const Value('available'),
        ),
      );
    }
  }

  Future<void> _updateDailyQuests({
    required String profileId,
    required String todayKey,
    required DateTime nowUtc,
    required int xpEarned,
    required GamificationDao gamificationDao,
  }) async {
    var todaysQuests = await gamificationDao.getQuestsForDate(todayKey);
    if (todaysQuests.isEmpty) {
      final generated = _questsEngine.generateDailyQuests(todayKey);
      await gamificationDao.upsertQuests(<QuestsCompanion>[
        for (final def in generated)
          QuestsCompanion.insert(
            id: '${todayKey}_${def.id}',
            localDate: todayKey,
            type: def.type.name,
            titleJson: jsonEncode(<String, String>{
              'en': def.title,
              'ur': def.titleUr,
            }),
            target: def.target,
            gemReward: def.gemReward,
          ),
      ]);
      todaysQuests = await gamificationDao.getQuestsForDate(todayKey);
    }

    final existingProgress = await gamificationDao.getQuestProgressForProfile(
      profileId,
    );
    final progressByQuestId = <String, QuestProgressEntry>{
      for (final entry in existingProgress) entry.questId: entry,
    };

    for (final quest in todaysQuests) {
      final prev = progressByQuestId[quest.id];
      final prevVal = prev?.progress ?? 0;
      final nextVal = switch (quest.type) {
        'earnXp' => prevVal + xpEarned,
        'completeLessons' => prevVal + 1,
        'perfectAnswers' => prevVal + state.correctFirstTry,
        'practiceSpeaking' => prevVal + state.speakingPassedCount,
        'reviewFlashcards' => prevVal + state.flashcardsReviewedCount,
        'listeningDrills' => prevVal + state.listeningPassedCount,
        'maintainCombo' => math.max(prevVal, state.maxCombo),
        _ => prevVal,
      };
      if (nextVal != prevVal || prev == null) {
        await gamificationDao.upsertQuestProgress(
          QuestProgressCompanion.insert(
            profileId: profileId,
            questId: quest.id,
            progress: Value(nextVal.clamp(0, quest.target)),
            claimed: Value(prev?.claimed ?? false),
            updatedAt: Value(nowUtc),
          ),
        );
      }
    }
  }

  static StreakState _buildStreakState({
    required List<StreakDay> rows,
    required DateTime nowLocal,
    required int freezesAvailable,
    required bool weekendAmuletActive,
  }) {
    final activeDates = <String>{
      for (final row in rows)
        if (row.xpEarned > 0 || row.lessonsCount > 0 || row.usedFreeze)
          row.localDate,
    };
    if (activeDates.isEmpty) {
      return StreakState(
        freezesAvailable: freezesAvailable,
        weekendAmuletActive: weekendAmuletActive,
      );
    }

    final sortedDates = activeDates.toList()..sort();
    final lastActiveLocalDate = sortedDates.last;
    final todayKey = StreakEngine.formatLocalDate(nowLocal);
    final activeToday = activeDates.contains(todayKey);

    var cursor = DateTime.utc(nowLocal.year, nowLocal.month, nowLocal.day);
    if (!activeToday) {
      cursor = cursor.subtract(const Duration(days: 1));
    }

    var currentStreak = 0;
    while (activeDates.contains(StreakEngine.formatLocalDate(cursor))) {
      currentStreak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    // Compute longest consecutive streak across recorded dates.
    var longest = currentStreak;
    var run = 0;
    DateTime? prevDate;
    for (final ymd in sortedDates) {
      final parsed = StreakEngine.parseLocalDate(ymd);
      if (parsed == null) {
        continue;
      }
      if (prevDate != null && parsed.difference(prevDate).inDays == 1) {
        run++;
      } else {
        run = 1;
      }
      longest = math.max(longest, run);
      prevDate = parsed;
    }

    return StreakState(
      currentStreak: currentStreak,
      longestStreak: longest,
      lastActiveLocalDate: lastActiveLocalDate,
      freezesAvailable: freezesAvailable,
      weekendAmuletActive: weekendAmuletActive,
    );
  }

  static List<LearnedVocabEntry> _mergeLearnedVocab(
    List<LearnedVocabEntry> existing,
    List<LearnedVocabEntry> additions,
  ) {
    if (additions.isEmpty) {
      return existing;
    }
    final seen = <String>{for (final item in existing) item.word.toLowerCase()};
    final merged = List<LearnedVocabEntry>.of(existing);
    for (final entry in additions) {
      final key = entry.word.toLowerCase();
      if (key.isNotEmpty && seen.add(key)) {
        merged.add(entry);
      }
    }
    return merged;
  }
}
