import 'dart:async';

import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/lesson/presentation/exercises/exercise_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Multiple-choice exercise supporting both text-list mode and 2-column
/// image/emoji card grid mode.
class MultipleChoiceExercise extends StatefulWidget {
  const MultipleChoiceExercise({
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
  State<MultipleChoiceExercise> createState() => _MultipleChoiceExerciseState();
}

class _MultipleChoiceExerciseState extends State<MultipleChoiceExercise> {
  final Stopwatch _stopwatch = Stopwatch();
  late final List<Map<String, Object?>> _options;
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _options = deterministicShuffle(
      widget.item.readMapList('options'),
      widget.item.id,
    );
    _stopwatch.start();
  }

  @override
  void dispose() {
    _stopwatch.stop();
    super.dispose();
  }

  void _selectOption(Map<String, Object?> option) {
    if (!widget.enabled) {
      return;
    }
    final optionId = (option['id'] ?? '').toString();
    final optionText = (option['text'] ?? '').toString();
    final correctId = widget.item.readString('correct_option_id');
    final isCorrect = optionId.isNotEmpty && optionId == correctId;

    setState(() {
      _selectedId = optionId;
    });

    widget.onChanged(
      ExerciseSubmission(
        answerSummary: optionText,
        isCorrect: isCorrect,
        mistakenTokens: isCorrect ? const <String>[] : <String>[optionText],
        responseMs: _stopwatch.elapsedMilliseconds,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final mode = widget.item.readString('mode', fallback: 'text');
    final question = widget.item.resolvePayloadText(
      'question',
      widget.nativeLanguageCode,
      mapKey: 'question_translations',
    );
    final questionEmoji = widget.item.readString('question_emoji');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ExercisePromptHeader(
          item: widget.item,
          nativeLanguageCode: widget.nativeLanguageCode,
        ),
        if (question.isNotEmpty || questionEmoji.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          ExerciseCard(
            backgroundColor: palette.surface,
            child: Row(
              children: <Widget>[
                if (questionEmoji.isNotEmpty) ...<Widget>[
                  Text(questionEmoji, style: const TextStyle(fontSize: 32)),
                  const SizedBox(width: AppSpacing.sm),
                ],
                if (question.isNotEmpty)
                  Expanded(
                    child: BidiText(
                      question,
                      style: AppTypography.forLanguage(
                        widget.nativeLanguageCode,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: palette.textStrong,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        if (mode == 'image')
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _options.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: AppSpacing.sm,
              mainAxisSpacing: AppSpacing.sm,
              childAspectRatio: 1.08,
            ),
            itemBuilder: (context, index) {
              final opt = _options[index];
              final optId = (opt['id'] ?? '$index').toString();
              final text = (opt['text'] ?? '').toString();
              final emoji = (opt['emoji'] ?? '').toString();
              final hex = (opt['openmoji_hex'] ?? '').toString();
              final isSelected = _selectedId == optId;

              return _ImageOptionTile(
                key: Key('mc_option_$optId'),
                text: text,
                emoji: emoji,
                openMojiHex: hex,
                isSelected: isSelected,
                enabled: widget.enabled,
                onTap: () => _selectOption(opt),
              );
            },
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (var i = 0; i < _options.length; i++) ...<Widget>[
                AnswerOption(
                  key: Key('mc_option_${_options[i]['id'] ?? i}'),
                  keyBadge: '${i + 1}',
                  text: (_options[i]['text'] ?? '').toString(),
                  state: _selectedId == (_options[i]['id'] ?? '').toString()
                      ? AnswerOptionState.selected
                      : AnswerOptionState.idle,
                  enabled: widget.enabled,
                  onTap: () => _selectOption(_options[i]),
                ),
                if (i < _options.length - 1)
                  const SizedBox(height: AppSpacing.sm),
              ],
            ],
          ),
      ],
    );
  }
}

class _ImageOptionTile extends StatelessWidget {
  const _ImageOptionTile({
    required this.text,
    required this.emoji,
    required this.openMojiHex,
    required this.isSelected,
    required this.enabled,
    required this.onTap,
    super.key,
  });

  final String text;
  final String emoji;
  final String openMojiHex;
  final bool isSelected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final borderColor = isSelected ? palette.primary : palette.border;
    final background = isSelected
        ? palette.primary.withValues(alpha: 0.12)
        : palette.surfaceElevated;

    return Semantics(
      button: true,
      enabled: enabled,
      selected: isSelected,
      label: text,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled
            ? () {
                unawaited(HapticFeedback.selectionClick());
                onTap();
              }
            : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTapTarget,
            minWidth: AppSpacing.minTapTarget,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: background,
              borderRadius: AppRadii.lgAll,
              border: Border.all(color: borderColor, width: 2),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: isSelected ? palette.primaryDark : palette.border,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (emoji.isNotEmpty)
                    Text(emoji, style: const TextStyle(fontSize: 40))
                  else
                    Icon(
                      Icons.image_outlined,
                      size: 38,
                      color: palette.primary,
                    ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    text,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.forLanguage(
                      'en',
                      fontWeight: FontWeight.w800,
                      color: isSelected
                          ? palette.primaryDark
                          : palette.textStrong,
                    ),
                  ),
                  if (openMojiHex.isNotEmpty) const SizedBox(height: 2),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
