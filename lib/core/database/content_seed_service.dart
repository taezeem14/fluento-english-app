import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/logging/app_logger.dart';
import 'package:flutter/services.dart';

/// Thrown when a content pack manifest is malformed or has an unsupported
/// `schema_version`.
class IncompatibleContentPackException implements Exception {
  const IncompatibleContentPackException(this.message);

  /// Human-readable reason the content pack was rejected.
  final String message;

  @override
  String toString() => 'IncompatibleContentPackException: $message';
}

/// Summary of a content pack seeding operation.
class ContentSeedResult {
  const ContentSeedResult({
    required this.packId,
    required this.version,
    required this.contentHash,
    required this.skipped,
    this.unitsCount = 0,
    this.skillsCount = 0,
    this.lessonsCount = 0,
    this.exercisesCount = 0,
    this.vocabCount = 0,
    this.sentencesCount = 0,
  });

  final String packId;
  final String version;
  final String contentHash;
  final bool skipped;
  final int unitsCount;
  final int skillsCount;
  final int lessonsCount;
  final int exercisesCount;
  final int vocabCount;
  final int sentencesCount;
}

/// Idempotent content pack seeder supporting Flutter asset bundles and
/// in-memory JSON maps.
class ContentSeedService {
  ContentSeedService(this._db, {AppLogger? logger}) : _logger = logger;

  /// Only content packs declaring this schema version are accepted.
  static const int supportedSchemaVersion = 1;

  /// Default bundled English-Urdu v1 content pack directory.
  static const String defaultPackAssetPrefix =
      'assets/content/packs/core_en_ur_v1';

  final AppDatabase _db;
  final AppLogger? _logger;

  /// Seeds a content pack from Flutter's [AssetBundle] at [packAssetPrefix].
  ///
  /// Checks `content_packs_installed.content_hash` immediately after reading
  /// `manifest.json` so already-seeded packs skip loading lesson/vocab files.
  Future<ContentSeedResult> seedFromBundle({
    String packAssetPrefix = defaultPackAssetPrefix,
    AssetBundle? bundle,
  }) async {
    final assetBundle = bundle ?? rootBundle;
    final prefix = packAssetPrefix.endsWith('/')
        ? packAssetPrefix.substring(0, packAssetPrefix.length - 1)
        : packAssetPrefix;

    final manifest = await _loadJsonMap(assetBundle, '$prefix/manifest.json');
    final validated = _validateManifest(manifest);

    final installed = await _db.contentDao.getInstalledPack(validated.packId);
    if (installed != null &&
        installed.contentHash == validated.contentHash &&
        installed.schemaVersion == supportedSchemaVersion) {
      _logger?.info(
        'Content pack ${validated.packId} (${validated.version}) is up to date',
        tag: 'SEED',
      );
      return ContentSeedResult(
        packId: validated.packId,
        version: validated.version,
        contentHash: validated.contentHash,
        skipped: true,
      );
    }

    final rawUnits = await _loadJsonAny(assetBundle, '$prefix/units.json');
    final units = <Map<String, Object?>>[];
    final skills = <Map<String, Object?>>[];
    final inlineLessons = <Map<String, Object?>>[];
    final lessonAssetPaths = <String>{};

    _collectLessonPathsFromManifest(manifest, prefix, lessonAssetPaths);
    _extractStructure(
      rawUnits,
      prefix: prefix,
      unitsOut: units,
      skillsOut: skills,
      inlineLessonsOut: inlineLessons,
      lessonAssetPathsOut: lessonAssetPaths,
    );

    final lessons = <Map<String, Object?>>[...inlineLessons];
    for (final lessonPath in lessonAssetPaths) {
      final decoded = await _loadJsonAny(assetBundle, lessonPath);
      if (decoded is List<Object?>) {
        lessons.addAll(_readOptionalMapList(decoded));
      } else if (decoded is Map<Object?, Object?>) {
        final lessonMap = _castStringMap(decoded);
        if (lessonMap['lessons'] is List<Object?>) {
          lessons.addAll(_readOptionalMapList(lessonMap['lessons']));
        } else {
          lessons.add(lessonMap);
        }
      }
    }

    final vocabItems = await _loadOptionalJsonList(
      assetBundle,
      '$prefix/vocab.json',
      possibleKeys: const ['vocab_items', 'vocab', 'items'],
    );

    final sentences = await _loadOptionalJsonList(
      assetBundle,
      '$prefix/sentences.json',
      possibleKeys: const ['sentences', 'items'],
    );

    return seedFromMaps(
      manifest: manifest,
      units: units,
      skills: skills,
      lessons: lessons,
      vocabItems: vocabItems,
      sentences: sentences,
    );
  }

