import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/logging/app_logger.dart';

/// Thrown when a backup JSON payload is malformed or has an unsupported
/// `backup_version`.
class BackupFormatException implements Exception {
  const BackupFormatException(this.message);

  /// Description of why backup validation failed.
  final String message;

  @override
  String toString() => 'BackupFormatException: $message';
}

/// Summary of records restored by [BackupService.importJson].
class BackupImportResult {
  const BackupImportResult({
    required this.backupVersion,
    required this.profilesRestored,
    required this.lessonProgressRestored,
    required this.srsCardsRestored,
    required this.xpEventsRestored,
  });

  final int backupVersion;
  final int profilesRestored;
  final int lessonProgressRestored;
  final int srsCardsRestored;
  final int xpEventsRestored;
}

/// Local JSON backup, restore, and user-data reset service.
///
/// Exports all learner tables while excluding sensitive settings keys (such as
/// API keys or tokens). Restores atomically inside a SQLite transaction without
/// touching installed curriculum content packs.
class BackupService {
  BackupService(this._db, {AppLogger? logger, DateTime Function()? clock})
    : _logger = logger,
      _clock = clock ?? DateTime.now;

  /// Current version of the Fluento JSON backup schema.
  static const int currentBackupVersion = 1;

  final AppDatabase _db;
  final AppLogger? _logger;
  final DateTime Function() _clock;

  /// Returns `true` if [key] looks like a sensitive credential setting that
  /// must never be exported in plaintext backups.
  static bool isSensitiveSettingKey(String key) {
    final lower = key.toLowerCase();
    return lower.contains('api_key') ||
        lower.contains('apikey') ||
        lower.contains('api-key') ||
        lower.contains('secret') ||
        lower.contains('token') ||
        lower.contains('password') ||
        lower.contains('credential') ||
        lower.contains('private_key');
  }

