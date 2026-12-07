import 'package:fluento/features/gamification/domain/crowns_engine.dart';
import 'package:fluento/features/gamification/domain/quests_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('QuestsEngine', () {
    const engine = QuestsEngine();

    test(
      'generates 3 deterministic unique quests with distinct types for a date',
      () {
        final first = engine.generateDailyQuests('2026-05-14');
        final second = engine.generateDailyQuests('2026-05-14');

        expect(first, hasLength(3));
        expect(first, equals(second));
        expect(first.map((q) => q.id).toSet(), hasLength(3));
        expect(first.map((q) => q.type).toSet(), hasLength(3));
      },
    );

    test('pool has at least 10 quests and different dates vary selection', () {
      expect(QuestsEngine.pool.length, greaterThanOrEqualTo(10));

      final seenSignatures = <String>{};
      for (var day = 1; day <= 15; day++) {
        final key = '2026-05-${day.toString().padLeft(2, '0')}';
        final quests = engine.generateDailyQuests(key);
        seenSignatures.add(quests.map((q) => q.id).join(','));
      }
      expect(seenSignatures.length, greaterThan(5));
    });

    test('monthlyChallengeTarget adapts to month length', () {
      expect(engine.monthlyChallengeTarget(2026, 2), equals(20)); // 28 days
      expect(engine.monthlyChallengeTarget(2028, 2), equals(20)); // 29 days
      expect(engine.monthlyChallengeTarget(2026, 4), equals(25)); // 30 days
      expect(engine.monthlyChallengeTarget(2026, 5), equals(30)); // 31 days
    });
  });

  group('CrownsEngine', () {
    const engine = CrownsEngine();

    test('computes crowns from completed lessons capped at 5', () {
      expect(engine.computeCrowns(completedLessons: 0), equals(0));
      expect(engine.computeCrowns(completedLessons: 2), equals(0));
      expect(engine.computeCrowns(completedLessons: 3), equals(1));
      expect(engine.computeCrowns(completedLessons: 9), equals(3));
      expect(engine.computeCrowns(completedLessons: 15), equals(5));
      expect(engine.computeCrowns(completedLessons: 40), equals(5));
    });

    test('needsReviewDecay triggers after 7 + crowns * 4 days', () {
      final practiced = DateTime.utc(2026, 5, 1, 12);

      // 0 crowns never cracks.
      expect(
        engine.needsReviewDecay(
          crowns: 0,
          lastPracticedUtc: practiced,
          nowUtc: practiced.add(const Duration(days: 60)),
        ),
        isFalse,
      );

      // 1 crown -> 7 + 4 = 11 days.
      expect(
        engine.needsReviewDecay(
          crowns: 1,
          lastPracticedUtc: practiced,
          nowUtc: practiced.add(const Duration(days: 10, hours: 23)),
        ),
        isFalse,
      );
      expect(
        engine.needsReviewDecay(
          crowns: 1,
          lastPracticedUtc: practiced,
          nowUtc: practiced.add(const Duration(days: 11)),
        ),
        isTrue,
      );

      // 5 crowns -> 7 + 20 = 27 days.
      expect(
        engine.needsReviewDecay(
          crowns: 5,
          lastPracticedUtc: practiced,
          nowUtc: practiced.add(const Duration(days: 26)),
        ),
        isFalse,
      );
      expect(
        engine.needsReviewDecay(
          crowns: 5,
          lastPracticedUtc: practiced,
          nowUtc: practiced.add(const Duration(days: 27)),
        ),
        isTrue,
      );
    });

    test('ignores backwards clock jumps for decay and strength', () {
      final practiced = DateTime.utc(2026, 5, 10, 12);
      final earlier = practiced.subtract(const Duration(days: 5));

      expect(
        engine.needsReviewDecay(
          crowns: 3,
          lastPracticedUtc: practiced,
          nowUtc: earlier,
        ),
        isFalse,
      );
      expect(
        engine.skillStrength(
          crowns: 3,
          lastPracticedUtc: practiced,
          nowUtc: earlier,
        ),
        equals(1),
      );
    });
  });
}
