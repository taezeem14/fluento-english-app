import 'package:drift/drift.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/tables.dart';

part 'content_dao.g.dart';

/// Data access object for curriculum content packs, lessons, vocab & sentences.
@DriftAccessor(
  tables: [
    Units,
    Skills,
    Lessons,
    Exercises,
    VocabItems,
    Sentences,
    ContentPacksInstalled,
  ],
)
class ContentDao extends DatabaseAccessor<AppDatabase> with _$ContentDaoMixin {
  ContentDao(super.attachedDatabase);

  /// Streams all curriculum units ordered by [Units.orderIndex].
  Stream<List<Unit>> watchUnits() {
    return (select(
      units,
    )..orderBy([(t) => OrderingTerm.asc(t.orderIndex)])).watch();
  }

  /// Fetches all curriculum units ordered by [Units.orderIndex].
  Future<List<Unit>> getUnits() {
    return (select(
      units,
    )..orderBy([(t) => OrderingTerm.asc(t.orderIndex)])).get();
  }

  /// Fetches a single unit by [unitId].
  Future<Unit?> getUnitById(String unitId) {
    return (select(units)..where((t) => t.id.equals(unitId))).getSingleOrNull();
  }

  /// Streams skills belonging to [unitId] in display order.
  Stream<List<Skill>> watchSkillsForUnit(String unitId) {
    return (select(skills)
          ..where((t) => t.unitId.equals(unitId))
          ..orderBy([(t) => OrderingTerm.asc(t.orderIndex)]))
        .watch();
  }

  /// Fetches skills belonging to [unitId] in display order.
  Future<List<Skill>> getSkillsForUnit(String unitId) {
    return (select(skills)
          ..where((t) => t.unitId.equals(unitId))
          ..orderBy([(t) => OrderingTerm.asc(t.orderIndex)]))
        .get();
  }

  /// Streams all skills ordered by unit and [Skills.orderIndex].
  Stream<List<Skill>> watchAllSkills() {
    return (select(skills)..orderBy([
          (t) => OrderingTerm.asc(t.unitId),
          (t) => OrderingTerm.asc(t.orderIndex),
        ]))
        .watch();
  }

  /// Fetches all skills ordered by unit and [Skills.orderIndex].
  Future<List<Skill>> getAllSkills() {
    return (select(skills)..orderBy([
          (t) => OrderingTerm.asc(t.unitId),
          (t) => OrderingTerm.asc(t.orderIndex),
        ]))
        .get();
  }

  /// Streams lessons belonging to [skillId] in display order.
  Stream<List<Lesson>> watchLessonsForSkill(String skillId) {
    return (select(lessons)
          ..where((t) => t.skillId.equals(skillId))
          ..orderBy([(t) => OrderingTerm.asc(t.orderIndex)]))
        .watch();
  }

  /// Fetches lessons belonging to [skillId] in display order.
  Future<List<Lesson>> getLessonsForSkill(String skillId) {
    return (select(lessons)
          ..where((t) => t.skillId.equals(skillId))
          ..orderBy([(t) => OrderingTerm.asc(t.orderIndex)]))
        .get();
  }

  /// Streams lessons belonging to [unitId] in display order.
  Stream<List<Lesson>> watchLessonsForUnit(String unitId) {
    return (select(lessons)
          ..where((t) => t.unitId.equals(unitId))
          ..orderBy([(t) => OrderingTerm.asc(t.orderIndex)]))
        .watch();
  }

  /// Fetches lessons belonging to [unitId] in display order.
  Future<List<Lesson>> getLessonsForUnit(String unitId) {
    return (select(lessons)
          ..where((t) => t.unitId.equals(unitId))
          ..orderBy([(t) => OrderingTerm.asc(t.orderIndex)]))
        .get();
  }

  /// Fetches all lessons ordered by [Lessons.orderIndex].
  Future<List<Lesson>> getAllLessons() {
    return (select(lessons)..orderBy([
          (t) => OrderingTerm.asc(t.unitId),
          (t) => OrderingTerm.asc(t.skillId),
          (t) => OrderingTerm.asc(t.orderIndex),
        ]))
        .get();
  }

  /// Fetches a single lesson by [lessonId].
  Future<Lesson?> getLessonById(String lessonId) {
    return (select(
      lessons,
    )..where((t) => t.id.equals(lessonId))).getSingleOrNull();
  }

