import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:equatable/equatable.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/daos/gamification_dao.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/gamification/domain/achievements_catalog.dart';
import 'package:fluento/features/gamification/domain/hearts_engine.dart';
import 'package:fluento/features/gamification/domain/league_simulator.dart';
import 'package:fluento/features/gamification/domain/quests_engine.dart';
import 'package:fluento/features/gamification/domain/streak_engine.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Clock provider for deterministic testing of hearts, quests, and leagues.
final Provider<DateTime Function()> gamificationClockProvider =
    Provider<DateTime Function()>((ref) => DateTime.now);

/// Shop item pricing constants (in gems).
abstract final class ShopPrices {
  static const int streakFreeze = 200;
  static const int heartRefill = 50;
  static const int weekendAmulet = 300;
}

/// Metadata for collectible Bolt outfits available in the Gem Shop.
final class MascotOutfitCatalogItem extends Equatable {
  const MascotOutfitCatalogItem({
    required this.outfit,
    required this.name,
    required this.nameUr,
    required this.description,
    required this.cost,
  });

  final MascotOutfit outfit;
  final String name;
  final String nameUr;
  final String description;
  final int cost;

  @override
  List<Object?> get props => <Object?>[outfit, name, nameUr, description, cost];
}

/// Metadata for collectible profile/app accent themes in the Gem Shop.
final class ThemeAccentCatalogItem extends Equatable {
  const ThemeAccentCatalogItem({
    required this.id,
    required this.name,
    required this.nameUr,
    required this.accentColor,
    required this.cost,
  });

  final String id;
  final String name;
  final String nameUr;
  final Color accentColor;
  final int cost;

  @override
  List<Object?> get props => <Object?>[id, name, nameUr, accentColor, cost];
}

/// Ordered catalog of Bolt outfits offered in the Shop.
const List<MascotOutfitCatalogItem> kMascotOutfitCatalog =
    <MascotOutfitCatalogItem>[
      MascotOutfitCatalogItem(
        outfit: MascotOutfit.classic,
        name: 'Classic Bolt',
        nameUr: 'کلاسک بولٹ',
        description: 'Original glowing cyber-blue Bolt.',
        cost: 0,
      ),
      MascotOutfitCatalogItem(
        outfit: MascotOutfit.scholar,
        name: 'Scholar Bolt',
        nameUr: 'عالم بولٹ',
        description: 'Mortarboard cap and smart study glasses.',
        cost: 150,
      ),
      MascotOutfitCatalogItem(
        outfit: MascotOutfit.cricket,
        name: 'Cricket Star',
        nameUr: 'کرکٹ اسٹار',
        description: 'Green & gold match cap for champions.',
        cost: 200,
      ),
      MascotOutfitCatalogItem(
        outfit: MascotOutfit.astronaut,
        name: 'Space Explorer',
        nameUr: 'خلائی مسافر',
        description: 'Translucent orbital visor helmet.',
        cost: 350,
      ),
      MascotOutfitCatalogItem(
        outfit: MascotOutfit.royal,
        name: 'Royal Crown',
        nameUr: 'شاہی تاج',
        description: 'Golden crown set with an amethyst gem.',
        cost: 500,
      ),
    ];

/// Ordered catalog of accent theme badges offered in the Shop.
const List<ThemeAccentCatalogItem> kThemeAccentCatalog =
    <ThemeAccentCatalogItem>[
      ThemeAccentCatalogItem(
        id: 'default',
        name: 'Fluento Blue',
        nameUr: 'فلوئنٹو نیلا',
        accentColor: AppColors.primary,
        cost: 0,
      ),
      ThemeAccentCatalogItem(
        id: 'emerald',
        name: 'Emerald Spark',
        nameUr: 'زمرد چمک',
        accentColor: AppColors.success,
        cost: 120,
      ),
      ThemeAccentCatalogItem(
        id: 'royal_purple',
        name: 'Amethyst Glow',
        nameUr: 'جامنی روشنی',
        accentColor: AppColors.purple,
        cost: 180,
      ),
      ThemeAccentCatalogItem(
        id: 'sunset_gold',
        name: 'Golden Crest',
        nameUr: 'سنہری تاج',
        accentColor: AppColors.warning,
        cost: 220,
      ),
    ];

/// Parses a persisted [Profile.mascotOutfit] string into a [MascotOutfit].
MascotOutfit parseMascotOutfit(String? raw) {
  final normalized = raw?.trim().toLowerCase() ?? 'classic';
  if (normalized == 'default' || normalized == 'classic') {
    return MascotOutfit.classic;
  }
  for (final value in MascotOutfit.values) {
    if (value.name == normalized) {
      return value;
    }
  }
  return MascotOutfit.classic;
}

/// Decodes owned outfit keys from [GemsWalletData.ownedOutfitsJson],
/// always including `classic`.
Set<String> decodeOwnedOutfits(String? jsonStr) {
  final raw = L10nMap.decodeJsonList(jsonStr ?? '["default"]');
  final result = <String>{'classic'};
  for (final entry in raw) {
    if (entry is String && entry.trim().isNotEmpty) {
      final normalized = entry.trim().toLowerCase();
      result.add(normalized == 'default' ? 'classic' : normalized);
    }
  }
  return result;
}

/// Decodes owned accent theme keys from [GemsWalletData.ownedThemesJson],
/// always including `default`.
Set<String> decodeOwnedThemes(String? jsonStr) {
  final raw = L10nMap.decodeJsonList(jsonStr ?? '["default"]');
  final result = <String>{'default'};
  for (final entry in raw) {
    if (entry is String && entry.trim().isNotEmpty) {
      result.add(entry.trim().toLowerCase());
    }
  }
  return result;
}

/// Currently equipped [MascotOutfit] for the active learner profile.
final Provider<MascotOutfit> equippedMascotOutfitProvider =
    Provider<MascotOutfit>((ref) {
      final profile = ref.watch(activeProfileProvider).valueOrNull;
      return parseMascotOutfit(profile?.mascotOutfit);
    });

