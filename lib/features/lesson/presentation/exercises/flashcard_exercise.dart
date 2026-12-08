import 'dart:math' as math;

import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/lesson/presentation/exercises/exercise_shared.dart';
import 'package:flutter/material.dart';

/// Animated 3D-flip vocabulary flashcard with front English/phonetic/TTS,
/// back Urdu meaning & example sentence, and 4 SM-2 self-grade buttons
/// (`Again=1`, `Hard=3`, `Good=4`, `Easy=5`).
class FlashcardExercise extends StatefulWidget {
  const FlashcardExercise({
    required this.item,
    required this.nativeLanguageCode,
    required this.enabled,
    required this.onChanged,
    this.ttsService,
    super.key,
  });

  final LessonExerciseItem item;
  final String nativeLanguageCode;
  final bool enabled;
  final ValueChanged<ExerciseSubmission?> onChanged;
  final TtsService? ttsService;

  @override
  State<FlashcardExercise> createState() => _FlashcardExerciseState();
}

class _FlashcardExerciseState extends State<FlashcardExercise> {
  final Stopwatch _stopwatch = Stopwatch();
  bool _isFlipped = false;
  int? _selectedQuality;

  @override
  void initState() {
    super.initState();
    _stopwatch.start();
  }

  @override
  void dispose() {
    _stopwatch.stop();
    super.dispose();
  }

  void _flipCard() {
    if (!widget.enabled) {
      return;
    }
    setState(() {
      _isFlipped = !_isFlipped;
    });
  }

