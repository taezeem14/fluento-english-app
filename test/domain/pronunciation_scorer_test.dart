import 'package:fluento/features/lesson/domain/pronunciation_scorer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PronunciationScorer', () {
    test(
      'gives perfect score ignoring case, punctuation, and smart apostrophes',
      () {
        final result = PronunciationScorer.score(
          expected: 'Hello, how are you doing today?!',
          recognized: 'hello how are you doing today',
        );

        expect(result.score, equals(1));
        expect(result.passed, isTrue);
        expect(result.levenshteinSimilarity, equals(1));
        expect(result.tokenSimilarity, equals(1));
        expect(result.tokens.every((t) => t.matched), isTrue);
      },
    );

    test('treats English contractions as equivalent to expanded forms', () {
      final result = PronunciationScorer.score(
        expected: "I'm sorry, I don't know where it’s located.",
        recognized: 'I am sorry I do not know where it is located',
      );

      expect(result.score, equals(1));
      expect(result.passed, isTrue);
      expect(result.tokens.every((t) => t.matched), isTrue);
    });

    test(
      'aligns skipped middle word via LCS without desynchronizing remaining words',
      () {
        final result = PronunciationScorer.score(
          expected: 'The quick brown fox jumps over the lazy dog',
          recognized: 'The quick fox jumps over the lazy dog',
        );

        expect(result.passed, isTrue);
        expect(result.score, greaterThan(0.8));

        final missed = result.tokens.where((t) => !t.matched).toList();
        expect(missed, hasLength(1));
        expect(missed.first.expected, equals('brown'));
        expect(missed.first.spoken, isNull);
      },
    );

    test(
      'captures substituted word and fails completely mismatched utterances',
      () {
        final result = PronunciationScorer.score(
          expected: 'Good morning my friend',
          recognized: 'Bad evening strange person',
        );

        expect(result.passed, isFalse);
        expect(result.score, lessThan(0.4));
        expect(result.tokens.where((t) => t.matched), isEmpty);
        expect(result.tokens.first.expected, equals('good'));
        expect(result.tokens.first.spoken, equals('bad'));
      },
    );

    test('respects custom passThreshold and handles empty strings safely', () {
      final borderline = PronunciationScorer.score(
        expected: 'Please open the window',
        recognized: 'Please open window',
        passThreshold: 0.9,
      );
      expect(borderline.passed, isFalse);

      final emptyRec = PronunciationScorer.score(
        expected: 'Good night',
        recognized: '',
      );
      expect(emptyRec.score, equals(0));
      expect(emptyRec.passed, isFalse);
      expect(emptyRec.tokens, hasLength(2));

      final emptyExp = PronunciationScorer.score(
        expected: '   ...  ',
        recognized: 'hello',
      );
      expect(emptyExp.score, equals(0));
      expect(emptyExp.passed, isFalse);
      expect(emptyExp.tokens, isEmpty);
    });
  });
}
