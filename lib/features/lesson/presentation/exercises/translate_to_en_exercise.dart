import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/lesson/presentation/exercises/exercise_shared.dart';
import 'package:flutter/material.dart';

/// Translates a native-language RTL prompt into English via Word Bank or
/// Keyboard Typing toggle.
class TranslateToEnExercise extends StatelessWidget {
  const TranslateToEnExercise({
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
    final tokens = item.readStringList('word_bank_tokens');
    final accepted = item.readStringList('accepted_answers');
    final allowTyping = item.readBool('allow_typing', fallback: true);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ExercisePromptHeader(
          item: item,
          nativeLanguageCode: nativeLanguageCode,
        ),
        const SizedBox(height: AppSpacing.md),
        ExerciseCard(
          backgroundColor: palette.surface,
          child: BidiText(
            sourceText,
            languageCode: sourceLang,
            style: AppTypography.forLanguage(
              sourceLang,
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: palette.textStrong,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        WordBankBuilder(
          seedKey: item.id,
          tokens: tokens,
          acceptedAnswers: accepted,
          answerLanguageCode: 'en',
          allowTyping: allowTyping,
          enabled: enabled,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
