import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/lesson/presentation/exercises/exercise_shared.dart';
import 'package:flutter/material.dart';

/// Grammar error-spotting exercise highlighting the `error_token` inside an
/// incorrect sentence and letting the learner pick or edit the correction.
class SentenceCorrectionExercise extends StatefulWidget {
  const SentenceCorrectionExercise({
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
  State<SentenceCorrectionExercise> createState() =>
      _SentenceCorrectionExerciseState();
}

class _SentenceCorrectionExerciseState
    extends State<SentenceCorrectionExercise> {
  final Stopwatch _stopwatch = Stopwatch();
  late final List<String> _options;
  late final TextEditingController _editController;
  String? _selectedOption;
  bool _isEditMode = false;

  @override
  void initState() {
    super.initState();
    _options = deterministicShuffle(
      widget.item.readStringList('options'),
      widget.item.id,
    );
    _editController = TextEditingController(
      text: widget.item.readString('incorrect_sentence'),
    );
    _stopwatch.start();
  }

  @override
  void dispose() {
    _editController.dispose();
    _stopwatch.stop();
    super.dispose();
  }

  void _emitAnswer(String candidate) {
    final trimmed = candidate.trim();
    if (trimmed.isEmpty) {
      widget.onChanged(null);
      return;
    }
    final corrected = widget.item.readString('corrected_sentence');
    final acceptedRaw = widget.item.readStringList('accepted_answers');
    final accepted = <String>[
      ...acceptedRaw,
      if (corrected.isNotEmpty) corrected,
    ];
    final isCorrect = matchesAcceptedAnswer(trimmed, accepted);
    final mistaken = isCorrect || corrected.isEmpty
        ? const <String>[]
        : extractMistakenTokens(trimmed, corrected);

    widget.onChanged(
      ExerciseSubmission(
        answerSummary: trimmed,
        isCorrect: isCorrect,
        mistakenTokens: mistaken,
        responseMs: _stopwatch.elapsedMilliseconds,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final incorrectSentence = widget.item.readString('incorrect_sentence');
    final errorToken = widget.item.readString('error_token');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ExercisePromptHeader(
          item: widget.item,
          nativeLanguageCode: widget.nativeLanguageCode,
        ),
        const SizedBox(height: AppSpacing.md),
        ExerciseCard(
          backgroundColor: palette.errorTint.withValues(alpha: 0.45),
          borderColor: palette.error.withValues(alpha: 0.55),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Spot & fix the mistake:',
                style: textTheme.labelMedium?.copyWith(
                  color: palette.errorDark,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              _buildHighlightedSentence(
                sentence: incorrectSentence,
                errorToken: errorToken,
                palette: palette,
              ),
            ],
          ),
        ),
        if (_options.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.xs),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              key: const Key('sentence_correction_mode_toggle'),
              onPressed: widget.enabled
                  ? () {
                      setState(() => _isEditMode = !_isEditMode);
                      _emitAnswer(
                        _isEditMode
                            ? _editController.text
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
                _isEditMode ? Icons.list_alt_rounded : Icons.edit_rounded,
                size: 18,
              ),
              label: Text(
                _isEditMode ? 'Pick from options' : 'Edit sentence',
                style: textTheme.labelLarge?.copyWith(color: palette.primary),
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        if (_isEditMode || _options.isEmpty)
          Semantics(
            textField: true,
            label: 'Edit corrected English sentence',
            child: TextField(
              key: const Key('sentence_correction_edit_input'),
              controller: _editController,
              enabled: widget.enabled,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: 'Write the corrected sentence...',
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
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (var i = 0; i < _options.length; i++) ...<Widget>[
                AnswerOption(
                  key: Key('correction_option_$i'),
                  keyBadge: '${i + 1}',
                  text: _options[i],
                  state: _selectedOption == _options[i]
                      ? AnswerOptionState.selected
                      : AnswerOptionState.idle,
                  enabled: widget.enabled,
                  onTap: () {
                    setState(() => _selectedOption = _options[i]);
                    _emitAnswer(_options[i]);
                  },
                ),
                if (i < _options.length - 1)
                  const SizedBox(height: AppSpacing.sm),
              ],
            ],
          ),
      ],
    );
  }

  Widget _buildHighlightedSentence({
    required String sentence,
    required String errorToken,
    required FluentoPalette palette,
  }) {
    final baseStyle = AppTypography.forLanguage(
      'en',
      fontSize: 18,
      fontWeight: FontWeight.w700,
      color: palette.textStrong,
    );

    if (errorToken.isEmpty) {
      return Text(sentence, style: baseStyle);
    }

    final pattern = RegExp(
      r'\b' + RegExp.escape(errorToken) + r'\b',
      caseSensitive: false,
    );
    final match = pattern.firstMatch(sentence);
    final start = match?.start ?? sentence.indexOf(errorToken);
    if (start < 0) {
      return Text(sentence, style: baseStyle);
    }
    final end = match?.end ?? (start + errorToken.length);

    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: <InlineSpan>[
          TextSpan(text: sentence.substring(0, start)),
          TextSpan(
            text: sentence.substring(start, end),
            style: baseStyle.copyWith(
              color: palette.errorDark,
              backgroundColor: palette.errorTint,
              decoration: TextDecoration.underline,
              decorationColor: palette.error,
              decorationStyle: TextDecorationStyle.wavy,
              fontWeight: FontWeight.w900,
            ),
          ),
          TextSpan(text: sentence.substring(end)),
        ],
      ),
    );
  }
}