  /// Idempotently seeds content tables from parsed JSON maps.
  ///
  /// Rejects packs whose `schema_version != 1` with
  /// [IncompatibleContentPackException]. Skips seeding when `pack_id` is
  /// already installed with an identical `content_hash`.
  Future<ContentSeedResult> seedFromMaps({
    required Map<String, Object?> manifest,
    required List<Map<String, Object?>> units,
    required List<Map<String, Object?>> lessons,
    List<Map<String, Object?>> skills = const <Map<String, Object?>>[],
    List<Map<String, Object?>> exercises = const <Map<String, Object?>>[],
    List<Map<String, Object?>> vocabItems = const <Map<String, Object?>>[],
    List<Map<String, Object?>> sentences = const <Map<String, Object?>>[],
  }) async {
    final validated = _validateManifest(manifest);

    final installed = await _db.contentDao.getInstalledPack(validated.packId);
    if (installed != null &&
        installed.contentHash == validated.contentHash &&
        installed.schemaVersion == supportedSchemaVersion) {
      _logger?.info(
        'Skipping seed for ${validated.packId}: content hash unchanged',
        tag: 'SEED',
      );
      return ContentSeedResult(
        packId: validated.packId,
        version: validated.version,
        contentHash: validated.contentHash,
        skipped: true,
      );
    }

    final resolvedSkills = <Map<String, Object?>>[...skills];
    final resolvedLessons = <Map<String, Object?>>[...lessons];
    final resolvedExercises = <Map<String, Object?>>[...exercises];

    // Also flatten any nested skills/lessons embedded inside unit maps.
    for (final unit in units) {
      final unitId = _readRequiredString(unit, const ['id']);
      final nestedSkills = _readOptionalMapList(unit['skills']);
      for (var i = 0; i < nestedSkills.length; i++) {
        final skill = Map<String, Object?>.of(nestedSkills[i]);
        skill.putIfAbsent('unit_id', () => unitId);
        skill.putIfAbsent('order_index', () => i);
        resolvedSkills.add(skill);

        final skillId = _readRequiredString(skill, const ['id']);
        final nestedLessons = _readOptionalMapList(skill['lessons']);
        for (var j = 0; j < nestedLessons.length; j++) {
          final lesson = Map<String, Object?>.of(nestedLessons[j]);
          lesson.putIfAbsent('unit_id', () => unitId);
          lesson.putIfAbsent('skill_id', () => skillId);
          lesson.putIfAbsent('order_index', () => j);
          resolvedLessons.add(lesson);
        }
      }
    }

    // Flatten exercises embedded inside lesson maps.
    for (final lesson in resolvedLessons) {
      final lessonId = _readRequiredString(lesson, const ['id']);
      final nestedExercises = _readOptionalMapList(lesson['exercises']);
      for (var i = 0; i < nestedExercises.length; i++) {
        final exercise = Map<String, Object?>.of(nestedExercises[i]);
        exercise.putIfAbsent('lesson_id', () => lessonId);
        exercise.putIfAbsent('order_index', () => i);
        resolvedExercises.add(exercise);
      }
    }

    final unitCompanions = <UnitsCompanion>[
      for (var i = 0; i < units.length; i++)
        _toUnitCompanion(units[i], validated.packId, i),
    ];
    final skillCompanions = <SkillsCompanion>[
      for (var i = 0; i < resolvedSkills.length; i++)
        _toSkillCompanion(resolvedSkills[i], i),
    ];
    final lessonCompanions = <LessonsCompanion>[
      for (var i = 0; i < resolvedLessons.length; i++)
        _toLessonCompanion(resolvedLessons[i], i),
    ];
    final exerciseCompanions = <ExercisesCompanion>[
      for (var i = 0; i < resolvedExercises.length; i++)
        _toExerciseCompanion(resolvedExercises[i], i),
    ];
    final vocabCompanions = <VocabItemsCompanion>[
      for (final item in vocabItems) _toVocabCompanion(item, validated.packId),
    ];
    final sentenceCompanions = <SentencesCompanion>[
      for (final sentence in sentences)
        _toSentenceCompanion(sentence, validated.packId),
    ];

    await _db.transaction(() async {
      await _db.batch((b) {
        for (final entry in unitCompanions) {
          b.insert(_db.units, entry, onConflict: DoUpdate((_) => entry));
        }
        for (final entry in skillCompanions) {
          b.insert(_db.skills, entry, onConflict: DoUpdate((_) => entry));
        }
        for (final entry in lessonCompanions) {
          b.insert(_db.lessons, entry, onConflict: DoUpdate((_) => entry));
        }
        for (final entry in exerciseCompanions) {
          b.insert(_db.exercises, entry, onConflict: DoUpdate((_) => entry));
        }
        for (final entry in vocabCompanions) {
          b.insert(_db.vocabItems, entry, onConflict: DoUpdate((_) => entry));
        }
        for (final entry in sentenceCompanions) {
          b.insert(_db.sentences, entry, onConflict: DoUpdate((_) => entry));
        }
      });

      await _db
          .into(_db.contentPacksInstalled)
          .insertOnConflictUpdate(
            ContentPacksInstalledCompanion.insert(
              packId: validated.packId,
              version: validated.version,
              schemaVersion: supportedSchemaVersion,
              contentHash: validated.contentHash,
              installedAt: Value(DateTime.now().toUtc()),
            ),
          );
    });

    _logger?.info(
      'Seeded pack ${validated.packId} v${validated.version}: '
      '${unitCompanions.length} units, ${skillCompanions.length} skills, '
      '${lessonCompanions.length} lessons, '
      '${exerciseCompanions.length} exercises, '
      '${vocabCompanions.length} vocab, '
      '${sentenceCompanions.length} sentences',
      tag: 'SEED',
    );

    return ContentSeedResult(
      packId: validated.packId,
      version: validated.version,
      contentHash: validated.contentHash,
      skipped: false,
      unitsCount: unitCompanions.length,
      skillsCount: skillCompanions.length,
      lessonsCount: lessonCompanions.length,
      exercisesCount: exerciseCompanions.length,
      vocabCount: vocabCompanions.length,
      sentencesCount: sentenceCompanions.length,
    );
  }

