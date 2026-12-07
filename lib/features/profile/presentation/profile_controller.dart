import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/features/gamification/domain/streak_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

/// AppSettings key for the learner's selected [ThemeMode].
const String kThemeModeSettingKey = 'theme_mode';

/// AppSettings key for the learner's reduced-motion preference.
const String kReduceMotionSettingKey = 'reduce_motion';

/// Currently active learner profile ID stored in Riverpod state.
final StateProvider<String?> activeProfileIdProvider = StateProvider<String?>(
  (ref) => null,
);

/// Temporary UI language preview during onboarding before a profile is saved.
final StateProvider<String?> onboardingPreviewUiLanguageProvider =
    StateProvider<String?>((ref) => null);

/// Streams all local learner profiles ordered by creation time.
final StreamProvider<List<Profile>> allProfilesProvider =
    StreamProvider<List<Profile>>((ref) {
      return ref.watch(profileDaoProvider).watchAllProfiles();
    });

/// Resolves the currently active [Profile] from [allProfilesProvider] and
/// [activeProfileIdProvider].
final Provider<AsyncValue<Profile?>> activeProfileProvider =
    Provider<AsyncValue<Profile?>>((ref) {
      final profilesAsync = ref.watch(allProfilesProvider);
      final activeId = ref.watch(activeProfileIdProvider);

      return profilesAsync.whenData((profiles) {
        if (profiles.isEmpty) {
          return null;
        }
        if (activeId != null) {
          for (final profile in profiles) {
            if (profile.id == activeId) {
              return profile;
            }
          }
        }
        return profiles.first;
      });
    });

/// Effective UI language code (supports live preview during onboarding).
final Provider<String> effectiveUiLanguageProvider = Provider<String>((ref) {
  final preview = ref.watch(onboardingPreviewUiLanguageProvider);
  if (preview != null && preview.isNotEmpty) {
    return preview;
  }
  final activeProfile = ref.watch(activeProfileProvider).valueOrNull;
  return activeProfile?.uiLanguage ?? 'en';
});

/// Effective native instruction language code for the active learner.
final Provider<String> effectiveNativeLanguageProvider = Provider<String>((
  ref,
) {
  final activeProfile = ref.watch(activeProfileProvider).valueOrNull;
  return activeProfile?.nativeLanguage ?? 'ur';
});

/// Reactive app [ThemeMode], persisted under [kThemeModeSettingKey].
final StateProvider<ThemeMode> themeModeProvider = StateProvider<ThemeMode>(
  (ref) => ThemeMode.system,
);

/// Reactive reduce-motion preference, persisted under [kReduceMotionSettingKey].
final StateProvider<bool> reduceMotionProvider = StateProvider<bool>(
  (ref) => false,
);

/// Provides [ProfileActions] for mutating profiles, progress unlocks, and
/// persisted app settings.
final Provider<ProfileActions> profileActionsProvider =
    Provider<ProfileActions>((ref) {
      return ProfileActions(ref);
    });

/// Controller encapsulating profile lifecycle, onboarding completion,
/// CEFR placement unlocks, jump-ahead unlocks, and app settings persistence.
class ProfileActions {
  ProfileActions(this._ref);

  final Ref _ref;
  static const Uuid _uuid = Uuid();

  /// Loads persisted settings (`theme_mode`, `reduce_motion`,
  /// `active_profile_id`) from [AppSettings] into Riverpod state.
  Future<void> loadPersistedSettings() async {
    final profileDao = _ref.read(profileDaoProvider);
    final settings = await profileDao.getAllSettings();

    final savedTheme = settings[kThemeModeSettingKey];
    _ref.read(themeModeProvider.notifier).state = _decodeThemeMode(savedTheme);

    final savedReduceMotion = settings[kReduceMotionSettingKey];
    _ref.read(reduceMotionProvider.notifier).state =
        savedReduceMotion == 'true';

    final savedActiveId = settings['active_profile_id'];
    final profiles = await profileDao.getAllProfiles();
    if (profiles.isEmpty) {
      _ref.read(activeProfileIdProvider.notifier).state = null;
      return;
    }

    final hasSaved =
        savedActiveId != null && profiles.any((p) => p.id == savedActiveId);
    final resolvedId = hasSaved ? savedActiveId : profiles.first.id;
    _ref.read(activeProfileIdProvider.notifier).state = resolvedId;
    if (!hasSaved) {
      await profileDao.setActiveProfileId(resolvedId);
    }
  }

