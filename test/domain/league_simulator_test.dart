import 'package:fluento/features/gamification/domain/league_simulator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const simulator = LeagueSimulator();

  group('LeagueSimulator ISO week IDs', () {
    test('computes ISO-8601 week IDs accurately across year boundaries', () {
      expect(simulator.weekIdForDate(DateTime(2026)), equals('2026-W01'));
      expect(
        simulator.weekIdForDate(DateTime(2025, 12, 29)),
        equals('2026-W01'),
      );
      expect(
        simulator.weekIdForDate(DateTime(2024, 12, 30)),
        equals('2025-W01'),
      );
      expect(
        simulator.weekIdForDate(DateTime(2026, 12, 31)),
        equals('2026-W53'),
      );
    });
  });

  group('LeagueSimulator rivals & XP progression', () {
    test(
      'generates 29 deterministic rivals with unique names per week & tier',
      () {
        final run1 = simulator.generateRivals(
          weekId: '2026-W19',
          tier: LeagueTier.gold,
        );
        final run2 = simulator.generateRivals(
          weekId: '2026-W19',
          tier: LeagueTier.gold,
        );
        final otherWeek = simulator.generateRivals(
          weekId: '2026-W20',
          tier: LeagueTier.gold,
        );

        expect(run1, hasLength(29));
        expect(run1, equals(run2));
        expect(run1.map((r) => r.name).toSet(), hasLength(29));
        expect(run1.first.name, isNot(equals(otherWeek.first.name)));
      },
    );

    test('computeRivalXp is monotonically non-decreasing across the week', () {
      final rivals = simulator.generateRivals(
        weekId: '2026-W19',
        tier: LeagueTier.emerald,
      );

      for (final rival in rivals) {
        var previousXp = -1;
        for (var step = 0; step <= 20; step++) {
          final progress = step / 20;
          final xp = simulator.computeRivalXp(
            baseRate: rival.baseRate,
            burstSeed: rival.burstSeed,
            tier: LeagueTier.emerald,
            weekProgress01: progress,
          );
          expect(xp, greaterThanOrEqualTo(previousXp));
          previousXp = xp;
        }
      }
    });
  });

  group('LeagueSimulator standings & week rollover', () {
    test('builds 30 sorted participants with valid ranks and zones', () {
      final standings = simulator.buildStandings(
        userName: 'Bilal',
        userWeeklyXp: 99999,
        tier: LeagueTier.gold,
        weekId: '2026-W19',
        weekProgress01: 0.75,
      );

      expect(standings, hasLength(30));
      expect(standings.first.isCurrentUser, isTrue);
      expect(standings.first.rank, equals(1));
      expect(standings.first.zone, equals(LeagueZone.promotion));

      for (var i = 0; i < standings.length; i++) {
        final row = standings[i];
        expect(row.rank, equals(i + 1));
        if (i > 0) {
          expect(standings[i - 1].xp, greaterThanOrEqualTo(row.xp));
        }
        if (row.rank <= 10) {
          expect(row.zone, equals(LeagueZone.promotion));
        } else if (row.rank >= 26) {
          expect(row.zone, equals(LeagueZone.demotion));
        } else {
          expect(row.zone, equals(LeagueZone.safe));
        }
      }
    });

    test('Bronze has no demotion zone and Diamond has no promotion zone', () {
      final bronze = simulator.buildStandings(
        userName: 'Learner',
        userWeeklyXp: 0,
        tier: LeagueTier.bronze,
        weekId: '2026-W19',
        weekProgress01: 0.9,
      );
      expect(bronze.any((p) => p.zone == LeagueZone.demotion), isFalse);

      final diamond = simulator.buildStandings(
        userName: 'Learner',
        userWeeklyXp: 99999,
        tier: LeagueTier.diamond,
        weekId: '2026-W19',
        weekProgress01: 0.9,
      );
      expect(diamond.any((p) => p.zone == LeagueZone.promotion), isFalse);
    });

    test(
      'resolveWeekEnd promotes, keeps safe, or demotes properly with gem rewards',
      () {
        final promoted = simulator.resolveWeekEnd(
          currentTier: LeagueTier.silver,
          finalRank: 1,
        );
        expect(promoted.nextTier, equals(LeagueTier.gold));
        expect(promoted.zone, equals(LeagueZone.promotion));
        expect(
          promoted.gemsReward,
          equals(LeagueTier.silver.promotionRewardGems + 50),
        );

        final safe = simulator.resolveWeekEnd(
          currentTier: LeagueTier.silver,
          finalRank: 15,
        );
        expect(safe.nextTier, equals(LeagueTier.silver));
        expect(safe.zone, equals(LeagueZone.safe));
        expect(safe.gemsReward, equals(10));

        final demoted = simulator.resolveWeekEnd(
          currentTier: LeagueTier.silver,
          finalRank: 28,
        );
        expect(demoted.nextTier, equals(LeagueTier.bronze));
        expect(demoted.zone, equals(LeagueZone.demotion));
        expect(demoted.gemsReward, equals(0));

        final bronzeBottom = simulator.resolveWeekEnd(
          currentTier: LeagueTier.bronze,
          finalRank: 30,
        );
        expect(bronzeBottom.nextTier, equals(LeagueTier.bronze));
        expect(bronzeBottom.zone, equals(LeagueZone.safe));

        final diamondWinner = simulator.resolveWeekEnd(
          currentTier: LeagueTier.diamond,
          finalRank: 1,
        );
        expect(diamondWinner.nextTier, equals(LeagueTier.diamond));
        expect(diamondWinner.zone, equals(LeagueZone.safe));
        expect(
          diamondWinner.gemsReward,
          equals(LeagueTier.diamond.promotionRewardGems + 50),
        );
      },
    );
  });
}
