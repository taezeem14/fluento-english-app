import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/utils/l10n_map.dart';

/// All 12 interactive exercise types supported by Fluento v1 content packs.
enum ExerciseType {
  multipleChoice('multiple_choice'),
  wordBank('word_bank'),
  translateToEn('translate_to_en'),
  translateToNative('translate_to_native'),
  listening('listening'),
  speaking('speaking'),
  matchPairs('match_pairs'),
  fillBlank('fill_blank'),
  tapHear('tap_hear'),
  flashcard('flashcard'),
  dialogue('dialogue'),
  sentenceCorrection('sentence_correction');

  const ExerciseType(this.wireName);

  /// Exact snake_case string used in bundled JSON content packs and SQLite.
  final String wireName;

  /// Parses a content-pack [wireName] into an [ExerciseType].
  ///
  /// Throws a [FormatException] when [raw] does not match any supported type.
  static ExerciseType fromWire(String raw) {
    final normalized = raw.trim().toLowerCase();
    for (final value in ExerciseType.values) {
      if (value.wireName == normalized) {
        return value;
      }
    }
    throw FormatException('Unsupported exercise type: $raw');
  }

  /// Safe variant of [fromWire] returning `null` for unrecognized values.
  static ExerciseType? tryFromWire(String raw) {
    final normalized = raw.trim().toLowerCase();
    for (final value in ExerciseType.values) {
      if (value.wireName == normalized) {
        return value;
      }
    }
    return null;
  }
}

/// Vocabulary entry surfaced on the Lesson Complete summary screen.
final class LearnedVocabEntry extends Equatable {
  const LearnedVocabEntry({
    required this.word,
    required this.translation,
    this.phonetic = '',
    this.emoji = '',
    this.languageCode = 'ur',
  });

  final String word;
  final String translation;
  final String phonetic;
  final String emoji;
  final String languageCode;

  Map<String, Object?> toJson() => <String, Object?>{
    'word': word,
    'translation': translation,
    'phonetic': phonetic,
    'emoji': emoji,
    'language_code': languageCode,
  };

  factory LearnedVocabEntry.fromJson(Map<String, Object?> json) {
    return LearnedVocabEntry(
      word: (json['word'] ?? '').toString(),
      translation: (json['translation'] ?? '').toString(),
      phonetic: (json['phonetic'] ?? '').toString(),
      emoji: (json['emoji'] ?? '').toString(),
      languageCode: (json['language_code'] ?? 'ur').toString(),
    );
  }

  @override
  List<Object?> get props => <Object?>[
    word,
    translation,
    phonetic,
    emoji,
    languageCode,
  ];
}

/// Typed in-memory representation of a Drift [Exercise] row.
final class LessonExerciseItem extends Equatable {
  const LessonExerciseItem({
    required this.id,
    required this.lessonId,
    required this.orderIndex,
    required this.type,
    required this.promptMap,
    required this.payloadMap,
    this.hintsList = const <Map<String, Object?>>[],
    this.explanationMap = const <String, Object?>{},
    this.difficulty = 1,
    this.tags = const <String>[],
  });

  /// Constructs a [LessonExerciseItem] by decoding JSON columns from a Drift
  /// [Exercise] database row.
  factory LessonExerciseItem.fromExercise(Exercise row) {
    final promptMap = L10nMap.decodeJsonObject(row.promptJson);
    final payloadMap = L10nMap.decodeJsonObject(row.payloadJson);
    final explanationMap = L10nMap.decodeJsonObject(row.explanationJson);

    final rawHints = L10nMap.decodeJsonList(row.hintsJson);
    final hintsList = <Map<String, Object?>>[];
    for (final entry in rawHints) {
      if (entry is Map<Object?, Object?>) {
        hintsList.add(<String, Object?>{
          for (final kv in entry.entries) kv.key.toString(): kv.value,
        });
      } else if (entry is String && entry.trim().isNotEmpty) {
        hintsList.add(<String, Object?>{'en': entry.trim()});
      }
    }

    final rawTags = L10nMap.decodeJsonList(row.tagsJson);
    final tags = <String>[
      for (final tag in rawTags)
        if (tag != null && tag.toString().trim().isNotEmpty)
          tag.toString().trim(),
    ];

    return LessonExerciseItem(
      id: row.id,
      lessonId: row.lessonId,
      orderIndex: row.orderIndex,
      type: ExerciseType.fromWire(row.type),
      promptMap: promptMap,
      payloadMap: payloadMap,
      hintsList: hintsList,
      explanationMap: explanationMap,
      difficulty: row.difficulty,
      tags: tags,
    );
  }