  void _selectGrade(String label, int quality) {
    if (!widget.enabled) {
      return;
    }
    setState(() {
      _selectedQuality = quality;
    });
    widget.onChanged(
      ExerciseSubmission(
        answerSummary: '$label (${widget.item.readString('word')})',
        isCorrect: true,
        srsSelfGrade: quality,
        responseMs: _stopwatch.elapsedMilliseconds,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final word = widget.item.readString('word');
    final pos = widget.item.readString('pos');
    final phonetic = widget.item.readString('phonetic');
    final emoji = widget.item.readString('emoji');
    final translationUr = widget.item.resolvePayloadText(
      'translation_ur',
      widget.nativeLanguageCode,
      mapKey: 'translations',
      suffixBaseKey: 'translation',
    );
    final exampleEn = widget.item.readString('example_en');
    final exampleUr = widget.item.resolvePayloadText(
      'example_ur',
      widget.nativeLanguageCode,
      mapKey: 'example_translations',
      suffixBaseKey: 'example',
    );

    final duration = AppMotion.duration(context, AppMotion.slow);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ExercisePromptHeader(
          item: widget.item,
          nativeLanguageCode: widget.nativeLanguageCode,
        ),
        const SizedBox(height: AppSpacing.md),
        Semantics(
          button: true,
          label: _isFlipped
              ? 'Flashcard back showing meaning $translationUr. Tap to flip.'
              : 'Flashcard front showing word $word. Tap to flip.',
          child: GestureDetector(
            key: const Key('flashcard_flip_surface'),
            behavior: HitTestBehavior.opaque,
            onTap: _flipCard,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: _isFlipped ? math.pi : 0),
              duration: duration,
              curve: AppMotion.smooth,
              builder: (context, angle, _) {
                final showBack = angle > math.pi / 2;
                final transform = Matrix4.identity()
                  ..setEntry(3, 2, 0.001)
                  ..rotateY(angle);
                return Transform(
                  alignment: Alignment.center,
                  transform: transform,
                  child: showBack
                      ? Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()..rotateY(math.pi),
                          child: _buildBackCard(
                            context: context,
                            palette: palette,
                            textTheme: textTheme,
                            word: word,
                            translationUr: translationUr,
                            exampleEn: exampleEn,
                            exampleUr: exampleUr,
                          ),
                        )
                      : _buildFrontCard(
                          context: context,
                          palette: palette,
                          textTheme: textTheme,
                          word: word,
                          pos: pos,
                          phonetic: phonetic,
                          emoji: emoji,
                        ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (!_isFlipped)
          Center(
            child: Text(
              'Tap the card to reveal translation & rate recall',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(color: palette.muted),
            ),
          )
        else ...<Widget>[
          Text(
            'How well did you know this word?',
            textAlign: TextAlign.center,
            style: textTheme.titleSmall?.copyWith(color: palette.textStrong),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              Expanded(
                child: _SelfGradeButton(
                  key: const Key('flashcard_grade_1'),
                  label: 'Again',
                  color: palette.error,
                  tint: palette.errorTint,
                  isSelected: _selectedQuality == 1,
                  enabled: widget.enabled,
                  onTap: () => _selectGrade('Again', 1),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _SelfGradeButton(
                  key: const Key('flashcard_grade_3'),
                  label: 'Hard',
                  color: palette.warningDark,
                  tint: palette.warningTint,
                  isSelected: _selectedQuality == 3,
                  enabled: widget.enabled,
                  onTap: () => _selectGrade('Hard', 3),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _SelfGradeButton(
                  key: const Key('flashcard_grade_4'),
                  label: 'Good',
                  color: palette.primary,
                  tint: palette.primary.withValues(alpha: 0.14),
                  isSelected: _selectedQuality == 4,
                  enabled: widget.enabled,
                  onTap: () => _selectGrade('Good', 4),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _SelfGradeButton(
                  key: const Key('flashcard_grade_5'),
                  label: 'Easy',
                  color: palette.success,
                  tint: palette.successTint,
                  isSelected: _selectedQuality == 5,
                  enabled: widget.enabled,
                  onTap: () => _selectGrade('Easy', 5),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildFrontCard({
    required BuildContext context,
    required FluentoPalette palette,
    required TextTheme textTheme,
    required String word,
    required String pos,
    required String phonetic,
    required String emoji,
  }) {
    return ExerciseCard(
      padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
      borderColor: palette.primary.withValues(alpha: 0.45),
      child: Column(
        children: <Widget>[
          if (emoji.isNotEmpty) ...<Widget>[
            Text(emoji, style: const TextStyle(fontSize: 48)),
            const SizedBox(height: AppSpacing.sm),
          ],
          Text(
            word,
            textAlign: TextAlign.center,
            style: AppTypography.forLanguage(
              'en',
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: palette.textStrong,
            ),
          ),
          if (phonetic.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              phonetic,
              style: textTheme.titleMedium?.copyWith(
                color: palette.primaryDark,
              ),
            ),
          ],
          if (pos.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: AppRadii.pillAll,
                border: Border.all(color: palette.border),
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 2,
                ),
                child: Text(
                  pos,
                  style: textTheme.labelSmall?.copyWith(color: palette.muted),
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          TtsAudioControls(
            text: word,
            ttsService: widget.ttsService,
            showSlowButton: false,
            compact: true,
          ),
        ],
      ),
    );
  }

  Widget _buildBackCard({
    required BuildContext context,
    required FluentoPalette palette,
    required TextTheme textTheme,
    required String word,
    required String translationUr,
    required String exampleEn,
    required String exampleUr,
  }) {
    return ExerciseCard(
      padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
      backgroundColor: palette.surface,
      borderColor: palette.success.withValues(alpha: 0.6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            word,
            textAlign: TextAlign.center,
            style: textTheme.titleLarge?.copyWith(color: palette.muted),
          ),
          const SizedBox(height: AppSpacing.xs),
          BidiText(
            translationUr,
            languageCode: widget.nativeLanguageCode,
            textAlign: TextAlign.center,
            style: AppTypography.forLanguage(
              widget.nativeLanguageCode,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: palette.textStrong,
            ),
          ),
          if (exampleEn.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Divider(color: palette.border),
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                TtsAudioControls(
                  text: exampleEn,
                  ttsService: widget.ttsService,
                  showSlowButton: false,
                  compact: true,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        exampleEn,
                        style: AppTypography.forLanguage(
                          'en',
                          fontSize: 15,
                          color: palette.textStrong,
                        ),
                      ),
                      if (exampleUr.isNotEmpty) ...<Widget>[
                        const SizedBox(height: AppSpacing.xxs),
                        BidiText(
                          exampleUr,
                          languageCode: widget.nativeLanguageCode,
                          style: AppTypography.forLanguage(
                            widget.nativeLanguageCode,
                            fontSize: 14,
                            color: palette.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SelfGradeButton extends StatelessWidget {
  const _SelfGradeButton({
    required this.label,
    required this.color,
    required this.tint,
    required this.isSelected,
    required this.enabled,
    required this.onTap,
    super.key,
  });

  final String label;
  final Color color;
  final Color tint;
  final bool isSelected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: isSelected,
      label: 'Rate recall as $label',
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: AppRadii.mdAll,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSpacing.minTapTarget),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: isSelected ? tint : palette.surfaceElevated,
              borderRadius: AppRadii.mdAll,
              border: Border.all(
                color: isSelected ? color : palette.border,
                width: 2,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: isSelected ? color : palette.border,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Center(
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: isSelected ? color : palette.textStrong,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
