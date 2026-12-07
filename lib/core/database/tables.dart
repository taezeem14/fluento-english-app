import 'package:drift/drift.dart';

/// Local learner profiles (supports multiple offline profiles per device).
class Profiles extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get avatar => text().withDefault(const Constant('bolt_blue'))();
  TextColumn get mascotOutfit =>
      text().withDefault(const Constant('default'))();
  TextColumn get nativeLanguage => text().withDefault(const Constant('ur'))();
  TextColumn get uiLanguage => text().withDefault(const Constant('en'))();
  IntColumn get dailyGoalXp => integer().withDefault(const Constant(20))();
  TextColumn get levelCefr => text().withDefault(const Constant('A1'))();
  BoolColumn get onboardingComplete =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Top-level curriculum units seeded from versioned content packs.
class Units extends Table {
  TextColumn get id => text()();
  TextColumn get packId => text()();
  IntColumn get orderIndex => integer()();
  TextColumn get cefr => text()();
  TextColumn get titleJson => text()();
  TextColumn get subtitleJson => text().withDefault(const Constant('{}'))();
  TextColumn get guidebookJson => text().withDefault(const Constant('{}'))();
  TextColumn get accentColorHex =>
      text().withDefault(const Constant('#1CB0F6'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Skills belonging to a curriculum [Units] row.
class Skills extends Table {
  TextColumn get id => text()();
  TextColumn get unitId =>
      text().references(Units, #id, onDelete: KeyAction.cascade)();
  IntColumn get orderIndex => integer()();
  TextColumn get titleJson => text()();
  TextColumn get iconName => text().withDefault(const Constant('star'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Individual lessons grouped inside [Skills] and [Units].
class Lessons extends Table {
  TextColumn get id => text()();
  TextColumn get unitId =>
      text().references(Units, #id, onDelete: KeyAction.cascade)();
  TextColumn get skillId =>
      text().references(Skills, #id, onDelete: KeyAction.cascade)();
  IntColumn get orderIndex => integer()();
  TextColumn get titleJson => text()();
  TextColumn get objectivesJson => text().withDefault(const Constant('[]'))();
  TextColumn get grammarNoteJson => text().withDefault(const Constant('{}'))();
  IntColumn get xpReward => integer().withDefault(const Constant(10))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Ordered exercises belonging to a [Lessons] row.
class Exercises extends Table {
  TextColumn get id => text()();
  TextColumn get lessonId =>
      text().references(Lessons, #id, onDelete: KeyAction.cascade)();
  IntColumn get orderIndex => integer()();
  TextColumn get type => text()();
  TextColumn get promptJson => text()();
  TextColumn get payloadJson => text()();
  TextColumn get hintsJson => text().withDefault(const Constant('[]'))();
  TextColumn get explanationJson => text().withDefault(const Constant('{}'))();
  IntColumn get difficulty => integer().withDefault(const Constant(1))();
  TextColumn get tagsJson => text().withDefault(const Constant('[]'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Vocabulary dictionary items seeded from content packs.
class VocabItems extends Table {
  TextColumn get id => text()();
  TextColumn get packId => text()();
  TextColumn get word => text()();
  TextColumn get pos => text()();
  TextColumn get phonetic => text().withDefault(const Constant(''))();
  TextColumn get translationsJson => text()();
  TextColumn get exampleIdsJson => text().withDefault(const Constant('[]'))();
  TextColumn get cefr => text().withDefault(const Constant('A1'))();
  IntColumn get frequencyRank => integer().withDefault(const Constant(0))();
  TextColumn get imageAsset => text().nullable()();
  TextColumn get unitId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Parallel English-native example sentences seeded from content packs.
class Sentences extends Table {
  TextColumn get id => text()();
  TextColumn get packId => text()();
  TextColumn get english => text()();
  TextColumn get translationsJson => text()();
  TextColumn get audioHint => text().withDefault(const Constant(''))();
  IntColumn get difficulty => integer().withDefault(const Constant(1))();
  TextColumn get tagsJson => text().withDefault(const Constant('[]'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Per-profile completion and mastery progress for each lesson.
@DataClassName('LessonProgressEntry')
class LessonProgress extends Table {
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();
  TextColumn get lessonId =>
      text().references(Lessons, #id, onDelete: KeyAction.cascade)();
  TextColumn get status => text().withDefault(const Constant('locked'))();
  IntColumn get bestScore => integer().withDefault(const Constant(0))();
  IntColumn get crowns => integer().withDefault(const Constant(0))();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get completedAt => dateTime().nullable()();
  DateTimeColumn get lastPracticedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {profileId, lessonId};
}

/// Historical record of each exercise answer for analytics and mistake review.
class ExerciseAttempts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();
  TextColumn get exerciseId => text()();
  TextColumn get lessonId => text()();
  BoolColumn get correct => boolean()();
  IntColumn get responseMs => integer()();
  TextColumn get mistakenTokensJson =>
      text().withDefault(const Constant('[]'))();
  DateTimeColumn get answeredAt => dateTime().withDefault(currentDateAndTime)();
}

/// Spaced repetition (SM-2) review cards per profile and item.
class SrsCards extends Table {
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();
  TextColumn get itemType => text()();
  TextColumn get itemId => text()();
  RealColumn get ease => real().withDefault(const Constant(2.5))();
  IntColumn get intervalDays => integer().withDefault(const Constant(0))();
  IntColumn get repetitions => integer().withDefault(const Constant(0))();
  DateTimeColumn get dueAt => dateTime()();
  IntColumn get lapses => integer().withDefault(const Constant(0))();
  DateTimeColumn get lastReviewedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {profileId, itemType, itemId};
}

/// Ledger of earned XP events for charts, leagues, and daily goals.
class XpEvents extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();
  TextColumn get source => text()();
  IntColumn get amount => integer()();
  DateTimeColumn get earnedAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get localDate => text()();
}

/// Daily streak activity snapshots keyed by profile and local ISO date.
class StreakDays extends Table {
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();
  TextColumn get localDate => text()();
  IntColumn get xpEarned => integer().withDefault(const Constant(0))();
  IntColumn get lessonsCount => integer().withDefault(const Constant(0))();
  BoolColumn get usedFreeze => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {profileId, localDate};
}

/// Current hearts and regeneration timestamp for a profile.
@DataClassName('HeartsStateData')
class HeartsState extends Table {
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();
  IntColumn get hearts => integer().withDefault(const Constant(5))();
  IntColumn get maxHearts => integer().withDefault(const Constant(5))();
  DateTimeColumn get lastRegenAt =>
      dateTime().withDefault(currentDateAndTime)();
  BoolColumn get isUnlimited => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {profileId};
}

/// Gem balance, streak freezes, and owned cosmetic items for a profile.
@DataClassName('GemsWalletData')
class GemsWallet extends Table {
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();
  IntColumn get balance => integer().withDefault(const Constant(0))();
  TextColumn get ownedOutfitsJson =>
      text().withDefault(const Constant('["default"]'))();
  TextColumn get ownedThemesJson =>
      text().withDefault(const Constant('["default"]'))();
  IntColumn get freezesAvailable => integer().withDefault(const Constant(0))();
  BoolColumn get weekendAmulet =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {profileId};
}

/// Daily quests generated locally for a given date.
class Quests extends Table {
  TextColumn get id => text()();
  TextColumn get localDate => text()();
  TextColumn get type => text()();
  TextColumn get titleJson => text()();
  IntColumn get target => integer()();
  IntColumn get gemReward => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Per-profile progress toward each daily [Quests] item.
@DataClassName('QuestProgressEntry')
class QuestProgress extends Table {
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();
  TextColumn get questId =>
      text().references(Quests, #id, onDelete: KeyAction.cascade)();
  IntColumn get progress => integer().withDefault(const Constant(0))();
  BoolColumn get claimed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {profileId, questId};
}

/// Badges and achievements unlocked by a profile.
@DataClassName('AchievementUnlocked')
class AchievementsUnlocked extends Table {
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();
  TextColumn get achievementId => text()();
  DateTimeColumn get unlockedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {profileId, achievementId};
}

/// Offline weekly league tier and standing state per profile.
@DataClassName('LeagueStateData')
class LeagueState extends Table {
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();
  TextColumn get weekId => text()();
  IntColumn get tierIndex => integer().withDefault(const Constant(0))();
  IntColumn get weeklyXp => integer().withDefault(const Constant(0))();
  TextColumn get lastResultJson => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {profileId};
}

/// Deterministic offline bot rivals for a profile's weekly league group.
class LeagueRivals extends Table {
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();
  TextColumn get weekId => text()();
  TextColumn get rivalId => text()();
  TextColumn get name => text()();
  IntColumn get avatarSeed => integer()();
  IntColumn get baseRate => integer()();
  IntColumn get burstSeed => integer()();

  @override
  Set<Column<Object>> get primaryKey => {profileId, weekId, rivalId};
}

/// Non-sensitive application settings stored as key/value pairs.
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// Registry of installed content packs and their content hashes.
@DataClassName('ContentPackInstalled')
class ContentPacksInstalled extends Table {
  TextColumn get packId => text()();
  TextColumn get version => text()();
  IntColumn get schemaVersion => integer()();
  TextColumn get contentHash => text()();
  DateTimeColumn get installedAt =>
      dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {packId};
}

/// Exact mid-lesson snapshot persisted for crash/kill state restoration.
class ActiveLessonSessions extends Table {
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();
  TextColumn get lessonId => text()();
  TextColumn get stateJson => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {profileId};
}

/// Local "Report issue" flags submitted by learners during exercises.
class IssueReports extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get profileId => text()();
  TextColumn get lessonId => text()();
  TextColumn get exerciseId => text()();
  TextColumn get note => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}