/// Streams the selected accent theme ID for the active learner profile.
final StreamProvider<String> selectedThemeAccentProvider =
    StreamProvider<String>((ref) {
      final profile = ref.watch(activeProfileProvider).valueOrNull;
      if (profile == null) {
        return Stream<String>.value('default');
      }
      return ref
          .watch(profileDaoProvider)
          .watchSetting('selected_theme_${profile.id}')
          .map((v) => (v == null || v.isEmpty) ? 'default' : v);
    });

/// Streams raw [HeartsStateData] for the active profile.
final StreamProvider<HeartsStateData?> heartsStateStreamProvider =
    StreamProvider<HeartsStateData?>((ref) {
      final profile = ref.watch(activeProfileProvider).valueOrNull;
      if (profile == null) {
        return Stream<HeartsStateData?>.value(null);
      }
      return ref.watch(gamificationDaoProvider).watchHeartsState(profile.id);
    });

/// Live computed [HeartsSnapshot] using [HeartsEngine.computeCurrent].
final Provider<AsyncValue<HeartsSnapshot>> heartsSnapshotProvider =
    Provider<AsyncValue<HeartsSnapshot>>((ref) {
      final rawAsync = ref.watch(heartsStateStreamProvider);
      final nowUtc = ref.watch(gamificationClockProvider)().toUtc();
      const engine = HeartsEngine();

      return rawAsync.whenData((row) {
        final rawSnapshot = row == null
            ? HeartsSnapshot(
                hearts: HeartsEngine.defaultMaxHearts,
                lastRegenAtUtc: nowUtc,
              )
            : HeartsSnapshot(
                hearts: row.hearts,
                maxHearts: row.maxHearts,
                lastRegenAtUtc: row.lastRegenAt.toUtc(),
                isUnlimited: row.isUnlimited,
              );
        return engine.computeCurrent(rawSnapshot, nowUtc);
      });
    });

/// Streams the active learner's [GemsWalletData].
final StreamProvider<GemsWalletData?> gemsWalletProvider =
    StreamProvider<GemsWalletData?>((ref) {
      final profile = ref.watch(activeProfileProvider).valueOrNull;
      if (profile == null) {
        return Stream<GemsWalletData?>.value(null);
      }
      return ref.watch(gamificationDaoProvider).watchGemsWallet(profile.id);
    });

/// Streams the active learner's [StreakDay] history.
final StreamProvider<List<StreakDay>> streakDaysStreamProvider =
    StreamProvider<List<StreakDay>>((ref) {
      final profile = ref.watch(activeProfileProvider).valueOrNull;
      if (profile == null) {
        return Stream<List<StreakDay>>.value(const <StreakDay>[]);
      }
      return ref.watch(gamificationDaoProvider).watchStreakDays(profile.id);
    });

/// Computes live [StreakState] from [streakDaysStreamProvider] and
/// [gemsWalletProvider] via [StreakEngine].
final Provider<AsyncValue<StreakState>> streakStateProvider =
    Provider<AsyncValue<StreakState>>((ref) {
      final rowsAsync = ref.watch(streakDaysStreamProvider);
      final wallet = ref.watch(gemsWalletProvider).valueOrNull;
      final nowLocal = ref.watch(gamificationClockProvider)();
      final nowUtc = nowLocal.toUtc();
      const engine = StreakEngine();

      return rowsAsync.whenData((rows) {
        final raw = buildStreakStateFromRows(
          rows: rows,
          nowLocal: nowLocal,
          freezesAvailable: wallet?.freezesAvailable ?? 0,
          weekendAmuletActive: wallet?.weekendAmulet ?? false,
        );
        return engine.evaluateStatus(raw, nowLocal, nowUtc);
      });
    });

/// Builds a [StreakState] summary from persisted [StreakDay] rows.
StreakState buildStreakStateFromRows({
  required List<StreakDay> rows,
  required DateTime nowLocal,
  required int freezesAvailable,
  required bool weekendAmuletActive,
}) {
  final activeDates = <String>{
    for (final row in rows)
      if (row.xpEarned > 0 || row.lessonsCount > 0 || row.usedFreeze)
        row.localDate,
  };
  if (activeDates.isEmpty) {
    return StreakState(
      freezesAvailable: freezesAvailable,
      weekendAmuletActive: weekendAmuletActive,
    );
  }

  final sortedDates = activeDates.toList()..sort();
  final lastActiveLocalDate = sortedDates.last;
  final todayKey = StreakEngine.formatLocalDate(nowLocal);
  final activeToday = activeDates.contains(todayKey);

  var cursor = DateTime.utc(nowLocal.year, nowLocal.month, nowLocal.day);
  if (!activeToday) {
    cursor = cursor.subtract(const Duration(days: 1));
  }

  var currentStreak = 0;
  while (activeDates.contains(StreakEngine.formatLocalDate(cursor))) {
    currentStreak++;
    cursor = cursor.subtract(const Duration(days: 1));
  }

  var longest = currentStreak;
  var run = 0;
  DateTime? prevDate;
  for (final ymd in sortedDates) {
    final parsed = StreakEngine.parseLocalDate(ymd);
    if (parsed == null) {
      continue;
    }
    if (prevDate != null && parsed.difference(prevDate).inDays == 1) {
      run++;
    } else {
      run = 1;
    }
    longest = math.max(longest, run);
    prevDate = parsed;
  }

  return StreakState(
    currentStreak: currentStreak,
    longestStreak: longest,
    lastActiveLocalDate: lastActiveLocalDate,
    freezesAvailable: freezesAvailable,
    weekendAmuletActive: weekendAmuletActive,
  );
}

/// View model pairing a daily [Quest] with the learner's progress and claim state.
final class DailyQuestView extends Equatable {
  const DailyQuestView({
    required this.id,
    required this.type,
    required this.titleEn,
    required this.titleUr,
    required this.target,
    required this.gemReward,
    required this.progress,
    required this.claimed,
  });

  final String id;
  final String type;
  final String titleEn;
  final String titleUr;
  final int target;
  final int gemReward;
  final int progress;
  final bool claimed;

  bool get isCompleted => progress >= target;
  bool get canClaim => isCompleted && !claimed;
  double get progress01 =>
      target <= 0 ? 1 : (progress / target).clamp(0, 1).toDouble();

