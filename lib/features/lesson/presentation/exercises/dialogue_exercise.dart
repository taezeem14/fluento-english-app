import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/lesson/presentation/exercises/exercise_shared.dart';
import 'package:flutter/material.dart';

/// Chat-bubble conversation exercise where the learner selects the most natural
/// English reply with native-language translations.
class DialogueExercise extends StatefulWidget {
  const DialogueExercise({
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
  State<DialogueExercise> createState() => _DialogueExerciseState();
}

class _DialogueExerciseState extends State<DialogueExercise> {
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
    final optId = (option['id'] ?? '').toString();
    final textEn = (option['text_en'] ?? option['text'] ?? '').toString();
    final correctId = widget.item.readString('correct_option_id');
    final isCorrect = optId.isNotEmpty && optId == correctId;

    setState(() => _selectedId = optId);
    widget.onChanged(
      ExerciseSubmission(
        answerSummary: textEn,
        isCorrect: isCorrect,
        mistakenTokens: isCorrect ? const <String>[] : <String>[textEn],
        responseMs: _stopwatch.elapsedMilliseconds,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final contextEn = widget.item.readString('context_en');
    final contextUr = widget.item.resolvePayloadText(
      'context_ur',
      widget.nativeLanguageCode,
      mapKey: 'context_translations',
      suffixBaseKey: 'context',
    );
    final turns = widget.item.readMapList('turns');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ExercisePromptHeader(
          item: widget.item,
          nativeLanguageCode: widget.nativeLanguageCode,
        ),
        if (contextEn.isNotEmpty || contextUr.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          DecoratedBox(
            decoration: BoxDecoration(
              color: palette.primary.withValues(alpha: 0.08),
              borderRadius: AppRadii.mdAll,
              border: Border.all(
                color: palette.primary.withValues(alpha: 0.35),
              ),
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (contextEn.isNotEmpty)
                    Text(
                      contextEn,
                      style: textTheme.labelMedium?.copyWith(
                        color: palette.primaryDark,
                      ),
                    ),
                  if (contextUr.isNotEmpty)
                    BidiText(
                      contextUr,
                      languageCode: widget.nativeLanguageCode,
                      style: AppTypography.forLanguage(
                        widget.nativeLanguageCode,
                        fontSize: 13,
                        color: palette.muted,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        for (var i = 0; i < turns.length; i++) ...<Widget>[
          _ChatTurnBubble(
            speaker: (turns[i]['speaker'] ?? 'Speaker').toString(),
            textEn: (turns[i]['text_en'] ?? '').toString(),
            textNative: LessonExerciseItem.resolveNestedText(
              turns[i],
              'text_ur',
              widget.nativeLanguageCode,
              suffixBase: 'text',
            ),
            nativeLanguageCode: widget.nativeLanguageCode,
            isAlternate: i.isOdd,
            ttsService: widget.ttsService,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        const SizedBox(height: AppSpacing.sm),
        for (var i = 0; i < _options.length; i++) ...<Widget>[
          AnswerOption(
            key: Key('dialogue_option_${_options[i]['id'] ?? i}'),
            keyBadge: '${i + 1}',
            text: (_options[i]['text_en'] ?? _options[i]['text'] ?? '')
                .toString(),
            subtitle:
                LessonExerciseItem.resolveNestedText(
                  _options[i],
                  'text_ur',
                  widget.nativeLanguageCode,
                  suffixBase: 'text',
                ).isEmpty
                ? null
                : LessonExerciseItem.resolveNestedText(
                    _options[i],
                    'text_ur',
                    widget.nativeLanguageCode,
                    suffixBase: 'text',
                  ),
            subtitleLanguageCode: widget.nativeLanguageCode,
            state: _selectedId == (_options[i]['id'] ?? '').toString()
                ? AnswerOptionState.selected
                : AnswerOptionState.idle,
            enabled: widget.enabled,
            onTap: () => _selectOption(_options[i]),
          ),
          if (i < _options.length - 1) const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

class _ChatTurnBubble extends StatelessWidget {
  const _ChatTurnBubble({
    required this.speaker,
    required this.textEn,
    required this.textNative,
    required this.nativeLanguageCode,
    required this.isAlternate,
    this.ttsService,
  });

  final String speaker;
  final String textEn;
  final String textNative;
  final String nativeLanguageCode;
  final bool isAlternate;
  final TtsService? ttsService;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return Align(
      alignment: isAlternate
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: ExerciseCard(
        backgroundColor: isAlternate
            ? palette.primary.withValues(alpha: 0.08)
            : palette.surfaceElevated,
        borderColor: isAlternate
            ? palette.primary.withValues(alpha: 0.35)
            : palette.border,
        padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                CircleAvatar(
                  radius: 13,
                  backgroundColor: palette.primary,
                  child: Text(
                    speaker.isNotEmpty ? speaker[0].toUpperCase() : 'S',
                    style: textTheme.labelSmall?.copyWith(
                      color: palette.onAccent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    speaker,
                    style: textTheme.labelLarge?.copyWith(
                      color: palette.primaryDark,
                    ),
                  ),
                ),
                if (ttsService != null && textEn.isNotEmpty)
                  TtsAudioControls(
                    text: textEn,
                    ttsService: ttsService,
                    showSlowButton: false,
                    compact: true,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              textEn,
              style: AppTypography.forLanguage(
                'en',
                fontWeight: FontWeight.w700,
                color: palette.textStrong,
              ),
            ),
            if (textNative.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.xxs),
              BidiText(
                textNative,
                languageCode: nativeLanguageCode,
                style: AppTypography.forLanguage(
                  nativeLanguageCode,
                  fontSize: 14,
                  color: palette.muted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
