import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/lesson/presentation/exercises/exercise_shared.dart';
import 'package:flutter/material.dart';

/// Audio comprehension dictation exercise with normal & 0.65x slow tortoise TTS
/// buttons and both Word Bank & Keyboard Typing modes.
class ListeningExercise extends StatelessWidget {
  const ListeningExercise({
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
    final audioText = item.readString('audio_text');
    final tokens = item.readStringList('word_bank_tokens');
    final acceptedRaw = item.readStringList('accepted_answers');
    final accepted = acceptedRaw.isNotEmpty ? acceptedRaw : <String>[audioText];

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
          child: Column(
            children: <Widget>[
              Center(
                child: TtsAudioControls(
                  text: audioText,
                  ttsService: ttsService,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Tap Listen or 0.65x to replay the English phrase',
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: palette.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        WordBankBuilder(
          seedKey: item.id,
          tokens: tokens,
          acceptedAnswers: accepted,
          answerLanguageCode: 'en',
          allowTyping: true,
          enabled: enabled,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