  @override
  List<Object?> get props => <Object?>[
    id,
    type,
    titleEn,
    titleUr,
    target,
    gemReward,
    progress,
    claimed,
  ];
}

/// Progress snapshot for the Monthly Challenge badge.
final class MonthlyChallengeProgress extends Equatable {
  const MonthlyChallengeProgress({
    required this.year,
    required this.month,
    required this.completedCount,
    required this.targetCount,
  });

  final int year;
  final int month;
  final int completedCount;
  final int targetCount;

  double get progress01 => targetCount <= 0
      ? 1
      : (completedCount / targetCount).clamp(0, 1).toDouble();

  bool get isCompleted => completedCount >= targetCount;

  @override
  List<Object?> get props => <Object?>[
    year,
    month,
    completedCount,
    targetCount,
  ];
}

/// Seeds today's deterministic 3 quests if absent and streams them.
final StreamProvider<List<Quest>> todaysQuestsStreamProvider =
    StreamProvider<List<Quest>>((ref) async* {
      final dao = ref.watch(gamificationDaoProvider);
      final nowLocal = ref.watch(gamificationClockProvider)();
      final todayKey = StreakEngine.formatLocalDate(nowLocal);
      await ensureDailyQuestsSeeded(dao, todayKey);
      yield* dao.watchQuestsForDate(todayKey);
    });

/// Streams all [QuestProgressEntry] rows for the active profile.
final StreamProvider<List<QuestProgressEntry>> questProgressStreamProvider =
    StreamProvider<List<QuestProgressEntry>>((ref) {
      final profile = ref.watch(activeProfileProvider).valueOrNull;
      if (profile == null) {
        return Stream<List<QuestProgressEntry>>.value(
          const <QuestProgressEntry>[],
        );
      }
      return ref
          .watch(gamificationDaoProvider)
          .watchQuestProgressForProfile(profile.id);
    });

/// Combines today's 3 deterministic quests with the active profile's progress.
final Provider<AsyncValue<List<DailyQuestView>>> dailyQuestsProvider =
    Provider<AsyncValue<List<DailyQuestView>>>((ref) {
      final questsAsync = ref.watch(todaysQuestsStreamProvider);
      final progressAsync = ref.watch(questProgressStreamProvider);

      return questsAsync.whenData((quests) {
        final entries =
            progressAsync.valueOrNull ?? const <QuestProgressEntry>[];
        final byQuestId = <String, QuestProgressEntry>{
          for (final entry in entries) entry.questId: entry,
        };

        return <DailyQuestView>[
          for (final quest in quests)
            DailyQuestView(
              id: quest.id,
              type: quest.type,
              titleEn: L10nMap.resolve(quest.titleJson, 'en'),
              titleUr: L10nMap.resolve(quest.titleJson, 'ur'),
              target: quest.target,
              gemReward: quest.gemReward,
              progress: byQuestId[quest.id]?.progress ?? 0,
              claimed: byQuestId[quest.id]?.claimed ?? false,
            ),
        ];
      });
    });

/// Live monthly challenge badge progress computed from claimed/completed quests.
final Provider<AsyncValue<MonthlyChallengeProgress>> monthlyChallengeProvider =
    Provider<AsyncValue<MonthlyChallengeProgress>>((ref) {
      final progressAsync = ref.watch(questProgressStreamProvider);
      final nowLocal = ref.watch(gamificationClockProvider)();
      final monthPrefix =
          '${nowLocal.year.toString().padLeft(4, '0')}-'
          '${nowLocal.month.toString().padLeft(2, '0')}-';
      const engine = QuestsEngine();
      final target = engine.monthlyChallengeTarget(
        nowLocal.year,
        nowLocal.month,
      );

      return progressAsync.whenData((entries) {
        final completed = entries
            .where((e) => e.questId.startsWith(monthPrefix) && e.claimed)
            .length;
        return MonthlyChallengeProgress(
          year: nowLocal.year,
          month: nowLocal.month,
          completedCount: completed,
          targetCount: target,
        );
      });
    });

/// Idempotently seeds 3 deterministic quests for [localDateKey] (`YYYY-MM-DD`).
Future<void> ensureDailyQuestsSeeded(
  GamificationDao dao,
  String localDateKey,
) async {
  final existing = await dao.getQuestsForDate(localDateKey);
  if (existing.length >= QuestsEngine.dailyQuestCount) {
    return;
  }
  const engine = QuestsEngine();
  final generated = engine.generateDailyQuests(localDateKey);
  await dao.upsertQuests(<QuestsCompanion>[
    for (final def in generated)
      QuestsCompanion.insert(
        id: '${localDateKey}_${def.id}',
        localDate: localDateKey,
        type: def.type.name,
        titleJson: jsonEncode(<String, String>{
          'en': def.title,
          'ur': def.titleUr,
        }),
        target: def.target,
        gemReward: def.gemReward,
      ),
  ]);
}

/// Live weekly league leaderboard snapshot for [LeagueScreen].
final class LeagueStandingsSnapshot extends Equatable {
  const LeagueStandingsSnapshot({
    required this.weekId,
    required this.tier,
    required this.weeklyXp,
    required this.timeRemaining,
    required this.participants,
    required this.currentUserRank,
    required this.currentUserZone,
    this.pendingResult,
  });

  final String weekId;
  final LeagueTier tier;
  final int weeklyXp;
  final Duration timeRemaining;
  final List<LeagueParticipant> participants;
  final int currentUserRank;
  final LeagueZone currentUserZone;
  final LeagueWeekResult? pendingResult;

  @override
  List<Object?> get props => <Object?>[
    weekId,
    tier,
    weeklyXp,
    timeRemaining,
    participants,
    currentUserRank,
    currentUserZone,
    pendingResult,
  ];
}

/// Streams raw [LeagueStateData] for the active learner profile.
final StreamProvider<LeagueStateData?> leagueStateStreamProvider =
    StreamProvider<LeagueStateData?>((ref) {
      final profile = ref.watch(activeProfileProvider).valueOrNull;
      if (profile == null) {
        return Stream<LeagueStateData?>.value(null);
      }
      return ref.watch(gamificationDaoProvider).watchLeagueState(profile.id);
    });