  final String id;
  final String lessonId;
  final int orderIndex;
  final ExerciseType type;
  final Map<String, Object?> promptMap;
  final Map<String, Object?> payloadMap;
  final List<Map<String, Object?>> hintsList;
  final Map<String, Object?> explanationMap;
  final int difficulty;
  final List<String> tags;

  /// Resolves the localized prompt text for [langCode].
  String resolvePrompt(String langCode, {String fallback = ''}) {
    return L10nMap.resolveMap(
      Map<String, dynamic>.from(promptMap),
      langCode,
      fallback: fallback,
    );
  }

  /// Resolves the localized post-answer explanation for [langCode].
  String resolveExplanation(String langCode, {String fallback = ''}) {
    return L10nMap.resolveMap(
      Map<String, dynamic>.from(explanationMap),
      langCode,
      fallback: fallback,
    );
  }

  /// Resolves a localized hint string at [index], or `null` if unavailable.
  String? resolveHint(String langCode, {int index = 0}) {
    if (index < 0 || index >= hintsList.length) {
      return null;
    }
    final resolved = L10nMap.resolveMap(
      Map<String, dynamic>.from(hintsList[index]),
      langCode,
    );
    return resolved.isEmpty ? null : resolved;
  }

  /// Reads a string payload field safely.
  String readString(String key, {String fallback = ''}) {
    final value = payloadMap[key];
    if (value is String) {
      return value;
    }
    if (value != null) {
      return value.toString();
    }
    return fallback;
  }

  /// Reads a boolean payload field safely.
  bool readBool(String key, {bool fallback = false}) {
    final value = payloadMap[key];
    if (value is bool) {
      return value;
    }
    if (value is String) {
      if (value.toLowerCase() == 'true') {
        return true;
      }
      if (value.toLowerCase() == 'false') {
        return false;
      }
    }
    return fallback;
  }

  /// Reads a double payload field safely.
  double readDouble(String key, {double fallback = 0}) {
    final value = payloadMap[key];
    if (value is num) {
      return value.toDouble();
    }
    if (value is String) {
      return double.tryParse(value) ?? fallback;
    }
    return fallback;
  }

  /// Reads a list of strings from [payloadMap] under [key].
  List<String> readStringList(String key) {
    final value = payloadMap[key];
    if (value is List<Object?>) {
      return <String>[
        for (final item in value)
          if (item != null && item.toString().isNotEmpty) item.toString(),
      ];
    }
    return const <String>[];
  }

  /// Reads a list of typed JSON maps from [payloadMap] under [key].
  List<Map<String, Object?>> readMapList(String key) {
    final value = payloadMap[key];
    if (value is List<Object?>) {
      final result = <Map<String, Object?>>[];
      for (final item in value) {
        if (item is Map<Object?, Object?>) {
          result.add(<String, Object?>{
            for (final kv in item.entries) kv.key.toString(): kv.value,
          });
        }
      }
      return result;
    }
    return const <Map<String, Object?>>[];
  }

  /// Resolves a localized string inside [payloadMap] checking:
  /// 1) a nested translation map `[mapKey][langCode]` (e.g. `translations`),
  /// 2) a flat suffix key `'[baseKey]_<lang>'` (e.g. `translation_hi`),
  /// 3) the legacy fallback field `[legacyKey]`.
  String resolvePayloadText(
    String legacyKey,
    String langCode, {
    String? mapKey,
    String? suffixBaseKey,
    String fallback = '',
  }) {
    final normalized = SupportedLanguage.normalizeCode(langCode);
    if (mapKey != null) {
      final rawMap = payloadMap[mapKey];
      if (rawMap is Map<Object?, Object?>) {
        final typed = <String, dynamic>{
          for (final kv in rawMap.entries) kv.key.toString(): kv.value,
        };
        final exact = typed[normalized]?.toString().trim() ?? '';
        if (exact.isNotEmpty) {
          return exact;
        }
      }
    }
    final prefix = suffixBaseKey ?? legacyKey;
    final flat = payloadMap['${prefix}_$normalized']?.toString().trim() ?? '';
    if (flat.isNotEmpty) {
      return flat;
    }
    if (mapKey != null) {
      final rawMap = payloadMap[mapKey];
      if (rawMap is Map<Object?, Object?>) {
        final resolved = L10nMap.resolveMap(<String, dynamic>{
          for (final kv in rawMap.entries) kv.key.toString(): kv.value,
        }, normalized);
        if (resolved.isNotEmpty) {
          return resolved;
        }
      }
    }
    return readString(legacyKey, fallback: fallback);
  }