  _ValidatedManifest _validateManifest(Map<String, Object?> manifest) {
    final schemaVersion = _readInt(manifest, const [
      'schema_version',
      'schemaVersion',
    ]);
    if (schemaVersion != supportedSchemaVersion) {
      throw IncompatibleContentPackException(
        'Unsupported content pack schema_version: $schemaVersion '
        '(expected $supportedSchemaVersion).',
      );
    }

    final packId = _readOptionalString(manifest, const ['pack_id', 'packId']);
    if (packId == null || packId.trim().isEmpty) {
      throw const IncompatibleContentPackException(
        'Manifest is missing a non-empty pack_id.',
      );
    }

    final version = _readOptionalString(manifest, const ['version']);
    if (version == null || version.trim().isEmpty) {
      throw const IncompatibleContentPackException(
        'Manifest is missing a non-empty version.',
      );
    }

    final contentHash = _readOptionalString(manifest, const [
      'content_hash',
      'contentHash',
    ]);
    if (contentHash == null || contentHash.trim().isEmpty) {
      throw const IncompatibleContentPackException(
        'Manifest is missing a non-empty content_hash.',
      );
    }

    return _ValidatedManifest(
      packId: packId.trim(),
      version: version.trim(),
      contentHash: contentHash.trim(),
    );
  }

