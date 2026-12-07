import 'package:fluento/features/gamification/domain/streak_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const engine = StreakEngine();

  group('StreakEngine basic progression', () {
    test(
      'starts streak at 1 on first qualifying activity and increments next day',
      () {
        const empty = StreakState();
        final day1Local = DateTime(2026, 3, 7, 20);
        final day1Utc = DateTime.utc(2026, 3, 7, 15);

        final afterDay1 = engine.recordActivity(
          state: empty,
          todayXp: 20,
          dailyGoalXp: 30,
          lessonsCompletedToday: 1,
          nowLocal: day1Local,
          nowUtc: day1Utc,
        );
        expect(afterDay1.currentStreak, equals(1));
        expect(afterDay1.longestStreak, equals(1));
        expect(afterDay1.lastActiveLocalDate, equals('2026-03-07'));
        expect(afterDay1.clockTampered, isFalse);

        // Same day second activity does not double-increment.
        final sameDay = engine.recordActivity(
          state: afterDay1,
          todayXp: 50,
          dailyGoalXp: 30,
          lessonsCompletedToday: 2,
          nowLocal: DateTime(2026, 3, 7, 22),
          nowUtc: DateTime.utc(2026, 3, 7, 17),
        );
        expect(sameDay.currentStreak, equals(1));

        // Next day increments streak to 2.
        final afterDay2 = engine.recordActivity(
          state: sameDay,
          todayXp: 30,
          dailyGoalXp: 30,
          lessonsCompletedToday: 0,
          nowLocal: DateTime(2026, 3, 8, 9),
          nowUtc: DateTime.utc(2026, 3, 8, 4),
        );
        expect(afterDay2.currentStreak, equals(2));
        expect(afterDay2.longestStreak, equals(2));
        expect(afterDay2.lastActiveLocalDate, equals('2026-03-08'));
      },
    );

    test('does not qualify when below daily goal and 0 lessons completed', () {
      const empty = StreakState();
      final res = engine.recordActivity(
        state: empty,
        todayXp: 10,
        dailyGoalXp: 30,
        lessonsCompletedToday: 0,
        nowLocal: DateTime(2026, 3, 7, 12),
        nowUtc: DateTime.utc(2026, 3, 7, 7),
      );

      expect(res.currentStreak, equals(0));
      expect(res.lastActiveLocalDate, isNull);
    });
  });

  group('StreakEngine DST safety', () {
    test(
      'handles spring-forward 23-hour day and fall-back 25-hour day accurately',
      () {
        // Simulate US DST spring-forward: 2026-03-08 -> 2026-03-09 only 23h apart in UTC.
        final beforeSpring = StreakState(
          currentStreak: 5,
          longestStreak: 5,
          lastActiveLocalDate: '2026-03-08',
          lastRecordedUtc: DateTime.utc(2026, 3, 8, 6, 30),
        );

        final afterSpring = engine.recordActivity(
          state: beforeSpring,
          todayXp: 30,
          dailyGoalXp: 30,
          lessonsCompletedToday: 1,
          nowLocal: DateTime(2026, 3, 9, 0, 30),
          nowUtc: DateTime.utc(2026, 3, 9, 4, 30), // only 22h elapsed in UTC!
        );
        expect(afterSpring.currentStreak, equals(6));
        expect(afterSpring.lastActiveLocalDate, equals('2026-03-09'));

        // Fall-back 25-hour day: 2026-11-01 -> 2026-11-02 (25+ hours elapsed in UTC).
        final beforeFall = StreakState(
          currentStreak: 10,
          longestStreak: 10,
          lastActiveLocalDate: '2026-11-01',
          lastRecordedUtc: DateTime.utc(2026, 11, 1, 5),
        );

        final afterFall = engine.recordActivity(
          state: beforeFall,
          todayXp: 30,
          dailyGoalXp: 30,
          lessonsCompletedToday: 1,
          nowLocal: DateTime(2026, 11, 2, 23),
          nowUtc: DateTime.utc(
            2026,
            11,
            3,
            4,
          ), // 47h elapsed in UTC, still next calendar day!
        );
        expect(afterFall.currentStreak, equals(11));
        expect(afterFall.lastActiveLocalDate, equals('2026-11-02'));
      },
    );
  });

  group('StreakEngine freezes, weekend amulet, and resets', () {
    test('consumes streak freezes to cover missed weekdays', () {
      final state = StreakState(
        currentStreak: 7,
        longestStreak: 7,
        lastActiveLocalDate: '2026-05-04', // Monday
        lastRecordedUtc: DateTime.utc(2026, 5, 4, 10),
        freezesAvailable: 2,
      );

      // Missed Tuesday (5th) and Wednesday (6th), active Thursday (7th).
      final statusBefore = engine.evaluateStatus(
        state,
        DateTime(2026, 5, 7, 8),
        DateTime.utc(2026, 5, 7, 3),
      );
      expect(statusBefore.currentStreak, equals(7));
      expect(
        statusBefore.freezesAvailable,
        equals(2),
      ); // evaluateStatus is non-mutating

      final afterActivity = engine.recordActivity(
        state: state,
        todayXp: 40,
        dailyGoalXp: 30,
        lessonsCompletedToday: 1,
        nowLocal: DateTime(2026, 5, 7, 12),
        nowUtc: DateTime.utc(2026, 5, 7, 7),
      );
      expect(afterActivity.currentStreak, equals(8));
      expect(afterActivity.longestStreak, equals(8));
      expect(afterActivity.freezesAvailable, equals(0));
    });

    test(
      'weekend amulet protects Saturday and Sunday without consuming freezes',
      () {
        // 2026-05-08 is Friday; 9th is Sat, 10th is Sun; 11th is Monday.
        final state = StreakState(
          currentStreak: 12,
          longestStreak: 12,
          lastActiveLocalDate: '2026-05-08',
          lastRecordedUtc: DateTime.utc(2026, 5, 8, 12),
          freezesAvailable: 1,
          weekendAmuletActive: true,
        );

        final monday = engine.recordActivity(
          state: state,
          todayXp: 30,
          dailyGoalXp: 30,
          lessonsCompletedToday: 1,
          nowLocal: DateTime(2026, 5, 11, 10),
          nowUtc: DateTime.utc(2026, 5, 11, 5),
        );

        expect(monday.currentStreak, equals(13));
        expect(monday.freezesAvailable, equals(1)); // untouched!
      },
    );

    test(
      'resets streak to 0 on evaluateStatus and 1 on new activity when gap exceeds protection',
      () {
        final state = StreakState(
          currentStreak: 9,
          longestStreak: 15,
          lastActiveLocalDate: '2026-05-04',
          lastRecordedUtc: DateTime.utc(2026, 5, 4, 12),
          freezesAvailable: 1,
        );

        // Missed 2 weekdays (5th and 6th) with only 1 freeze.
        final evaluated = engine.evaluateStatus(
          state,
          DateTime(2026, 5, 7, 10),
          DateTime.utc(2026, 5, 7, 5),
        );
        expect(evaluated.currentStreak, equals(0));
        expect(evaluated.longestStreak, equals(15));

        final resumed = engine.recordActivity(
          state: state,
          todayXp: 30,
          dailyGoalXp: 30,
          lessonsCompletedToday: 1,
          nowLocal: DateTime(2026, 5, 7, 10),
          nowUtc: DateTime.utc(2026, 5, 7, 5),
        );
        expect(resumed.currentStreak, equals(1));
        expect(resumed.longestStreak, equals(15));
      },
    );

    test('buyFreeze caps at 2', () {
      const s0 = StreakState();
      final s1 = engine.buyFreeze(s0);
      final s2 = engine.buyFreeze(s1);
      final s3 = engine.buyFreeze(s2);

      expect(s1.freezesAvailable, equals(1));
      expect(s2.freezesAvailable, equals(2));
      expect(s3.freezesAvailable, equals(2));
    });
  });

  group('StreakEngine clock tamper protection', () {
    test(
      'detects backwards UTC clock jump beyond 5 minutes and does not mutate streak',
      () {
        final state = StreakState(
          currentStreak: 5,
          longestStreak: 5,
          lastActiveLocalDate: '2026-05-10',
          lastRecordedUtc: DateTime.utc(2026, 5, 10, 12),
        );

        final tampered = engine.recordActivity(
          state: state,
          todayXp: 50,
          dailyGoalXp: 30,
          lessonsCompletedToday: 2,
          nowLocal: DateTime(2026, 5, 11, 12),
          nowUtc: DateTime.utc(
            2026,
            5,
            10,
            11,
            50,
          ), // 10 min before lastRecordedUtc
        );

        expect(tampered.clockTampered, isTrue);
        expect(tampered.currentStreak, equals(5));
        expect(tampered.lastActiveLocalDate, equals('2026-05-10'));
        expect(tampered.lastRecordedUtc, equals(DateTime.utc(2026, 5, 10, 12)));

        final evaluated = engine.evaluateStatus(
          state,
          DateTime(2026, 5, 10, 10),
          DateTime.utc(2026, 5, 10, 11, 50),
        );
        expect(evaluated.clockTampered, isTrue);
        expect(evaluated.currentStreak, equals(5));
      },
    );

    test('allows minor NTP drift within 5 minutes', () {
      final state = StreakState(
        currentStreak: 5,
        longestStreak: 5,
        lastActiveLocalDate: '2026-05-10',
        lastRecordedUtc: DateTime.utc(2026, 5, 10, 12),
      );

      final drift = engine.evaluateStatus(
        state,
        DateTime(2026, 5, 10, 16, 57),
        DateTime.utc(2026, 5, 10, 11, 57), // 3 min drift
      );
      expect(drift.clockTampered, isFalse);
      expect(drift.currentStreak, equals(5));
    });
  });
}
