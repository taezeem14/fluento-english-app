import 'package:drift/drift.dart';
import 'package:fluento/core/database/connection/connection.dart';
import 'package:fluento/core/database/daos/content_dao.dart';
import 'package:fluento/core/database/daos/gamification_dao.dart';
import 'package:fluento/core/database/daos/profile_dao.dart';
import 'package:fluento/core/database/daos/progress_dao.dart';
import 'package:fluento/core/database/daos/srs_dao.dart';
import 'package:fluento/core/database/tables.dart';

part 'app_database.g.dart';

/// Offline-first local SQLite database for Fluento backed by Drift.
@DriftDatabase(
  tables: [
    Profiles,
    Units,
    Skills,
    Lessons,
    Exercises,
    VocabItems,
    Sentences,
    LessonProgress,
    ExerciseAttempts,
    SrsCards,
    XpEvents,
    StreakDays,
    HeartsState,
    GemsWallet,
    Quests,
    QuestProgress,
    AchievementsUnlocked,
    LeagueState,
    LeagueRivals,
    AppSettings,
    ContentPacksInstalled,
    ActiveLessonSessions,
    IssueReports,
  ],
  daos: [ProfileDao, ContentDao, ProgressDao, GamificationDao, SrsDao],
)
class AppDatabase extends _$AppDatabase {
  /// Opens the default persistent SQLite database on device storage.
  AppDatabase.openDefault() : super(openDefaultConnection());

  /// Opens a database backed by a custom [QueryExecutor] (e.g. in-memory test).
  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createCustomIndexes();
    },
    onUpgrade: (m, from, to) async {
      await _createCustomIndexes();
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON;');
    },
  );

  Future<void> _createCustomIndexes() async {
    const indexStatements = <String>[
      'CREATE INDEX IF NOT EXISTS idx_units_pack_order ON units (pack_id, order_index);',
      'CREATE INDEX IF NOT EXISTS idx_skills_unit_order ON skills (unit_id, order_index);',
      'CREATE INDEX IF NOT EXISTS idx_lessons_skill_order ON lessons (skill_id, order_index);',
      'CREATE INDEX IF NOT EXISTS idx_lessons_unit_order ON lessons (unit_id, order_index);',
      'CREATE INDEX IF NOT EXISTS idx_exercises_lesson_order ON exercises (lesson_id, order_index);',
      'CREATE INDEX IF NOT EXISTS idx_vocab_word ON vocab_items (word);',
      'CREATE INDEX IF NOT EXISTS idx_vocab_pack ON vocab_items (pack_id);',
      'CREATE INDEX IF NOT EXISTS idx_vocab_unit ON vocab_items (unit_id);',
      'CREATE INDEX IF NOT EXISTS idx_vocab_cefr ON vocab_items (cefr);',
      'CREATE INDEX IF NOT EXISTS idx_sentences_pack ON sentences (pack_id);',
      'CREATE INDEX IF NOT EXISTS idx_sentences_difficulty ON sentences (difficulty);',
      'CREATE INDEX IF NOT EXISTS idx_lesson_progress_profile_status ON lesson_progress (profile_id, status);',
      'CREATE INDEX IF NOT EXISTS idx_exercise_attempts_profile_answered ON exercise_attempts (profile_id, answered_at);',
      'CREATE INDEX IF NOT EXISTS idx_exercise_attempts_profile_correct ON exercise_attempts (profile_id, correct);',
      'CREATE INDEX IF NOT EXISTS idx_srs_cards_profile_due ON srs_cards (profile_id, due_at);',
      'CREATE INDEX IF NOT EXISTS idx_xp_events_profile_date ON xp_events (profile_id, local_date);',
      'CREATE INDEX IF NOT EXISTS idx_quests_local_date ON quests (local_date);',
      'CREATE INDEX IF NOT EXISTS idx_issue_reports_profile ON issue_reports (profile_id, created_at);',
    ];

    for (final statement in indexStatements) {
      await customStatement(statement);
    }
  }
}