  UnitsCompanion _toUnitCompanion(
    Map<String, Object?> json,
    String packId,
    int fallbackIndex,
  ) {
    return UnitsCompanion.insert(
      id: _readRequiredString(json, const ['id']),
      packId: _readOptionalString(json, const ['pack_id', 'packId']) ?? packId,
      orderIndex:
          _readInt(json, const ['order_index', 'orderIndex']) ?? fallbackIndex,
      cefr: _readOptionalString(json, const ['cefr']) ?? 'A1',
      titleJson: _encodeJsonField(
        json['title_json'] ?? json['titleJson'] ?? json['title'],
        fallback: '{}',
      ),
      subtitleJson: Value(
        _encodeJsonField(
          json['subtitle_json'] ?? json['subtitleJson'] ?? json['subtitle'],
          fallback: '{}',
        ),
      ),
      guidebookJson: Value(
        _encodeJsonField(
          json['guidebook_json'] ?? json['guidebookJson'] ?? json['guidebook'],
          fallback: '{}',
        ),
      ),
      accentColorHex: Value(
        _readOptionalString(json, const [
              'accent_color_hex',
              'accentColorHex',
              'accent_hex',
            ]) ??
            '#1CB0F6',
      ),
    );
  }

  SkillsCompanion _toSkillCompanion(
    Map<String, Object?> json,
    int fallbackIndex,
  ) {
    return SkillsCompanion.insert(
      id: _readRequiredString(json, const ['id']),
      unitId: _readRequiredString(json, const ['unit_id', 'unitId']),
      orderIndex:
          _readInt(json, const ['order_index', 'orderIndex']) ?? fallbackIndex,
      titleJson: _encodeJsonField(
        json['title_json'] ?? json['titleJson'] ?? json['title'],
        fallback: '{}',
      ),
      iconName: Value(
        _readOptionalString(json, const ['icon_name', 'iconName', 'icon']) ??
            'star',
      ),
    );
  }

  LessonsCompanion _toLessonCompanion(
    Map<String, Object?> json,
    int fallbackIndex,
  ) {
    return LessonsCompanion.insert(
      id: _readRequiredString(json, const ['id']),
      unitId: _readRequiredString(json, const ['unit_id', 'unitId']),
      skillId: _readRequiredString(json, const ['skill_id', 'skillId']),
      orderIndex:
          _readInt(json, const ['order_index', 'orderIndex']) ?? fallbackIndex,
      titleJson: _encodeJsonField(
        json['title_json'] ?? json['titleJson'] ?? json['title'],
        fallback: '{}',
      ),
      objectivesJson: Value(
        _encodeJsonField(
          json['objectives_json'] ??
              json['objectivesJson'] ??
              json['objectives'],
          fallback: '[]',
        ),
      ),
      grammarNoteJson: Value(
        _encodeJsonField(
          json['grammar_note_json'] ??
              json['grammarNoteJson'] ??
              json['grammar_note'] ??
              json['grammarNote'],
          fallback: '{}',
        ),
      ),
      xpReward: Value(_readInt(json, const ['xp_reward', 'xpReward']) ?? 10),
    );
  }

  ExercisesCompanion _toExerciseCompanion(
    Map<String, Object?> json,
    int fallbackIndex,
  ) {
    return ExercisesCompanion.insert(
      id: _readRequiredString(json, const ['id']),
      lessonId: _readRequiredString(json, const ['lesson_id', 'lessonId']),
      orderIndex:
          _readInt(json, const ['order_index', 'orderIndex']) ?? fallbackIndex,
      type: _readRequiredString(json, const ['type']),
      promptJson: _encodeJsonField(
        json['prompt_json'] ?? json['promptJson'] ?? json['prompt'],
        fallback: '{}',
      ),
      payloadJson: _encodeJsonField(
        json['payload_json'] ?? json['payloadJson'] ?? json['payload'],
        fallback: '{}',
      ),
      hintsJson: Value(
        _encodeJsonField(
          json['hints_json'] ?? json['hintsJson'] ?? json['hints'],
          fallback: '[]',
        ),
      ),
      explanationJson: Value(
        _encodeJsonField(
          json['explanation_json'] ??
              json['explanationJson'] ??
              json['explanation'],
          fallback: '{}',
        ),
      ),
      difficulty: Value(_readInt(json, const ['difficulty']) ?? 1),
      tagsJson: Value(
        _encodeJsonField(
          json['tags_json'] ?? json['tagsJson'] ?? json['tags'],
          fallback: '[]',
        ),
      ),
    );
  }

