import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:fluento/features/lesson/presentation/exercises/exercise_dispatcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrapExercise(Widget child) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.md),
        child: child,
      ),
    ),
  );
}

LessonExerciseItem _makeItem({
  required String id,
  required ExerciseType type,
  required Map<String, Object?> payload,
  Map<String, Object?> prompt = const <String, Object?>{
    'en': 'Test prompt',
    'ur': 'ٹیسٹ سوال',
  },
}) {
  return LessonExerciseItem(
    id: id,
    lessonId: 'u1_s1_l1',
    orderIndex: 0,
    type: type,
    promptMap: prompt,
    payloadMap: payload,
  );
}

void main() {
  group('All 12 Exercise Widgets', () {
    testWidgets('1. MultipleChoiceExercise handles image & text modes', (
      tester,
    ) async {
      ExerciseSubmission? latest;
      final item = _makeItem(
        id: 'mc_img',
        type: ExerciseType.multipleChoice,
        payload: <String, Object?>{
          'mode': 'image',
          'question': 'ہیلو',
          'question_emoji': '🙂',
          'options': <Map<String, Object?>>[
            <String, Object?>{
              'id': 'opt_1',
              'text': 'goodbye',
              'emoji': '👋',
              'openmoji_hex': '1F44B',
            },
            <String, Object?>{
              'id': 'opt_correct',
              'text': 'hi',
              'emoji': '🙂',
              'openmoji_hex': '1F642',
            },
          ],
          'correct_option_id': 'opt_correct',
        },
      );

      await tester.pumpWidget(
        _wrapExercise(
          ExerciseDispatcher(
            item: item,
            nativeLanguageCode: 'ur',
            enabled: true,
            onChanged: (s) => latest = s,
          ),
        ),
      );

      expect(find.text('ہیلو'), findsOneWidget);
      await tester.tap(find.byKey(const Key('mc_option_opt_1')));
      await tester.pump();
      expect(latest?.isCorrect, isFalse);

      await tester.tap(find.byKey(const Key('mc_option_opt_correct')));
      await tester.pump();
      expect(latest?.isCorrect, isTrue);
      expect(latest?.answerSummary, 'hi');
    });

    testWidgets(
      '2. WordBankExercise supports tap-to-place, tap-to-return, and drag reorder',
      (tester) async {
        ExerciseSubmission? latest;
        final item = _makeItem(
          id: 'wb_1',
          type: ExerciseType.wordBank,
          payload: <String, Object?>{
            'source_text': 'شکریہ دوست',
            'source_lang': 'ur',
            'target_lang': 'en',
            'correct_tokens': <String>['Thank', 'you'],
            'distractor_tokens': <String>['cat'],
            'accepted_answers': <String>['Thank you'],
          },
        );

        await tester.pumpWidget(
          _wrapExercise(
            ExerciseDispatcher(
              item: item,
              nativeLanguageCode: 'ur',
              enabled: true,
              onChanged: (s) => latest = s,
            ),
          ),
        );

        // Place 'you' first, then 'Thank' -> wrong order 'you Thank'
        final youInBank = find.descendant(
          of: find.byKey(const Key('word_bank_pool')),
          matching: find.text('you'),
        );
        final thankInBank = find.descendant(
          of: find.byKey(const Key('word_bank_pool')),
          matching: find.text('Thank'),
        );

        await tester.tap(youInBank);
        await tester.pump();
        await tester.tap(thankInBank);
        await tester.pump();

        expect(latest?.answerSummary, 'you Thank');
        expect(latest?.isCorrect, isFalse);

        // Drag-reorder 'Thank' onto 'you' inside answer line
        final thankInAnswer = find.descendant(
          of: find.byKey(const Key('word_bank_answer_line')),
          matching: find.text('Thank'),
        );
        final youInAnswer = find.descendant(
          of: find.byKey(const Key('word_bank_answer_line')),
          matching: find.text('you'),
        );

        final gesture = await tester.startGesture(
          tester.getCenter(thankInAnswer),
        );
        await tester.pump(const Duration(milliseconds: 600));
        await gesture.moveTo(tester.getCenter(youInAnswer));
        await tester.pump();
        await gesture.up();
        await tester.pump();

        expect(latest?.answerSummary, 'Thank you');
        expect(latest?.isCorrect, isTrue);

        // Tap answer tile to return it
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('word_bank_answer_line')),
            matching: find.text('Thank'),
          ),
        );
        await tester.pump();
        expect(latest?.answerSummary, 'you');
        expect(latest?.isCorrect, isFalse);
      },
    );

    testWidgets(
      '3. TranslateToEnExercise renders RTL Urdu source & supports typing toggle',
      (tester) async {
        ExerciseSubmission? latest;
        final item = _makeItem(
          id: 'tr_en_1',
          type: ExerciseType.translateToEn,
          payload: <String, Object?>{
            'source_text': 'شام بخیر، خوش آمدید۔',
            'source_lang': 'ur',
            'accepted_answers': <String>['Good evening, welcome.'],
            'word_bank_tokens': <String>['Good', 'evening', 'welcome', 'cat'],
            'allow_typing': true,
          },
        );

        await tester.pumpWidget(
          _wrapExercise(
            ExerciseDispatcher(
              item: item,
              nativeLanguageCode: 'ur',
              enabled: true,
              onChanged: (s) => latest = s,
            ),
          ),
        );

        final sourceTextWidget = tester.widget<Text>(
          find.text('شام بخیر، خوش آمدید۔'),
        );
        final dir = tester.widget<Directionality>(
          find
              .ancestor(
                of: find.byWidget(sourceTextWidget),
                matching: find.byType(Directionality),
              )
              .first,
        );
        expect(dir.textDirection, TextDirection.rtl);

        // Switch to keyboard typing mode
        await tester.tap(find.byKey(const Key('word_bank_mode_toggle')));
        await tester.pump();

        await tester.enterText(
          find.byKey(const Key('exercise_typing_input')),
          'wrong text',
        );
        await tester.pump();
        expect(latest?.isCorrect, isFalse);

        await tester.enterText(
          find.byKey(const Key('exercise_typing_input')),
          'good evening welcome',
        );
        await tester.pump();
        expect(latest?.isCorrect, isTrue);
      },
    );

    testWidgets(
      '4. TranslateToNativeExercise renders RTL Urdu word bank tiles & grades',
      (tester) async {
        ExerciseSubmission? latest;
        final item = _makeItem(
          id: 'tr_nat_1',
          type: ExerciseType.translateToNative,
          payload: <String, Object?>{
            'source_text': 'Good morning',
            'target_lang': 'ur',
            'accepted_answers': <String>['صبح بخیر'],
            'word_bank_tokens': <String>['صبح', 'بخیر', 'شام'],
            'is_rtl': true,
          },
        );

        await tester.pumpWidget(
          _wrapExercise(
            ExerciseDispatcher(
              item: item,
              nativeLanguageCode: 'ur',
              enabled: true,
              onChanged: (s) => latest = s,
            ),
          ),
        );

        final poolDir = tester.widget<Directionality>(
          find
              .ancestor(
                of: find.byKey(const Key('word_bank_pool')),
                matching: find.byType(Directionality),
              )
              .first,
        );
        expect(poolDir.textDirection, TextDirection.rtl);

        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('word_bank_pool')),
            matching: find.text('صبح'),
          ),
        );
        await tester.pump();
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('word_bank_pool')),
            matching: find.text('بخیر'),
          ),
        );
        await tester.pump();

        expect(latest?.answerSummary, 'صبح بخیر');
        expect(latest?.isCorrect, isTrue);
      },
    );

    testWidgets(
      '5. ListeningExercise calls TtsService normal & slow and grades dictation',
      (tester) async {
        ExerciseSubmission? latest;
        final tts = NoopTtsService();
        final item = _makeItem(
          id: 'listen_1',
          type: ExerciseType.listening,
          payload: <String, Object?>{
            'audio_text': 'Nice to meet you.',
            'normal_rate': 1.0,
            'slow_rate': 0.65,
            'accepted_answers': <String>['Nice to meet you.'],
            'word_bank_tokens': <String>['Nice', 'to', 'meet', 'you', 'bye'],
          },
        );

        await tester.pumpWidget(
          _wrapExercise(
            ExerciseDispatcher(
              item: item,
              nativeLanguageCode: 'ur',
              enabled: true,
              ttsService: tts,
              onChanged: (s) => latest = s,
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('tts_play_normal_button')));
        await tester.tap(find.byKey(const Key('tts_play_slow_button')));
        await tester.pump();

        expect(tts.calls, hasLength(2));
        expect(tts.calls[0].text, 'Nice to meet you.');
        expect(tts.calls[1].rate, closeTo(0.32, 0.01));

        await tester.tap(find.byKey(const Key('word_bank_mode_toggle')));
        await tester.pump();
        await tester.enterText(
          find.byKey(const Key('exercise_typing_input')),
          'Nice to meet you',
        );
        await tester.pump();
        expect(latest?.isCorrect, isTrue);
      },
    );

    testWidgets(
      '6. SpeakingExercise scores speech & skips safely without penalty on mic denial',
      (tester) async {
        ExerciseSubmission? latest;
        final tts = NoopTtsService();
        final speech = FakeSpeechService(
          cannedResults: <String>['Good morning my friend'],
          autoEmitOnStart: true,
        );
        final item = _makeItem(
          id: 'speak_1',
          type: ExerciseType.speaking,
          payload: <String, Object?>{
            'target_text': 'Good morning my friend.',
            'phonetic': '/ɡʊd ˈmɔːrnɪŋ/',
            'translation_ur': 'صبح بخیر میرے دوست۔',
            'min_similarity': 0.72,
            'allow_skip_without_heart_loss': true,
          },
        );

        await tester.pumpWidget(
          _wrapExercise(
            ExerciseDispatcher(
              item: item,
              nativeLanguageCode: 'ur',
              enabled: true,
              ttsService: tts,
              speechService: speech,
              onChanged: (s) => latest = s,
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('speaking_mic_button')));
        await tester.pump();

        expect(find.byKey(const Key('speaking_score_card')), findsOneWidget);
        expect(latest?.isCorrect, isTrue);
        expect(latest?.skippedWithoutPenalty, isFalse);

        // Now test mic permission denied + graceful skip
        final deniedSpeech = FakeSpeechService(permissionDenied: true);
        latest = null;
        await tester.pumpWidget(
          _wrapExercise(
            ExerciseDispatcher(
              item: item,
              attemptKey: 2,
              nativeLanguageCode: 'ur',
              enabled: true,
              ttsService: tts,
              speechService: deniedSpeech,
              onChanged: (s) => latest = s,
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('speaking_mic_button')));
        await tester.pump();
        expect(
          find.byKey(const Key('speaking_mic_unavailable_banner')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('speaking_skip_button')));
        await tester.pump();
        expect(latest?.isCorrect, isTrue);
        expect(latest?.skippedWithoutPenalty, isTrue);
      },
    );

    testWidgets(
      '7. MatchPairsExercise handles mismatch flash and emits submission when all matched',
      (tester) async {
        ExerciseSubmission? latest;
        final item = _makeItem(
          id: 'mp_1',
          type: ExerciseType.matchPairs,
          payload: <String, Object?>{
            'pairs': <Map<String, Object?>>[
              <String, Object?>{
                'id': 'p_1',
                'left': 'please',
                'right': 'براہ کرم',
                'emoji': '🙏',
              },
              <String, Object?>{
                'id': 'p_2',
                'left': 'thanks',
                'right': 'شکریہ',
                'emoji': '🙌',
              },
            ],
          },
        );

        await tester.pumpWidget(
          _wrapExercise(
            ExerciseDispatcher(
              item: item,
              nativeLanguageCode: 'ur',
              enabled: true,
              onChanged: (s) => latest = s,
            ),
          ),
        );

        // Mismatch: p_1 left + p_2 right
        await tester.tap(find.byKey(const Key('match_left_p_1')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('match_right_p_2')));
        await tester.pump();
        expect(latest, isNull);

        await tester.pump(const Duration(milliseconds: 600));

        // Match p_1 and p_2
        await tester.tap(find.byKey(const Key('match_left_p_1')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('match_right_p_1')));
        await tester.pump();
        expect(latest, isNull);

        await tester.tap(find.byKey(const Key('match_left_p_2')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('match_right_p_2')));
        await tester.pump();
        expect(latest?.isCorrect, isTrue);
        expect(latest?.answerSummary, '2/2 pairs matched');
      },
    );

    testWidgets(
      '8. FillBlankExercise renders blank slot, options, and typing toggle',
      (tester) async {
        ExerciseSubmission? latest;
        final item = _makeItem(
          id: 'fb_1',
          type: ExerciseType.fillBlank,
          payload: <String, Object?>{
            'sentence_template': 'Good ___ my friend.',
            'blank_answer': 'afternoon',
            'options': <String>['afternoon', 'year'],
            'accepted_answers': <String>['afternoon'],
            'translation_ur': 'سہ پہر بخیر میرے دوست۔',
            'allow_typing': true,
          },
        );

        await tester.pumpWidget(
          _wrapExercise(
            ExerciseDispatcher(
              item: item,
              nativeLanguageCode: 'ur',
              enabled: true,
              onChanged: (s) => latest = s,
            ),
          ),
        );

        expect(find.byKey(const Key('fill_blank_slot')), findsOneWidget);
        await tester.tap(find.byKey(const Key('fill_blank_option_year')));
        await tester.pump();
        expect(latest?.isCorrect, isFalse);

        await tester.tap(find.byKey(const Key('fill_blank_option_afternoon')));
        await tester.pump();
        expect(latest?.isCorrect, isTrue);

        // Toggle typing mode
        await tester.tap(find.byKey(const Key('fill_blank_mode_toggle')));
        await tester.pump();
        await tester.enterText(
          find.byKey(const Key('fill_blank_typing_input')),
          'afternoon',
        );
        await tester.pump();
        expect(latest?.isCorrect, isTrue);
      },
    );

    testWidgets(
      '9. TapHearExercise plays TTS normal & slow and grades comprehension options',
      (tester) async {
        ExerciseSubmission? latest;
        final tts = NoopTtsService();
        final item = _makeItem(
          id: 'th_1',
          type: ExerciseType.tapHear,
          payload: <String, Object?>{
            'audio_text': 'goodbye',
            'slow_rate': 0.65,
            'options': <Map<String, Object?>>[
              <String, Object?>{'id': 'opt_correct', 'text': 'goodbye'},
              <String, Object?>{'id': 'opt_1', 'text': 'city'},
            ],
            'correct_option_id': 'opt_correct',
          },
        );

        await tester.pumpWidget(
          _wrapExercise(
            ExerciseDispatcher(
              item: item,
              nativeLanguageCode: 'ur',
              enabled: true,
              ttsService: tts,
              onChanged: (s) => latest = s,
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('tts_play_normal_button')));
        await tester.tap(find.byKey(const Key('tts_play_slow_button')));
        await tester.pump();
        expect(tts.spokenTexts, <String>['goodbye', 'goodbye']);

        await tester.tap(find.byKey(const Key('tap_hear_option_opt_1')));
        await tester.pump();
        expect(latest?.isCorrect, isFalse);

        await tester.tap(find.byKey(const Key('tap_hear_option_opt_correct')));
        await tester.pump();
        expect(latest?.isCorrect, isTrue);
      },
    );

    testWidgets(
      '10. FlashcardExercise flips 3D card and emits SM-2 grades 1/3/4/5',
      (tester) async {
        ExerciseSubmission? latest;
        final tts = NoopTtsService();
        final item = _makeItem(
          id: 'fc_1',
          type: ExerciseType.flashcard,
          payload: <String, Object?>{
            'vocab_id': 'v_0001',
            'word': 'hello',
            'pos': 'interjection',
            'phonetic': '/həˈloʊ/',
            'translation_ur': 'سلام',
            'emoji': '👋',
            'example_en': 'Hello, nice to meet you.',
            'example_ur': 'سلام، آپ سے مل کر خوشی ہوئی۔',
          },
        );

        await tester.pumpWidget(
          _wrapExercise(
            ExerciseDispatcher(
              item: item,
              nativeLanguageCode: 'ur',
              enabled: true,
              ttsService: tts,
              onChanged: (s) => latest = s,
            ),
          ),
        );

        expect(find.text('hello'), findsOneWidget);
        expect(find.byKey(const Key('flashcard_grade_4')), findsNothing);

        // Flip card
        await tester.tap(find.byKey(const Key('flashcard_flip_surface')));
        await tester.pumpAndSettle();

        expect(find.text('سلام'), findsOneWidget);
        expect(find.byKey(const Key('flashcard_grade_1')), findsOneWidget);
        expect(find.byKey(const Key('flashcard_grade_3')), findsOneWidget);
        expect(find.byKey(const Key('flashcard_grade_4')), findsOneWidget);
        expect(find.byKey(const Key('flashcard_grade_5')), findsOneWidget);

        await tester.tap(find.byKey(const Key('flashcard_grade_1')));
        await tester.pump();
        expect(latest?.srsSelfGrade, 1);

        await tester.tap(find.byKey(const Key('flashcard_grade_3')));
        await tester.pump();
        expect(latest?.srsSelfGrade, 3);

        await tester.tap(find.byKey(const Key('flashcard_grade_5')));
        await tester.pump();
        expect(latest?.srsSelfGrade, 5);
        expect(latest?.isCorrect, isTrue);
      },
    );

    testWidgets(
      '11. DialogueExercise displays conversation turns & natural reply options',
      (tester) async {
        ExerciseSubmission? latest;
        final tts = NoopTtsService();
        final item = _makeItem(
          id: 'dlg_1',
          type: ExerciseType.dialogue,
          payload: <String, Object?>{
            'context_en': 'Asking where someone is from',
            'context_ur': 'کسی سے پوچھنا کہ وہ کہاں سے ہیں',
            'turns': <Map<String, Object?>>[
              <String, Object?>{
                'speaker': 'Sara',
                'text_en': 'Where are you from?',
                'text_ur': 'آپ کہاں سے ہیں؟',
              },
            ],
            'options': <Map<String, Object?>>[
              <String, Object?>{
                'id': 'a',
                'text_en': 'I am from Lahore.',
                'text_ur': 'میں لاہور سے ہوں۔',
              },
              <String, Object?>{
                'id': 'b',
                'text_en': 'Close the door.',
                'text_ur': 'دروازہ بند کریں۔',
              },
            ],
            'correct_option_id': 'a',
          },
        );

        await tester.pumpWidget(
          _wrapExercise(
            ExerciseDispatcher(
              item: item,
              nativeLanguageCode: 'ur',
              enabled: true,
              ttsService: tts,
              onChanged: (s) => latest = s,
            ),
          ),
        );

        expect(find.text('Where are you from?'), findsOneWidget);
        await tester.tap(find.byKey(const Key('dialogue_option_b')));
        await tester.pump();
        expect(latest?.isCorrect, isFalse);

        await tester.tap(find.byKey(const Key('dialogue_option_a')));
        await tester.pump();
        expect(latest?.isCorrect, isTrue);
      },
    );

    testWidgets(
      '12. SentenceCorrectionExercise highlights error token & supports option or edit mode',
      (tester) async {
        ExerciseSubmission? latest;
        final item = _makeItem(
          id: 'sc_1',
          type: ExerciseType.sentenceCorrection,
          payload: <String, Object?>{
            'incorrect_sentence': 'I is a student.',
            'error_token': 'is',
            'corrected_sentence': 'I am a student.',
            'accepted_answers': <String>['I am a student.'],
            'options': <String>['I am a student.', 'I is a student.'],
            'grammar_rule_en': 'Use am with I.',
            'grammar_rule_ur': 'I کے ساتھ am آتا ہے۔',
          },
        );

        await tester.pumpWidget(
          _wrapExercise(
            ExerciseDispatcher(
              item: item,
              nativeLanguageCode: 'ur',
              enabled: true,
              onChanged: (s) => latest = s,
            ),
          ),
        );

        await tester.tap(find.text('I is a student.').last);
        await tester.pump();
        expect(latest?.isCorrect, isFalse);

        await tester.tap(find.text('I am a student.').first);
        await tester.pump();
        expect(latest?.isCorrect, isTrue);

        // Toggle edit mode
        await tester.tap(
          find.byKey(const Key('sentence_correction_mode_toggle')),
        );
        await tester.pump();
        await tester.enterText(
          find.byKey(const Key('sentence_correction_edit_input')),
          'I am a student.',
        );
        await tester.pump();
        expect(latest?.isCorrect, isTrue);
      },
    );
  });
}