/// Loads/generates 29 deterministic rivals, handles weekly rollover rewards,
/// and computes live 30-row standings from clock `weekProgress01`.
final FutureProvider<LeagueStandingsSnapshot?> leagueStandingsProvider =
    FutureProvider<LeagueStandingsSnapshot?>((ref) async {
      final profile = ref.watch(activeProfileProvider).valueOrNull;
      if (profile == null) {
        return null;
      }

      // Watch leagueStateStreamProvider so weekly XP changes & acknowledgements
      // immediately recompute standings.
      final streamedLeague = ref.watch(leagueStateStreamProvider).valueOrNull;
      final dao = ref.watch(gamificationDaoProvider);
      final nowLocal = ref.watch(gamificationClockProvider)();
      const simulator = LeagueSimulator();

      final currentWeekId = simulator.weekIdForDate(nowLocal);
      final mondayStart = DateTime(
        nowLocal.year,
        nowLocal.month,
        nowLocal.day - (nowLocal.weekday - 1),
      );
      final nextMonday = mondayStart.add(const Duration(days: 7));
      final totalWeekMinutes = const Duration(days: 7).inMinutes;
      final elapsedMinutes = nowLocal
          .difference(mondayStart)
          .inMinutes
          .clamp(0, totalWeekMinutes);
      final weekProgress01 = (elapsedMinutes / totalWeekMinutes)
          .clamp(0, 1)
          .toDouble();
      final timeRemaining = nextMonday.difference(nowLocal).isNegative
          ? Duration.zero
          : nextMonday.difference(nowLocal);

      var leagueState = streamedLeague ?? await dao.getLeagueState(profile.id);

      if (leagueState == null) {
        await dao.upsertLeagueState(
          LeagueStateCompanion.insert(
            profileId: profile.id,
            weekId: currentWeekId,
          ),
        );
        final generated = simulator.generateRivals(
          weekId: currentWeekId,
          tier: LeagueTier.bronze,
        );
        await dao.replaceLeagueRivals(
          profile.id,
          currentWeekId,
          _toRivalCompanions(profile.id, currentWeekId, generated),
        );
        leagueState = await dao.getLeagueState(profile.id);
      } else if (leagueState.weekId != currentWeekId) {
        final prevTierIndex = leagueState.tierIndex.clamp(
          0,
          LeagueTier.values.length - 1,
        );
        final prevTier = LeagueTier.values[prevTierIndex];
        final prevStandings = simulator.buildStandings(
          userName: profile.name,
          userWeeklyXp: leagueState.weeklyXp,
          tier: prevTier,
          weekId: leagueState.weekId,
          weekProgress01: 1,
        );
        final userEntry = prevStandings.firstWhere(
          (p) => p.isCurrentUser,
          orElse: () => prevStandings.last,
        );
        final result = simulator.resolveWeekEnd(
          currentTier: prevTier,
          finalRank: userEntry.rank,
          totalParticipants: prevStandings.length,
        );

        if (result.gemsReward > 0) {
          final wallet = await dao.getGemsWallet(profile.id);
          await dao.upsertGemsWallet(
            GemsWalletCompanion.insert(
              profileId: profile.id,
              balance: Value((wallet?.balance ?? 0) + result.gemsReward),
              ownedOutfitsJson: wallet != null
                  ? Value(wallet.ownedOutfitsJson)
                  : const Value.absent(),
              ownedThemesJson: wallet != null
                  ? Value(wallet.ownedThemesJson)
                  : const Value.absent(),
              freezesAvailable: wallet != null
                  ? Value(wallet.freezesAvailable)
                  : const Value.absent(),
              weekendAmulet: wallet != null
                  ? Value(wallet.weekendAmulet)
                  : const Value.absent(),
            ),
          );
        }

        final encodedResult = _encodeWeekResult(result);
        await dao.upsertLeagueState(
          LeagueStateCompanion.insert(
            profileId: profile.id,
            weekId: currentWeekId,
            tierIndex: Value(result.nextTier.index),
            weeklyXp: const Value(0),
            lastResultJson: Value(encodedResult),
          ),
        );

        final generated = simulator.generateRivals(
          weekId: currentWeekId,
          tier: result.nextTier,
        );
        await dao.replaceLeagueRivals(
          profile.id,
          currentWeekId,
          _toRivalCompanions(profile.id, currentWeekId, generated),
        );
        leagueState = await dao.getLeagueState(profile.id);
      }

      final tierIdx = (leagueState?.tierIndex ?? 0).clamp(
        0,
        LeagueTier.values.length - 1,
      );
      final tier = LeagueTier.values[tierIdx];
      final weeklyXp = leagueState?.weeklyXp ?? 0;

      var storedRivals = await dao.getLeagueRivals(profile.id, currentWeekId);
      if (storedRivals.length < LeagueSimulator.defaultRivalCount) {
        final generated = simulator.generateRivals(
          weekId: currentWeekId,
          tier: tier,
        );
        await dao.replaceLeagueRivals(
          profile.id,
          currentWeekId,
          _toRivalCompanions(profile.id, currentWeekId, generated),
        );
        storedRivals = await dao.getLeagueRivals(profile.id, currentWeekId);
      }

      final standings = _buildStandingsFromRivals(
        simulator: simulator,
        userName: profile.name,
        userWeeklyXp: weeklyXp,
        tier: tier,
        rivals: storedRivals,
        weekProgress01: weekProgress01,
      );

      final userRow = standings.firstWhere(
        (p) => p.isCurrentUser,
        orElse: () => standings.first,
      );

      return LeagueStandingsSnapshot(
        weekId: currentWeekId,
        tier: tier,
        weeklyXp: weeklyXp,
        timeRemaining: timeRemaining,
        participants: standings,
        currentUserRank: userRow.rank,
        currentUserZone: userRow.zone,
        pendingResult: _decodeWeekResult(leagueState?.lastResultJson),
      );
    });

