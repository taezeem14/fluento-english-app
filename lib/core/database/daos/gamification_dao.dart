import 'package:drift/drift.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/tables.dart';

part 'gamification_dao.g.dart';

/// Data access object for XP, streaks, hearts, gems, quests, achievements,
/// and offline weekly leagues.
@DriftAccessor(
  tables: [
    XpEvents,
    StreakDays,
    HeartsState,
    GemsWallet,
    Quests,
    QuestProgress,
    AchievementsUnlocked,
    LeagueState,
    LeagueRivals,
  ],
)
class GamificationDao extends DatabaseAccessor<AppDatabase>
    with _$GamificationDaoMixin {
  GamificationDao(super.attachedDatabase);

  // ---------------------------------------------------------------------------
  // XP Events
  // ---------------------------------------------------------------------------

  /// Appends an XP event and returns its row ID.
  Future<int> addXpEvent(XpEventsCompanion event) {
    return into(xpEvents).insert(event);
  }

  /// Streams the total lifetime XP earned by [profileId].
  Stream<int> watchTotalXp(String profileId) {
    final sumExp = xpEvents.amount.sum();
    final query = selectOnly(xpEvents)
      ..addColumns([sumExp])
      ..where(xpEvents.profileId.equals(profileId));
    return query.watchSingle().map((row) => row.read(sumExp) ?? 0);
  }

  /// Returns the total lifetime XP earned by [profileId].
  Future<int> getTotalXp(String profileId) async {
    final sumExp = xpEvents.amount.sum();
    final query = selectOnly(xpEvents)
      ..addColumns([sumExp])
      ..where(xpEvents.profileId.equals(profileId));
    final row = await query.getSingle();
    return row.read(sumExp) ?? 0;
  }

  /// Streams total XP earned by [profileId] on [localDate] (`YYYY-MM-DD`).
  Stream<int> watchXpForDate(String profileId, String localDate) {
    final sumExp = xpEvents.amount.sum();
    final query = selectOnly(xpEvents)
      ..addColumns([sumExp])
      ..where(
        xpEvents.profileId.equals(profileId) &
            xpEvents.localDate.equals(localDate),
      );
    return query.watchSingle().map((row) => row.read(sumExp) ?? 0);
  }

  /// Returns total XP earned by [profileId] on [localDate] (`YYYY-MM-DD`).
  Future<int> getXpForDate(String profileId, String localDate) async {
    final sumExp = xpEvents.amount.sum();
    final query = selectOnly(xpEvents)
      ..addColumns([sumExp])
      ..where(
        xpEvents.profileId.equals(profileId) &
            xpEvents.localDate.equals(localDate),
      );
    final row = await query.getSingle();
    return row.read(sumExp) ?? 0;
  }

  /// Streams all XP events for [profileId], newest first.
  Stream<List<XpEvent>> watchXpEvents(String profileId) {
    return (select(xpEvents)
          ..where((t) => t.profileId.equals(profileId))
          ..orderBy([(t) => OrderingTerm.desc(t.earnedAt)]))
        .watch();
  }

  /// Fetches XP events for [profileId] between [startLocalDate] and
  /// [endLocalDate] inclusive (`YYYY-MM-DD`).
  Future<List<XpEvent>> getXpEventsInRange(
    String profileId,
    String startLocalDate,
    String endLocalDate,
  ) {
    return (select(xpEvents)
          ..where(
            (t) =>
                t.profileId.equals(profileId) &
                t.localDate.isBiggerOrEqualValue(startLocalDate) &
                t.localDate.isSmallerOrEqualValue(endLocalDate),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.localDate)]))
        .get();
  }

  // ---------------------------------------------------------------------------
  // Streak Days
  // ---------------------------------------------------------------------------

  /// Streams all streak day snapshots for [profileId], ordered by date.
  Stream<List<StreakDay>> watchStreakDays(String profileId) {
    return (select(streakDays)
          ..where((t) => t.profileId.equals(profileId))
          ..orderBy([(t) => OrderingTerm.asc(t.localDate)]))
        .watch();
  }

  /// Fetches all streak day snapshots for [profileId], ordered by date.
  Future<List<StreakDay>> getStreakDays(String profileId) {
    return (select(streakDays)
          ..where((t) => t.profileId.equals(profileId))
          ..orderBy([(t) => OrderingTerm.asc(t.localDate)]))
        .get();
  }

  /// Inserts or updates a daily streak record.
  Future<void> upsertStreakDay(StreakDaysCompanion entry) {
    return into(streakDays).insertOnConflictUpdate(entry);
  }

  // ---------------------------------------------------------------------------
  // Hearts State
  // ---------------------------------------------------------------------------

  /// Streams the hearts state for [profileId].
  Stream<HeartsStateData?> watchHeartsState(String profileId) {
    return (select(
      heartsState,
    )..where((t) => t.profileId.equals(profileId))).watchSingleOrNull();
  }

  /// Fetches the hearts state for [profileId].
  Future<HeartsStateData?> getHeartsState(String profileId) {
    return (select(
      heartsState,
    )..where((t) => t.profileId.equals(profileId))).getSingleOrNull();
  }

  /// Inserts or updates hearts state for a profile.
  Future<void> upsertHeartsState(HeartsStateCompanion entry) {
    return into(heartsState).insertOnConflictUpdate(entry);
  }

  // ---------------------------------------------------------------------------
  // Gems Wallet
  // ---------------------------------------------------------------------------

  /// Streams the gems wallet for [profileId].
  Stream<GemsWalletData?> watchGemsWallet(String profileId) {
    return (select(
      gemsWallet,
    )..where((t) => t.profileId.equals(profileId))).watchSingleOrNull();
  }

  /// Fetches the gems wallet for [profileId].
  Future<GemsWalletData?> getGemsWallet(String profileId) {
    return (select(
      gemsWallet,
    )..where((t) => t.profileId.equals(profileId))).getSingleOrNull();
  }

  /// Inserts or updates gems wallet state for a profile.
  Future<void> upsertGemsWallet(GemsWalletCompanion entry) {
    return into(gemsWallet).insertOnConflictUpdate(entry);
  }

  // ---------------------------------------------------------------------------
  // Quests & Quest Progress
  // ---------------------------------------------------------------------------

  /// Inserts or updates a batch of daily quests.
  Future<void> upsertQuests(List<QuestsCompanion> entries) async {
    await batch((b) {
      for (final entry in entries) {
        b.insert(quests, entry, onConflict: DoUpdate((_) => entry));
      }
    });
  }

  /// Streams daily quests for [localDate] (`YYYY-MM-DD`).
  Stream<List<Quest>> watchQuestsForDate(String localDate) {
    return (select(quests)
          ..where((t) => t.localDate.equals(localDate))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .watch();
  }

  /// Fetches daily quests for [localDate] (`YYYY-MM-DD`).
  Future<List<Quest>> getQuestsForDate(String localDate) {
    return (select(quests)
          ..where((t) => t.localDate.equals(localDate))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
  }

  /// Streams all quest progress rows for [profileId].
  Stream<List<QuestProgressEntry>> watchQuestProgressForProfile(
    String profileId,
  ) {
    return (select(
      questProgress,
    )..where((t) => t.profileId.equals(profileId))).watch();
  }

  /// Fetches all quest progress rows for [profileId].
  Future<List<QuestProgressEntry>> getQuestProgressForProfile(
    String profileId,
  ) {
    return (select(
      questProgress,
    )..where((t) => t.profileId.equals(profileId))).get();
  }

  /// Inserts or updates a quest progress row.
  Future<void> upsertQuestProgress(QuestProgressCompanion entry) {
    return into(questProgress).insertOnConflictUpdate(entry);
  }

  // ---------------------------------------------------------------------------
  // Achievements
  // ---------------------------------------------------------------------------

  /// Streams unlocked achievements for [profileId].
  Stream<List<AchievementUnlocked>> watchAchievementsUnlocked(
    String profileId,
  ) {
    return (select(achievementsUnlocked)
          ..where((t) => t.profileId.equals(profileId))
          ..orderBy([(t) => OrderingTerm.desc(t.unlockedAt)]))
        .watch();
  }

  /// Fetches unlocked achievements for [profileId].
  Future<List<AchievementUnlocked>> getAchievementsUnlocked(String profileId) {
    return (select(achievementsUnlocked)
          ..where((t) => t.profileId.equals(profileId))
          ..orderBy([(t) => OrderingTerm.desc(t.unlockedAt)]))
        .get();
  }

  /// Unlocks an achievement idempotently (ignores if already unlocked).
  Future<void> unlockAchievement(AchievementsUnlockedCompanion entry) {
    return into(
      achievementsUnlocked,
    ).insert(entry, mode: InsertMode.insertOrIgnore);
  }

  // ---------------------------------------------------------------------------
  // Leagues & Bot Rivals
  // ---------------------------------------------------------------------------

  /// Streams the weekly league state for [profileId].
  Stream<LeagueStateData?> watchLeagueState(String profileId) {
    return (select(
      leagueState,
    )..where((t) => t.profileId.equals(profileId))).watchSingleOrNull();
  }

  /// Fetches the weekly league state for [profileId].
  Future<LeagueStateData?> getLeagueState(String profileId) {
    return (select(
      leagueState,
    )..where((t) => t.profileId.equals(profileId))).getSingleOrNull();
  }

  /// Inserts or updates the weekly league state for a profile.
  Future<void> upsertLeagueState(LeagueStateCompanion entry) {
    return into(leagueState).insertOnConflictUpdate(entry);
  }

  /// Streams deterministic league rivals for [profileId] and [weekId].
  Stream<List<LeagueRival>> watchLeagueRivals(String profileId, String weekId) {
    return (select(leagueRivals)
          ..where(
            (t) => t.profileId.equals(profileId) & t.weekId.equals(weekId),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.rivalId)]))
        .watch();
  }

  /// Fetches deterministic league rivals for [profileId] and [weekId].
  Future<List<LeagueRival>> getLeagueRivals(String profileId, String weekId) {
    return (select(leagueRivals)
          ..where(
            (t) => t.profileId.equals(profileId) & t.weekId.equals(weekId),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.rivalId)]))
        .get();
  }

  /// Replaces all league rivals for [profileId] and [weekId] atomically.
  Future<void> replaceLeagueRivals(
    String profileId,
    String weekId,
    List<LeagueRivalsCompanion> rivals,
  ) async {
    await transaction(() async {
      await (delete(leagueRivals)..where(
            (t) => t.profileId.equals(profileId) & t.weekId.equals(weekId),
          ))
          .go();
      await batch((b) {
        b.insertAll(leagueRivals, rivals);
      });
    });
  }
}