  /// Updates and persists [ThemeMode] under [kThemeModeSettingKey].
  Future<void> setThemeMode(ThemeMode mode) async {
    _ref.read(themeModeProvider.notifier).state = mode;
    await _ref
        .read(profileDaoProvider)
        .setSetting(kThemeModeSettingKey, mode.name);
  }

  /// Updates and persists the reduce-motion toggle under
  /// [kReduceMotionSettingKey].
  Future<void> setReduceMotion(bool enabled) async {
    _ref.read(reduceMotionProvider.notifier).state = enabled;
    await _ref
        .read(profileDaoProvider)
        .setSetting(kReduceMotionSettingKey, enabled ? 'true' : 'false');
  }

  /// Creates a new local learner profile with initial hearts and gems wallet,
  /// unlocks the first lesson, and optionally activates it.
  Future<Profile> createProfile({
    required String name,
    String nativeLanguage = 'ur',
    String uiLanguage = 'en',
    int dailyGoalXp = 20,
    String levelCefr = 'A1',
    bool onboardingComplete = false,
    bool setAsActive = true,
    String avatar = 'bolt_blue',
  }) async {
    final trimmedName = name.trim().isEmpty ? 'Learner' : name.trim();
    final id = 'prof_${_uuid.v4()}';
    final profileDao = _ref.read(profileDaoProvider);

    await profileDao.createProfile(
      ProfilesCompanion.insert(
        id: id,
        name: trimmedName,
        avatar: Value(avatar),
        nativeLanguage: Value(nativeLanguage),
        uiLanguage: Value(uiLanguage),
        dailyGoalXp: Value(dailyGoalXp),
        levelCefr: Value(levelCefr),
        onboardingComplete: Value(onboardingComplete),
      ),
      initialGems: 50,
      setAsActive: setAsActive,
    );

    await _ensureFirstLessonUnlocked(id);

    if (setAsActive) {
      _ref.read(activeProfileIdProvider.notifier).state = id;
      _ref.read(onboardingPreviewUiLanguageProvider.notifier).state = null;
    }

    final created = await profileDao.getProfile(id);
    if (created != null) {
      return created;
    }
    return Profile(
      id: id,
      name: trimmedName,
      avatar: avatar,
      mascotOutfit: 'default',
      nativeLanguage: nativeLanguage,
      uiLanguage: uiLanguage,
      dailyGoalXp: dailyGoalXp,
      levelCefr: levelCefr,
      onboardingComplete: onboardingComplete,
      createdAt: DateTime.now(),
    );
  }

  /// Switches the active learner profile on this device immediately.
  Future<void> switchProfile(String profileId) async {
    final profileDao = _ref.read(profileDaoProvider);
    await profileDao.setActiveProfileId(profileId);
    _ref.read(activeProfileIdProvider.notifier).state = profileId;
    _ref.read(onboardingPreviewUiLanguageProvider.notifier).state = null;
  }

  /// Marks onboarding complete for [profileId] and activates it.
  Future<void> completeOnboarding(String profileId) async {
    final profileDao = _ref.read(profileDaoProvider);
    await profileDao.updateProfile(
      profileId,
      const ProfilesCompanion(onboardingComplete: Value(true)),
    );
    await profileDao.setActiveProfileId(profileId);
    _ref.read(activeProfileIdProvider.notifier).state = profileId;
    _ref.read(onboardingPreviewUiLanguageProvider.notifier).state = null;
  }