List<LeagueRivalsCompanion> _toRivalCompanions(
  String profileId,
  String weekId,
  List<LeagueRivalProfile> rivals,
) {
  return <LeagueRivalsCompanion>[
    for (final rival in rivals)
      LeagueRivalsCompanion.insert(
        profileId: profileId,
        weekId: weekId,
        rivalId: rival.id,
        name: rival.name,
        avatarSeed: rival.avatarSeed,
        baseRate: rival.baseRate,
        burstSeed: rival.burstSeed,
      ),
  ];
}

List<LeagueParticipant> _buildStandingsFromRivals({
  required LeagueSimulator simulator,
  required String userName,
  required int userWeeklyXp,
  required LeagueTier tier,
  required List<LeagueRival> rivals,
  required double weekProgress01,
}) {
  final safeUserXp = math.max(0, userWeeklyXp);
  final userAvatarSeed = _fnv1a32('user|$userName') & 0xFFFFFF;
  final rawList = <_LeagueRowDraft>[
    _LeagueRowDraft(
      id: 'current_user',
      name: userName,
      avatarSeed: userAvatarSeed,
      xp: safeUserXp,
      isCurrentUser: true,
    ),
    for (final rival in rivals)
      _LeagueRowDraft(
        id: rival.rivalId,
        name: rival.name,
        avatarSeed: rival.avatarSeed,
        xp: simulator.computeRivalXp(
          baseRate: rival.baseRate,
          burstSeed: rival.burstSeed,
          tier: tier,
          weekProgress01: weekProgress01,
        ),
        isCurrentUser: false,
      ),
  ];

  rawList.sort((a, b) {
    final xpCmp = b.xp.compareTo(a.xp);
    if (xpCmp != 0) {
      return xpCmp;
    }
    if (a.isCurrentUser != b.isCurrentUser) {
      return a.isCurrentUser ? -1 : 1;
    }
    return a.id.compareTo(b.id);
  });

  final total = rawList.length;
  return List<LeagueParticipant>.generate(total, (index) {
    final rank = index + 1;
    final row = rawList[index];
    final zone = _zoneForRank(tier: tier, rank: rank, totalParticipants: total);
    return LeagueParticipant(
      id: row.id,
      name: row.name,
      avatarSeed: row.avatarSeed,
      xp: row.xp,
      isCurrentUser: row.isCurrentUser,
      rank: rank,
      zone: zone,
    );
  });
}

LeagueZone _zoneForRank({
  required LeagueTier tier,
  required int rank,
  required int totalParticipants,
}) {
  if (rank <= LeagueSimulator.promotionCutoff && tier != LeagueTier.diamond) {
    return LeagueZone.promotion;
  }
  if (rank > totalParticipants - LeagueSimulator.demotionCount &&
      tier != LeagueTier.bronze) {
    return LeagueZone.demotion;
  }
  return LeagueZone.safe;
}