  VocabItemsCompanion _toVocabCompanion(
    Map<String, Object?> json,
    String packId,
  ) {
    return VocabItemsCompanion.insert(
      id: _readRequiredString(json, const ['id']),
      packId: _readOptionalString(json, const ['pack_id', 'packId']) ?? packId,
      word: _readRequiredString(json, const ['word']),
      pos: _readOptionalString(json, const ['pos']) ?? 'noun',
      phonetic: Value(_readOptionalString(json, const ['phonetic']) ?? ''),
      translationsJson: _encodeJsonField(
        json['translations_json'] ??
            json['translationsJson'] ??
            json['translations'],
        fallback: '{}',
      ),
      exampleIdsJson: Value(
        _encodeJsonField(
          json['example_ids_json'] ??
              json['exampleIdsJson'] ??
              json['example_ids'] ??
              json['exampleIds'] ??
              (json['example_en'] != null
                  ? <String, Object?>{
                      'en': json['example_en'],
                      'ur': json['example_ur'] ?? '',
                    }
                  : null),
          fallback: '[]',
        ),
      ),
      cefr: Value(_readOptionalString(json, const ['cefr']) ?? 'A1'),
      frequencyRank: Value(
        _readInt(json, const ['frequency_rank', 'frequencyRank']) ?? 0,
      ),
      imageAsset: Value(
        _readOptionalString(json, const ['image_asset', 'imageAsset', 'emoji']),
      ),
      unitId: Value(_readOptionalString(json, const ['unit_id', 'unitId'])),
    );
  }

  SentencesCompanion _toSentenceCompanion(
    Map<String, Object?> json,
    String packId,
  ) {
    return SentencesCompanion.insert(
      id: _readRequiredString(json, const ['id']),
      packId: _readOptionalString(json, const ['pack_id', 'packId']) ?? packId,
      english: _readRequiredString(json, const ['english']),
      translationsJson: _encodeJsonField(
        json['translations_json'] ??
            json['translationsJson'] ??
            json['translations'],
        fallback: '{}',
      ),
      audioHint: Value(
        _readOptionalString(json, const ['audio_hint', 'audioHint']) ?? '',
      ),
      difficulty: Value(_readInt(json, const ['difficulty']) ?? 1),
      tagsJson: Value(
        _encodeJsonField(
          json['tags_json'] ?? json['tagsJson'] ?? json['tags'],
          fallback: '[]',
        ),
      ),
    );
  }

  void _collectLessonPathsFromManifest(
    Map<String, Object?> manifest,
    String prefix,
    Set<String> out,
  ) {
    final files = manifest['lesson_files'] ?? manifest['lessonFiles'];
    if (files is List<Object?>) {
      for (final item in files) {
        if (item is String && item.isNotEmpty) {
          out.add(_resolveLessonAssetPath(prefix, item));
        }
      }
    }
  }

  void _extractStructure(
    Object? rawUnits, {
    required String prefix,
    required List<Map<String, Object?>> unitsOut,
    required List<Map<String, Object?>> skillsOut,
    required List<Map<String, Object?>> inlineLessonsOut,
    required Set<String> lessonAssetPathsOut,
  }) {
    if (rawUnits is List<Object?>) {
      for (final item in _readOptionalMapList(rawUnits)) {
        unitsOut.add(item);
        _collectLessonIdsFromUnit(item, prefix, lessonAssetPathsOut);
      }
      return;
    }

    if (rawUnits is Map<Object?, Object?>) {
      final map = _castStringMap(rawUnits);
      for (final unit in _readOptionalMapList(map['units'])) {
        unitsOut.add(unit);
        _collectLessonIdsFromUnit(unit, prefix, lessonAssetPathsOut);
      }
      for (final skill in _readOptionalMapList(map['skills'])) {
        skillsOut.add(skill);
        _collectLessonIdsFromSkill(skill, prefix, lessonAssetPathsOut);
      }
      for (final lesson in _readOptionalMapList(map['lessons'])) {
        inlineLessonsOut.add(lesson);
      }
      final files = map['lesson_files'] ?? map['lessonFiles'];
      if (files is List<Object?>) {
        for (final item in files) {
          if (item is String && item.isNotEmpty) {
            lessonAssetPathsOut.add(_resolveLessonAssetPath(prefix, item));
          }
        }
      }
    }
  }

