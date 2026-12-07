import 'dart:async';

import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/router/app_router.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 5-question unit test-out screen drawn from the target unit's exercises and
/// vocabulary. Scoring >= 80% unlocks/completes prior unit lessons and returns
/// to `/home` with celebration.
class JumpAheadScreen extends ConsumerStatefulWidget {
  const JumpAheadScreen({required this.unitId, super.key});

  /// Target unit ID the learner is attempting to jump ahead into.
  final String unitId;

  @override
  ConsumerState<JumpAheadScreen> createState() => _JumpAheadScreenState();
}

class _JumpAheadScreenState extends ConsumerState<JumpAheadScreen> {
  static const int _questionCount = 5;
  static const double _passingThreshold = 0.8;

  bool _loading = true;
  Unit? _unit;
  List<_JumpQuestion> _questions = const <_JumpQuestion>[];
  int _currentIndex = 0;
  int? _selectedOption;
  bool _hasSubmitted = false;
  bool _lastCorrect = false;
  int _score = 0;
  bool _finished = false;
  bool _unlocked = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadQuestions());
  }

  Future<void> _loadQuestions() async {
    final contentDao = ref.read(contentDaoProvider);
    final nativeLang = ref.read(effectiveNativeLanguageProvider);
    final unit = await contentDao.getUnitById(widget.unitId);
    final lessons = await contentDao.getLessonsForUnit(widget.unitId);
    final vocab = await contentDao.getVocabItems(unitId: widget.unitId);

    final built = <_JumpQuestion>[];

    // 1. Draw MCQ / fill_blank / dialogue exercises from this unit's lessons.
    for (final lesson in lessons) {
      if (built.length >= _questionCount) {
        break;
      }
      final exercises = await contentDao.getExercisesForLesson(lesson.id);
      for (final exercise in exercises) {
        if (built.length >= _questionCount) {
          break;
        }
        final q = _extractQuestionFromExercise(exercise, nativeLang);
        if (q != null) {
          built.add(q);
        }
      }
    }

    // 2. Supplement from unit vocabulary if needed so we always have 5 items.
    if (built.length < _questionCount && vocab.length >= 4) {
      for (var i = 0; i < vocab.length && built.length < _questionCount; i++) {
        final target = vocab[i];
        final nativeWord = L10nMap.resolve(target.translationsJson, nativeLang);
        final distractors = <String>[
          for (var j = 1; j <= 3; j++) vocab[(i + j) % vocab.length].word,
        ];
        final options = <String>[target.word, ...distractors];
        final correctIdx = i % options.length;
        if (correctIdx != 0) {
          final tmp = options[0];
          options[0] = options[correctIdx];
          options[correctIdx] = tmp;
        }

        built.add(
          _JumpQuestion(
            promptEn: 'Choose the English word for "$nativeWord"',
            promptNative: '"$nativeWord" کے لیے درست انگریزی لفظ منتخب کریں',
            options: options,
            correctIndex: correctIdx,
            explanationNative: '"${target.word}" means "$nativeWord".',
          ),
        );
      }
    }

    if (!mounted) {
      return;
    }
    setState(() {
      _unit = unit;
      _questions = built;
      _loading = false;
    });
  }

  _JumpQuestion? _extractQuestionFromExercise(
    Exercise exercise,
    String nativeLang,
  ) {
    final payload = L10nMap.decodeJsonObject(exercise.payloadJson);
    final promptEn = L10nMap.resolve(exercise.promptJson, 'en');
    final promptNative = L10nMap.resolve(exercise.promptJson, nativeLang);
    final explanationNative = L10nMap.resolve(
      exercise.explanationJson,
      nativeLang,
    );

    if (exercise.type == 'multiple_choice') {
      final rawOptions = payload['options'];
      final correctId = payload['correct_option_id'];
      if (rawOptions is List<Object?> && correctId is String) {
        final texts = <String>[];
        var correctIdx = -1;
        for (final item in rawOptions) {
          if (item is Map<Object?, Object?>) {
            final text = item['text'];
            final id = item['id'];
            if (text is String) {
              if (id == correctId) {
                correctIdx = texts.length;
              }
              texts.add(text);
            }
          }
        }
        if (texts.length >= 2 && correctIdx >= 0) {
          return _JumpQuestion(
            promptEn: promptEn,
            promptNative: promptNative,
            options: texts,
            correctIndex: correctIdx,
            explanationNative: explanationNative,
          );
        }
      }
    } else if (exercise.type == 'fill_blank') {
      final template = payload['sentence_template'];
      final blankAnswer = payload['blank_answer'];
      final rawOptions = payload['options'];
      if (template is String &&
          blankAnswer is String &&
          rawOptions is List<Object?>) {
        final texts = <String>[
          for (final o in rawOptions)
            if (o is String) o,
        ];
        final correctIdx = texts.indexWhere(
          (t) => t.toLowerCase() == blankAnswer.toLowerCase(),
        );
        if (texts.length >= 2 && correctIdx >= 0) {
          return _JumpQuestion(
            promptEn: '$promptEn: "$template"',
            promptNative: promptNative,
            options: texts,
            correctIndex: correctIdx,
            explanationNative: explanationNative,
          );
        }
      }
    }
    return null;
  }

  void _checkAnswer() {
    final selected = _selectedOption;
    if (selected == null || _hasSubmitted) {
      return;
    }
    final question = _questions[_currentIndex];
    final isCorrect = selected == question.correctIndex;
    setState(() {
      _hasSubmitted = true;
      _lastCorrect = isCorrect;
      if (isCorrect) {
        _score++;
      }
    });
  }

  Future<void> _nextQuestion() async {
    if (_currentIndex + 1 < _questions.length) {
      setState(() {
        _currentIndex++;
        _selectedOption = null;
        _hasSubmitted = false;
      });
      return;
    }

    final accuracy = _questions.isEmpty ? 0.0 : _score / _questions.length;
    final passed = accuracy >= _passingThreshold;
    if (passed) {
      final profile = ref.read(activeProfileProvider).valueOrNull;
      if (profile != null) {
        await ref
            .read(profileActionsProvider)
            .unlockUnitViaJumpAhead(profile.id, widget.unitId);
      }
    }

    if (!mounted) {
      return;
    }
    setState(() {
      _finished = true;
      _unlocked = passed;
    });
  }

  void _retry() {
    setState(() {
      _currentIndex = 0;
      _selectedOption = null;
      _hasSubmitted = false;
      _lastCorrect = false;
      _score = 0;
      _finished = false;
      _unlocked = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final nativeLang = ref.watch(effectiveNativeLanguageProvider);

    if (_loading) {
      return Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(title: const Text('Jump Ahead')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_questions.isEmpty) {
      return Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(title: const Text('Jump Ahead')),
        body: EmptyStateView(
          title: 'Test-out unavailable',
          subtitle: 'No quiz questions were found for this unit yet.',
          actionLabel: 'BACK TO PATH',
          onAction: () => context.go(AppRoutes.home),
        ),
      );
    }

    if (_finished) {
      return _buildResultView(context, palette, textTheme);
    }

    final question = _questions[_currentIndex];
    final progress = _currentIndex / _questions.length;
    final unitNumber = (_unit?.orderIndex ?? 0) + 1;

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
                    tooltip: 'Close Jump Ahead test',
                    onPressed: () => context.pop(),
                    icon: Icon(Icons.close_rounded, color: palette.muted),
                  ),
                  Expanded(
                    child: FluentoProgressBar(
                      value: progress,
                      semanticsLabel:
                          'Question ${_currentIndex + 1} of '
                          '${_questions.length}',
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    '${_currentIndex + 1}/${_questions.length}',
                    style: textTheme.labelMedium?.copyWith(
                      color: palette.muted,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsetsDirectional.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'Jump Ahead • Unit $unitNumber',
                      style: textTheme.labelLarge?.copyWith(
                        color: palette.primaryDark,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    ExerciseCard(
                      backgroundColor: palette.surface,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          BidiText(
                            question.promptEn,
                            languageCode: 'en',
                            style: textTheme.titleMedium,
                          ),
                          if (question.promptNative.isNotEmpty &&
                              question.promptNative != question.promptEn)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                top: AppSpacing.xs,
                              ),
                              child: BidiText(
                                question.promptNative,
                                languageCode: nativeLang,
                                style: AppTypography.forLanguage(
                                  nativeLang,
                                  fontSize: 15,
                                  color: palette.muted,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    for (
                      var i = 0;
                      i < question.options.length;
                      i++
                    ) ...<Widget>[
                      AnswerOption(
                        key: Key('jump_option_$i'),
                        text: question.options[i],
                        keyBadge: '${i + 1}',
                        state: _resolveOptionState(i, question.correctIndex),
                        enabled: !_hasSubmitted,
                        onTap: () => setState(() => _selectedOption = i),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                  ],
                ),
              ),
            ),
            if (_hasSubmitted)
              FeedbackSheet(
                isCorrect: _lastCorrect,
                correctAnswer: _lastCorrect
                    ? null
                    : question.options[question.correctIndex],
                nativeExplanation: question.explanationNative,
                nativeLanguageCode: nativeLang,
                onContinue: () => unawaited(_nextQuestion()),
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
                  key: const Key('jump_check_button'),
                  label: 'CHECK',
                  onPressed: _selectedOption != null ? _checkAnswer : null,
                ),
              ),
          ],
        ),
      ),
    );
  }

  AnswerOptionState _resolveOptionState(int index, int correctIndex) {
    if (!_hasSubmitted) {
      return _selectedOption == index
          ? AnswerOptionState.selected
          : AnswerOptionState.idle;
    }
    if (index == correctIndex) {
      return AnswerOptionState.correct;
    }
    if (index == _selectedOption) {
      return AnswerOptionState.incorrect;
    }
    return AnswerOptionState.idle;
  }

  Widget _buildResultView(
    BuildContext context,
    FluentoPalette palette,
    TextTheme textTheme,
  ) {
    final accuracyPct = ((_score / _questions.length) * 100).round();
    final unitNumber = (_unit?.orderIndex ?? 0) + 1;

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
                  const Spacer(),
                  Center(
                    child: MascotView(
                      mood: _unlocked
                          ? MascotMood.celebrating
                          : MascotMood.thinking,
                      outfit: _unlocked
                          ? MascotOutfit.royal
                          : MascotOutfit.classic,
                      size: 140,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    _unlocked ? 'Unit $unitNumber Unlocked!' : 'Almost there!',
                    textAlign: TextAlign.center,
                    style: textTheme.headlineLarge,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    _unlocked
                        ? 'You scored $_score/${_questions.length} '
                              '($accuracyPct%) and earned +25 XP!'
                        : 'You scored $_score/${_questions.length} '
                              '($accuracyPct%). Score 80% or higher to jump '
                              'ahead.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyLarge?.copyWith(color: palette.muted),
                  ),
                  const Spacer(),
                  if (!_unlocked) ...<Widget>[
                    ChunkyButton(label: 'TRY AGAIN', onPressed: _retry),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  ChunkyButton(
                    key: const Key('jump_back_to_path_button'),
                    label: 'BACK TO PATH',
                    variant: _unlocked
                        ? ChunkyButtonVariant.success
                        : ChunkyButtonVariant.secondary,
                    onPressed: () => context.go(AppRoutes.home),
                  ),
                ],
              ),
            ),
          ),
          if (_unlocked)
            const Positioned.fill(child: FluentoConfetti(isPlaying: true)),
        ],
      ),
    );
  }
}

class _JumpQuestion {
  const _JumpQuestion({
    required this.promptEn,
    required this.promptNative,
    required this.options,
    required this.correctIndex,
    required this.explanationNative,
  });

  final String promptEn;
  final String promptNative;
  final List<String> options;
  final int correctIndex;
  final String explanationNative;
}
