import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/backup_service.dart';
import 'package:fluento/core/database/content_seed_service.dart';
import 'package:fluento/core/database/daos/content_dao.dart';
import 'package:fluento/core/database/daos/gamification_dao.dart';
import 'package:fluento/core/database/daos/profile_dao.dart';
import 'package:fluento/core/database/daos/progress_dao.dart';
import 'package:fluento/core/database/daos/srs_dao.dart';
import 'package:fluento/core/logging/app_logger.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provides the application rolling logger (override in `main.dart` with a
/// persistent directory once path_provider resolves).
final Provider<AppLogger> appLoggerProvider = Provider<AppLogger>((ref) {
  return AppLogger();
});

/// Provides the singleton local Drift [AppDatabase] and closes it on dispose.
final Provider<AppDatabase> appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.openDefault();
  ref.onDispose(db.close);
  return db;
});

/// Provides the idempotent [ContentSeedService] backed by [appDatabaseProvider].
final Provider<ContentSeedService> contentSeedServiceProvider =
    Provider<ContentSeedService>((ref) {
      final db = ref.watch(appDatabaseProvider);
      final logger = ref.watch(appLoggerProvider);
      return ContentSeedService(db, logger: logger);
    });

/// Provides the JSON [BackupService] backed by [appDatabaseProvider].
final Provider<BackupService> backupServiceProvider = Provider<BackupService>((
  ref,
) {
  final db = ref.watch(appDatabaseProvider);
  final logger = ref.watch(appLoggerProvider);
  return BackupService(db, logger: logger);
});

/// Provides [ProfileDao] from [appDatabaseProvider].
final Provider<ProfileDao> profileDaoProvider = Provider<ProfileDao>((ref) {
  return ref.watch(appDatabaseProvider).profileDao;
});

/// Provides [ContentDao] from [appDatabaseProvider].
final Provider<ContentDao> contentDaoProvider = Provider<ContentDao>((ref) {
  return ref.watch(appDatabaseProvider).contentDao;
});

/// Provides [ProgressDao] from [appDatabaseProvider].
final Provider<ProgressDao> progressDaoProvider = Provider<ProgressDao>((ref) {
  return ref.watch(appDatabaseProvider).progressDao;
});

/// Provides [GamificationDao] from [appDatabaseProvider].
final Provider<GamificationDao> gamificationDaoProvider =
    Provider<GamificationDao>((ref) {
      return ref.watch(appDatabaseProvider).gamificationDao;
    });

/// Provides [SrsDao] from [appDatabaseProvider].
final Provider<SrsDao> srsDaoProvider = Provider<SrsDao>((ref) {
  return ref.watch(appDatabaseProvider).srsDao;
});