  /// Resolves a localized string inside a nested item [map] (such as a dialogue
  /// turn/option or match-pair entry), checking `[mapKey][langCode]` first,
  /// then `[suffixBase]_<lang>`, then `[legacyKey]`.
  static String resolveNestedText(
    Map<String, Object?> map,
    String legacyKey,
    String langCode, {
    String mapKey = 'translations',
    String? suffixBase,
    String fallback = '',
  }) {
    final normalized = SupportedLanguage.normalizeCode(langCode);
    final nested = map[mapKey];
    if (nested is Map<Object?, Object?>) {
      final exact = nested[normalized]?.toString().trim() ?? '';
      if (exact.isNotEmpty) {
        return exact;
      }
    }
    final base = suffixBase ?? legacyKey;
    final flat = map['${base}_$normalized']?.toString().trim() ?? '';
    if (flat.isNotEmpty) {
      return flat;
    }
    if (nested is Map<Object?, Object?>) {
      final resolved = L10nMap.resolveMap(<String, dynamic>{
        for (final kv in nested.entries) kv.key.toString(): kv.value,
      }, normalized);
      if (resolved.isNotEmpty) {
        return resolved;
      }
    }
    return (map[legacyKey] ?? fallback).toString();
  }

  /// Resolves a localized `List<String>` from `[mapKey][langCode]` or falls
  /// back to `[legacyKey]`.
  List<String> resolveLocalizedList(
    String legacyKey,
    String langCode, {
    required String mapKey,
  }) {
    final normalized = SupportedLanguage.normalizeCode(langCode);
    final rawMap = payloadMap[mapKey];
    if (rawMap is Map<Object?, Object?>) {
      final rawList = rawMap[normalized] ?? rawMap['ur'] ?? rawMap['en'];
      if (rawList is List<Object?>) {
        final items = <String>[
          for (final entry in rawList)
            if (entry != null && entry.toString().isNotEmpty) entry.toString(),
        ];
        if (items.isNotEmpty) {
          return items;
        }
      }
    }
    return readStringList(legacyKey);
  }

  /// Returns the language code of the expected solution for proper directionality.
  String expectedAnswerLanguageCode() {
    if (type == ExerciseType.translateToNative) {
      return readString('target_lang', fallback: 'ur');
    }
    return 'en';
  }

  /// Computes a clean human-readable correct solution string for feedback sheets.
  String expectedAnswerDisplay() {
    switch (type) {
      case ExerciseType.multipleChoice:
      case ExerciseType.tapHear:
        final correctId = readString('correct_option_id');
        for (final opt in readMapList('options')) {
          if (opt['id']?.toString() == correctId) {
            return opt['text']?.toString() ?? '';
          }
        }
        return readString('audio_text');
      case ExerciseType.dialogue:
        final correctId = readString('correct_option_id');
        for (final opt in readMapList('options')) {
          if (opt['id']?.toString() == correctId) {
            return opt['text_en']?.toString() ?? opt['text']?.toString() ?? '';
          }
        }
        return '';
      case ExerciseType.wordBank:
        final accepted = readStringList('accepted_answers');
        if (accepted.isNotEmpty) {
          return accepted.first;
        }
        return readStringList('correct_tokens').join(' ');
      case ExerciseType.translateToEn:
      case ExerciseType.translateToNative:
      case ExerciseType.listening:
        final accepted = readStringList('accepted_answers');
        if (accepted.isNotEmpty) {
          return accepted.first;
        }
        return readString('audio_text');
      case ExerciseType.speaking:
        return readString('target_text');
      case ExerciseType.matchPairs:
        final pairs = readMapList('pairs');
        return pairs
            .map((p) => '${p['left'] ?? ''} = ${p['right'] ?? ''}')
            .join(', ');
      case ExerciseType.fillBlank:
        final blank = readString('blank_answer');
        final template = readString('sentence_template');
        if (template.contains('___') && blank.isNotEmpty) {
          return template.replaceFirst('___', blank);
        }
        return blank;
      case ExerciseType.flashcard:
        final word = readString('word');
        final tr = readString('translation_ur');
        return tr.isNotEmpty ? '$word — $tr' : word;
      case ExerciseType.sentenceCorrection:
        final corrected = readString('corrected_sentence');
        if (corrected.isNotEmpty) {
          return corrected;
        }
        final accepted = readStringList('accepted_answers');
        return accepted.isNotEmpty ? accepted.first : '';
    }
  }

