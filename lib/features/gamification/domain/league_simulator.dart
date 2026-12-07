import 'dart:math' as math;

import 'package:equatable/equatable.dart';

/// Ten competitive offline-simulated weekly leagues from Bronze to Diamond.
enum LeagueTier {
  bronze(
    displayName: 'Bronze',
    displayNameUr: 'کانسی',
    accentHex: 0xFFCD7F32,
    weeklyXpScale: 1,
    promotionRewardGems: 20,
  ),
  silver(
    displayName: 'Silver',
    displayNameUr: 'چاندی',
    accentHex: 0xFFC0C0C0,
    weeklyXpScale: 1.3,
    promotionRewardGems: 30,
  ),
  gold(
    displayName: 'Gold',
    displayNameUr: 'سونا',
    accentHex: 0xFFFFD700,
    weeklyXpScale: 1.7,
    promotionRewardGems: 40,
  ),
  sapphire(
    displayName: 'Sapphire',
    displayNameUr: 'نیلم',
    accentHex: 0xFF1CB0F6,
    weeklyXpScale: 2.2,
    promotionRewardGems: 50,
  ),
  ruby(
    displayName: 'Ruby',
    displayNameUr: 'یاقوت',
    accentHex: 0xFFFF4B4B,
    weeklyXpScale: 2.8,
    promotionRewardGems: 60,
  ),
  emerald(
    displayName: 'Emerald',
    displayNameUr: 'زمرد',
    accentHex: 0xFF58CC02,
    weeklyXpScale: 3.5,
    promotionRewardGems: 75,
  ),
  amethyst(
    displayName: 'Amethyst',
    displayNameUr: 'جمشید',
    accentHex: 0xFFCE82FF,
    weeklyXpScale: 4.3,
    promotionRewardGems: 90,
  ),
  pearl(
    displayName: 'Pearl',
    displayNameUr: 'موتی',
    accentHex: 0xFFE8D5F2,
    weeklyXpScale: 5.2,
    promotionRewardGems: 110,
  ),
  obsidian(
    displayName: 'Obsidian',
    displayNameUr: 'اوبسیڈین',
    accentHex: 0xFF2B2D42,
    weeklyXpScale: 6.3,
    promotionRewardGems: 130,
  ),
  diamond(
    displayName: 'Diamond',
    displayNameUr: 'ہیرا',
    accentHex: 0xFF00D4FF,
    weeklyXpScale: 7.6,
    promotionRewardGems: 150,
  );

  const LeagueTier({
    required this.displayName,
    required this.displayNameUr,
    required this.accentHex,
    required this.weeklyXpScale,
    required this.promotionRewardGems,
  });

  final String displayName;
  final String displayNameUr;
  final int accentHex;
  final double weeklyXpScale;
  final int promotionRewardGems;
}

/// Standing zone within a weekly league table.
enum LeagueZone { promotion, safe, demotion }

/// Deterministic profile for a simulated rival learner.
final class LeagueRivalProfile extends Equatable {
  const LeagueRivalProfile({
    required this.id,
    required this.name,
    required this.avatarSeed,
    required this.baseRate,
    required this.burstSeed,
  });

  final String id;
  final String name;
  final int avatarSeed;
  final int baseRate;
  final int burstSeed;

  @override
  List<Object?> get props => [id, name, avatarSeed, baseRate, burstSeed];

  @override
  bool get stringify => true;
}

/// Ranked participant row in a weekly league leaderboard.
final class LeagueParticipant extends Equatable {
  const LeagueParticipant({
    required this.id,
    required this.name,
    required this.avatarSeed,
    required this.xp,
    required this.isCurrentUser,
    required this.rank,
    required this.zone,
  });

  final String id;
  final String name;
  final int avatarSeed;
  final int xp;
  final bool isCurrentUser;
  final int rank;
  final LeagueZone zone;

  @override
  List<Object?> get props => [
    id,
    name,
    avatarSeed,
    xp,
    isCurrentUser,
    rank,
    zone,
  ];

  @override
  bool get stringify => true;
}

/// Outcome of closing out a weekly league competition.
final class LeagueWeekResult extends Equatable {
  const LeagueWeekResult({
    required this.previousTier,
    required this.nextTier,
    required this.finalRank,
    required this.zone,
    required this.gemsReward,
  });

  final LeagueTier previousTier;
  final LeagueTier nextTier;
  final int finalRank;
  final LeagueZone zone;
  final int gemsReward;

  @override
  List<Object?> get props => [
    previousTier,
    nextTier,
    finalRank,
    zone,
    gemsReward,
  ];

  @override
  bool get stringify => true;
}

/// Pure Dart deterministic offline weekly league simulator.
final class LeagueSimulator {
  const LeagueSimulator();

  static const int defaultRivalCount = 29;
  static const int promotionCutoff = 10;
  static const int demotionCount = 5;