  /// Updates the native and/or UI language for [profileId].
  Future<void> updateLanguages(
    String profileId, {
    String? nativeLanguage,
    String? uiLanguage,
  }) async {
    final companion = ProfilesCompanion(
      nativeLanguage: nativeLanguage != null
          ? Value(nativeLanguage)
          : const Value.absent(),
      uiLanguage: uiLanguage != null ? Value(uiLanguage) : const Value.absent(),
    );
    await _ref.read(profileDaoProvider).updateProfile(profileId, companion);
  }

  /// Updates the daily XP target for [profileId].
  Future<void> updateDailyGoal(String profileId, int dailyGoalXp) async {
    await _ref
        .read(profileDaoProvider)
        .updateProfile(
          profileId,
          ProfilesCompanion(dailyGoalXp: Value(dailyGoalXp)),
        );
  }

  /// Saves the learner's awarded [cefrCode] (`A1`–`B2`), marks onboarding
  /// complete, and unlocks all prior curriculum units.
  ///
  /// Returns the zero-based index of the learner's starting unit.
  Future<int> updateCefrAndUnlockUnits(
    String profileId, {
    required String cefrCode,
    int? startingUnitIndex,
  }) async {
    final normalizedCefr = cefrCode.trim().toUpperCase();
    final profileDao = _ref.read(profileDaoProvider);
    final contentDao = _ref.read(contentDaoProvider);
    final progressDao = _ref.read(progressDaoProvider);

    await profileDao.updateProfile(
      profileId,
      ProfilesCompanion(
        levelCefr: Value(normalizedCefr),
        onboardingComplete: const Value(true),
      ),
    );
    await profileDao.setActiveProfileId(profileId);
    _ref.read(activeProfileIdProvider.notifier).state = profileId;
    _ref.read(onboardingPreviewUiLanguageProvider.notifier).state = null;

    final units = await contentDao.getUnits();
    if (units.isEmpty) {
      return 0;
    }

    final targetIndex = _resolveStartingUnitIndex(
      units: units,
      cefrCode: normalizedCefr,
      hintIndex: startingUnitIndex,
    );

    final now = DateTime.now().toUtc();
    final existingProgress = await progressDao.getLessonProgressForProfile(
      profileId,
    );
    final existingByLesson = <String, LessonProgressEntry>{
      for (final entry in existingProgress) entry.lessonId: entry,
    };

    for (var i = 0; i < targetIndex; i++) {
      final unitLessons = await contentDao.getLessonsForUnit(units[i].id);
      for (final lesson in unitLessons) {
        final existing = existingByLesson[lesson.id];
        if (existing != null && existing.status == 'completed') {
          continue;
        }
        await progressDao.upsertLessonProgress(
          LessonProgressCompanion.insert(
            profileId: profileId,
            lessonId: lesson.id,
            status: const Value('completed'),
            bestScore: const Value(80),
            crowns: const Value(1),
            attempts: const Value(1),
            completedAt: Value(now),
            lastPracticedAt: Value(now),
          ),
        );
      }
    }

    final startUnitLessons = await contentDao.getLessonsForUnit(
      units[targetIndex].id,
    );
    if (startUnitLessons.isNotEmpty) {
      final firstLesson = startUnitLessons.first;
      final existing = existingByLesson[firstLesson.id];
      if (existing == null || existing.status == 'locked') {
        await progressDao.upsertLessonProgress(
          LessonProgressCompanion.insert(
            profileId: profileId,
            lessonId: firstLesson.id,
            status: const Value('available'),
          ),
        );
      }
    }

    return targetIndex;
  }

