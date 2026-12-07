import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/lesson/presentation/exercises/dialogue_exercise.dart';
import 'package:fluento/features/lesson/presentation/exercises/fill_blank_exercise.dart';
import 'package:fluento/features/lesson/presentation/exercises/flashcard_exercise.dart';
import 'package:fluento/features/lesson/presentation/exercises/listening_exercise.dart';
import 'package:fluento/features/lesson/presentation/exercises/match_pairs_exercise.dart';
import 'package:fluento/features/lesson/presentation/exercises/multiple_choice_exercise.dart';
import 'package:fluento/features/lesson/presentation/exercises/sentence_correction_exercise.dart';
import 'package:fluento/features/lesson/presentation/exercises/speaking_exercise.dart';
import 'package:fluento/features/lesson/presentation/exercises/tap_hear_exercise.dart';
import 'package:fluento/features/lesson/presentation/exercises/translate_to_en_exercise.dart';
import 'package:fluento/features/lesson/presentation/exercises/translate_to_native_exercise.dart';
import 'package:fluento/features/lesson/presentation/exercises/word_bank_exercise.dart';
import 'package:flutter/material.dart';

/// Dispatches a [LessonExerciseItem] to its matching interactive widget keyed
/// by [ValueKey] on [LessonExerciseItem.id] (and optional [attemptKey]) so
/// internal widget state resets cleanly between exercises and re-queued retries.
class ExerciseDispatcher extends StatelessWidget {
  const ExerciseDispatcher({
    required this.item,
    required this.nativeLanguageCode,
    required this.enabled,
    required this.onChanged,
    this.ttsService,
    this.speechService,
    this.attemptKey,
    super.key,
  });

  final LessonExerciseItem item;
  final String nativeLanguageCode;
  final bool enabled;
  final ValueChanged<ExerciseSubmission?> onChanged;
  final TtsService? ttsService;
  final SpeechService? speechService;
  final int? attemptKey;

  @override
  Widget build(BuildContext context) {
    final widgetKey = ValueKey<String>(
      attemptKey == null ? item.id : '${item.id}_$attemptKey',
    );

    return switch (item.type) {
      ExerciseType.multipleChoice => MultipleChoiceExercise(
        key: widgetKey,
        item: item,
        nativeLanguageCode: nativeLanguageCode,
        enabled: enabled,
        onChanged: onChanged,
      ),
      ExerciseType.wordBank => WordBankExercise(
        key: widgetKey,
        item: item,
        nativeLanguageCode: nativeLanguageCode,
        enabled: enabled,
        onChanged: onChanged,
      ),
      ExerciseType.translateToEn => TranslateToEnExercise(
        key: widgetKey,
        item: item,
        nativeLanguageCode: nativeLanguageCode,
        enabled: enabled,
        onChanged: onChanged,
      ),
      ExerciseType.translateToNative => TranslateToNativeExercise(
        key: widgetKey,
        item: item,
        nativeLanguageCode: nativeLanguageCode,
        enabled: enabled,
        onChanged: onChanged,
        ttsService: ttsService,
      ),
      ExerciseType.listening => ListeningExercise(
        key: widgetKey,
        item: item,
        nativeLanguageCode: nativeLanguageCode,
        enabled: enabled,
        onChanged: onChanged,
        ttsService: ttsService,
      ),
      ExerciseType.speaking => SpeakingExercise(
        key: widgetKey,
        item: item,
        nativeLanguageCode: nativeLanguageCode,
        enabled: enabled,
        onChanged: onChanged,
        ttsService: ttsService,
        speechService: speechService,
      ),
      ExerciseType.matchPairs => MatchPairsExercise(
        key: widgetKey,
        item: item,
        nativeLanguageCode: nativeLanguageCode,
        enabled: enabled,
        onChanged: onChanged,
      ),
      ExerciseType.fillBlank => FillBlankExercise(
        key: widgetKey,
        item: item,
        nativeLanguageCode: nativeLanguageCode,
        enabled: enabled,
        onChanged: onChanged,
      ),
      ExerciseType.tapHear => TapHearExercise(
        key: widgetKey,
        item: item,
        nativeLanguageCode: nativeLanguageCode,
        enabled: enabled,
        onChanged: onChanged,
        ttsService: ttsService,
      ),
      ExerciseType.flashcard => FlashcardExercise(
        key: widgetKey,
        item: item,
        nativeLanguageCode: nativeLanguageCode,
        enabled: enabled,
        onChanged: onChanged,
        ttsService: ttsService,
      ),
      ExerciseType.dialogue => DialogueExercise(
        key: widgetKey,
        item: item,
        nativeLanguageCode: nativeLanguageCode,
        enabled: enabled,
        onChanged: onChanged,
        ttsService: ttsService,
      ),
      ExerciseType.sentenceCorrection => SentenceCorrectionExercise(
        key: widgetKey,
        item: item,
        nativeLanguageCode: nativeLanguageCode,
        enabled: enabled,
        onChanged: onChanged,
      ),
    };
  }
}