  static const List<String> _namePool = [
    'Ayesha K.',
    'Bilal A.',
    'Fatima S.',
    'Hamza R.',
    'Zainab M.',
    'Omar F.',
    'Hina T.',
    'Usman N.',
    'Sana J.',
    'Tariq H.',
    'Maryam Z.',
    'Danish I.',
    'Saad Q.',
    'Noor B.',
    'Hassan W.',
    'Amna C.',
    'Farhan D.',
    'Iqra P.',
    'Kamran G.',
    'Mahnoor L.',
    'Salman V.',
    'Areeba Y.',
    'Taha E.',
    'Rabia U.',
    'Priya S.',
    'Arjun P.',
    'Ananya R.',
    'Rohan M.',
    'Nadia B.',
    'Tanvir H.',
    'Samira K.',
    'Faisal A.',
    'Zoya N.',
    'Imran S.',
    'Sadia M.',
    'Waqas J.',
    'Khadija R.',
    'Yasir T.',
    'Sofia L.',
    'Lucas M.',
    'Yuki T.',
    'Amina O.',
    'Mateo G.',
    'Elena V.',
    'Karim W.',
    'Layla H.',
    'Mehwish F.',
    'Adeel B.',
    'Sumbul Z.',
    'Junaid K.',
  ];

  /// Returns the ISO-8601 week identifier `YYYY-Www` for [localDate].
  String weekIdForDate(DateTime localDate) {
    final date = DateTime.utc(localDate.year, localDate.month, localDate.day);
    final thursday = date.add(Duration(days: DateTime.thursday - date.weekday));
    final isoYear = thursday.year;
    final jan4 = DateTime.utc(isoYear, 1, 4);
    final week1Monday = jan4.subtract(
      Duration(days: jan4.weekday - DateTime.monday),
    );
    final weekNumber = (thursday.difference(week1Monday).inDays ~/ 7) + 1;
    final paddedYear = isoYear.toString().padLeft(4, '0');
    final paddedWeek = weekNumber.toString().padLeft(2, '0');
    return '$paddedYear-W$paddedWeek';
  }

  /// Generates [count] deterministic rivals for [weekId] and [tier].
  List<LeagueRivalProfile> generateRivals({
    required String weekId,
    required LeagueTier tier,
    int count = defaultRivalCount,
  }) {
    if (count <= 0) {
      return const [];
    }

    final seed = _fnv1a32('fluento-league|$weekId|${tier.name}');
    final rng = _SeededRng(seed);

    final indices = List<int>.generate(_namePool.length, (i) => i);
    for (var i = indices.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final tmp = indices[i];
      indices[i] = indices[j];
      indices[j] = tmp;
    }

    final rivals = <LeagueRivalProfile>[];
    for (var i = 0; i < count; i++) {
      final baseName = _namePool[indices[i % indices.length]];
      final suffix = i >= _namePool.length
          ? ' ${(i ~/ _namePool.length) + 1}'
          : '';
      // Spread rival archetypes from casual learners to intense grinders.
      final bucket = i % 5;
      final baseRate = switch (bucket) {
        0 => 55 + rng.nextInt(45),
        1 => 95 + rng.nextInt(55),
        2 => 145 + rng.nextInt(65),
        3 => 205 + rng.nextInt(70),
        _ => 265 + rng.nextInt(85),
      };
      final avatarSeed = rng.nextInt(1 << 24);
      final burstSeed = rng.nextInt(1 << 24);

      rivals.add(
        LeagueRivalProfile(
          id: 'rival_${weekId}_${tier.name}_$i',
          name: '$baseName$suffix',
          avatarSeed: avatarSeed,
          baseRate: baseRate,
          burstSeed: burstSeed,
        ),
      );
    }

    return rivals;
  }

  /// Deterministically computes a rival's accumulated XP at [weekProgress01]
  /// (`0.0` = Monday 00:00, `1.0` = Sunday 23:59).
  ///
  /// Guaranteed monotonically non-decreasing as [weekProgress01] increases.
  int computeRivalXp({
    required int baseRate,
    required int burstSeed,
    required LeagueTier tier,
    required double weekProgress01,
  }) {
    final p = weekProgress01.clamp(0, 1).toDouble();
    if (p <= 0 || baseRate <= 0) {
      return 0;
    }

    final rng = _SeededRng(burstSeed ^ 0x5A3C9E17);
    final scaledTarget = baseRate * tier.weeklyXpScale;
    final steadyPart = scaledTarget * 0.72 * p;

    var burstPart = 0.0;
    const burstCount = 3;
    for (var b = 0; b < burstCount; b++) {
      final center = 0.14 + (b * 0.28) + (rng.nextDouble() * 0.16);
      final width = 0.04 + (rng.nextDouble() * 0.04);
      final amplitude = scaledTarget * (0.06 + rng.nextDouble() * 0.06);
      final t = ((p - (center - width)) / (2 * width)).clamp(0, 1).toDouble();
      // Smoothstep curve (3t^2 - 2t^3) is monotonically non-decreasing on [0, 1].
      final smooth = t * t * (3 - 2 * t);
      burstPart += amplitude * smooth;
    }

    return (steadyPart + burstPart).round();
  }

