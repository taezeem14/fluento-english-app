import 'package:drift/drift.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/tables.dart';

part 'progress_dao.g.dart';

/// Data access object for lesson progress, exercise attempts, active sessions,
/// and local exercise issue reports.
@DriftAccessor(
  tables: [
    LessonProgress,
    ExerciseAttempts,
    ActiveLessonSessions,
    IssueReports,
  ],
)
class ProgressDao extends DatabaseAccessor<AppDatabase>
    with _$ProgressDaoMixin {
  ProgressDao(super.attachedDatabase);

  /// Streams all lesson progress entries for [profileId].
  Stream<List<LessonProgressEntry>> watchLessonProgressForProfile(
    String profileId,
  ) {
    return (select(
      lessonProgress,
    )..where((t) => t.profileId.equals(profileId))).watch();
  }

  /// Fetches all lesson progress entries for [profileId].
  Future<List<LessonProgressEntry>> getLessonProgressForProfile(
    String profileId,
  ) {
    return (select(
      lessonProgress,
    )..where((t) => t.profileId.equals(profileId))).get();
  }

  /// Streams lesson progress for a specific [profileId] and [lessonId].
  Stream<LessonProgressEntry?> watchLessonProgress(
    String profileId,
    String lessonId,
  ) {
    return (select(lessonProgress)..where(
          (t) => t.profileId.equals(profileId) & t.lessonId.equals(lessonId),
        ))
        .watchSingleOrNull();
  }

  /// Fetches lesson progress for a specific [profileId] and [lessonId].
  Future<LessonProgressEntry?> getLessonProgress(
    String profileId,
    String lessonId,
  ) {
    return (select(lessonProgress)..where(
          (t) => t.profileId.equals(profileId) & t.lessonId.equals(lessonId),
        ))
        .getSingleOrNull();
  }

  /// Inserts or updates a lesson progress entry.
  Future<void> upsertLessonProgress(LessonProgressCompanion entry) {
    return into(lessonProgress).insertOnConflictUpdate(entry);
  }

  /// Records a single exercise attempt and returns its row ID.
  Future<int> recordExerciseAttempt(ExerciseAttemptsCompanion attempt) {
    return into(exerciseAttempts).insert(attempt);
  }

  /// Fetches recent exercise attempts for [profileId], newest first.
  Future<List<ExerciseAttempt>> getRecentAttempts(
    String profileId, {
    int limit = 100,
  }) {
    return (select(exerciseAttempts)
          ..where((t) => t.profileId.equals(profileId))
          ..orderBy([(t) => OrderingTerm.desc(t.answeredAt)])
          ..limit(limit))
        .get();
  }

  /// Streams recent exercise attempts for [profileId], newest first.
  Stream<List<ExerciseAttempt>> watchRecentAttempts(
    String profileId, {
    int limit = 100,
  }) {
    return (select(exerciseAttempts)
          ..where((t) => t.profileId.equals(profileId))
          ..orderBy([(t) => OrderingTerm.desc(t.answeredAt)])
          ..limit(limit))
        .watch();
  }

  /// Fetches incorrect exercise attempts for [profileId], newest first.
  Future<List<ExerciseAttempt>> getMistakenAttempts(
    String profileId, {
    int limit = 50,
  }) {
    return (select(exerciseAttempts)
          ..where(
            (t) => t.profileId.equals(profileId) & t.correct.equals(false),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.answeredAt)])
          ..limit(limit))
        .get();
  }

  /// Streams the active mid-lesson snapshot for [profileId], if present.
  Stream<ActiveLessonSession?> watchActiveLessonSession(String profileId) {
    return (select(
      activeLessonSessions,
    )..where((t) => t.profileId.equals(profileId))).watchSingleOrNull();
  }

  /// Reads the active mid-lesson snapshot for [profileId], if present.
  Future<ActiveLessonSession?> getActiveLessonSession(String profileId) {
    return (select(
      activeLessonSessions,
    )..where((t) => t.profileId.equals(profileId))).getSingleOrNull();
  }

  /// Saves or replaces the active mid-lesson snapshot for crash restoration.
  Future<void> saveActiveLessonSession(ActiveLessonSessionsCompanion session) {
    return into(activeLessonSessions).insertOnConflictUpdate(session);
  }

  /// Clears any saved mid-lesson snapshot for [profileId].
  Future<int> clearActiveLessonSession(String profileId) {
    return (delete(
      activeLessonSessions,
    )..where((t) => t.profileId.equals(profileId))).go();
  }

  /// Stores a local user issue report for an exercise.
  Future<int> reportIssue(IssueReportsCompanion report) {
    return into(issueReports).insert(report);
  }

  /// Fetches stored issue reports, optionally filtered by [profileId].
  Future<List<IssueReport>> getIssueReports({String? profileId}) {
    final stmt = select(issueReports);
    if (profileId != null) {
      stmt.where((t) => t.profileId.equals(profileId));
    }
    stmt.orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    return stmt.get();
  }
}