int _fnv1a32(String input) {
  var hash = 0x811C9DC5;
  for (final unit in input.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash;
}

String _encodeWeekResult(LeagueWeekResult result) {
  return jsonEncode(<String, Object?>{
    'previous_tier': result.previousTier.index,
    'next_tier': result.nextTier.index,
    'final_rank': result.finalRank,
    'zone': result.zone.name,
    'gems_reward': result.gemsReward,
  });
}

LeagueWeekResult? _decodeWeekResult(String? raw) {
  if (raw == null || raw.trim().isEmpty) {
    return null;
  }
  final map = L10nMap.decodeJsonObject(raw);
  if (map.isEmpty) {
    return null;
  }
  final prevIdx = (map['previous_tier'] as num?)?.toInt() ?? 0;
  final nextIdx = (map['next_tier'] as num?)?.toInt() ?? 0;
  final finalRank = (map['final_rank'] as num?)?.toInt() ?? 1;
  final gemsReward = (map['gems_reward'] as num?)?.toInt() ?? 0;
  final zoneName = map['zone']?.toString() ?? 'safe';

  final zone = LeagueZone.values.firstWhere(
    (z) => z.name == zoneName,
    orElse: () => LeagueZone.safe,
  );

  return LeagueWeekResult(
    previousTier:
        LeagueTier.values[prevIdx.clamp(0, LeagueTier.values.length - 1)],
    nextTier: LeagueTier.values[nextIdx.clamp(0, LeagueTier.values.length - 1)],
    finalRank: finalRank,
    zone: zone,
    gemsReward: gemsReward,
  );
}

final class _LeagueRowDraft {
  const _LeagueRowDraft({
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

/// View model pairing an [AchievementDef] with unlock state & live progress.
final class AchievementView extends Equatable {
  const AchievementView({
    required this.def,
    required this.isUnlocked,
    required this.currentProgress,
    this.unlockedAt,
  });

  final AchievementDef def;
  final bool isUnlocked;
  final int currentProgress;
  final DateTime? unlockedAt;

  double get progress01 {
    if (isUnlocked) {
      return 1;
    }
    if (def.target <= 0) {
      return 0;
    }
    return (currentProgress / def.target).clamp(0, 1).toDouble();
  }

  @override
  List<Object?> get props => <Object?>[
    def,
    isUnlocked,
    currentProgress,
    unlockedAt,
  ];
}

/// Complete achievements summary for the active profile.
final class AchievementsSnapshot extends Equatable {
  const AchievementsSnapshot({
    required this.stats,
    required this.items,
    required this.unlockedCount,
    required this.totalCount,
  });

  final AchievementStats stats;
  final List<AchievementView> items;
  final int unlockedCount;
  final int totalCount;

  @override
  List<Object?> get props => <Object?>[stats, items, unlockedCount, totalCount];
}

/// Streams unlocked achievements for the active learner profile.
final StreamProvider<List<AchievementUnlocked>> unlockedAchievementsProvider =
    StreamProvider<List<AchievementUnlocked>>((ref) {
      final profile = ref.watch(activeProfileProvider).valueOrNull;
      if (profile == null) {
        return Stream<List<AchievementUnlocked>>.value(
          const <AchievementUnlocked>[],
        );
      }
      return ref
          .watch(gamificationDaoProvider)
          .watchAchievementsUnlocked(profile.id);
    });

/// Streams total lifetime XP for the active learner profile.
final StreamProvider<int> totalXpStreamProvider = StreamProvider<int>((ref) {
  final profile = ref.watch(activeProfileProvider).valueOrNull;
  if (profile == null) {
    return Stream<int>.value(0);
  }
  return ref.watch(gamificationDaoProvider).watchTotalXp(profile.id);
});

/// Computes unlocked + live progress across all 47 [AchievementsCatalog.all]
/// items from Drift tables.
final FutureProvider<AchievementsSnapshot> achievementsStateProvider =
    FutureProvider<AchievementsSnapshot>((ref) async {
      final profile = ref.watch(activeProfileProvider).valueOrNull;
      const catalog = AchievementsCatalog();

      if (profile == null) {
        const emptyStats = AchievementStats();
        return AchievementsSnapshot(
          stats: emptyStats,
          items: <AchievementView>[
            for (final def in AchievementsCatalog.all)
              AchievementView(def: def, isUnlocked: false, currentProgress: 0),
          ],
          unlockedCount: 0,
          totalCount: AchievementsCatalog.all.length,
        );
      }

      // Reactive triggers so achievement progress updates automatically.
      final unlockedRows =
          ref.watch(unlockedAchievementsProvider).valueOrNull ??
          await ref
              .read(gamificationDaoProvider)
              .getAchievementsUnlocked(profile.id);
      final totalXp =
          ref.watch(totalXpStreamProvider).valueOrNull ??
          await ref.read(gamificationDaoProvider).getTotalXp(profile.id);
      final streakState = ref.watch(streakStateProvider).valueOrNull;
      final leagueState = ref.watch(leagueStateStreamProvider).valueOrNull;

      final progressDao = ref.read(progressDaoProvider);
      final srsDao = ref.read(srsDaoProvider);
      final profileDao = ref.read(profileDaoProvider);
      final gamificationDao = ref.read(gamificationDaoProvider);

      final lessonProgress = await progressDao.getLessonProgressForProfile(
        profile.id,
      );
      final srsCards = await srsDao.getCardsForProfile(profile.id);
      final attempts = await progressDao.getRecentAttempts(
        profile.id,
        limit: 500,
      );
      final xpEvents = await gamificationDao.getXpEventsInRange(
        profile.id,
        '2000-01-01',
        '2099-12-31',
      );
      final contentDao = ref.read(contentDaoProvider);
      final lessonsCompleted = lessonProgress
          .where((p) => p.status == 'completed')
          .length;
      final perfectLessons = lessonProgress
          .where((p) => p.status == 'completed' && p.bestScore >= 100)
          .length;
      var crownsTotal = 0;
      for (final p in lessonProgress) {
        crownsTotal += p.crowns;
      }

      var speakingPassed = 0;
      var listeningPassed = 0;
      final correctExerciseIds = <String>{
        for (final a in attempts)
          if (a.correct) a.exerciseId,
      };
      if (correctExerciseIds.isNotEmpty) {
        for (final a in attempts) {
          if (!a.correct) {
            continue;
          }
          final ex = await contentDao.getExerciseById(a.exerciseId);
          if (ex == null) {
            continue;
          }
          if (ex.type == 'speaking') {
            speakingPassed++;
          } else if (ex.type == 'listening' || ex.type == 'tap_hear') {
            listeningPassed++;
          }
        }
      }

      final earlyDates = <String>{};
      final nightDates = <String>{};
      for (final ev in xpEvents) {
        final localHour = ev.earnedAt.toLocal().hour;
        if (localHour < 9) {
          earlyDates.add(ev.localDate);
        } else if (localHour >= 21) {
          nightDates.add(ev.localDate);
        }
      }

      final roleplaysRaw = await profileDao.getSetting(
        'roleplays_completed_${profile.id}',
      );
      final translatorsRaw = await profileDao.getSetting(
        'translators_used_${profile.id}',
      );

      final vocabLearned = srsCards.where((c) => c.itemType == 'vocab').length;
      final srsReviews = srsCards.fold<int>(0, (sum, c) => sum + c.repetitions);

      final stats = AchievementStats(
        currentStreak: streakState?.currentStreak ?? 0,
        longestStreak: streakState?.longestStreak ?? 0,
        lessonsCompleted: lessonsCompleted,
        perfectLessons: perfectLessons,
        vocabLearned: vocabLearned,
        totalXp: totalXp,
        speakingPassed: speakingPassed,
        listeningPassed: listeningPassed,
        srsReviews: srsReviews,
        leagueTierIndex: leagueState?.tierIndex ?? 0,
        roleplaysCompleted: int.tryParse(roleplaysRaw ?? '') ?? 0,
        earlyBirdSessions: earlyDates.length,
        nightOwlSessions: nightDates.length,
        crownsTotal: crownsTotal,
        translatorsUsed: int.tryParse(translatorsRaw ?? '') ?? 0,
      );

      final unlockedById = <String, AchievementUnlocked>{
        for (final row in unlockedRows) row.achievementId: row,
      };

      var unlockedCount = 0;
      final items = <AchievementView>[];
      for (final def in AchievementsCatalog.all) {
        final unlockedRow = unlockedById[def.id];
        final progress = catalog.progressFor(def, stats);
        final isUnlocked = unlockedRow != null || progress >= def.target;
        if (isUnlocked) {
          unlockedCount++;
        }
        items.add(
          AchievementView(
            def: def,
            isUnlocked: isUnlocked,
            currentProgress: progress.clamp(0, def.target),
            unlockedAt: unlockedRow?.unlockedAt,
          ),
        );
      }

      return AchievementsSnapshot(
        stats: stats,
        items: items,
        unlockedCount: unlockedCount,
        totalCount: AchievementsCatalog.all.length,
      );
    });

/// Provides [GamificationActions] for shop purchases, quest claims, and
/// league rollovers.
final Provider<GamificationActions> gamificationActionsProvider =
    Provider<GamificationActions>((ref) {
      return GamificationActions(ref);
    });

/// Controller encapsulating gem shop purchases, Bolt outfit/theme equipping,
/// daily quest reward claims, and weekly league result acknowledgement.
class GamificationActions {
  GamificationActions(this._ref);

  final Ref _ref;

  static const HeartsEngine _heartsEngine = HeartsEngine();

  String? _resolveProfileIdSync() {
    return _ref.read(activeProfileProvider).valueOrNull?.id ??
        _ref.read(activeProfileIdProvider);
  }

  Future<String?> _resolveProfileId() async {
    final syncId = _resolveProfileIdSync();
    if (syncId != null) {
      return syncId;
    }
    return _ref.read(profileDaoProvider).getActiveProfileId();
  }

  /// Purchases 1 Streak Freeze for 200 gems (max 2 equipped).
  Future<bool> buyStreakFreeze() async {
    final profileId = await _resolveProfileId();
    if (profileId == null) {
      return false;
    }
    final dao = _ref.read(gamificationDaoProvider);
    final wallet = await dao.getGemsWallet(profileId);
    final balance = wallet?.balance ?? 0;
    final currentFreezes = wallet?.freezesAvailable ?? 0;
    if (balance < ShopPrices.streakFreeze ||
        currentFreezes >= StreakEngine.maxFreezes) {
      return false;
    }

    await dao.upsertGemsWallet(
      GemsWalletCompanion.insert(
        profileId: profileId,
        balance: Value(balance - ShopPrices.streakFreeze),
        ownedOutfitsJson: wallet != null
            ? Value(wallet.ownedOutfitsJson)
            : const Value.absent(),
        ownedThemesJson: wallet != null
            ? Value(wallet.ownedThemesJson)
            : const Value.absent(),
        freezesAvailable: Value(currentFreezes + 1),
        weekendAmulet: wallet != null
            ? Value(wallet.weekendAmulet)
            : const Value.absent(),
      ),
    );
    return true;
  }

  /// Refills hearts to full (5/5) for 50 gems.
  Future<bool> buyHeartRefill() async {
    final profileId = await _resolveProfileId();
    if (profileId == null) {
      return false;
    }
    final dao = _ref.read(gamificationDaoProvider);
    final nowUtc = _ref.read(gamificationClockProvider)().toUtc();

    final wallet = await dao.getGemsWallet(profileId);
    final balance = wallet?.balance ?? 0;
    if (balance < ShopPrices.heartRefill) {
      return false;
    }

    final heartsRow = await dao.getHeartsState(profileId);
    final rawSnapshot = heartsRow == null
        ? HeartsSnapshot(
            hearts: HeartsEngine.defaultMaxHearts,
            lastRegenAtUtc: nowUtc,
          )
        : HeartsSnapshot(
            hearts: heartsRow.hearts,
            maxHearts: heartsRow.maxHearts,
            lastRegenAtUtc: heartsRow.lastRegenAt.toUtc(),
            isUnlimited: heartsRow.isUnlimited,
          );
    final liveSnapshot = _heartsEngine.computeCurrent(rawSnapshot, nowUtc);
    if (liveSnapshot.isFull) {
      return false;
    }

    final refilled = _heartsEngine.refillFull(liveSnapshot, nowUtc);
    await dao.upsertGemsWallet(
      GemsWalletCompanion.insert(
        profileId: profileId,
        balance: Value(balance - ShopPrices.heartRefill),
        ownedOutfitsJson: wallet != null
            ? Value(wallet.ownedOutfitsJson)
            : const Value.absent(),
        ownedThemesJson: wallet != null
            ? Value(wallet.ownedThemesJson)
            : const Value.absent(),
        freezesAvailable: wallet != null
            ? Value(wallet.freezesAvailable)
            : const Value.absent(),
        weekendAmulet: wallet != null
            ? Value(wallet.weekendAmulet)
            : const Value.absent(),
      ),
    );
    await dao.upsertHeartsState(
      HeartsStateCompanion.insert(
        profileId: profileId,
        hearts: Value(refilled.hearts),
        maxHearts: Value(refilled.maxHearts),
        lastRegenAt: Value(refilled.lastRegenAtUtc),
        isUnlimited: Value(refilled.isUnlimited),
      ),
    );
    return true;
  }

  /// Purchases the Weekend Amulet for 300 gems.
  Future<bool> buyWeekendAmulet() async {
    final profileId = await _resolveProfileId();
    if (profileId == null) {
      return false;
    }
    final dao = _ref.read(gamificationDaoProvider);
    final wallet = await dao.getGemsWallet(profileId);
    final balance = wallet?.balance ?? 0;
    if (balance < ShopPrices.weekendAmulet ||
        (wallet?.weekendAmulet ?? false)) {
      return false;
    }

    await dao.upsertGemsWallet(
      GemsWalletCompanion.insert(
        profileId: profileId,
        balance: Value(balance - ShopPrices.weekendAmulet),
        ownedOutfitsJson: wallet != null
            ? Value(wallet.ownedOutfitsJson)
            : const Value.absent(),
        ownedThemesJson: wallet != null
            ? Value(wallet.ownedThemesJson)
            : const Value.absent(),
        freezesAvailable: wallet != null
            ? Value(wallet.freezesAvailable)
            : const Value.absent(),
        weekendAmulet: const Value(true),
      ),
    );
    return true;
  }

  /// Purchases a Bolt [MascotOutfit] for [cost] gems and unlocks it.
  Future<bool> buyMascotOutfit(MascotOutfit outfit, int cost) async {
    final profileId = await _resolveProfileId();
    if (profileId == null) {
      return false;
    }
    final dao = _ref.read(gamificationDaoProvider);
    final wallet = await dao.getGemsWallet(profileId);
    final balance = wallet?.balance ?? 0;
    final owned = decodeOwnedOutfits(wallet?.ownedOutfitsJson);
    if (owned.contains(outfit.name)) {
      return false;
    }
    if (balance < cost) {
      return false;
    }

    final updatedOwned = <String>[...owned, outfit.name];
    await dao.upsertGemsWallet(
      GemsWalletCompanion.insert(
        profileId: profileId,
        balance: Value(balance - cost),
        ownedOutfitsJson: Value(jsonEncode(updatedOwned)),
        ownedThemesJson: wallet != null
            ? Value(wallet.ownedThemesJson)
            : const Value.absent(),
        freezesAvailable: wallet != null
            ? Value(wallet.freezesAvailable)
            : const Value.absent(),
        weekendAmulet: wallet != null
            ? Value(wallet.weekendAmulet)
            : const Value.absent(),
      ),
    );
    return true;
  }

  /// Equips an owned [MascotOutfit] on the active learner profile.
  Future<bool> equipMascotOutfit(MascotOutfit outfit) async {
    final profileId = await _resolveProfileId();
    if (profileId == null) {
      return false;
    }
    final dao = _ref.read(gamificationDaoProvider);
    final wallet = await dao.getGemsWallet(profileId);
    final owned = decodeOwnedOutfits(wallet?.ownedOutfitsJson);
    if (!owned.contains(outfit.name)) {
      return false;
    }

    await _ref
        .read(profileDaoProvider)
        .updateProfile(
          profileId,
          ProfilesCompanion(mascotOutfit: Value(outfit.name)),
        );
    return true;
  }

  /// Purchases an accent theme badge [themeId] for [cost] gems.
  Future<bool> buyThemeAccent(String themeId, int cost) async {
    final profileId = await _resolveProfileId();
    if (profileId == null) {
      return false;
    }
    final normalizedId = themeId.trim().toLowerCase();
    final dao = _ref.read(gamificationDaoProvider);
    final wallet = await dao.getGemsWallet(profileId);
    final balance = wallet?.balance ?? 0;
    final owned = decodeOwnedThemes(wallet?.ownedThemesJson);
    if (owned.contains(normalizedId) || balance < cost) {
      return false;
    }

    final updatedOwned = <String>[...owned, normalizedId];
    await dao.upsertGemsWallet(
      GemsWalletCompanion.insert(
        profileId: profileId,
        balance: Value(balance - cost),
        ownedOutfitsJson: wallet != null
            ? Value(wallet.ownedOutfitsJson)
            : const Value.absent(),
        ownedThemesJson: Value(jsonEncode(updatedOwned)),
        freezesAvailable: wallet != null
            ? Value(wallet.freezesAvailable)
            : const Value.absent(),
        weekendAmulet: wallet != null
            ? Value(wallet.weekendAmulet)
            : const Value.absent(),
      ),
    );
    await equipThemeAccent(normalizedId);
    return true;
  }

  /// Equips an owned accent theme [themeId] for the active profile.
  Future<bool> equipThemeAccent(String themeId) async {
    final profileId = await _resolveProfileId();
    if (profileId == null) {
      return false;
    }
    final normalizedId = themeId.trim().toLowerCase();
    final wallet = await _ref
        .read(gamificationDaoProvider)
        .getGemsWallet(profileId);
    final owned = decodeOwnedThemes(wallet?.ownedThemesJson);
    if (!owned.contains(normalizedId)) {
      return false;
    }
    await _ref
        .read(profileDaoProvider)
        .setSetting('selected_theme_$profileId', normalizedId);
    return true;
  }

  /// Claims a completed daily quest reward and credits gems to the wallet.
  ///
  /// Returns the gem reward credited, or `0` if the quest is incomplete or
  /// already claimed.
  Future<int> claimQuestReward(String questId) async {
    final profileId = await _resolveProfileId();
    if (profileId == null) {
      return 0;
    }
    final dao = _ref.read(gamificationDaoProvider);
    final nowLocal = _ref.read(gamificationClockProvider)();
    final todayKey = StreakEngine.formatLocalDate(nowLocal);

    final todaysQuests = await dao.getQuestsForDate(todayKey);
    Quest? targetQuest;
    for (final q in todaysQuests) {
      if (q.id == questId) {
        targetQuest = q;
        break;
      }
    }
    if (targetQuest == null) {
      return 0;
    }

    final progressRows = await dao.getQuestProgressForProfile(profileId);
    QuestProgressEntry? entry;
    for (final row in progressRows) {
      if (row.questId == questId) {
        entry = row;
        break;
      }
    }
    if (entry == null || entry.claimed || entry.progress < targetQuest.target) {
      return 0;
    }

    await dao.upsertQuestProgress(
      QuestProgressCompanion.insert(
        profileId: profileId,
        questId: questId,
        progress: Value(entry.progress),
        claimed: const Value(true),
        updatedAt: Value(nowLocal.toUtc()),
      ),
    );

    final wallet = await dao.getGemsWallet(profileId);
    await dao.upsertGemsWallet(
      GemsWalletCompanion.insert(
        profileId: profileId,
        balance: Value((wallet?.balance ?? 0) + targetQuest.gemReward),
        ownedOutfitsJson: wallet != null
            ? Value(wallet.ownedOutfitsJson)
            : const Value.absent(),
        ownedThemesJson: wallet != null
            ? Value(wallet.ownedThemesJson)
            : const Value.absent(),
        freezesAvailable: wallet != null
            ? Value(wallet.freezesAvailable)
            : const Value.absent(),
        weekendAmulet: wallet != null
            ? Value(wallet.weekendAmulet)
            : const Value.absent(),
      ),
    );

    return targetQuest.gemReward;
  }

  /// Dismisses the pending weekly league rollover result banner.
  Future<void> acknowledgeWeeklyLeagueResult() async {
    final profileId = await _resolveProfileId();
    if (profileId == null) {
      return;
    }
    final dao = _ref.read(gamificationDaoProvider);
    final current = await dao.getLeagueState(profileId);
    if (current == null || current.lastResultJson == null) {
      return;
    }

    await dao.upsertLeagueState(
      LeagueStateCompanion.insert(
        profileId: profileId,
        weekId: current.weekId,
        tierIndex: Value(current.tierIndex),
        weeklyXp: Value(current.weeklyXp),
        lastResultJson: const Value<String?>(null),
      ),
    );
  }

  /// Increments the local translator usage counter for achievement progress.
  Future<void> recordTranslatorUsed() async {
    final profileId = await _resolveProfileId();
    if (profileId == null) {
      return;
    }
    final profileDao = _ref.read(profileDaoProvider);
    final key = 'translators_used_$profileId';
    final raw = await profileDao.getSetting(key);
    final next = (int.tryParse(raw ?? '') ?? 0) + 1;
    await profileDao.setSetting(key, '$next');
  }
}
