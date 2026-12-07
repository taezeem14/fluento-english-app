import 'package:drift/drift.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/tables.dart';

part 'profile_dao.g.dart';

/// Data access object for local learner profiles and non-sensitive settings.
@DriftAccessor(tables: [Profiles, HeartsState, GemsWallet, AppSettings])
class ProfileDao extends DatabaseAccessor<AppDatabase> with _$ProfileDaoMixin {
  ProfileDao(super.attachedDatabase);

  /// Settings key tracking the currently active learner profile ID.
  static const String activeProfileKey = 'active_profile_id';

  /// Streams all learner profiles ordered by creation time.
  Stream<List<Profile>> watchAllProfiles() {
    return (select(
      profiles,
    )..orderBy([(t) => OrderingTerm.asc(t.createdAt)])).watch();
  }

  /// Fetches all learner profiles ordered by creation time.
  Future<List<Profile>> getAllProfiles() {
    return (select(
      profiles,
    )..orderBy([(t) => OrderingTerm.asc(t.createdAt)])).get();
  }

  /// Streams a single learner profile by [id].
  Stream<Profile?> watchProfile(String id) {
    return (select(
      profiles,
    )..where((t) => t.id.equals(id))).watchSingleOrNull();
  }

  /// Fetches a single learner profile by [id].
  Future<Profile?> getProfile(String id) {
    return (select(profiles)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  /// Creates a new profile along with default hearts state and gems wallet.
  Future<void> createProfile(
    ProfilesCompanion profile, {
    int initialHearts = 5,
    int initialGems = 0,
    bool setAsActive = false,
  }) async {
    await transaction(() async {
      await into(profiles).insert(profile);
      final profileId = profile.id.value;
      await into(heartsState).insert(
        HeartsStateCompanion.insert(
          profileId: profileId,
          hearts: Value(initialHearts),
          maxHearts: Value(initialHearts),
        ),
        mode: InsertMode.insertOrIgnore,
      );
      await into(gemsWallet).insert(
        GemsWalletCompanion.insert(
          profileId: profileId,
          balance: Value(initialGems),
        ),
        mode: InsertMode.insertOrIgnore,
      );
      if (setAsActive) {
        await setActiveProfileId(profileId);
      }
    });
  }

  /// Inserts or updates a profile row.
  Future<void> upsertProfile(ProfilesCompanion profile) {
    return into(profiles).insertOnConflictUpdate(profile);
  }

  /// Updates fields on an existing profile matching [id].
  Future<int> updateProfile(String id, ProfilesCompanion companion) {
    return (update(profiles)..where((t) => t.id.equals(id))).write(companion);
  }

  /// Deletes a profile and cascades to all per-profile child tables.
  Future<int> deleteProfile(String id) async {
    return transaction(() async {
      final activeId = await getActiveProfileId();
      if (activeId == id) {
        await deleteSetting(activeProfileKey);
      }
      return (delete(profiles)..where((t) => t.id.equals(id))).go();
    });
  }

  /// Streams a single setting value by [key].
  Stream<String?> watchSetting(String key) {
    return (select(appSettings)..where((t) => t.key.equals(key)))
        .watchSingleOrNull()
        .map((row) => row?.value);
  }

  /// Reads a single setting value by [key].
  Future<String?> getSetting(String key) async {
    final row = await (select(
      appSettings,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  /// Reads all non-sensitive settings as a map.
  Future<Map<String, String>> getAllSettings() async {
    final rows = await select(appSettings).get();
    return {for (final row in rows) row.key: row.value};
  }

  /// Inserts or updates a key/value setting.
  Future<void> setSetting(String key, String value) {
    return into(appSettings).insertOnConflictUpdate(
      AppSettingsCompanion.insert(key: key, value: value),
    );
  }

  /// Deletes a setting by [key].
  Future<int> deleteSetting(String key) {
    return (delete(appSettings)..where((t) => t.key.equals(key))).go();
  }

  /// Streams the currently selected profile ID, if any.
  Stream<String?> watchActiveProfileId() => watchSetting(activeProfileKey);

  /// Reads the currently selected profile ID, if any.
  Future<String?> getActiveProfileId() => getSetting(activeProfileKey);

  /// Sets the currently active profile ID.
  Future<void> setActiveProfileId(String profileId) {
    return setSetting(activeProfileKey, profileId);
  }
}