  /// Builds the full sorted standings (rivals + current user) with ranks and
  /// promotion/safe/demotion zones.
  List<LeagueParticipant> buildStandings({
    required String userName,
    required int userWeeklyXp,
    required LeagueTier tier,
    required String weekId,
    required double weekProgress01,
  }) {
    final rivals = generateRivals(weekId: weekId, tier: tier);
    final safeUserXp = math.max(0, userWeeklyXp);
    final userAvatarSeed = _fnv1a32('user|$userName') & 0xFFFFFF;

    final unsorted = <_PendingParticipant>[
      _PendingParticipant(
        id: 'current_user',
        name: userName,
        avatarSeed: userAvatarSeed,
        xp: safeUserXp,
        isCurrentUser: true,
      ),
      for (final rival in rivals)
        _PendingParticipant(
          id: rival.id,
          name: rival.name,
          avatarSeed: rival.avatarSeed,
          xp: computeRivalXp(
            baseRate: rival.baseRate,
            burstSeed: rival.burstSeed,
            tier: tier,
            weekProgress01: weekProgress01,
          ),
          isCurrentUser: false,
        ),
    ];

    unsorted.sort((a, b) {
      final xpCmp = b.xp.compareTo(a.xp);
      if (xpCmp != 0) {
        return xpCmp;
      }
      if (a.isCurrentUser != b.isCurrentUser) {
        return a.isCurrentUser ? -1 : 1;
      }
      return a.id.compareTo(b.id);
    });

    final total = unsorted.length;
    return List<LeagueParticipant>.generate(total, (index) {
      final rank = index + 1;
      final item = unsorted[index];
      final zone = _zoneForRank(
        tier: tier,
        rank: rank,
        totalParticipants: total,
      );
      return LeagueParticipant(
        id: item.id,
        name: item.name,
        avatarSeed: item.avatarSeed,
        xp: item.xp,
        isCurrentUser: item.isCurrentUser,
        rank: rank,
        zone: zone,
      );
    });
  }

  /// Resolves tier promotion/demotion and gem rewards at week end.
  LeagueWeekResult resolveWeekEnd({
    required LeagueTier currentTier,
    required int finalRank,
    int totalParticipants = defaultRivalCount + 1,
  }) {
    final clampedRank = finalRank
        .clamp(1, math.max(1, totalParticipants))
        .toInt();
    final zone = _zoneForRank(
      tier: currentTier,
      rank: clampedRank,
      totalParticipants: totalParticipants,
    );

    final nextTier = switch (zone) {
      LeagueZone.promotion => LeagueTier.values[currentTier.index + 1],
      LeagueZone.demotion => LeagueTier.values[currentTier.index - 1],
      LeagueZone.safe => currentTier,
    };

    final gemsReward = switch (clampedRank) {
      1 => currentTier.promotionRewardGems + 50,
      2 => currentTier.promotionRewardGems + 25,
      3 => currentTier.promotionRewardGems + 10,
      _ => switch (zone) {
        LeagueZone.promotion => currentTier.promotionRewardGems,
        LeagueZone.safe =>
          currentTier == LeagueTier.diamond && clampedRank <= promotionCutoff
              ? currentTier.promotionRewardGems
              : 10,
        LeagueZone.demotion => 0,
      },
    };

    return LeagueWeekResult(
      previousTier: currentTier,
      nextTier: nextTier,
      finalRank: clampedRank,
      zone: zone,
      gemsReward: gemsReward,
    );
  }

  LeagueZone _zoneForRank({
    required LeagueTier tier,
    required int rank,
    required int totalParticipants,
  }) {
    if (rank <= promotionCutoff && tier != LeagueTier.diamond) {
      return LeagueZone.promotion;
    }
    if (rank > totalParticipants - demotionCount && tier != LeagueTier.bronze) {
      return LeagueZone.demotion;
    }
    return LeagueZone.safe;
  }

  static int _fnv1a32(String input) {
    var hash = 0x811C9DC5;
    for (final unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash;
  }
}

final class _PendingParticipant {
  const _PendingParticipant({
    required this.id,
    required this.name,
    required this.avatarSeed,
    required this.xp,
    required this.isCurrentUser,
  });

  final String id;
  final String name;
  final int avatarSeed;
  final int xp;
  final bool isCurrentUser;
}

/// Cross-platform deterministic 32-bit xorshift PRNG.
final class _SeededRng {
  _SeededRng(int seed)
    : _state = (seed & 0xFFFFFFFF) == 0 ? 0x9E3779B9 : seed & 0xFFFFFFFF;

  int _state;

  int nextUint32() {
    var x = _state;
    x ^= (x << 13) & 0xFFFFFFFF;
    x ^= x >> 17;
    x ^= (x << 5) & 0xFFFFFFFF;
    _state = x & 0xFFFFFFFF;
    return _state;
  }

  int nextInt(int maxExclusive) {
    if (maxExclusive <= 1) {
      return 0;
    }
    return nextUint32() % maxExclusive;
  }

  double nextDouble() => nextUint32() / 0x100000000;
}