  /// Stable SRS card item type (`vocab` for vocabulary-linked items, `exercise`
  /// otherwise).
  String get srsItemType {
    if (type == ExerciseType.flashcard && readString('vocab_id').isNotEmpty) {
      return 'vocab';
    }
    return 'exercise';
  }

  /// Stable SRS card item identifier for spaced repetition scheduling.
  String srsItemId() {
    if (type == ExerciseType.flashcard) {
      final vocabId = readString('vocab_id');
      if (vocabId.isNotEmpty) {
        return vocabId;
      }
    }
    return id;
  }

  /// Extracts any vocabulary items introduced or practiced by this exercise for
  /// the Lesson Complete "Words Learned" summary.
  List<LearnedVocabEntry> extractVocabEntries() {
    switch (type) {
      case ExerciseType.flashcard:
        final word = readString('word').trim();
        if (word.isEmpty) {
          return const <LearnedVocabEntry>[];
        }
        return <LearnedVocabEntry>[
          LearnedVocabEntry(
            word: word,
            translation: readString('translation_ur'),
            phonetic: readString('phonetic'),
            emoji: readString('emoji'),
          ),
        ];
      case ExerciseType.multipleChoice:
        final correctId = readString('correct_option_id');
        for (final opt in readMapList('options')) {
          if (opt['id']?.toString() == correctId) {
            final word = opt['text']?.toString().trim() ?? '';
            if (word.isNotEmpty) {
              return <LearnedVocabEntry>[
                LearnedVocabEntry(
                  word: word,
                  translation: readString('question'),
                  emoji:
                      opt['emoji']?.toString() ?? readString('question_emoji'),
                ),
              ];
            }
          }
        }
        return const <LearnedVocabEntry>[];
      case ExerciseType.tapHear:
        final word = readString('audio_text').trim();
        if (word.isEmpty) {
          return const <LearnedVocabEntry>[];
        }
        return <LearnedVocabEntry>[
          LearnedVocabEntry(
            word: word,
            translation: resolveExplanation('ur'),
            phonetic: readString('phonetic'),
          ),
        ];
      case ExerciseType.matchPairs:
        return <LearnedVocabEntry>[
          for (final pair in readMapList('pairs'))
            if ((pair['left']?.toString().trim() ?? '').isNotEmpty)
              LearnedVocabEntry(
                word: pair['left'].toString().trim(),
                translation: pair['right']?.toString().trim() ?? '',
                emoji: pair['emoji']?.toString() ?? '',
              ),
        ];
      case ExerciseType.fillBlank:
        final blank = readString('blank_answer').trim();
        if (blank.isEmpty) {
          return const <LearnedVocabEntry>[];
        }
        return <LearnedVocabEntry>[
          LearnedVocabEntry(
            word: blank,
            translation: readString('translation_ur'),
          ),
        ];
      case ExerciseType.wordBank:
      case ExerciseType.translateToEn:
      case ExerciseType.translateToNative:
      case ExerciseType.listening:
      case ExerciseType.speaking:
      case ExerciseType.dialogue:
      case ExerciseType.sentenceCorrection:
        return const <LearnedVocabEntry>[];
    }
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    lessonId,
    orderIndex,
    type,
    promptMap,
    payloadMap,
    hintsList,
    explanationMap,
    difficulty,
    tags,
  ];
}

/// Submission draft reported by every interactive exercise widget.
final class ExerciseSubmission extends Equatable {
  const ExerciseSubmission({
    required this.answerSummary,
    required this.isCorrect,
    this.mistakenTokens = const <String>[],
    this.skippedWithoutPenalty = false,
    this.srsSelfGrade,
    this.responseMs = 0,
  });

  final String answerSummary;
  final bool isCorrect;
  final List<String> mistakenTokens;
  final bool skippedWithoutPenalty;
  final int? srsSelfGrade;
  final int responseMs;

