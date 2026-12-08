import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/lesson/presentation/exercises/exercise_shared.dart';
import 'package:flutter/material.dart';

/// Sentence completion exercise displaying a `___` blank slot with tap-to-choose
/// options and optional keyboard input toggle.
class FillBlankExercise extends StatefulWidget {
  const FillBlankExercise({
    required this.item,
    required this.nativeLanguageCode,
    required this.enabled,
    required this.onChanged,
    super.key,
  });

  final LessonExerciseItem item;
  final String nativeLanguageCode;
  final bool enabled;
  final ValueChanged<ExerciseSubmission?> onChanged;

  @override
  State<FillBlankExercise> createState() => _FillBlankExerciseState();
}

class _FillBlankExerciseState extends State<FillBlankExercise> {
  final Stopwatch _stopwatch = Stopwatch();
  late final List<String> _options;
  late final TextEditingController _typingController;
  String? _selectedOption;
  bool _isTypingMode = false;

  @override
  void initState() {
    super.initState();
    _options = deterministicShuffle(
      widget.item.readStringList('options'),
      widget.item.id,
    );
    _typingController = TextEditingController();
    _stopwatch.start();
  }

  @override
  void dispose() {
    _typingController.dispose();
    _stopwatch.stop();
    super.dispose();
  }

  void _emitAnswer(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      widget.onChanged(null);
      return;
    }
    final blankAnswer = widget.item.readString('blank_answer');
    final acceptedRaw = widget.item.readStringList('accepted_answers');
    final accepted = <String>[
      ...acceptedRaw,
      if (blankAnswer.isNotEmpty) blankAnswer,
    ];
    final isCorrect = matchesAcceptedAnswer(trimmed, accepted);
    widget.onChanged(
      ExerciseSubmission(
        answerSummary: trimmed,
        isCorrect: isCorrect,
        mistakenTokens: isCorrect ? const <String>[] : <String>[trimmed],
        responseMs: _stopwatch.elapsedMilliseconds,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final template = widget.item.readString('sentence_template');
    final translationUr = widget.item.resolvePayloadText(
      'translation_ur',
      widget.nativeLanguageCode,
      mapKey: 'translations',
      suffixBaseKey: 'translation',
    );
    final allowTyping = widget.item.readBool('allow_typing', fallback: true);
    final activeWord = _isTypingMode
        ? _typingController.text.trim()
        : (_selectedOption ?? '');

    final parts = template.split('___');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ExercisePromptHeader(
          item: widget.item,
          nativeLanguageCode: widget.nativeLanguageCode,
        ),
        const SizedBox(height: AppSpacing.md),
        ExerciseCard(
          backgroundColor: palette.surface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Directionality(
                textDirection: TextDirection.ltr,
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.xxs,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    for (var i = 0; i < parts.length; i++) ...<Widget>[
                      if (parts[i].trim().isNotEmpty)
                        Text(
                          parts[i].trim(),
                          style: AppTypography.forLanguage(
                            'en',
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: palette.textStrong,
                          ),
                        ),
                      if (i < parts.length - 1)
                        DecoratedBox(
                          key: const Key('fill_blank_slot'),
                          decoration: BoxDecoration(
                            color: activeWord.isNotEmpty
                                ? palette.primary.withValues(alpha: 0.14)
                                : palette.surfaceElevated,
                            borderRadius: AppRadii.smAll,
                            border: Border.all(
                              color: activeWord.isNotEmpty
                                  ? palette.primary
                                  : palette.border,
                              width: 2,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: AppSpacing.xxs,
                            ),
                            child: Text(
                              activeWord.isNotEmpty ? activeWord : '_____',
                              style: AppTypography.forLanguage(
                                'en',
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: activeWord.isNotEmpty
                                    ? palette.primaryDark
                                    : palette.muted,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              if (translationUr.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                BidiText(
                  translationUr,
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
        if (allowTyping && _options.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.xs),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              key: const Key('fill_blank_mode_toggle'),
              onPressed: widget.enabled
                  ? () {
                      setState(() => _isTypingMode = !_isTypingMode);
                      _emitAnswer(
                        _isTypingMode
                            ? _typingController.text
                            : (_selectedOption ?? ''),
                      );
                    }
                  : null,
              style: TextButton.styleFrom(
                minimumSize: const Size(
                  AppSpacing.minTapTarget,
                  AppSpacing.minTapTarget,
                ),
              ),
              icon: Icon(
                _isTypingMode
                    ? Icons.touch_app_rounded
                    : Icons.keyboard_alt_outlined,
                size: 18,
              ),
              label: Text(
                _isTypingMode ? 'Choose option' : 'Type word',
                style: textTheme.labelLarge?.copyWith(color: palette.primary),
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        if (_isTypingMode)
          Semantics(
            textField: true,
            label: 'Type missing English word',
            child: TextField(
              key: const Key('fill_blank_typing_input'),
              controller: _typingController,
              enabled: widget.enabled,
              decoration: InputDecoration(
                hintText: 'Type the missing word...',
                filled: true,
                fillColor: palette.surfaceElevated,
                border: OutlineInputBorder(
                  borderRadius: AppRadii.mdAll,
                  borderSide: BorderSide(color: palette.border, width: 2),
                ),
              ),
              onChanged: _emitAnswer,
            ),
          )
        else
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              for (final opt in _options)
                WordTile(
                  key: Key('fill_blank_option_$opt'),
                  word: opt,
                  state: _selectedOption == opt
                      ? WordTileState.selected
                      : WordTileState.normal,
                  onTap: widget.enabled
                      ? () {
                          setState(() => _selectedOption = opt);
                          _emitAnswer(opt);
                        }
                      : null,
                ),
            ],
          ),
      ],
    );
  }
}
