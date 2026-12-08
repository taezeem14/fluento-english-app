import 'dart:async';

import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/router/app_router.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/gamification/domain/achievements_catalog.dart';
import 'package:fluento/features/gamification/domain/xp_calculator.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/lesson/presentation/exercises/exercise_dispatcher.dart';
import 'package:fluento/features/lesson/presentation/lesson_controller.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Full interactive lesson player supporting all 12 exercise types, live
/// combo flames, hearts management, expandable grammar "Why?" feedback,
/// local issue reporting, crash-safe session restoration, and celebration summary.
class LessonPlayerScreen extends ConsumerStatefulWidget {
  const LessonPlayerScreen({required this.lessonId, super.key});

  final String lessonId;

  @override
  ConsumerState<LessonPlayerScreen> createState() => _LessonPlayerScreenState();
}

class _LessonPlayerScreenState extends ConsumerState<LessonPlayerScreen>
    with WidgetsBindingObserver {
  Timer? _elapsedTimer;
  bool _showHint = false;
  int _lastObservedIndex = -1;
  String? _prefetchedLessonId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) {
        return;
      }
      ref
          .read(lessonControllerProvider(widget.lessonId).notifier)
          .tickElapsed(1);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      unawaited(
        ref
            .read(lessonControllerProvider(widget.lessonId).notifier)
            .saveSnapshotNow(),
      );
    }
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _confirmExit() async {
    final controller = ref.read(
      lessonControllerProvider(widget.lessonId).notifier,
    );
    await controller.saveSnapshotNow();
    if (!mounted) {
      return;
    }

    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Leave lesson?'),
          content: const Text(
            'Your progress in this lesson is saved so you can resume right where you left off.',
          ),
          actions: <Widget>[
            TextButton(
              key: const Key('lesson_exit_stay_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('KEEP LEARNING'),
            ),
            TextButton(
              key: const Key('lesson_exit_confirm_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('EXIT'),
            ),
          ],
        );
      },
    );

    if (shouldExit == true && mounted) {
      _exitToHome();
    }
  }

  void _exitToHome() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  Future<void> _showReportIssueDialog(LessonController controller) async {
    final submittedNote = await showDialog<String>(
      context: context,
      builder: (_) => const _ReportIssueDialog(),
    );

    if (submittedNote != null && submittedNote.isNotEmpty) {
      await controller.reportCurrentIssue(submittedNote);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final state = ref.watch(lessonControllerProvider(widget.lessonId));
    final controller = ref.read(
      lessonControllerProvider(widget.lessonId).notifier,
    );
    final nativeLang = ref.watch(effectiveNativeLanguageProvider);
    final ttsService = ref.watch(ttsServiceProvider);
    final speechService = ref.watch(speechServiceProvider);

    if (_lastObservedIndex != state.currentIndex) {
      _lastObservedIndex = state.currentIndex;
      _showHint = false;
    }

    if (state.phase == LessonPhase.inProgress &&
        _prefetchedLessonId != widget.lessonId &&
        state.exercises.isNotEmpty &&
        ttsService is HybridNeuralTtsService) {
      _prefetchedLessonId = widget.lessonId;
      final audioLines = <String>[
        for (final ex in state.exercises) ...<String>[
          if (ex.readString('audio_text').isNotEmpty)
            ex.readString('audio_text'),
          if (ex.readString('target_text').isNotEmpty)
            ex.readString('target_text'),
          if (ex.readString('word').isNotEmpty) ex.readString('word'),
          if (ex.readString('example_en').isNotEmpty)
            ex.readString('example_en'),
        ],
      ];
      if (audioLines.isNotEmpty) {
        unawaited(ttsService.prefetch(audioLines));
      }
    }

    if (state.phase == LessonPhase.loading) {
      return Scaffold(
        backgroundColor: palette.background,
        body: const SafeArea(child: Center(child: CircularProgressIndicator())),
      );
    }

    if (state.phase == LessonPhase.error) {
      return Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(title: const Text('Lesson')),
        body: EmptyStateView(
          mood: MascotMood.sad,
          title: 'Could not open lesson',
          subtitle: state.errorMessage ?? 'Please try again.',
          actionLabel: 'BACK TO PATH',
          onAction: _exitToHome,
        ),
      );
    }

    if (state.phase == LessonPhase.completed) {
      return _LessonCompletedView(
        state: state,
        nativeLanguageCode: nativeLang,
        ttsService: ttsService,
        onContinue: _exitToHome,
      );
    }

    final currentExercise = state.currentExercise;
    final canPopDirectly = state.phase == LessonPhase.outOfHearts;

    return PopScope(
      canPop: canPopDirectly,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_confirmExit());
        }
      },
      child: Scaffold(
        backgroundColor: palette.background,
        body: SafeArea(
          child: Stack(
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _LessonTopBar(
                    progress: state.progress,
                    combo: state.currentCombo,
                    hearts: state.hearts,
                    maxHearts: state.maxHearts,
                    isUnlimitedHearts: state.isUnlimitedHearts,
                    regenCountdown: _formatCountdown(state.nextHeartIn),
                    onClose: () => unawaited(_confirmExit()),
                  ),
                  Expanded(
                    child: currentExercise == null
                        ? const SizedBox.shrink()
                        : SingleChildScrollView(
                            key: const Key('lesson_exercise_scroll'),
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              AppSpacing.md,
                              AppSpacing.sm,
                              AppSpacing.md,
                              AppSpacing.lg,
                            ),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 680,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    _BoltMicroReactionRow(
                                      state: state,
                                      hintAvailable:
                                          currentExercise.resolveHint(
                                            nativeLang,
                                          ) !=
                                          null,
                                      showHint: _showHint,
                                      onToggleHint: () {
                                        setState(() => _showHint = !_showHint);
                                      },
                                    ),
                                    if (!state.canReportIssue) ...<Widget>[
                                      const SizedBox(height: AppSpacing.xs),
                                      ExerciseCard(
                                        key: const Key('issue_reported_banner'),
                                        backgroundColor: palette.successTint,
                                        borderColor: palette.success,
                                        padding:
                                            const EdgeInsetsDirectional.all(
                                              AppSpacing.xs,
                                            ),
                                        child: Text(
                                          'Issue saved locally. Thank you for helping improve Fluento!',
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelMedium
                                              ?.copyWith(
                                                color: palette.successDark,
                                              ),
                                        ),
                                      ),
                                    ],
                                    if (_showHint &&
                                        currentExercise.resolveHint(
                                              nativeLang,
                                            ) !=
                                            null) ...<Widget>[
                                      const SizedBox(height: AppSpacing.xs),
                                      ExerciseCard(
                                        key: const Key('lesson_hint_card'),
                                        backgroundColor: palette.warningTint,
                                        borderColor: palette.warningDark,
                                        padding:
                                            const EdgeInsetsDirectional.all(
                                              AppSpacing.sm,
                                            ),
                                        child: BidiText(
                                          currentExercise.resolveHint(
                                            nativeLang,
                                          )!,
                                          languageCode: nativeLang,
                                          style: AppTypography.forLanguage(
                                            nativeLang,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: palette.textStrong,
                                          ),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: AppSpacing.md),
                                    ExerciseDispatcher(
                                      item: currentExercise,
                                      attemptKey: state.currentIndex,
                                      nativeLanguageCode: nativeLang,
                                      enabled:
                                          state.phase == LessonPhase.inProgress,
                                      ttsService: ttsService,
                                      speechService: speechService,
                                      onChanged: controller.updateDraft,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                  ),
                  if (state.phase == LessonPhase.inProgress)
                    _CheckBottomBar(
                      canCheck: state.draftSubmission != null,
                      onCheck: () => unawaited(controller.checkAnswer()),
                    )
                  else if (state.phase == LessonPhase.showingFeedback &&
                      state.lastSubmission != null &&
                      currentExercise != null)
                    _buildFeedbackBanner(
                      state: state,
                      exercise: currentExercise,
                      nativeLang: nativeLang,
                      controller: controller,
                    ),
                ],
              ),
              if (state.phase == LessonPhase.outOfHearts)
                _OutOfHeartsOverlay(
                  gems: state.gems,
                  nextHeartIn: state.nextHeartIn,
                  onPracticeRefill: () =>
                      unawaited(controller.refillOneHeartByPractice()),
                  onGemsRefill: () =>
                      unawaited(controller.refillHeartsWithGems()),
                  onExit: _exitToHome,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeedbackBanner({
    required LessonPlayerState state,
    required LessonExerciseItem exercise,
    required String nativeLang,
    required LessonController controller,
  }) {
    final submission = state.lastSubmission!;
    final isCorrect = submission.isCorrect;
    final header = submission.skippedWithoutPenalty
        ? 'Skipped safely — no heart lost'
        : isCorrect
        ? (state.currentCombo >= 3
              ? '${state.currentCombo} in a row! Awesome!'
              : 'Awesome!')
        : 'Correct solution:';

    final explanation = exercise.resolveExplanation(nativeLang);
    final whyDetails = _resolveWhyDetails(
      exercise: exercise,
      lesson: state.lesson,
      nativeLang: nativeLang,
    );

    return AnimatedSwitcher(
      duration: AppMotion.duration(context, AppMotion.normal),
      child: FeedbackSheet(
        key: ValueKey<String>('feedback_${state.currentIndex}'),
        isCorrect: isCorrect,
        header: header,
        correctAnswer: isCorrect ? null : exercise.expectedAnswerDisplay(),
        correctAnswerLanguageCode: exercise.expectedAnswerLanguageCode(),
        nativeExplanation: explanation.isEmpty ? null : explanation,
        nativeLanguageCode: nativeLang,
        whyDetails: whyDetails,
        onReportIssue: state.canReportIssue
            ? () => unawaited(_showReportIssueDialog(controller))
            : null,
        onContinue: () => unawaited(controller.continueNext()),
      ),
    );
  }

  static String? _resolveWhyDetails({
    required LessonExerciseItem exercise,
    required Lesson? lesson,
    required String nativeLang,
  }) {
    final ruleKey = nativeLang == 'ur' ? 'grammar_rule_ur' : 'grammar_rule_en';
    final rule = exercise.readString(ruleKey);
    if (rule.isNotEmpty) {
      return rule;
    }
    final fallbackRule = exercise.readString('grammar_rule_en');
    if (fallbackRule.isNotEmpty) {
      return fallbackRule;
    }
    if (lesson != null) {
      final note = L10nMap.resolve(lesson.grammarNoteJson, nativeLang);
      if (note.isNotEmpty) {
        return note;
      }
    }
    return exercise.resolveHint(nativeLang);
  }

  static String? _formatCountdown(Duration? duration) {
    if (duration == null || duration <= Duration.zero) {
      return null;
    }
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    if (hours > 0) {
      return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
    }
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }
}

class _LessonTopBar extends StatelessWidget {
  const _LessonTopBar({
    required this.progress,
    required this.combo,
    required this.hearts,
    required this.maxHearts,
    required this.isUnlimitedHearts,
    required this.regenCountdown,
    required this.onClose,
  });

  final double progress;
  final int combo;
  final int hearts;
  final int maxHearts;
  final bool isUnlimitedHearts;
  final String? regenCountdown;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.xs,
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.xs,
      ),
      child: Row(
        children: <Widget>[
          Semantics(
            button: true,
            label: 'Close lesson',
            child: IconButton(
              key: const Key('lesson_close_button'),
              tooltip: 'Close lesson',
              onPressed: onClose,
              icon: Icon(Icons.close_rounded, color: palette.muted, size: 28),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: FluentoProgressBar(
              value: progress,
              fillColor: palette.success,
              semanticsLabel: 'Lesson progress',
            ),
          ),
          if (combo >= 2) ...<Widget>[
            const SizedBox(width: AppSpacing.xs),
            Semantics(
              label: '$combo answer combo streak',
              child: DecoratedBox(
                key: const Key('lesson_combo_pill'),
                decoration: BoxDecoration(
                  color: palette.warningTint,
                  borderRadius: AppRadii.pillAll,
                  border: Border.all(color: palette.warningDark, width: 1.5),
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: AppSpacing.xxs,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.local_fire_department_rounded,
                        size: 16,
                        color: palette.warningDark,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        '${combo}x',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: palette.warningDark,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(width: AppSpacing.xs),
          HeartCounter(
            hearts: hearts,
            maxHearts: maxHearts,
            isUnlimited: isUnlimitedHearts,
            regenCountdown: regenCountdown,
          ),
        ],
      ),
    );
  }
}

class _BoltMicroReactionRow extends StatelessWidget {
  const _BoltMicroReactionRow({
    required this.state,
    required this.hintAvailable,
    required this.showHint,
    required this.onToggleHint,
  });

  final LessonPlayerState state;
  final bool hintAvailable;
  final bool showHint;
  final VoidCallback onToggleHint;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    final MascotMood mood;
    final String caption;
    if (state.phase == LessonPhase.showingFeedback &&
        state.lastSubmission != null) {
      if (state.lastSubmission!.isCorrect) {
        mood = MascotMood.happy;
        caption = state.currentCombo >= 3
            ? 'Bolt is cheering! ${state.currentCombo}x combo!'
            : 'Nice work! Keep the momentum going.';
      } else {
        mood = MascotMood.sad;
        caption = 'No worries — we will practice this one again!';
      }
    } else if (state.currentCombo >= 3) {
      mood = MascotMood.happy;
      caption = 'On fire! ${state.currentCombo} straight right answers.';
    } else {
      mood = MascotMood.thinking;
      caption = 'Take your time and check carefully.';
    }

    return Row(
      children: <Widget>[
        MascotView(mood: mood, size: 48),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            caption,
            style: textTheme.bodySmall?.copyWith(
              color: palette.muted,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (hintAvailable && state.phase == LessonPhase.inProgress)
          Semantics(
            button: true,
            label: showHint ? 'Hide hint' : 'Show hint',
            child: InkWell(
              key: const Key('lesson_hint_toggle'),
              onTap: onToggleHint,
              borderRadius: AppRadii.pillAll,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSpacing.minTapTarget,
                  minWidth: AppSpacing.minTapTarget,
                ),
                child: Center(
                  widthFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: showHint ? palette.warningTint : palette.surface,
                      borderRadius: AppRadii.pillAll,
                      border: Border.all(
                        color: showHint ? palette.warningDark : palette.border,
                        width: 1.5,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xxs + 2,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.lightbulb_outline_rounded,
                            size: 16,
                            color: palette.warningDark,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Hint',
                            style: textTheme.labelMedium?.copyWith(
                              color: palette.textStrong,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CheckBottomBar extends StatelessWidget {
  const _CheckBottomBar({required this.canCheck, required this.onCheck});

  final bool canCheck;
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.background,
        border: Border(top: BorderSide(color: palette.border, width: 1.5)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsetsDirectional.all(AppSpacing.md),
          child: ChunkyButton(
            key: const Key('lesson_check_button'),
            label: 'CHECK',
            variant: ChunkyButtonVariant.success,
            onPressed: canCheck ? onCheck : null,
          ),
        ),
      ),
    );
  }
}

class _OutOfHeartsOverlay extends StatelessWidget {
  const _OutOfHeartsOverlay({
    required this.gems,
    required this.nextHeartIn,
    required this.onPracticeRefill,
    required this.onGemsRefill,
    required this.onExit,
  });

  final int gems;
  final Duration? nextHeartIn;
  final VoidCallback onPracticeRefill;
  final VoidCallback onGemsRefill;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final canAfford = gems >= LessonController.heartRefillGemCost;
    final waitText = _formatWait(nextHeartIn);

    return ColoredBox(
      key: const Key('out_of_hearts_overlay'),
      color: palette.background.withValues(alpha: 0.96),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Center(
                  child: MascotView(mood: MascotMood.sad, size: 112),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'You ran out of hearts!',
                  textAlign: TextAlign.center,
                  style: textTheme.headlineMedium?.copyWith(
                    color: palette.errorDark,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Refill your hearts to keep going without losing your lesson progress.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(color: palette.muted),
                ),
                const SizedBox(height: AppSpacing.lg),
                ChunkyButton(
                  key: const Key('out_of_hearts_practice_button'),
                  label: 'PRACTICE TO REFILL (+1 HEART)',
                  icon: Icons.favorite_rounded,
                  onPressed: onPracticeRefill,
                ),
                const SizedBox(height: AppSpacing.sm),
                ChunkyButton(
                  key: const Key('out_of_hearts_gems_button'),
                  label:
                      'REFILL FULL (${LessonController.heartRefillGemCost} GEMS)',
                  variant: ChunkyButtonVariant.success,
                  icon: Icons.diamond_rounded,
                  onPressed: canAfford ? onGemsRefill : null,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Your balance: $gems gems',
                  textAlign: TextAlign.center,
                  style: textTheme.labelMedium?.copyWith(
                    color: palette.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                ExerciseCard(
                  backgroundColor: palette.surface,
                  padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(Icons.schedule_rounded, color: palette.muted),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        'Next free heart in $waitText',
                        style: textTheme.bodyMedium?.copyWith(
                          color: palette.textStrong,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                ChunkyButton(
                  key: const Key('out_of_hearts_exit_button'),
                  label: 'SAVE & EXIT LESSON',
                  variant: ChunkyButtonVariant.ghost,
                  onPressed: onExit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _formatWait(Duration? duration) {
    if (duration == null || duration <= Duration.zero) {
      return '4h 00m';
    }
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    if (hours > 0) {
      return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
    }
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }
}

class _LessonCompletedView extends StatelessWidget {
  const _LessonCompletedView({
    required this.state,
    required this.nativeLanguageCode,
    required this.ttsService,
    required this.onContinue,
  });

  final LessonPlayerState state;
  final String nativeLanguageCode;
  final TtsService ttsService;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final breakdown =
        state.xpBreakdown ??
        const XpBreakdown(
          baseXp: 10,
          exerciseXp: 0,
          comboBonus: 0,
          perfectBonus: 0,
          dailyFirstBonus: 0,
          speedBonus: 0,
        );

    return Scaffold(
      key: const Key('lesson_completed_view'),
      backgroundColor: palette.background,
      body: SafeArea(
        child: Stack(
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  child: ListView(
                    padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
                    children: <Widget>[
                      const Center(
                        child: MascotView(
                          mood: MascotMood.celebrating,
                          size: 124,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Lesson Complete!',
                        textAlign: TextAlign.center,
                        style: textTheme.displaySmall?.copyWith(
                          color: palette.successDark,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (nativeLanguageCode != 'en') ...<Widget>[
                        const SizedBox(height: AppSpacing.xxs),
                        BidiText(
                          _praiseFor(nativeLanguageCode),
                          languageCode: nativeLanguageCode,
                          textAlign: TextAlign.center,
                          style: AppTypography.forLanguage(
                            nativeLanguageCode,
                            fontSize: 18,
                            color: palette.primaryDark,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: <Widget>[
                          XpChip(xp: breakdown.totalXp, showPlus: true),
                          _StatPill(
                            icon: Icons.track_changes_rounded,
                            label: '${state.accuracyPercent}% Accuracy',
                            color: palette.successDark,
                          ),
                          _StatPill(
                            icon: Icons.timer_outlined,
                            label: _formatElapsed(state.elapsedSeconds),
                            color: palette.primaryDark,
                          ),
                          StreakFlame(days: state.streakDaysAfter),
                          GemCounter(gems: state.gems),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      _XpBreakdownCard(breakdown: breakdown),
                      if (state
                          .newlyUnlockedAchievements
                          .isNotEmpty) ...<Widget>[
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'Achievements Unlocked',
                          style: textTheme.titleLarge,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        for (final AchievementDef badge
                            in state.newlyUnlockedAchievements) ...<Widget>[
                          ExerciseCard(
                            backgroundColor: palette.warningTint,
                            borderColor: palette.warningDark,
                            padding: const EdgeInsetsDirectional.all(
                              AppSpacing.sm,
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.emoji_events_rounded,
                                  color: palette.warningDark,
                                  size: 28,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        badge.title,
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      Text(
                                        badge.description,
                                        style: textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '+${badge.gemReward} 💎',
                                  style: textTheme.labelLarge?.copyWith(
                                    color: palette.primaryDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                        ],
                      ],
                      if (state.learnedVocab.isNotEmpty) ...<Widget>[
                        const SizedBox(height: AppSpacing.lg),
                        Text('Words Learned', style: textTheme.titleLarge),
                        const SizedBox(height: AppSpacing.xs),
                        for (final entry in state.learnedVocab) ...<Widget>[
                          _LearnedVocabTile(
                            key: Key('learned_vocab_${entry.word}'),
                            entry: entry,
                            nativeLanguageCode: nativeLanguageCode,
                            onTapHear: () =>
                                unawaited(ttsService.speak(entry.word)),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                        ],
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.all(AppSpacing.md),
                  child: ChunkyButton(
                    key: const Key('lesson_complete_continue_button'),
                    label: 'CONTINUE',
                    variant: ChunkyButtonVariant.success,
                    onPressed: onContinue,
                  ),
                ),
              ],
            ),
            const Positioned.fill(child: FluentoConfetti(isPlaying: true)),
          ],
        ),
      ),
    );
  }

  static String _praiseFor(String langCode) {
    switch (SupportedLanguage.normalizeCode(langCode)) {
      case 'hi':
        return 'शाबाश! आपने पाठ पूरा कर लिया।';
      case 'ar':
        return 'أحسنت! لقد أكملت الدرس بنجاح.';
      case 'ps':
        return 'شاباس! تاسو درس بشپړ کړ.';
      case 'bn':
        return 'দারুণ! আপনি পাঠটি সম্পন্ন করেছেন।';
      case 'ur':
      default:
        return 'شاباش! آپ نے سبق مکمل کر لیا۔';
    }
  }

  static String _formatElapsed(int totalSeconds) {
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes}m ${seconds.toString().padLeft(2, '0')}s';
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadii.pillAll,
        border: Border.all(color: palette.border, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xxs + 2,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 18, color: color),
            const SizedBox(width: AppSpacing.xxs),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: palette.textStrong,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _XpBreakdownCard extends StatelessWidget {
  const _XpBreakdownCard({required this.breakdown});

  final XpBreakdown breakdown;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final rows = <(String, int)>[
      ('Base lesson XP', breakdown.baseXp),
      ('Exercise accuracy XP', breakdown.exerciseXp),
      if (breakdown.comboBonus > 0) ('Combo bonus', breakdown.comboBonus),
      if (breakdown.perfectBonus > 0)
        ('Perfect lesson bonus', breakdown.perfectBonus),
      if (breakdown.dailyFirstBonus > 0)
        ('First lesson today', breakdown.dailyFirstBonus),
      if (breakdown.speedBonus > 0) ('Speed bonus', breakdown.speedBonus),
    ];

    return ExerciseCard(
      backgroundColor: palette.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('XP Breakdown', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          for (final row in rows)
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(vertical: 2),
              child: Row(
                children: <Widget>[
                  Expanded(child: Text(row.$1)),
                  Text(
                    '+${row.$2} XP',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: palette.warningDark,
                    ),
                  ),
                ],
              ),
            ),
          Divider(color: palette.border),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Total Earned',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              Text(
                '+${breakdown.totalXp} XP',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: palette.primaryDark,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LearnedVocabTile extends StatelessWidget {
  const _LearnedVocabTile({
    required this.entry,
    required this.nativeLanguageCode,
    required this.onTapHear,
    super.key,
  });

  final LearnedVocabEntry entry;
  final String nativeLanguageCode;
  final VoidCallback onTapHear;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    return Semantics(
      button: true,
      label: 'Hear pronunciation of ${entry.word}',
      child: InkWell(
        onTap: onTapHear,
        borderRadius: AppRadii.lgAll,
        child: ExerciseCard(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: <Widget>[
              if (entry.emoji.isNotEmpty) ...<Widget>[
                Text(entry.emoji, style: const TextStyle(fontSize: 24)),
                const SizedBox(width: AppSpacing.sm),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      entry.word,
                      style: AppTypography.forLanguage(
                        'en',
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: palette.textStrong,
                      ),
                    ),
                    if (entry.translation.isNotEmpty)
                      BidiText(
                        entry.translation,
                        languageCode: nativeLanguageCode,
                        style: AppTypography.forLanguage(
                          nativeLanguageCode,
                          fontSize: 15,
                          color: palette.muted,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Listen to ${entry.word}',
                onPressed: onTapHear,
                icon: Icon(Icons.volume_up_rounded, color: palette.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportIssueDialog extends StatefulWidget {
  const _ReportIssueDialog();

  @override
  State<_ReportIssueDialog> createState() => _ReportIssueDialogState();
}

class _ReportIssueDialogState extends State<_ReportIssueDialog> {
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController();
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Report an issue'),
      content: TextField(
        key: const Key('report_issue_note_field'),
        controller: _noteController,
        maxLines: 3,
        decoration: const InputDecoration(
          hintText: 'Describe the typo, audio, or grading issue...',
          border: OutlineInputBorder(),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('CANCEL'),
        ),
        TextButton(
          key: const Key('report_issue_submit_button'),
          onPressed: () =>
              Navigator.of(context).pop(_noteController.text.trim()),
          child: const Text('SUBMIT'),
        ),
      ],
    );
  }
}