  ExerciseSubmission copyWith({
    String? answerSummary,
    bool? isCorrect,
    List<String>? mistakenTokens,
    bool? skippedWithoutPenalty,
    int? srsSelfGrade,
    int? responseMs,
  }) {
    return ExerciseSubmission(
      answerSummary: answerSummary ?? this.answerSummary,
      isCorrect: isCorrect ?? this.isCorrect,
      mistakenTokens: mistakenTokens ?? this.mistakenTokens,
      skippedWithoutPenalty:
          skippedWithoutPenalty ?? this.skippedWithoutPenalty,
      srsSelfGrade: srsSelfGrade ?? this.srsSelfGrade,
      responseMs: responseMs ?? this.responseMs,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    answerSummary,
    isCorrect,
    mistakenTokens,
    skippedWithoutPenalty,
    srsSelfGrade,
    responseMs,
  ];
}

/// Exact mid-lesson session snapshot persisted to `active_lesson_sessions`.
final class LessonSessionSnapshot extends Equatable {
  const LessonSessionSnapshot({
    required this.lessonId,
    required this.queueExerciseIds,
    required this.currentIndex,
    required this.initialTotal,
    required this.correctFirstTry,
    required this.totalAnswered,
    required this.currentCombo,
    required this.maxCombo,
    required this.mistakesMade,
    required this.elapsedSeconds,
    required this.learnedVocabWords,
    this.missedExerciseIds = const <String>[],
    this.speakingPassedCount = 0,
    this.listeningPassedCount = 0,
    this.flashcardsReviewedCount = 0,
  });

  final String lessonId;
  final List<String> queueExerciseIds;
  final int currentIndex;
  final int initialTotal;
  final int correctFirstTry;
  final int totalAnswered;
  final int currentCombo;
  final int maxCombo;
  final int mistakesMade;
  final int elapsedSeconds;
  final List<LearnedVocabEntry> learnedVocabWords;
  final List<String> missedExerciseIds;
  final int speakingPassedCount;
  final int listeningPassedCount;
  final int flashcardsReviewedCount;

  Map<String, Object?> toJson() => <String, Object?>{
    'lesson_id': lessonId,
    'queue_exercise_ids': queueExerciseIds,
    'current_index': currentIndex,
    'initial_total': initialTotal,
    'correct_first_try': correctFirstTry,
    'total_answered': totalAnswered,
    'current_combo': currentCombo,
    'max_combo': maxCombo,
    'mistakes_made': mistakesMade,
    'elapsed_seconds': elapsedSeconds,
    'learned_vocab_words': <Map<String, Object?>>[
      for (final item in learnedVocabWords) item.toJson(),
    ],
    'missed_exercise_ids': missedExerciseIds,
    'speaking_passed_count': speakingPassedCount,
    'listening_passed_count': listeningPassedCount,
    'flashcards_reviewed_count': flashcardsReviewedCount,
  };

  String toJsonString() => jsonEncode(toJson());

  factory LessonSessionSnapshot.fromJson(Map<String, Object?> json) {
    final queueRaw = json['queue_exercise_ids'];
    final queueIds = queueRaw is List<Object?>
        ? queueRaw.whereType<String>().toList()
        : const <String>[];

    final missedRaw = json['missed_exercise_ids'];
    final missedIds = missedRaw is List<Object?>
        ? missedRaw.whereType<String>().toList()
        : const <String>[];

    final vocabRaw = json['learned_vocab_words'];
    final learnedVocab = <LearnedVocabEntry>[];
    if (vocabRaw is List<Object?>) {
      for (final entry in vocabRaw) {
        if (entry is Map<Object?, Object?>) {
          learnedVocab.add(
            LearnedVocabEntry.fromJson(<String, Object?>{
              for (final kv in entry.entries) kv.key.toString(): kv.value,
            }),
          );
        } else if (entry is String && entry.trim().isNotEmpty) {
          learnedVocab.add(
            LearnedVocabEntry(word: entry.trim(), translation: ''),
          );
        }
      }
    }

    int readInt(String key, [int fallback = 0]) {
      final raw = json[key];
      if (raw is int) {
        return raw;
      }
      if (raw is num) {
        return raw.toInt();
      }
      return fallback;
    }

    return LessonSessionSnapshot(
      lessonId: (json['lesson_id'] ?? '').toString(),
      queueExerciseIds: queueIds,
      currentIndex: readInt('current_index'),
      initialTotal: readInt('initial_total', queueIds.length),
      correctFirstTry: readInt('correct_first_try'),
      totalAnswered: readInt('total_answered'),
      currentCombo: readInt('current_combo'),
      maxCombo: readInt('max_combo'),
      mistakesMade: readInt('mistakes_made'),
      elapsedSeconds: readInt('elapsed_seconds'),
      learnedVocabWords: learnedVocab,
      missedExerciseIds: missedIds,
      speakingPassedCount: readInt('speaking_passed_count'),
      listeningPassedCount: readInt('listening_passed_count'),
      flashcardsReviewedCount: readInt('flashcards_reviewed_count'),
    );
  }

