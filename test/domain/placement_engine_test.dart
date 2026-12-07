import 'package:fluento/features/onboarding/domain/placement_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const engine = PlacementEngine();

  group('PlacementEngine question bank', () {
    test(
      'contains 24 valid graded questions with 6 per CEFR difficulty band',
      () {
        expect(PlacementEngine.questionBank, hasLength(24));

        final ids = PlacementEngine.questionBank.map((q) => q.id).toSet();
        expect(ids, hasLength(24));

        for (var band = 1; band <= 4; band++) {
          final inBand = PlacementEngine.questionBank
              .where((q) => q.difficulty == band)
              .toList();
          expect(inBand, hasLength(6));
        }

        for (final q in PlacementEngine.questionBank) {
          expect(q.prompt.trim(), isNotEmpty);
          expect(q.promptUr.trim(), isNotEmpty);
          expect(q.explanationUr.trim(), isNotEmpty);
          expect(q.options.length, greaterThanOrEqualTo(4));
          expect(q.correctIndex, inInclusiveRange(0, q.options.length - 1));
        }
      },
    );
  });

  group('PlacementEngine adaptive selection', () {
    test(
      'steps difficulty up on correct answers and down on wrong answers',
      () {
        final q1 = engine.nextQuestion(const []);
        expect(q1, isNotNull);
        expect(q1!.difficulty, equals(2));

        // Correct on d2 -> steps up to d3.
        final h1 = [
          PlacementAnswer(
            questionId: q1.id,
            selectedIndex: q1.correctIndex,
            isCorrect: true,
            difficulty: q1.difficulty,
          ),
        ];
        final q2 = engine.nextQuestion(h1);
        expect(q2, isNotNull);
        expect(q2!.difficulty, equals(3));

        // Wrong on d3 -> steps down to d2.
        final h2 = [
          ...h1,
          PlacementAnswer(
            questionId: q2.id,
            selectedIndex: (q2.correctIndex + 1) % q2.options.length,
            isCorrect: false,
            difficulty: q2.difficulty,
          ),
        ];
        final q3 = engine.nextQuestion(h2);
        expect(q3, isNotNull);
        expect(q3!.difficulty, equals(2));
        expect(q3.id, isNot(equals(q1.id)));
      },
    );

    test('runs exactly 15 unique questions and then returns null', () {
      final history = <PlacementAnswer>[];
      final seenIds = <String>{};

      for (var i = 0; i < PlacementEngine.testLength; i++) {
        final next = engine.nextQuestion(history);
        expect(next, isNotNull);
        expect(seenIds.add(next!.id), isTrue);
        history.add(
          PlacementAnswer(
            questionId: next.id,
            selectedIndex: next.correctIndex,
            isCorrect: true,
            difficulty: next.difficulty,
          ),
        );
      }

      expect(engine.nextQuestion(history), isNull);
    });
  });

  group('PlacementEngine evaluation across CEFR profiles', () {
    PlacementResult simulateLearner({required int maxMasteredDifficulty}) {
      final history = <PlacementAnswer>[];
      while (true) {
        final q = engine.nextQuestion(history);
        if (q == null) {
          break;
        }
        final isCorrect = q.difficulty <= maxMasteredDifficulty;
        history.add(
          PlacementAnswer(
            questionId: q.id,
            selectedIndex: isCorrect
                ? q.correctIndex
                : (q.correctIndex + 1) % 4,
            isCorrect: isCorrect,
            difficulty: q.difficulty,
          ),
        );
      }
      return engine.evaluate(history);
    }

    test(
      'places beginner, elementary, intermediate, and upper-intermediate learners accurately',
      () {
        final a1 = simulateLearner(maxMasteredDifficulty: 1);
        final a2 = simulateLearner(maxMasteredDifficulty: 2);
        final b1 = simulateLearner(maxMasteredDifficulty: 3);
        final b2 = simulateLearner(maxMasteredDifficulty: 4);

        expect(a1.cefr, equals(CefrLevel.a1));
        expect(a1.startingUnitIndex, equals(0));

        expect(a2.cefr, equals(CefrLevel.a2));
        expect(a2.startingUnitIndex, equals(3));

        expect(b1.cefr, equals(CefrLevel.b1));
        expect(b1.startingUnitIndex, equals(6));

        expect(b2.cefr, equals(CefrLevel.b2));
        expect(b2.startingUnitIndex, equals(9));
        expect(b2.score, equals(15));
        expect(b2.accuracy, equals(1));
      },
    );

    test('handles empty answer list safely as A1', () {
      final result = engine.evaluate(const []);
      expect(result.cefr, equals(CefrLevel.a1));
      expect(result.startingUnitIndex, equals(0));
      expect(result.score, equals(0));
      expect(result.totalQuestions, equals(0));
      expect(result.accuracy, equals(0));
    });
  });
}
