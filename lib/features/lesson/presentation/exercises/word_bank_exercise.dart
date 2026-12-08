import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/lesson/presentation/exercises/exercise_shared.dart';
import 'package:flutter/material.dart';

/// Interactive sentence-building exercise with tap-to-place, tap-to-return, and
/// `LongPressDraggable` / `DragTarget` word reordering.
class WordBankExercise extends StatelessWidget {
  const WordBankExercise({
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
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final sourceText = item.resolvePayloadText(
      'source_text',
      nativeLanguageCode,
      mapKey: 'source_translations',
    );
    final sourceLang = nativeLanguageCode;
    final targetLang = item.readString('target_lang', fallback: 'en');
    final correctTokens = item.readStringList('correct_tokens');
    final distractorTokens = item.readStringList('distractor_tokens');
    final acceptedRaw = item.readStringList('accepted_answers');
    final accepted = acceptedRaw.isNotEmpty
        ? acceptedRaw
        : <String>[correctTokens.join(' ')];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ExercisePromptHeader(
          item: item,
          nativeLanguageCode: nativeLanguageCode,
        ),
        if (sourceText.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          ExerciseCard(
            backgroundColor: palette.surface,
            child: BidiText(
              sourceText,
              languageCode: sourceLang,
              style: AppTypography.forLanguage(
                sourceLang,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: palette.textStrong,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        WordBankBuilder(
          seedKey: item.id,
          tokens: <String>[...correctTokens, ...distractorTokens],
          acceptedAnswers: accepted,
          answerLanguageCode: targetLang,
          enabled: enabled,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
