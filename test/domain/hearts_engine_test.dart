import 'package:fluento/features/gamification/domain/hearts_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const engine = HeartsEngine();
  final t0 = DateTime.utc(2026, 5, 10, 8);

  group('HeartsEngine', () {
    test(
      'regenerates 1 heart every 4 full hours and preserves partial progress',
      () {
        final initial = HeartsSnapshot(hearts: 2, lastRegenAtUtc: t0);

        final after3h59m = engine.computeCurrent(
          initial,
          t0.add(const Duration(hours: 3, minutes: 59)),
        );
        expect(after3h59m.hearts, equals(2));

        final after9h = engine.computeCurrent(
          initial,
          t0.add(const Duration(hours: 9)),
        );
        expect(after9h.hearts, equals(4));
        expect(
          after9h.lastRegenAtUtc,
          equals(t0.add(const Duration(hours: 8))),
        );

        final remaining = engine.timeUntilNextHeart(
          initial,
          t0.add(const Duration(hours: 9)),
        );
        expect(remaining, equals(const Duration(hours: 3)));
      },
    );

    test(
      'clamps regenerated hearts to maxHearts and returns null countdown when full',
      () {
        final initial = HeartsSnapshot(hearts: 1, lastRegenAtUtc: t0);

        final after24h = engine.computeCurrent(
          initial,
          t0.add(const Duration(hours: 24)),
        );
        expect(after24h.hearts, equals(5));
        expect(after24h.isFull, isTrue);
        expect(
          engine.timeUntilNextHeart(initial, t0.add(const Duration(hours: 24))),
          isNull,
        );
      },
    );

    test('ignores backwards clock jumps without granting or losing hearts', () {
      final initial = HeartsSnapshot(hearts: 3, lastRegenAtUtc: t0);
      final backwards = t0.subtract(const Duration(hours: 10));

      final computed = engine.computeCurrent(initial, backwards);
      expect(computed.hearts, equals(3));
      expect(computed.lastRegenAtUtc, equals(t0));
      expect(
        engine.timeUntilNextHeart(initial, backwards),
        equals(const Duration(hours: 4)),
      );
    });

    test(
      'loseHeart starts regen clock only when dropping from max to max-1',
      () {
        final full = HeartsSnapshot(hearts: 5, lastRegenAtUtc: t0);

        final t1 = t0.add(const Duration(hours: 2));
        final afterFirstLoss = engine.loseHeart(full, t1);
        expect(afterFirstLoss.hearts, equals(4));
        expect(afterFirstLoss.lastRegenAtUtc, equals(t1));

        final t2 = t1.add(const Duration(hours: 1));
        final afterSecondLoss = engine.loseHeart(afterFirstLoss, t2);
        expect(afterSecondLoss.hearts, equals(3));
        // Preserves t1 so 1h of regen progress is not lost.
        expect(afterSecondLoss.lastRegenAtUtc, equals(t1));
      },
    );

    test(
      'unlimited mode never loses hearts and has null timeUntilNextHeart',
      () {
        final unlimited = HeartsSnapshot(
          hearts: 5,
          lastRegenAtUtc: t0,
          isUnlimited: true,
        );

        final afterLoss = engine.loseHeart(
          unlimited,
          t0.add(const Duration(minutes: 5)),
        );
        expect(afterLoss.hearts, equals(5));
        expect(afterLoss.isUnlimited, isTrue);
        expect(engine.timeUntilNextHeart(unlimited, t0), isNull);
      },
    );

    test('refillOne and refillFull restore hearts correctly', () {
      final low = HeartsSnapshot(hearts: 1, lastRegenAtUtc: t0);
      final t1 = t0.add(const Duration(minutes: 30));

      final plusOne = engine.refillOne(low, t1);
      expect(plusOne.hearts, equals(2));
      expect(plusOne.lastRegenAtUtc, equals(t0));

      final full = engine.refillFull(plusOne, t1);
      expect(full.hearts, equals(5));
      expect(full.lastRegenAtUtc, equals(t1));
    });
  });
}