  /// Exports all local user data as a formatted, versioned JSON string.
  Future<String> exportJson() async {
    final profiles = await _db.select(_db.profiles).get();
    final lessonProgress = await _db.select(_db.lessonProgress).get();
    final exerciseAttempts = await _db.select(_db.exerciseAttempts).get();
    final srsCards = await _db.select(_db.srsCards).get();
    final xpEvents = await _db.select(_db.xpEvents).get();
    final streakDays = await _db.select(_db.streakDays).get();
    final heartsState = await _db.select(_db.heartsState).get();
    final gemsWallet = await _db.select(_db.gemsWallet).get();
    final quests = await _db.select(_db.quests).get();
    final questProgress = await _db.select(_db.questProgress).get();
    final achievements = await _db.select(_db.achievementsUnlocked).get();
    final leagueState = await _db.select(_db.leagueState).get();
    final leagueRivals = await _db.select(_db.leagueRivals).get();
    final activeSessions = await _db.select(_db.activeLessonSessions).get();
    final issueReports = await _db.select(_db.issueReports).get();
    final settings = await _db.select(_db.appSettings).get();

    final safeSettings = settings
        .where((row) => !isSensitiveSettingKey(row.key))
        .toList();

    final payload = <String, Object?>{
      'app': 'fluento',
      'backup_version': currentBackupVersion,
      'exported_at': _clock().toUtc().toIso8601String(),
      'tables': <String, Object?>{
        'profiles': [
          for (final row in profiles)
            <String, Object?>{
              'id': row.id,
              'name': row.name,
              'avatar': row.avatar,
              'mascot_outfit': row.mascotOutfit,
              'native_language': row.nativeLanguage,
              'ui_language': row.uiLanguage,
              'daily_goal_xp': row.dailyGoalXp,
              'level_cefr': row.levelCefr,
              'onboarding_complete': row.onboardingComplete,
              'created_at': row.createdAt.toUtc().toIso8601String(),
            },
        ],
        'lesson_progress': [
          for (final row in lessonProgress)
            <String, Object?>{
              'profile_id': row.profileId,
              'lesson_id': row.lessonId,
              'status': row.status,
              'best_score': row.bestScore,
              'crowns': row.crowns,
              'attempts': row.attempts,
              'completed_at': row.completedAt?.toUtc().toIso8601String(),
              'last_practiced_at': row.lastPracticedAt
                  ?.toUtc()
                  .toIso8601String(),
            },
        ],
        'exercise_attempts': [
          for (final row in exerciseAttempts)
            <String, Object?>{
              'id': row.id,
              'profile_id': row.profileId,
              'exercise_id': row.exerciseId,
              'lesson_id': row.lessonId,
              'correct': row.correct,
              'response_ms': row.responseMs,
              'mistaken_tokens_json': row.mistakenTokensJson,
              'answered_at': row.answeredAt.toUtc().toIso8601String(),
            },
        ],
        'srs_cards': [
          for (final row in srsCards)
            <String, Object?>{
              'profile_id': row.profileId,
              'item_type': row.itemType,
              'item_id': row.itemId,
              'ease': row.ease,
              'interval_days': row.intervalDays,
              'repetitions': row.repetitions,
              'due_at': row.dueAt.toUtc().toIso8601String(),
              'lapses': row.lapses,
              'last_reviewed_at': row.lastReviewedAt?.toUtc().toIso8601String(),
            },
        ],
        'xp_events': [
          for (final row in xpEvents)
            <String, Object?>{
              'id': row.id,
              'profile_id': row.profileId,
              'source': row.source,
              'amount': row.amount,
              'earned_at': row.earnedAt.toUtc().toIso8601String(),
              'local_date': row.localDate,
            },
        ],
        'streak_days': [
          for (final row in streakDays)
            <String, Object?>{
              'profile_id': row.profileId,
              'local_date': row.localDate,
              'xp_earned': row.xpEarned,
              'lessons_count': row.lessonsCount,
              'used_freeze': row.usedFreeze,
            },
        ],
        'hearts_state': [
          for (final row in heartsState)
            <String, Object?>{
              'profile_id': row.profileId,
              'hearts': row.hearts,
              'max_hearts': row.maxHearts,
              'last_regen_at': row.lastRegenAt.toUtc().toIso8601String(),
              'is_unlimited': row.isUnlimited,
            },
        ],
        'gems_wallet': [
          for (final row in gemsWallet)
            <String, Object?>{
              'profile_id': row.profileId,
              'balance': row.balance,
              'owned_outfits_json': row.ownedOutfitsJson,
              'owned_themes_json': row.ownedThemesJson,
              'freezes_available': row.freezesAvailable,
              'weekend_amulet': row.weekendAmulet,
            },
        ],
        'quests': [
          for (final row in quests)
            <String, Object?>{
              'id': row.id,
              'local_date': row.localDate,
              'type': row.type,
              'title_json': row.titleJson,
              'target': row.target,
              'gem_reward': row.gemReward,
            },
        ],
        'quest_progress': [
          for (final row in questProgress)
            <String, Object?>{
              'profile_id': row.profileId,
              'quest_id': row.questId,
              'progress': row.progress,
              'claimed': row.claimed,
              'updated_at': row.updatedAt.toUtc().toIso8601String(),
            },
        ],
        'achievements_unlocked': [
          for (final row in achievements)
            <String, Object?>{
              'profile_id': row.profileId,
              'achievement_id': row.achievementId,
              'unlocked_at': row.unlockedAt.toUtc().toIso8601String(),
            },
        ],
        'league_state': [
          for (final row in leagueState)
            <String, Object?>{
              'profile_id': row.profileId,
              'week_id': row.weekId,
              'tier_index': row.tierIndex,
              'weekly_xp': row.weeklyXp,
              'last_result_json': row.lastResultJson,
            },
        ],
        'league_rivals': [
          for (final row in leagueRivals)
            <String, Object?>{
              'profile_id': row.profileId,
              'week_id': row.weekId,
              'rival_id': row.rivalId,
              'name': row.name,
              'avatar_seed': row.avatarSeed,
              'base_rate': row.baseRate,
              'burst_seed': row.burstSeed,
            },
        ],
        'active_lesson_sessions': [
          for (final row in activeSessions)
            <String, Object?>{
              'profile_id': row.profileId,
              'lesson_id': row.lessonId,
              'state_json': row.stateJson,
              'updated_at': row.updatedAt.toUtc().toIso8601String(),
            },
        ],
        'issue_reports': [
          for (final row in issueReports)
            <String, Object?>{
              'id': row.id,
              'profile_id': row.profileId,
              'lesson_id': row.lessonId,
              'exercise_id': row.exerciseId,
              'note': row.note,
              'created_at': row.createdAt.toUtc().toIso8601String(),
            },
        ],
        'app_settings': [
          for (final row in safeSettings)
            <String, Object?>{'key': row.key, 'value': row.value},
        ],
      },
    };

    _logger?.info(
      'Exported backup with ${profiles.length} profile(s) and '
      '${lessonProgress.length} progress row(s)',
      tag: 'BACKUP',
    );
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Validates [rawJson] and restores all user data atomically inside a
  /// transaction while keeping installed content packs intact.
  Future<BackupImportResult> importJson(String rawJson) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException catch (e) {
      throw BackupFormatException('Invalid JSON backup: ${e.message}');
    }

    if (decoded is! Map<Object?, Object?>) {
      throw const BackupFormatException('Backup root must be a JSON object.');
    }
    final root = _castMap(decoded);

    final backupVersion = root['backup_version'];
    if (backupVersion is! int || backupVersion != currentBackupVersion) {
      throw BackupFormatException(
        'Unsupported backup_version: $backupVersion '
        '(expected $currentBackupVersion).',
      );
    }

    final rawTables = root['tables'];
    if (rawTables is! Map<Object?, Object?>) {
      throw const BackupFormatException('Backup is missing the tables object.');
    }
    final tables = _castMap(rawTables);

    final profileRows = _readRowList(tables, 'profiles');
    final questRows = _readRowList(tables, 'quests');
    final lessonProgressRows = _readRowList(tables, 'lesson_progress');
    final attemptRows = _readRowList(tables, 'exercise_attempts');
    final srsRows = _readRowList(tables, 'srs_cards');
    final xpRows = _readRowList(tables, 'xp_events');
    final streakRows = _readRowList(tables, 'streak_days');
    final heartsRows = _readRowList(tables, 'hearts_state');
    final gemsRows = _readRowList(tables, 'gems_wallet');
    final questProgressRows = _readRowList(tables, 'quest_progress');
    final achievementRows = _readRowList(tables, 'achievements_unlocked');
    final leagueStateRows = _readRowList(tables, 'league_state');
    final leagueRivalRows = _readRowList(tables, 'league_rivals');
    final activeSessionRows = _readRowList(tables, 'active_lesson_sessions');
    final issueReportRows = _readRowList(tables, 'issue_reports');
    final settingsRows = _readRowList(tables, 'app_settings');

    var restoredProgressCount = 0;

    await _db.transaction(() async {
      await _deleteAllUserTables();

      final existingLessonIds = (await _db.select(_db.lessons).get())
          .map((lesson) => lesson.id)
          .toSet();

      await _db.batch((b) {
        for (final row in profileRows) {
          b.insert(
            _db.profiles,
            ProfilesCompanion.insert(
              id: _reqString(row, 'id'),
              name: _reqString(row, 'name'),
              avatar: Value(_optString(row, 'avatar') ?? 'bolt_blue'),
              mascotOutfit: Value(
                _optString(row, 'mascot_outfit') ?? 'default',
              ),
              nativeLanguage: Value(_optString(row, 'native_language') ?? 'ur'),
              uiLanguage: Value(_optString(row, 'ui_language') ?? 'en'),
              dailyGoalXp: Value(_optInt(row, 'daily_goal_xp') ?? 20),
              levelCefr: Value(_optString(row, 'level_cefr') ?? 'A1'),
              onboardingComplete: Value(
                _optBool(row, 'onboarding_complete') ?? false,
              ),
              createdAt: Value(_reqDateTime(row, 'created_at')),
            ),
          );
        }

        for (final row in questRows) {
          b.insert(
            _db.quests,
            QuestsCompanion.insert(
              id: _reqString(row, 'id'),
              localDate: _reqString(row, 'local_date'),
              type: _reqString(row, 'type'),
              titleJson: _reqString(row, 'title_json'),
              target: _reqInt(row, 'target'),
              gemReward: _reqInt(row, 'gem_reward'),
            ),
          );
        }

        for (final row in lessonProgressRows) {
          final lessonId = _reqString(row, 'lesson_id');
          if (!existingLessonIds.contains(lessonId)) {
            _logger?.warning(
              'Skipping progress restore for uninstalled lesson $lessonId',
              tag: 'BACKUP',
            );
            continue;
          }
          restoredProgressCount++;
          b.insert(
            _db.lessonProgress,
            LessonProgressCompanion.insert(
              profileId: _reqString(row, 'profile_id'),
              lessonId: lessonId,
              status: Value(_optString(row, 'status') ?? 'locked'),
              bestScore: Value(_optInt(row, 'best_score') ?? 0),
              crowns: Value(_optInt(row, 'crowns') ?? 0),
              attempts: Value(_optInt(row, 'attempts') ?? 0),
              completedAt: Value(_optDateTime(row, 'completed_at')),
              lastPracticedAt: Value(_optDateTime(row, 'last_practiced_at')),
            ),
          );
        }

        for (final row in attemptRows) {
          final id = _optInt(row, 'id');
          b.insert(
            _db.exerciseAttempts,
            ExerciseAttemptsCompanion.insert(
              id: id == null ? const Value.absent() : Value(id),
              profileId: _reqString(row, 'profile_id'),
              exerciseId: _reqString(row, 'exercise_id'),
              lessonId: _reqString(row, 'lesson_id'),
              correct: _reqBool(row, 'correct'),
              responseMs: _reqInt(row, 'response_ms'),
              mistakenTokensJson: Value(
                _optString(row, 'mistaken_tokens_json') ?? '[]',
              ),
              answeredAt: Value(_reqDateTime(row, 'answered_at')),
            ),
          );
        }

        for (final row in srsRows) {
          b.insert(
            _db.srsCards,
            SrsCardsCompanion.insert(
              profileId: _reqString(row, 'profile_id'),
              itemType: _reqString(row, 'item_type'),
              itemId: _reqString(row, 'item_id'),
              ease: Value(_optDouble(row, 'ease') ?? 2.5),
              intervalDays: Value(_optInt(row, 'interval_days') ?? 0),
              repetitions: Value(_optInt(row, 'repetitions') ?? 0),
              dueAt: _reqDateTime(row, 'due_at'),
              lapses: Value(_optInt(row, 'lapses') ?? 0),
              lastReviewedAt: Value(_optDateTime(row, 'last_reviewed_at')),
            ),
          );
        }

        for (final row in xpRows) {
          final id = _optInt(row, 'id');
          b.insert(
            _db.xpEvents,
            XpEventsCompanion.insert(
              id: id == null ? const Value.absent() : Value(id),
              profileId: _reqString(row, 'profile_id'),
              source: _reqString(row, 'source'),
              amount: _reqInt(row, 'amount'),
              earnedAt: Value(_reqDateTime(row, 'earned_at')),
              localDate: _reqString(row, 'local_date'),
            ),
          );
        }

        for (final row in streakRows) {
          b.insert(
            _db.streakDays,
            StreakDaysCompanion.insert(
              profileId: _reqString(row, 'profile_id'),
              localDate: _reqString(row, 'local_date'),
              xpEarned: Value(_optInt(row, 'xp_earned') ?? 0),
              lessonsCount: Value(_optInt(row, 'lessons_count') ?? 0),
              usedFreeze: Value(_optBool(row, 'used_freeze') ?? false),
            ),
          );
        }

        for (final row in heartsRows) {
          b.insert(
            _db.heartsState,
            HeartsStateCompanion.insert(
              profileId: _reqString(row, 'profile_id'),
              hearts: Value(_optInt(row, 'hearts') ?? 5),
              maxHearts: Value(_optInt(row, 'max_hearts') ?? 5),
              lastRegenAt: Value(_reqDateTime(row, 'last_regen_at')),
              isUnlimited: Value(_optBool(row, 'is_unlimited') ?? false),
            ),
          );
        }

        for (final row in gemsRows) {
          b.insert(
            _db.gemsWallet,
            GemsWalletCompanion.insert(
              profileId: _reqString(row, 'profile_id'),
              balance: Value(_optInt(row, 'balance') ?? 0),
              ownedOutfitsJson: Value(
                _optString(row, 'owned_outfits_json') ?? '["default"]',
              ),
              ownedThemesJson: Value(
                _optString(row, 'owned_themes_json') ?? '["default"]',
              ),
              freezesAvailable: Value(_optInt(row, 'freezes_available') ?? 0),
              weekendAmulet: Value(_optBool(row, 'weekend_amulet') ?? false),
            ),
          );
        }

        for (final row in questProgressRows) {
          b.insert(
            _db.questProgress,
            QuestProgressCompanion.insert(
              profileId: _reqString(row, 'profile_id'),
              questId: _reqString(row, 'quest_id'),
              progress: Value(_optInt(row, 'progress') ?? 0),
              claimed: Value(_optBool(row, 'claimed') ?? false),
              updatedAt: Value(_reqDateTime(row, 'updated_at')),
            ),
          );
        }

        for (final row in achievementRows) {
          b.insert(
            _db.achievementsUnlocked,
            AchievementsUnlockedCompanion.insert(
              profileId: _reqString(row, 'profile_id'),
              achievementId: _reqString(row, 'achievement_id'),
              unlockedAt: Value(_reqDateTime(row, 'unlocked_at')),
            ),
          );
        }

        for (final row in leagueStateRows) {
          b.insert(
            _db.leagueState,
            LeagueStateCompanion.insert(
              profileId: _reqString(row, 'profile_id'),
              weekId: _reqString(row, 'week_id'),
              tierIndex: Value(_optInt(row, 'tier_index') ?? 0),
              weeklyXp: Value(_optInt(row, 'weekly_xp') ?? 0),
              lastResultJson: Value(_optString(row, 'last_result_json')),
            ),
          );
        }

        for (final row in leagueRivalRows) {
          b.insert(
            _db.leagueRivals,
            LeagueRivalsCompanion.insert(
              profileId: _reqString(row, 'profile_id'),
              weekId: _reqString(row, 'week_id'),
              rivalId: _reqString(row, 'rival_id'),
              name: _reqString(row, 'name'),
              avatarSeed: _reqInt(row, 'avatar_seed'),
              baseRate: _reqInt(row, 'base_rate'),
              burstSeed: _reqInt(row, 'burst_seed'),
            ),
          );
        }

        for (final row in activeSessionRows) {
          b.insert(
            _db.activeLessonSessions,
            ActiveLessonSessionsCompanion.insert(
              profileId: _reqString(row, 'profile_id'),
              lessonId: _reqString(row, 'lesson_id'),
              stateJson: _reqString(row, 'state_json'),
              updatedAt: Value(_reqDateTime(row, 'updated_at')),
            ),
          );
        }

        for (final row in issueReportRows) {
          final id = _optInt(row, 'id');
          b.insert(
            _db.issueReports,
            IssueReportsCompanion.insert(
              id: id == null ? const Value.absent() : Value(id),
              profileId: _reqString(row, 'profile_id'),
              lessonId: _reqString(row, 'lesson_id'),
              exerciseId: _reqString(row, 'exercise_id'),
              note: _reqString(row, 'note'),
              createdAt: Value(_reqDateTime(row, 'created_at')),
            ),
          );
        }

        for (final row in settingsRows) {
          final key = _reqString(row, 'key');
          if (isSensitiveSettingKey(key)) {
            continue;
          }
          b.insert(
            _db.appSettings,
            AppSettingsCompanion.insert(
              key: key,
              value: _reqString(row, 'value'),
            ),
          );
        }
      });
    });

    _logger?.info(
      'Imported backup v$backupVersion: ${profileRows.length} profile(s), '
      '$restoredProgressCount progress row(s), ${srsRows.length} SRS card(s)',
      tag: 'BACKUP',
    );

    return BackupImportResult(
      backupVersion: backupVersion,
      profilesRestored: profileRows.length,
      lessonProgressRestored: restoredProgressCount,
      srsCardsRestored: srsRows.length,
      xpEventsRestored: xpRows.length,
    );
  }