  /// Marks all lessons in units prior to [unitId] as completed and unlocks
  /// [unitId]'s first lesson after passing a Jump-Ahead test.
  Future<void> unlockUnitViaJumpAhead(String profileId, String unitId) async {
    final contentDao = _ref.read(contentDaoProvider);
    final progressDao = _ref.read(progressDaoProvider);
    final gamificationDao = _ref.read(gamificationDaoProvider);

    final units = await contentDao.getUnits();
    final targetIdx = units.indexWhere((u) => u.id == unitId);
    if (targetIdx < 0) {
      return;
    }

    final now = DateTime.now().toUtc();
    final existingProgress = await progressDao.getLessonProgressForProfile(
      profileId,
    );
    final existingByLesson = <String, LessonProgressEntry>{
      for (final entry in existingProgress) entry.lessonId: entry,
    };

    for (var i = 0; i < targetIdx; i++) {
      final unitLessons = await contentDao.getLessonsForUnit(units[i].id);
      for (final lesson in unitLessons) {
        final existing = existingByLesson[lesson.id];
        if (existing != null && existing.status == 'completed') {
          continue;
        }
        await progressDao.upsertLessonProgress(
          LessonProgressCompanion.insert(
            profileId: profileId,
            lessonId: lesson.id,
            status: const Value('completed'),
            bestScore: const Value(80),
            crowns: const Value(1),
            attempts: const Value(1),
            completedAt: Value(now),
            lastPracticedAt: Value(now),
          ),
        );
      }
    }

    final targetLessons = await contentDao.getLessonsForUnit(unitId);
    if (targetLessons.isNotEmpty) {
      final firstLesson = targetLessons.first;
      final existing = existingByLesson[firstLesson.id];
      if (existing == null || existing.status == 'locked') {
        await progressDao.upsertLessonProgress(
          LessonProgressCompanion.insert(
            profileId: profileId,
            lessonId: firstLesson.id,
            status: const Value('available'),
          ),
        );
      }
    }

    final todayKey = StreakEngine.formatLocalDate(DateTime.now());
    await gamificationDao.addXpEvent(
      XpEventsCompanion.insert(
        profileId: profileId,
        source: 'jump_ahead',
        amount: 25,
        localDate: todayKey,
      ),
    );
  }

  /// Deletes [profileId] and falls back to another local profile if present.
  Future<void> deleteProfile(String profileId) async {
    final profileDao = _ref.read(profileDaoProvider);
    await profileDao.deleteProfile(profileId);

    final remaining = await profileDao.getAllProfiles();
    if (remaining.isEmpty) {
      _ref.read(activeProfileIdProvider.notifier).state = null;
      return;
    }

    final nextId = remaining.first.id;
    await profileDao.setActiveProfileId(nextId);
    _ref.read(activeProfileIdProvider.notifier).state = nextId;
  }

  Future<void> _ensureFirstLessonUnlocked(String profileId) async {
    final contentDao = _ref.read(contentDaoProvider);
    final progressDao = _ref.read(progressDaoProvider);
    final units = await contentDao.getUnits();
    if (units.isEmpty) {
      return;
    }
    final firstUnitLessons = await contentDao.getLessonsForUnit(units.first.id);
    if (firstUnitLessons.isEmpty) {
      return;
    }
    await progressDao.upsertLessonProgress(
      LessonProgressCompanion.insert(
        profileId: profileId,
        lessonId: firstUnitLessons.first.id,
        status: const Value('available'),
      ),
    );
  }

  static int _resolveStartingUnitIndex({
    required List<Unit> units,
    required String cefrCode,
    int? hintIndex,
  }) {
    if (cefrCode == 'A1') {
      return 0;
    }
    final matchingIdx = units.indexWhere(
      (u) => u.cefr.toUpperCase() == cefrCode,
    );
    if (matchingIdx >= 0) {
      return matchingIdx;
    }
    if (hintIndex != null) {
      return math.min(math.max(hintIndex, 0), units.length - 1);
    }
    return 0;
  }

  static ThemeMode _decodeThemeMode(String? raw) {
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
      default:
        return ThemeMode.system;
    }
  }
}