  void _collectLessonIdsFromUnit(
    Map<String, Object?> unit,
    String prefix,
    Set<String> out,
  ) {
    for (final skill in _readOptionalMapList(unit['skills'])) {
      _collectLessonIdsFromSkill(skill, prefix, out);
    }
  }

  void _collectLessonIdsFromSkill(
    Map<String, Object?> skill,
    String prefix,
    Set<String> out,
  ) {
    final ids = skill['lesson_ids'] ?? skill['lessonIds'];
    if (ids is List<Object?>) {
      for (final id in ids) {
        if (id is String && id.isNotEmpty) {
          out.add('$prefix/lessons/$id.json');
        }
      }
    }
  }

  String _resolveLessonAssetPath(String prefix, String relativeOrFull) {
    if (relativeOrFull.startsWith(prefix)) {
      return relativeOrFull;
    }
    if (relativeOrFull.startsWith('lessons/')) {
      return '$prefix/$relativeOrFull';
    }
    if (relativeOrFull.endsWith('.json')) {
      return '$prefix/lessons/$relativeOrFull';
    }
    return '$prefix/lessons/$relativeOrFull.json';
  }

  Future<Object?> _loadJsonAny(AssetBundle bundle, String assetPath) async {
    final raw = await bundle.loadString(assetPath);
    return jsonDecode(raw);
  }

  Future<Map<String, Object?>> _loadJsonMap(
    AssetBundle bundle,
    String assetPath,
  ) async {
    final decoded = await _loadJsonAny(bundle, assetPath);
    if (decoded is! Map<Object?, Object?>) {
      throw IncompatibleContentPackException(
        'Expected JSON object in $assetPath.',
      );
    }
    return _castStringMap(decoded);
  }

  Future<List<Map<String, Object?>>> _loadOptionalJsonList(
    AssetBundle bundle,
    String assetPath, {
    required List<String> possibleKeys,
  }) async {
    try {
      final decoded = await _loadJsonAny(bundle, assetPath);
      if (decoded is List<Object?>) {
        return _readOptionalMapList(decoded);
      }
      if (decoded is Map<Object?, Object?>) {
        final map = _castStringMap(decoded);
        for (final key in possibleKeys) {
          if (map.containsKey(key)) {
            return _readOptionalMapList(map[key]);
          }
        }
      }
      return const <Map<String, Object?>>[];
    } on Object {
      return const <Map<String, Object?>>[];
    }
  }

  static Map<String, Object?> _castStringMap(Map<Object?, Object?> raw) {
    return <String, Object?>{
      for (final entry in raw.entries) entry.key.toString(): entry.value,
    };
  }

  static List<Map<String, Object?>> _readOptionalMapList(Object? value) {
    if (value is! List<Object?>) {
      return const <Map<String, Object?>>[];
    }
    return <Map<String, Object?>>[
      for (final item in value)
        if (item is Map<Object?, Object?>) _castStringMap(item),
    ];
  }

  static String _readRequiredString(
    Map<String, Object?> json,
    List<String> keys,
  ) {
    final value = _readOptionalString(json, keys);
    if (value == null || value.isEmpty) {
      throw IncompatibleContentPackException(
        'Missing required string field: ${keys.first}',
      );
    }
    return value;
  }

  static String? _readOptionalString(
    Map<String, Object?> json,
    List<String> keys,
  ) {
    for (final key in keys) {
      final value = json[key];
      if (value is String) {
        return value;
      }
    }
    return null;
  }

  static int? _readInt(Map<String, Object?> json, List<String> keys) {
    for (final key in keys) {
      final value = json[key];
      if (value is int) {
        return value;
      }
      if (value is num) {
        return value.toInt();
      }
    }
    return null;
  }

  static String _encodeJsonField(Object? value, {required String fallback}) {
    if (value == null) {
      return fallback;
    }
    if (value is String) {
      return value;
    }
    return jsonEncode(value);
  }
}

class _ValidatedManifest {
  const _ValidatedManifest({
    required this.packId,
    required this.version,
    required this.contentHash,
  });

  final String packId;
  final String version;
  final String contentHash;
}