  /// Wipes all local user progress, profiles, and settings while keeping
  /// installed curriculum content packs completely intact.
  Future<void> resetAllUserData() async {
    await _db.transaction(_deleteAllUserTables);
    _logger?.info(
      'Reset all user progress tables (content packs preserved)',
      tag: 'BACKUP',
    );
  }

  Future<void> _deleteAllUserTables() async {
    await _db.delete(_db.activeLessonSessions).go();
    await _db.delete(_db.issueReports).go();
    await _db.delete(_db.leagueRivals).go();
    await _db.delete(_db.leagueState).go();
    await _db.delete(_db.achievementsUnlocked).go();
    await _db.delete(_db.questProgress).go();
    await _db.delete(_db.quests).go();
    await _db.delete(_db.gemsWallet).go();
    await _db.delete(_db.heartsState).go();
    await _db.delete(_db.streakDays).go();
    await _db.delete(_db.xpEvents).go();
    await _db.delete(_db.srsCards).go();
    await _db.delete(_db.exerciseAttempts).go();
    await _db.delete(_db.lessonProgress).go();
    await _db.delete(_db.appSettings).go();
    await _db.delete(_db.profiles).go();
  }

  static Map<String, Object?> _castMap(Map<Object?, Object?> raw) {
    return <String, Object?>{
      for (final entry in raw.entries) entry.key.toString(): entry.value,
    };
  }

