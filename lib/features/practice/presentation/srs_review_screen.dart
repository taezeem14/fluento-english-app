import 'dart:async';
import 'dart:math' as math;

import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/gamification/presentation/gamification_providers.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/lesson/presentation/exercises/exercise_dispatcher.dart';
import 'package:fluento/features/practice/presentation/practice_providers.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Supported drill modes for [SrsReviewScreen].
abstract final class PracticeDrillModes {
  static const String smart = 'smart';
  static const String mistakes = 'mistakes';
  static const String listening = 'listening';
  static const String speaking = 'speaking';
}

final class _DrillQueueItem {
  const _DrillQueueItem({
    required this.exercise,
    required this.srsItemType,
    required this.srsItemId,
  });

  final LessonExerciseItem exercise;
  final String srsItemType;
  final String srsItemId;
}

/// Interactive Smart Review & Focused Drill Runner supporting `'smart'`,
/// `'mistakes'`, `'listening'`, and `'speaking'` modes with SM-2 scheduling.
class SrsReviewScreen extends ConsumerStatefulWidget {
  const SrsReviewScreen({this.mode = PracticeDrillModes.smart, super.key});

  /// Drill mode: `'smart'`, `'mistakes'`, `'listening'`, or `'speaking'`.
  final String mode;

  @override
  ConsumerState<SrsReviewScreen> createState() => _SrsReviewScreenState();
}

class _SrsReviewScreenState extends ConsumerState<SrsReviewScreen> {
  bool _loading = true;
  String? _error;
  List<_DrillQueueItem> _queue = const <_DrillQueueItem>[];
  int _index = 0;

  ExerciseSubmission? _draft;
  bool _showingFeedback = false;
  bool _lastCorrect = false;
  String? _feedbackHeadline;
  String? _feedbackDetail;