  /// Safely decodes a JSON string into a [LessonSessionSnapshot], returning
  /// `null` on invalid JSON.
  static LessonSessionSnapshot? tryFromJsonString(String raw) {
    final map = L10nMap.decodeJsonObject(raw);
    if (map.isEmpty) {
      return null;
    }
    final snapshot = LessonSessionSnapshot.fromJson(map);
    if (snapshot.lessonId.isEmpty || snapshot.queueExerciseIds.isEmpty) {
      return null;
    }
    return snapshot;
  }

  @override
  List<Object?> get props => <Object?>[
    lessonId,
    queueExerciseIds,
    currentIndex,
    initialTotal,
    correctFirstTry,
    totalAnswered,
    currentCombo,
    maxCombo,
    mistakesMade,
    elapsedSeconds,
    learnedVocabWords,
    missedExerciseIds,
    speakingPassedCount,
    listeningPassedCount,
    flashcardsReviewedCount,
  ];
}

final RegExp _smartApostrophes = RegExp('[\u2018\u2019\u02BC`]');
final RegExp _punctuationPattern = RegExp(
  r'''[.,!?;:"'()\[\]{}\-–—…،۔؟؛/\\|@#$%^&*_+=~<>«»“”‘’]''',
);
final RegExp _multiWhitespace = RegExp(r'\s+');

/// Normalizes typed or word-bank answers across English and Urdu/Arabic scripts
/// by ignoring punctuation, extra whitespace, and ASCII letter case.
String normalizeAnswer(String input) {
  final unifiedQuotes = input.replaceAll(_smartApostrophes, "'");
  final withoutPunctuation = unifiedQuotes.replaceAll(_punctuationPattern, ' ');
  return withoutPunctuation.trim().toLowerCase().replaceAll(
    _multiWhitespace,
    ' ',
  );
}

/// Returns `true` when [candidate] matches any entry in [acceptedAnswers] after
/// applying [normalizeAnswer].
bool matchesAcceptedAnswer(String candidate, List<String> acceptedAnswers) {
  final normalizedCandidate = normalizeAnswer(candidate);
  if (normalizedCandidate.isEmpty) {
    return false;
  }
  for (final accepted in acceptedAnswers) {
    if (normalizeAnswer(accepted) == normalizedCandidate) {
      return true;
    }
  }
  return false;
}

/// Returns normalized tokens expected in [expected] that were missing from
/// [candidate], useful for mistake analytics.
List<String> extractMistakenTokens(String candidate, String expected) {
  final expectedTokens = normalizeAnswer(
    expected,
  ).split(' ').where((t) => t.isNotEmpty).toList();
  final candidateSet = normalizeAnswer(
    candidate,
  ).split(' ').where((t) => t.isNotEmpty).toSet();

  return <String>[
    for (final token in expectedTokens)
      if (!candidateSet.contains(token)) token,
  ];
}

/// Deterministic Fisher-Yates shuffle seeded by [seedKey] so exercise tiles stay
/// stable across widget rebuilds while remaining varied per exercise.
List<T> deterministicShuffle<T>(List<T> items, String seedKey) {
  final copy = List<T>.of(items);
  var hash = 0x811C9DC5;
  for (final unit in seedKey.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  var state = hash == 0 ? 0x9E3779B9 : hash;

  int nextInt(int maxExclusive) {
    state ^= (state << 13) & 0xFFFFFFFF;
    state ^= state >> 17;
    state ^= (state << 5) & 0xFFFFFFFF;
    state &= 0xFFFFFFFF;
    return state % maxExclusive;
  }

  for (var i = copy.length - 1; i > 0; i--) {
    final j = nextInt(i + 1);
    final tmp = copy[i];
    copy[i] = copy[j];
    copy[j] = tmp;
  }
  return copy;
}