  static List<Map<String, Object?>> _readRowList(
    Map<String, Object?> tables,
    String tableName,
  ) {
    final value = tables[tableName];
    if (value == null) {
      return const <Map<String, Object?>>[];
    }
    if (value is! List<Object?>) {
      throw BackupFormatException(
        'Table "$tableName" in backup must be a JSON array.',
      );
    }
    final result = <Map<String, Object?>>[];
    for (final item in value) {
      if (item is! Map<Object?, Object?>) {
        throw BackupFormatException(
          'Row inside table "$tableName" must be a JSON object.',
        );
      }
      result.add(_castMap(item));
    }
    return result;
  }

  static String _reqString(Map<String, Object?> row, String key) {
    final value = row[key];
    if (value is! String) {
      throw BackupFormatException('Missing or invalid string field "$key".');
    }
    return value;
  }

  static String? _optString(Map<String, Object?> row, String key) {
    final value = row[key];
    if (value == null) {
      return null;
    }
    if (value is! String) {
      throw BackupFormatException('Invalid string field "$key".');
    }
    return value;
  }

  static int _reqInt(Map<String, Object?> row, String key) {
    final value = _optInt(row, key);
    if (value == null) {
      throw BackupFormatException('Missing or invalid integer field "$key".');
    }
    return value;
  }