  int _correctCount = 0;
  int _flashcardsReviewed = 0;
  int _listeningPassed = 0;
  int _speakingPassed = 0;
  bool _completed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadQueue());
  }

  Future<void> _loadQueue({bool allowAllVocabFallback = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final profileId =
          ref.read(activeProfileProvider).valueOrNull?.id ??
          ref.read(activeProfileIdProvider) ??
          await ref.read(profileDaoProvider).getActiveProfileId();

      if (profileId == null) {
        if (!mounted) {
          return;
        }
        setState(() {
          _loading = false;
          _error = 'No active learner profile found.';
        });
        return;
      }

      final nativeLang = ref.read(effectiveNativeLanguageProvider);
      final contentDao = ref.read(contentDaoProvider);
      final srsDao = ref.read(srsDaoProvider);
      final progressDao = ref.read(progressDaoProvider);
      final nowUtc = ref.read(gamificationClockProvider)().toUtc();

      final items = <_DrillQueueItem>[];

      switch (widget.mode) {
        case PracticeDrillModes.smart:
          final dueCards = await srsDao.getDueCards(
            profileId,
            nowUtc.add(const Duration(seconds: 10)),
            limit: 20,
          );
          for (final card in dueCards) {
            if (card.itemType == 'vocab') {
              final vocab = await contentDao.getVocabById(card.itemId);
              if (vocab != null) {
                final examples = await resolveExamplesForVocab(
                  contentDao,
                  vocab,
                );
                final exItem = buildFlashcardItemFromVocab(
                  vocab,
                  nativeLanguageCode: nativeLang,
                  example: examples.isNotEmpty ? examples.first : null,
                );
                items.add(
                  _DrillQueueItem(
                    exercise: exItem,
                    srsItemType: 'vocab',
                    srsItemId: vocab.id,
                  ),
                );
              }
            } else {
              final row = await contentDao.getExerciseById(card.itemId);
              if (row != null) {
                final exItem = LessonExerciseItem.fromExercise(row);
                items.add(
                  _DrillQueueItem(
                    exercise: exItem,
                    srsItemType: exItem.srsItemType,
                    srsItemId: exItem.srsItemId(),
                  ),
                );
              }
            }
          }
          if (items.isEmpty && allowAllVocabFallback) {
            final allVocab = await contentDao.getVocabItems();
            for (final vocab in allVocab.take(5)) {
              final examples = await resolveExamplesForVocab(contentDao, vocab);
              final exItem = buildFlashcardItemFromVocab(
                vocab,
                nativeLanguageCode: nativeLang,
                example: examples.isNotEmpty ? examples.first : null,
              );
              items.add(
                _DrillQueueItem(
                  exercise: exItem,
                  srsItemType: 'vocab',
                  srsItemId: vocab.id,
                ),
              );
            }
          }
        case PracticeDrillModes.mistakes:
          final attempts = await progressDao.getMistakenAttempts(
            profileId,
            limit: 30,
          );
          final seen = <String>{};
          for (final attempt in attempts) {
            if (!seen.add(attempt.exerciseId)) {
              continue;
            }
            final row = await contentDao.getExerciseById(attempt.exerciseId);
            if (row != null) {
              final exItem = LessonExerciseItem.fromExercise(row);
              items.add(
                _DrillQueueItem(
                  exercise: exItem,
                  srsItemType: exItem.srsItemType,
                  srsItemId: exItem.srsItemId(),
                ),
              );
              if (items.length >= 10) {
                break;
              }
            }
          }
        case PracticeDrillModes.listening:
          final lessons = await contentDao.getAllLessons();
          for (final lesson in lessons) {
            final exRows = await contentDao.getExercisesForLesson(lesson.id);
            for (final row in exRows) {
              if (row.type == 'listening' || row.type == 'tap_hear') {
                final exItem = LessonExerciseItem.fromExercise(row);
                items.add(
                  _DrillQueueItem(
                    exercise: exItem,
                    srsItemType: exItem.srsItemType,
                    srsItemId: exItem.srsItemId(),
                  ),
                );
                if (items.length >= 5) {
                  break;
                }
              }
            }
            if (items.length >= 5) {
              break;
            }
          }
          if (items.isEmpty) {
            final vocab = await contentDao.getVocabItems();
            for (var i = 0; i < math.min(5, vocab.length); i++) {
              final v = vocab[i];
              items.add(
                _DrillQueueItem(
                  exercise: _buildFallbackListeningFromVocab(v, vocab),
                  srsItemType: 'vocab',
                  srsItemId: v.id,
                ),
              );
            }
          }
        case PracticeDrillModes.speaking:
          final lessons = await contentDao.getAllLessons();
          for (final lesson in lessons) {
            final exRows = await contentDao.getExercisesForLesson(lesson.id);
            for (final row in exRows) {
              if (row.type == 'speaking') {
                final exItem = LessonExerciseItem.fromExercise(row);
                items.add(
                  _DrillQueueItem(
                    exercise: exItem,
                    srsItemType: exItem.srsItemType,
                    srsItemId: exItem.srsItemId(),
                  ),
                );
                if (items.length >= 5) {
                  break;
                }
              }
            }
            if (items.length >= 5) {
              break;
            }
          }
          if (items.isEmpty) {
            final vocab = await contentDao.getVocabItems();
            for (var i = 0; i < math.min(5, vocab.length); i++) {
              final v = vocab[i];
              items.add(
                _DrillQueueItem(
                  exercise: _buildFallbackSpeakingFromVocab(v, nativeLang),
                  srsItemType: 'vocab',
                  srsItemId: v.id,
                ),
              );
            }
          }
      }

      if (!mounted) {
        return;
      }
      setState(() {
        _queue = items;
        _index = 0;
        _draft = null;
        _showingFeedback = false;
        _completed = false;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = 'Failed to load drill: $error';
      });
    }
  }

  LessonExerciseItem _buildFallbackListeningFromVocab(
    VocabItem target,
    List<VocabItem> allVocab,
  ) {
    final distractors = allVocab
        .where((v) => v.id != target.id)
        .take(3)
        .map((v) => <String, Object?>{'id': 'opt_${v.id}', 'text': v.word})
        .toList();
    final options = <Map<String, Object?>>[
      <String, Object?>{'id': 'opt_correct', 'text': target.word},
      ...distractors,
    ];
    return LessonExerciseItem(
      id: 'drill_listen_${target.id}',
      lessonId: 'practice',
      orderIndex: 0,
      type: ExerciseType.tapHear,
      promptMap: const <String, Object?>{
        'en': 'Tap the word you hear',
        'ur': 'جو لفظ آپ سنیں اس پر ٹیپ کریں',
      },
      payloadMap: <String, Object?>{
        'audio_text': target.word,
        'options': options,
        'correct_option_id': 'opt_correct',
        'phonetic': target.phonetic,
      },
    );
  }

  LessonExerciseItem _buildFallbackSpeakingFromVocab(
    VocabItem target,
    String nativeLang,
  ) {
    return LessonExerciseItem(
      id: 'drill_speak_${target.id}',
      lessonId: 'practice',
      orderIndex: 0,
      type: ExerciseType.speaking,
      promptMap: const <String, Object?>{
        'en': 'Speak this word aloud clearly',
        'ur': 'یہ لفظ واضح آواز میں بولیں',
      },
      payloadMap: <String, Object?>{
        'target_text': target.word,
        'phonetic': target.phonetic,
        'translation_ur': L10nMap.resolve(target.translationsJson, nativeLang),
        'min_similarity': 0.72,
        'allow_skip_without_heart_loss': true,
      },
    );
  }

  Future<void> _onExerciseChanged(ExerciseSubmission? submission) async {
    if (_showingFeedback || _busy) {
      return;
    }
    final current = _queue[_index];
    if (current.exercise.type == ExerciseType.flashcard &&
        submission?.srsSelfGrade != null) {
      await _submitFlashcardGrade(submission!);
      return;
    }
    setState(() => _draft = submission);
  }

  Future<void> _submitFlashcardGrade(ExerciseSubmission submission) async {
    if (_busy || _showingFeedback) {
      return;
    }
    _busy = true;
    try {
      final current = _queue[_index];
      final quality = submission.srsSelfGrade ?? 4;
      final updated = await ref
          .read(practiceActionsProvider)
          .reviewSrsCard(current.srsItemType, current.srsItemId, quality);

      final sfx = ref.read(sfxServiceProvider);
      unawaited(sfx.play(quality >= 3 ? SfxType.correct : SfxType.tap));

      if (!mounted) {
        return;
      }
      final intervalDays = updated?.intervalDays ?? 1;
      setState(() {
        _draft = submission;
        _showingFeedback = true;
        _lastCorrect = quality >= 3;
        _flashcardsReviewed++;
        if (quality >= 3) {
          _correctCount++;
        }
        _feedbackHeadline = quality >= 3
            ? 'Memory strengthened!'
            : 'Marked for quick repeat';
        _feedbackDetail =
            'Next review scheduled in $intervalDays '
            '${intervalDays == 1 ? 'day' : 'days'}.';
      });
    } finally {
      _busy = false;
    }
  }

  Future<void> _checkNonFlashcard() async {
    final submission = _draft;
    if (_busy || _showingFeedback || submission == null) {
      return;
    }
    _busy = true;
    try {
      final current = _queue[_index];
      final isCorrect = submission.isCorrect;
      final isSkipped = submission.skippedWithoutPenalty;
      final sfx = ref.read(sfxServiceProvider);
      unawaited(sfx.play(isCorrect ? SfxType.correct : SfxType.wrong));

      if (!isSkipped) {
        final quality = isCorrect ? 4 : 1;
        await ref
            .read(practiceActionsProvider)
            .reviewSrsCard(current.srsItemType, current.srsItemId, quality);
      }

      if (!mounted) {
        return;
      }
      setState(() {
        _showingFeedback = true;
        _lastCorrect = isCorrect;
        if (isCorrect && !isSkipped) {
          _correctCount++;
          if (current.exercise.type == ExerciseType.listening ||
              current.exercise.type == ExerciseType.tapHear) {
            _listeningPassed++;
          } else if (current.exercise.type == ExerciseType.speaking) {
            _speakingPassed++;
          }
        }
        _feedbackHeadline = isSkipped
            ? 'Skipped safely'
            : isCorrect
            ? 'Well done!'
            : 'Correct answer:';
        _feedbackDetail = isCorrect
            ? current.exercise.resolveExplanation(
                ref.read(effectiveNativeLanguageProvider),
              )
            : current.exercise.expectedAnswerDisplay();
      });
    } finally {
      _busy = false;
    }
  }

  Future<void> _continueNext() async {
    if (_busy) {
      return;
    }
    if (_index + 1 >= _queue.length) {
      _busy = true;
      try {
        final xp = math.max(5, _correctCount * 3);
        await ref
            .read(practiceActionsProvider)
            .recordPracticeSessionCompletion(
              xpEarned: xp,
              flashcardsReviewed: _flashcardsReviewed,
              listeningPassed: _listeningPassed,
              speakingPassed: _speakingPassed,
              perfectAnswers: _correctCount,
            );
        unawaited(ref.read(sfxServiceProvider).play(SfxType.celebrate));
        if (!mounted) {
          return;
        }
        setState(() {
          _showingFeedback = false;
          _completed = true;
        });
      } finally {
        _busy = false;
      }
      return;
    }

    setState(() {
      _index++;
      _draft = null;
      _showingFeedback = false;
      _feedbackHeadline = null;
      _feedbackDetail = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final nativeLang = ref.watch(effectiveNativeLanguageProvider);
    final outfit = ref.watch(equippedMascotOutfitProvider);
    final ttsService = ref.read(ttsServiceProvider);
    final speechService = ref.read(speechServiceProvider);

    final title = switch (widget.mode) {
      PracticeDrillModes.mistakes => 'Mistakes Review',
      PracticeDrillModes.listening => 'Listening Drills',
      PracticeDrillModes.speaking => 'Speaking Drills',
      _ => 'Smart Review',
    };

    if (_loading) {
      return Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(title: Text(title)),
        body: const Padding(
          padding: EdgeInsetsDirectional.all(AppSpacing.md),
          child: Column(
            children: <Widget>[
              SkeletonBox(height: 18),
              SizedBox(height: AppSpacing.lg),
              SkeletonBox(height: 220),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(title: Text(title)),
        body: EmptyStateView(
          title: 'Unable to start drill',
          subtitle: _error!,
          actionLabel: 'GO BACK',
          onAction: () => Navigator.of(context).pop(),
        ),
      );
    }

    if (_queue.isEmpty) {
      return Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(title: Text(title)),
        body: EmptyStateView(
          mood: MascotMood.happy,
          outfit: outfit,
          title: widget.mode == PracticeDrillModes.smart
              ? 'All caught up!'
              : 'Nothing to review yet',
          subtitle: widget.mode == PracticeDrillModes.smart
              ? 'No SRS cards are due right now. Want to practice 5 vocabulary cards anyway?'
              : 'Complete a few lessons first so we can build personalized drills.',
          actionLabel: widget.mode == PracticeDrillModes.smart
              ? 'PRACTICE 5 WORDS'
              : 'BACK TO PRACTICE',
          onAction: widget.mode == PracticeDrillModes.smart
              ? () => unawaited(_loadQueue(allowAllVocabFallback: true))
              : () => Navigator.of(context).pop(),
        ),
      );
    }

    if (_completed) {
      final xpEarned = math.max(5, _correctCount * 3);
      return Stack(
        children: <Widget>[
          Scaffold(
            backgroundColor: palette.background,
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Center(
                      child: MascotView(
                        mood: MascotMood.celebrating,
                        outfit: outfit,
                        size: 140,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      '$title Complete!',
                      textAlign: TextAlign.center,
                      style: textTheme.headlineMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Reviewed ${_queue.length} cards • $_correctCount strong recalls',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyLarge?.copyWith(
                        color: palette.muted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Center(child: XpChip(xp: xpEarned, showPlus: true)),
                    const SizedBox(height: AppSpacing.xl),
                    ChunkyButton(
                      key: const Key('srs_done_button'),
                      label: 'DONE',
                      variant: ChunkyButtonVariant.success,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Positioned.fill(child: FluentoConfetti(isPlaying: true)),
        ],
      );
    }

    final current = _queue[_index];
    final progressValue = (_index + (_showingFeedback ? 1 : 0)) / _queue.length;
    final isFlashcard = current.exercise.type == ExerciseType.flashcard;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            // Top Bar
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.xs,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Row(
                children: <Widget>[
                  IconButton(
                    tooltip: 'Close review',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                  Expanded(
                    child: FluentoProgressBar(
                      value: progressValue,
                      height: 14,
                      semanticsLabel: 'Card ${_index + 1} of ${_queue.length}',
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    '${_index + 1}/${_queue.length}',
                    style: textTheme.labelLarge?.copyWith(
                      color: palette.primaryDark,
                    ),
                  ),
                ],
              ),
            ),

            // Exercise Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsetsDirectional.all(AppSpacing.md),
                child: ExerciseDispatcher(
                  item: current.exercise,
                  attemptKey: _index,
                  nativeLanguageCode: nativeLang,
                  enabled: !_showingFeedback,
                  ttsService: ttsService,
                  speechService: speechService,
                  onChanged: (sub) => unawaited(_onExerciseChanged(sub)),
                ),
              ),
            ),

            // Bottom Action / Feedback Area
            if (_showingFeedback)
              DecoratedBox(
                key: const Key('srs_feedback_banner'),
                decoration: BoxDecoration(
                  color: _lastCorrect ? palette.successTint : palette.errorTint,
                  border: Border(
                    top: BorderSide(
                      color: _lastCorrect ? palette.success : palette.error,
                      width: 2,
                    ),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(
                            _lastCorrect
                                ? Icons.check_circle_rounded
                                : Icons.info_rounded,
                            color: _lastCorrect
                                ? palette.successDark
                                : palette.errorDark,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              _feedbackHeadline ?? '',
                              style: textTheme.titleMedium?.copyWith(
                                color: _lastCorrect
                                    ? palette.successDark
                                    : palette.errorDark,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_feedbackDetail != null &&
                          _feedbackDetail!.isNotEmpty) ...<Widget>[
                        const SizedBox(height: AppSpacing.xxs),
                        BidiText(
                          _feedbackDetail!,
                          style: textTheme.bodyMedium?.copyWith(
                            color: palette.textStrong,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.md),
                      ChunkyButton(
                        key: const Key('srs_continue_button'),
                        label: _index + 1 >= _queue.length
                            ? 'FINISH'
                            : 'CONTINUE',
                        variant: _lastCorrect
                            ? ChunkyButtonVariant.success
                            : ChunkyButtonVariant.danger,
                        onPressed: () => unawaited(_continueNext()),
                      ),
                    ],
                  ),
                ),
              )
            else if (!isFlashcard)
              Padding(
                padding: const EdgeInsetsDirectional.all(AppSpacing.md),
                child: ChunkyButton(
                  key: const Key('srs_check_button'),
                  label: 'CHECK',
                  variant: ChunkyButtonVariant.success,
                  onPressed: _draft == null
                      ? null
                      : () => unawaited(_checkNonFlashcard()),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
