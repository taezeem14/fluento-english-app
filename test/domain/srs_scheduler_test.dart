import 'package:fluento/features/practice/domain/srs_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const scheduler = SrsScheduler();
  final t0 = DateTime.utc(2026, 5, 1, 9);

  group('SrsScheduler SM-2', () {
    test('initialCard sets ease 2.5, interval 0, reps 0, lapses 0', () {
      final card = scheduler.initialCard(t0);

      expect(card.easeFactor, equals(2.5));
      expect(card.intervalDays, equals(0));
      expect(card.repetitions, equals(0));
      expect(card.lapses, equals(0));
      expect(card.dueAtUtc, equals(t0));
    });

    test(
      'schedules intervals 1 -> 6 -> round(prev * ef) on successful reviews',
      () {
        final c0 = scheduler.initialCard(t0);

        final c1 = scheduler.review(c0, quality: 5, nowUtc: t0);
        expect(c1.repetitions, equals(1));
        expect(c1.intervalDays, equals(1));
        expect(c1.easeFactor, closeTo(2.6, 1e-9));
        expect(c1.dueAtUtc, equals(t0.add(const Duration(days: 1))));

        final t1 = c1.dueAtUtc;
        final c2 = scheduler.review(c1, quality: 4, nowUtc: t1);
        expect(c2.repetitions, equals(2));
        expect(c2.intervalDays, equals(6));
        expect(c2.easeFactor, closeTo(2.6, 1e-9));
        expect(c2.dueAtUtc, equals(t1.add(const Duration(days: 6))));

        final t2 = c2.dueAtUtc;
        final c3 = scheduler.review(c2, quality: 4, nowUtc: t2);
        expect(c3.repetitions, equals(3));
        expect(c3.intervalDays, equals((6 * 2.6).round())); // 16
        expect(c3.dueAtUtc, equals(t2.add(const Duration(days: 16))));
      },
    );

    test(
      'clamps easeFactor at minimum 1.3 after repeated bare passes (q=3)',
      () {
        var card = scheduler.initialCard(t0);
        var now = t0;
        for (var i = 0; i < 15; i++) {
          card = scheduler.review(card, quality: 3, nowUtc: now);
          now = card.dueAtUtc;
        }

        expect(card.easeFactor, equals(1.3));
        expect(card.repetitions, equals(15));
      },
    );

    test(
      'quality < 3 resets repetitions to 0, sets interval to 1, and increments lapses',
      () {
        final c1 = scheduler.review(
          scheduler.initialCard(t0),
          quality: 5,
          nowUtc: t0,
        );
        final c2 = scheduler.review(c1, quality: 5, nowUtc: c1.dueAtUtc);
        expect(c2.repetitions, equals(2));
        expect(c2.intervalDays, equals(6));

        final lapsed = scheduler.review(c2, quality: 2, nowUtc: c2.dueAtUtc);
        expect(lapsed.repetitions, equals(0));
        expect(lapsed.intervalDays, equals(1));
        expect(lapsed.lapses, equals(1));
        expect(
          lapsed.dueAtUtc,
          equals(c2.dueAtUtc.add(const Duration(days: 1))),
        );
      },
    );

    test(
      'recordMistake creates a lapsed card when null or increments lapses when existing',
      () {
        final fromNull = scheduler.recordMistake(null, t0);
        expect(fromNull.lapses, equals(1));
        expect(fromNull.repetitions, equals(0));
        expect(fromNull.intervalDays, equals(1));

        final again = scheduler.recordMistake(
          fromNull,
          t0.add(const Duration(hours: 2)),
        );
        expect(again.lapses, equals(2));
        expect(again.repetitions, equals(0));
      },
    );
  });

  group('SrsScheduler strength & forecast', () {
    test(
      'strengthPercent decreases monotonically from review time through overdue',
      () {
        final fresh = scheduler.initialCard(t0);
        expect(scheduler.strengthPercent(fresh, t0), equals(0));

        final reviewed = scheduler.review(fresh, quality: 4, nowUtc: t0);
        final second = scheduler.review(
          reviewed,
          quality: 4,
          nowUtc: reviewed.dueAtUtc,
        );
        // Interval is 6 days.
        final rightAfter = scheduler.strengthPercent(second, reviewed.dueAtUtc);
        final midWay = scheduler.strengthPercent(
          second,
          reviewed.dueAtUtc.add(const Duration(days: 3)),
        );
        final atDue = scheduler.strengthPercent(second, second.dueAtUtc);
        final overdue = scheduler.strengthPercent(
          second,
          second.dueAtUtc.add(const Duration(days: 6)),
        );

        expect(rightAfter, closeTo(1.0, 1e-6));
        expect(midWay, closeTo(0.8, 1e-6));
        expect(atDue, closeTo(0.6, 1e-6));
        expect(overdue, lessThan(atDue));
        expect(overdue, greaterThan(0));
      },
    );

    test(
      'forecastDueCounts groups overdue cards into day 0 and excludes beyond window',
      () {
        final cards = [
          SrsCardState(
            easeFactor: 2.5,
            intervalDays: 1,
            repetitions: 1,
            lapses: 0,
            dueAtUtc: t0.subtract(const Duration(days: 2)), // overdue -> 0
          ),
          SrsCardState(
            easeFactor: 2.5,
            intervalDays: 1,
            repetitions: 1,
            lapses: 0,
            dueAtUtc: t0.add(const Duration(hours: 3)), // today -> 0
          ),
          SrsCardState(
            easeFactor: 2.5,
            intervalDays: 2,
            repetitions: 1,
            lapses: 0,
            dueAtUtc: t0.add(const Duration(days: 2)), // day 2
          ),
          SrsCardState(
            easeFactor: 2.5,
            intervalDays: 6,
            repetitions: 2,
            lapses: 0,
            dueAtUtc: t0.add(const Duration(days: 6)), // day 6
          ),
          SrsCardState(
            easeFactor: 2.5,
            intervalDays: 10,
            repetitions: 3,
            lapses: 0,
            dueAtUtc: t0.add(const Duration(days: 10)), // outside 7-day window
          ),
        ];

        final forecast = scheduler.forecastDueCounts(cards, t0);
        expect(forecast, equals({0: 2, 1: 0, 2: 1, 3: 0, 4: 0, 5: 0, 6: 1}));
      },
    );
  });
}