  static int? _optInt(Map<String, Object?> row, String key) {
    final value = row[key];
    if (value == null) {
      return null;
    }
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    throw BackupFormatException('Invalid integer field "$key".');
  }

  static double? _optDouble(Map<String, Object?> row, String key) {
    final value = row[key];
    if (value == null) {
      return null;
    }
    if (value is num) {
      return value.toDouble();
    }
    throw BackupFormatException('Invalid numeric field "$key".');
  }

  static bool _reqBool(Map<String, Object?> row, String key) {
    final value = _optBool(row, key);
    if (value == null) {
      throw BackupFormatException('Missing or invalid boolean field "$key".');
    }
    return value;
  }

  static bool? _optBool(Map<String, Object?> row, String key) {
    final value = row[key];
    if (value == null) {
      return null;
    }
    if (value is bool) {
      return value;
    }
    throw BackupFormatException('Invalid boolean field "$key".');
  }

  static DateTime _reqDateTime(Map<String, Object?> row, String key) {
    final value = _optDateTime(row, key);
    if (value == null) {
      throw BackupFormatException('Missing or invalid timestamp field "$key".');
    }
    return value;
  }

  static DateTime? _optDateTime(Map<String, Object?> row, String key) {
    final raw = _optString(row, key);
    if (raw == null) {
      return null;
    }
    try {
      return DateTime.parse(raw);
    } on FormatException catch (e) {
      throw BackupFormatException(
        'Invalid ISO-8601 timestamp for "$key": ${e.message}',
      );
    }
  }
}