  /// Streams exercises belonging to [lessonId] in display order.
  Stream<List<Exercise>> watchExercisesForLesson(String lessonId) {
    return (select(exercises)
          ..where((t) => t.lessonId.equals(lessonId))
          ..orderBy([(t) => OrderingTerm.asc(t.orderIndex)]))
        .watch();
  }

  /// Fetches exercises belonging to [lessonId] in display order.
  Future<List<Exercise>> getExercisesForLesson(String lessonId) {
    return (select(exercises)
          ..where((t) => t.lessonId.equals(lessonId))
          ..orderBy([(t) => OrderingTerm.asc(t.orderIndex)]))
        .get();
  }

  /// Fetches a single exercise by [exerciseId].
  Future<Exercise?> getExerciseById(String exerciseId) {
    return (select(
      exercises,
    )..where((t) => t.id.equals(exerciseId))).getSingleOrNull();
  }

  /// Streams vocabulary items optionally filtered by [cefr], [unitId], or text.
  Stream<List<VocabItem>> watchVocabItems({
    String? cefr,
    String? unitId,
    String? query,
  }) {
    return _buildVocabQuery(cefr: cefr, unitId: unitId, query: query).watch();
  }

  /// Fetches vocabulary items optionally filtered by [cefr], [unitId], or text.
  Future<List<VocabItem>> getVocabItems({
    String? cefr,
    String? unitId,
    String? query,
  }) {
    return _buildVocabQuery(cefr: cefr, unitId: unitId, query: query).get();
  }

  SimpleSelectStatement<$VocabItemsTable, VocabItem> _buildVocabQuery({
    String? cefr,
    String? unitId,
    String? query,
  }) {
    final stmt = select(vocabItems);
    if (cefr != null && cefr.isNotEmpty) {
      stmt.where((t) => t.cefr.equals(cefr));
    }
    if (unitId != null && unitId.isNotEmpty) {
      stmt.where((t) => t.unitId.equals(unitId));
    }
    if (query != null && query.trim().isNotEmpty) {
      final pattern = '%${query.trim()}%';
      stmt.where(
        (t) => t.word.like(pattern) | t.translationsJson.like(pattern),
      );
    }
    stmt.orderBy([
      (t) => OrderingTerm.asc(t.frequencyRank),
      (t) => OrderingTerm.asc(t.word),
    ]);
    return stmt;
  }

  /// Fetches a vocabulary item by [id].
  Future<VocabItem?> getVocabById(String id) {
    return (select(
      vocabItems,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  /// Searches vocabulary items matching [word] (case-insensitive substring).
  Future<List<VocabItem>> searchVocabByWord(String word, {int limit = 50}) {
    final pattern = '%${word.trim()}%';
    return (select(vocabItems)
          ..where((t) => t.word.like(pattern))
          ..orderBy([(t) => OrderingTerm.asc(t.frequencyRank)])
          ..limit(limit))
        .get();
  }

  /// Fetches sentences matching the provided [ids].
  Future<List<Sentence>> getSentencesByIds(List<String> ids) {
    if (ids.isEmpty) {
      return Future<List<Sentence>>.value(const <Sentence>[]);
    }
    return (select(sentences)..where((t) => t.id.isIn(ids))).get();
  }

  /// Searches parallel sentences by English or native text substring.
  Future<List<Sentence>> searchSentences(String query, {int limit = 50}) {
    final pattern = '%${query.trim()}%';
    return (select(sentences)
          ..where(
            (t) => t.english.like(pattern) | t.translationsJson.like(pattern),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.difficulty)])
          ..limit(limit))
        .get();
  }

  /// Fetches all sentences belonging to a pack.
  Future<List<Sentence>> getAllSentences() => select(sentences).get();

  /// Fetches an installed content pack record by [packId].
  Future<ContentPackInstalled?> getInstalledPack(String packId) {
    return (select(
      contentPacksInstalled,
    )..where((t) => t.packId.equals(packId))).getSingleOrNull();
  }

  /// Streams all installed content packs.
  Stream<List<ContentPackInstalled>> watchInstalledPacks() {
    return (select(
      contentPacksInstalled,
    )..orderBy([(t) => OrderingTerm.asc(t.packId)])).watch();
  }

  /// Fetches all installed content packs.
  Future<List<ContentPackInstalled>> getInstalledPacks() {
    return (select(
      contentPacksInstalled,
    )..orderBy([(t) => OrderingTerm.asc(t.packId)])).get();
  }
}
