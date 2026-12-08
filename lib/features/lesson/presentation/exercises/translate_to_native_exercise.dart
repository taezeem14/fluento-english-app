import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/lesson/presentation/exercises/exercise_shared.dart';
import 'package:flutter/material.dart';

/// Translates an English prompt into the learner's native language (e.g. RTL
/// Urdu word-bank tiles with optional keyboard input).
class TranslateToNativeExercise extends StatelessWidget {
  const TranslateToNativeExercise({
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
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final sourceText = item.readString('source_text');
    final targetLang = nativeLanguageCode;
    final tokens = item.resolveLocalizedList(
      'word_bank_tokens',
      nativeLanguageCode,
      mapKey: 'word_bank_tokens_by_lang',
    );
    final accepted = item.resolveLocalizedList(
      'accepted_answers',
      nativeLanguageCode,
      mapKey: 'accepted_answers_by_lang',
    );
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
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (ttsService != null) ...<Widget>[
                TtsAudioControls(
                  text: sourceText,
                  ttsService: ttsService,
                  showSlowButton: false,
                  compact: true,
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              Expanded(
                child: BidiText(
                  sourceText,
                  languageCode: 'en',
                  style: AppTypography.forLanguage(
                    'en',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: palette.textStrong,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        WordBankBuilder(
          seedKey: item.id,
          tokens: tokens,
          acceptedAnswers: accepted,
          answerLanguageCode: targetLang,
          allowTyping: allowTyping,
          enabled: enabled,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
