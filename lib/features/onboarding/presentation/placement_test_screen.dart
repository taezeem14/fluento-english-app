import 'dart:async';

import 'package:fluento/core/router/app_router.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/onboarding/domain/placement_engine.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Interactive 15-question adaptive CEFR placement test powered by
/// [PlacementEngine].
class PlacementTestScreen extends ConsumerStatefulWidget {
  const PlacementTestScreen({super.key});

  @override
  ConsumerState<PlacementTestScreen> createState() =>
      _PlacementTestScreenState();
}

class _PlacementTestScreenState extends ConsumerState<PlacementTestScreen> {
  static const PlacementEngine _engine = PlacementEngine();

  final List<PlacementAnswer> _answers = <PlacementAnswer>[];
  PlacementQuestion? _currentQuestion;
  int? _selectedIndex;
  bool _hasSubmitted = false;
  bool _lastCorrect = false;
  PlacementResult? _result;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _currentQuestion = _engine.nextQuestion(_answers);
  }

  void _selectOption(int index) {
    if (_hasSubmitted) {
      return;
    }
    setState(() => _selectedIndex = index);
  }

  void _checkAnswer() {
    final question = _currentQuestion;
    final selected = _selectedIndex;
    if (question == null || selected == null || _hasSubmitted) {
      return;
    }

    final isCorrect = selected == question.correctIndex;
    setState(() {
      _hasSubmitted = true;
      _lastCorrect = isCorrect;
      _answers.add(
        PlacementAnswer(
          questionId: question.id,
          selectedIndex: selected,
          isCorrect: isCorrect,
          difficulty: question.difficulty,
        ),
      );
    });
  }

  void _continueToNext() {
    final next = _engine.nextQuestion(_answers);
    if (next == null) {
      setState(() {
        _currentQuestion = null;
        _selectedIndex = null;
        _hasSubmitted = false;
        _result = _engine.evaluate(_answers);
      });
      return;
    }

    setState(() {
      _currentQuestion = next;
      _selectedIndex = null;
      _hasSubmitted = false;
    });
  }

  Future<void> _confirmExit() async {
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Exit Placement Test?'),
          content: const Text(
            'Your current answers will not be saved. You can retake the '
            'placement test anytime from your Profile.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('KEEP GOING'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('EXIT'),
            ),
          ],
        );
      },
    );

    if (shouldExit != true || !mounted) {
      return;
    }

    final activeProfile = ref.read(activeProfileProvider).valueOrNull;
    if (activeProfile != null && activeProfile.onboardingComplete) {
      context.go(AppRoutes.home);
    } else {
      context.go(AppRoutes.onboarding);
    }
  }

  Future<void> _completePlacementAndStart() async {
    final result = _result;
    if (result == null || _isSaving) {
      return;
    }

    setState(() => _isSaving = true);
    try {
      final actions = ref.read(profileActionsProvider);
      var profileId = ref.read(activeProfileIdProvider);
      if (profileId == null) {
        final existing = ref.read(activeProfileProvider).valueOrNull;
        if (existing != null) {
          profileId = existing.id;
        } else {
          final created = await actions.createProfile(
            name: 'Learner',
            levelCefr: result.cefr.code,
            onboardingComplete: true,
          );
          profileId = created.id;
        }
      }

      await actions.updateCefrAndUnlockUnits(
        profileId,
        cefrCode: result.cefr.code,
        startingUnitIndex: result.startingUnitIndex,
      );

      if (!mounted) {
        return;
      }
      context.go(AppRoutes.home);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  String _bandLabel(int difficulty) {
    switch (difficulty) {
      case 1:
        return 'A1';
      case 2:
        return 'A2';
      case 3:
        return 'B1';
      case 4:
      default:
        return 'B2';
    }
  }

  int _displayUnitNumber(CefrLevel cefr) {
    switch (cefr) {
      case CefrLevel.a1:
        return 1;
      case CefrLevel.a2:
        return 3;
      case CefrLevel.b1:
        return 5;
      case CefrLevel.b2:
        return 6;
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    if (result != null) {
      return _buildResultView(context, result);
    }

    final question = _currentQuestion;
    if (question == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final questionNumber = (_answers.length + (_hasSubmitted ? 0 : 1)).clamp(
      1,
      PlacementEngine.testLength,
    );
    final progress = _answers.length / PlacementEngine.testLength;
    final mood = !_hasSubmitted
        ? MascotMood.thinking
        : _lastCorrect
        ? MascotMood.happy
        : MascotMood.sad;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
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
                    key: const Key('placement_close_button'),
                    tooltip: 'Close placement test',
                    onPressed: () => unawaited(_confirmExit()),
                    icon: Icon(Icons.close_rounded, color: palette.muted),
                  ),
                  Expanded(
                    child: FluentoProgressBar(
                      value: progress,
                      semanticsLabel:
                          'Placement progress $questionNumber of '
                          '${PlacementEngine.testLength}',
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.primary.withValues(alpha: 0.14),
                      borderRadius: AppRadii.pillAll,
                    ),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: AppSpacing.xs,
                        vertical: 4,
                      ),
                      child: Text(
                        '$questionNumber/${PlacementEngine.testLength} • '
                        '${_bandLabel(question.difficulty)}',
                        style: textTheme.labelSmall?.copyWith(
                          color: palette.primaryDark,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  AppSpacing.xs,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        MascotView(mood: mood, size: 78),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: ExerciseCard(
                            backgroundColor: palette.surface,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                BidiText(
                                  question.prompt,
                                  languageCode: 'en',
                                  style: textTheme.titleMedium?.copyWith(
                                    color: palette.textStrong,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                BidiText(
                                  question.promptUr,
                                  languageCode: 'ur',
                                  style: AppTypography.forLanguage(
                                    'ur',
                                    fontSize: 15,
                                    color: palette.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    for (
                      var i = 0;
                      i < question.options.length;
                      i++
                    ) ...<Widget>[
                      AnswerOption(
                        key: Key('placement_option_$i'),
                        text: question.options[i],
                        keyBadge: '${i + 1}',
                        state: _resolveOptionState(i, question.correctIndex),
                        enabled: !_hasSubmitted,
                        onTap: () => _selectOption(i),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                  ],
                ),
              ),
            ),
            if (_hasSubmitted)
              FeedbackSheet(
                key: const Key('placement_feedback_sheet'),
                isCorrect: _lastCorrect,
                correctAnswer: _lastCorrect
                    ? null
                    : question.options[question.correctIndex],
                nativeExplanation: question.explanationUr,
                onContinue: _continueToNext,
              )
            else
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  AppSpacing.xs,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: ChunkyButton(
                  key: const Key('placement_check_button'),
                  label: 'CHECK',
                  onPressed: _selectedIndex != null ? _checkAnswer : null,
                ),
              ),
          ],
        ),
      ),
    );
  }

  AnswerOptionState _resolveOptionState(int index, int correctIndex) {
    if (!_hasSubmitted) {
      return _selectedIndex == index
          ? AnswerOptionState.selected
          : AnswerOptionState.idle;
    }
    if (index == correctIndex) {
      return AnswerOptionState.correct;
    }
    if (index == _selectedIndex) {
      return AnswerOptionState.incorrect;
    }
    return AnswerOptionState.idle;
  }

  Widget _buildResultView(BuildContext context, PlacementResult result) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final accuracyPct = (result.accuracy * 100).round();
    final unitNumber = _displayUnitNumber(result.cefr);

    return Scaffold(
      backgroundColor: palette.background,
      body: Stack(
        children: <Widget>[
          SafeArea(
            child: Padding(
              padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        children: <Widget>[
                          const SizedBox(height: AppSpacing.md),
                          const MascotView(
                            mood: MascotMood.celebrating,
                            outfit: MascotOutfit.scholar,
                            size: 140,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            'Placement Complete!',
                            textAlign: TextAlign.center,
                            style: textTheme.headlineLarge,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          BidiText(
                            'آپ کی انگریزی سطح کا تعین ہو گیا ہے!',
                            languageCode: 'ur',
                            textAlign: TextAlign.center,
                            style: AppTypography.forLanguage(
                              'ur',
                              fontSize: 17,
                              color: palette.muted,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          ExerciseCard(
                            borderColor: palette.primary,
                            backgroundColor: palette.primary.withValues(
                              alpha: 0.08,
                            ),
                            padding: const EdgeInsetsDirectional.all(
                              AppSpacing.lg,
                            ),
                            child: Column(
                              children: <Widget>[
                                Text(
                                  'YOUR CEFR LEVEL',
                                  style: textTheme.labelMedium?.copyWith(
                                    color: palette.primaryDark,
                                    letterSpacing: 1,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  result.cefr.code,
                                  key: const Key('placement_result_cefr'),
                                  style: textTheme.displayLarge?.copyWith(
                                    fontSize: 48,
                                    color: palette.primary,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  result.cefr.label,
                                  style: textTheme.titleLarge,
                                ),
                                BidiText(
                                  result.cefr.labelUr,
                                  languageCode: 'ur',
                                  style: AppTypography.forLanguage(
                                    'ur',
                                    fontSize: 17,
                                    color: palette.primaryDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: _ResultStatTile(
                                  label: 'Accuracy',
                                  value: '$accuracyPct%',
                                  accent: palette.success,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: _ResultStatTile(
                                  label: 'Score',
                                  value:
                                      '${result.score}/${result.totalQuestions}',
                                  accent: palette.warningDark,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: _ResultStatTile(
                                  label: 'Starting Unit',
                                  value: 'Unit $unitNumber',
                                  accent: palette.primary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ChunkyButton(
                    key: const Key('placement_start_learning_button'),
                    label: 'START LEARNING',
                    variant: ChunkyButtonVariant.success,
                    isLoading: _isSaving,
                    onPressed: _isSaving ? null : _completePlacementAndStart,
                  ),
                ],
              ),
            ),
          ),
          const Positioned.fill(child: FluentoConfetti(isPlaying: true)),
        ],
      ),
    );
  }
}

class _ResultStatTile extends StatelessWidget {
  const _ResultStatTile({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return ExerciseCard(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        children: <Widget>[
          Text(
            value,
            style: textTheme.titleLarge?.copyWith(
              color: accent,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: textTheme.labelSmall?.copyWith(color: palette.muted),
          ),
        ],
      ),
    );
  }
}
