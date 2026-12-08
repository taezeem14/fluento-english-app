import 'dart:convert';
import 'dart:math' as math;

import 'package:equatable/equatable.dart';

/// How an offline [TranslationMatch] was resolved from local SQLite packs.
enum TranslationMatchKind { exactSentence, vocabExact, phraseGloss, wordByWord }

/// A paired English and native-language example sentence.
final class TranslationExample extends Equatable {
  const TranslationExample({
    required this.english,
    required this.translated,
    required this.targetLang,
  });

  final String english;
  final String translated;
  final String targetLang;

  @override
  List<Object?> get props => [english, translated, targetLang];

  @override
  bool get stringify => true;
}

/// Offline translation result produced by [OfflineTranslationEngine].
final class TranslationMatch extends Equatable {
  const TranslationMatch({
    required this.sourceText,
    required this.translatedText,
    required this.sourceLang,
    required this.targetLang,
    required this.confidence,
    required this.matchKind,
    this.phonetic = '',
    this.examples = const <TranslationExample>[],
    this.pos,
  });

  final String sourceText;
  final String translatedText;
  final String sourceLang;
  final String targetLang;
  final double confidence;
  final TranslationMatchKind matchKind;
  final String phonetic;
  final List<TranslationExample> examples;
  final String? pos;

  @override
  List<Object?> get props => [
    sourceText,
    translatedText,
    sourceLang,
    targetLang,
    confidence,
    matchKind,
    phonetic,
    examples,
    pos,
  ];

  @override
  bool get stringify => true;
}

/// Pure-Dart representation of a vocabulary row indexed for offline translation
/// and dictionary lookup.
final class OfflineVocabEntry extends Equatable {
  const OfflineVocabEntry({
    required this.id,
    required this.word,
    required this.pos,
    required this.translations,
    this.phonetic = '',
    this.inlineExamples = const <TranslationExample>[],
    this.exampleSentenceIds = const <String>[],
    this.cefr = 'A1',
    this.frequencyRank = 0,
    this.emoji,
  });

  final String id;
  final String word;
  final String pos;
  final String phonetic;
  final Map<String, String> translations;
  final List<TranslationExample> inlineExamples;
  final List<String> exampleSentenceIds;
  final String cefr;
  final int frequencyRank;
  final String? emoji;

  @override
  List<Object?> get props => [
    id,
    word,
    pos,
    phonetic,
    translations,
    inlineExamples,
    exampleSentenceIds,
    cefr,
    frequencyRank,
    emoji,
  ];
}

/// Pure-Dart representation of a parallel sentence row indexed for offline
/// translation and dictionary examples.
final class OfflineSentenceEntry extends Equatable {
  const OfflineSentenceEntry({
    required this.id,
    required this.english,
    required this.translations,
    this.difficulty = 1,
    this.audioHint = '',
  });

  final String id;
  final String english;
  final Map<String, String> translations;
  final int difficulty;
  final String audioHint;

  @override
  List<Object?> get props => [id, english, translations, difficulty, audioHint];
}

/// Rich local SQLite dictionary entry aggregating multilingual translations and
/// example sentences.
final class LocalDictionaryEntry extends Equatable {
  const LocalDictionaryEntry({
    required this.id,
    required this.word,
    required this.pos,
    required this.phonetic,
    required this.cefr,
    required this.translations,
    this.emoji,
    this.examples = const <TranslationExample>[],
  });

  final String id;
  final String word;
  final String pos;
  final String phonetic;
  final String cefr;
  final Map<String, String> translations;
  final String? emoji;
  final List<TranslationExample> examples;

  @override
  List<Object?> get props => [
    id,
    word,
    pos,
    phonetic,
    cefr,
    translations,
    emoji,
    examples,
  ];
}

/// Optional cached definition entry fetched from dictionaryapi.dev when the
/// learner explicitly enables online dictionary lookups.
final class OnlineDictionaryEntry extends Equatable {
  const OnlineDictionaryEntry({
    required this.word,
    required this.phonetic,
    required this.partOfSpeech,
    required this.definitions,
    required this.examples,
    required this.fromCache,
  });

  factory OnlineDictionaryEntry.fromJson(
    Map<String, Object?> json, {
    bool fromCache = false,
  }) {
    final rawDefs = json['definitions'];
    final definitions = <String>[
      if (rawDefs is List<Object?>)
        for (final item in rawDefs)
          if (item is String && item.trim().isNotEmpty) item.trim(),
    ];

    final rawExamples = json['examples'];
    final examples = <String>[
      if (rawExamples is List<Object?>)
        for (final item in rawExamples)
          if (item is String && item.trim().isNotEmpty) item.trim(),
    ];

    return OnlineDictionaryEntry(
      word: (json['word'] as String? ?? '').trim(),
      phonetic: (json['phonetic'] as String? ?? '').trim(),
      partOfSpeech: (json['partOfSpeech'] as String? ?? '').trim(),
      definitions: definitions,
      examples: examples,
      fromCache: fromCache,
    );
  }

  /// Parses the standard `https://api.dictionaryapi.dev/api/v2/entries/en/{w}`
  /// JSON array response.
  factory OnlineDictionaryEntry.fromDictionaryApiJson(
    List<Object?> payload, {
    required String fallbackWord,
    bool fromCache = false,
  }) {
    var word = fallbackWord.trim();
    var phonetic = '';
    var partOfSpeech = '';
    final definitions = <String>[];
    final examples = <String>[];

    for (final rawEntry in payload) {
      if (rawEntry is! Map<Object?, Object?>) {
        continue;
      }
      final entryWord = rawEntry['word'];
      if (entryWord is String && entryWord.trim().isNotEmpty) {
        word = entryWord.trim();
      }
      final topPhonetic = rawEntry['phonetic'];
      if (phonetic.isEmpty &&
          topPhonetic is String &&
          topPhonetic.trim().isNotEmpty) {
        phonetic = topPhonetic.trim();
      }
      final phonetics = rawEntry['phonetics'];
      if (phonetic.isEmpty && phonetics is List<Object?>) {
        for (final item in phonetics) {
          if (item is Map<Object?, Object?>) {
            final text = item['text'];
            if (text is String && text.trim().isNotEmpty) {
              phonetic = text.trim();
              break;
            }
          }
        }
      }

      final meanings = rawEntry['meanings'];
      if (meanings is! List<Object?>) {
        continue;
      }
      for (final rawMeaning in meanings) {
        if (rawMeaning is! Map<Object?, Object?>) {
          continue;
        }
        final pos = rawMeaning['partOfSpeech'];
        if (partOfSpeech.isEmpty && pos is String && pos.trim().isNotEmpty) {
          partOfSpeech = pos.trim();
        }
        final defs = rawMeaning['definitions'];
        if (defs is! List<Object?>) {
          continue;
        }
        for (final rawDef in defs) {
          if (rawDef is! Map<Object?, Object?>) {
            continue;
          }
          final defText = rawDef['definition'];
          if (defText is String && defText.trim().isNotEmpty) {
            definitions.add(defText.trim());
          }
          final exText = rawDef['example'];
          if (exText is String && exText.trim().isNotEmpty) {
            examples.add(exText.trim());
          }
          if (definitions.length >= 6) {
            break;
          }
        }
        if (definitions.length >= 6) {
          break;
        }
      }
    }

    return OnlineDictionaryEntry(
      word: word,
      phonetic: phonetic,
      partOfSpeech: partOfSpeech,
      definitions: definitions,
      examples: examples,
      fromCache: fromCache,
    );
  }

  final String word;
  final String phonetic;
  final String partOfSpeech;
  final List<String> definitions;
  final List<String> examples;
  final bool fromCache;

  OnlineDictionaryEntry copyWith({
    String? word,
    String? phonetic,
    String? partOfSpeech,
    List<String>? definitions,
    List<String>? examples,
    bool? fromCache,
  }) {
    return OnlineDictionaryEntry(
      word: word ?? this.word,
      phonetic: phonetic ?? this.phonetic,
      partOfSpeech: partOfSpeech ?? this.partOfSpeech,
      definitions: definitions ?? this.definitions,
      examples: examples ?? this.examples,
      fromCache: fromCache ?? this.fromCache,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'word': word,
    'phonetic': phonetic,
    'partOfSpeech': partOfSpeech,
    'definitions': definitions,
    'examples': examples,
  };

  @override
  List<Object?> get props => [
    word,
    phonetic,
    partOfSpeech,
    definitions,
    examples,
    fromCache,
  ];

  @override
  bool get stringify => true;
}

/// 100% offline bidirectional translation and local dictionary search engine
/// powered by indexed vocabulary items and parallel sentences.
class OfflineTranslationEngine {
  OfflineTranslationEngine({
    required List<OfflineVocabEntry> vocab,
    required List<OfflineSentenceEntry> sentences,
  }) : _vocab = List<OfflineVocabEntry>.unmodifiable(vocab),
       _sentences = List<OfflineSentenceEntry>.unmodifiable(sentences) {
    _buildIndexes();
  }

  /// Supported language codes for offline translation.
  static const List<String> supportedLanguages = <String>[
    'en',
    'ur',
    'hi',
    'ar',
    'ps',
    'bn',
  ];

  static final RegExp _edgePunctuationPattern = RegExp(
    r'^[\s\.,!?\u061F\u060C\u061B:;()\[\]{}"\u201C\u201D\u2018\u2019\-—–]+|[\s\.,!?\u061F\u060C\u061B:;()\[\]{}"\u201C\u201D\u2018\u2019\-—–]+$',
  );
  static final RegExp _whitespacePattern = RegExp(r'\s+');
  static final RegExp _parentheticalPattern = RegExp(r'\([^)]*\)');
  static final RegExp _splitSeparatorsPattern = RegExp('[,/،؛]+');

  static const Map<String, String> _irregularEnglishLemmas = <String, String>{
    'am': 'be',
    'is': 'be',
    'are': 'be',
    'was': 'be',
    'were': 'be',
    'been': 'be',
    'being': 'be',
    'has': 'have',
    'had': 'have',
    'having': 'have',
    'does': 'do',
    'did': 'do',
    'done': 'do',
    'doing': 'do',
    'goes': 'go',
    'went': 'go',
    'gone': 'go',
    'going': 'go',
    'came': 'come',
    'coming': 'come',
    'saw': 'see',
    'seen': 'see',
    'said': 'say',
    'men': 'man',
    'women': 'woman',
    'children': 'child',
    'people': 'people',
    'better': 'good',
    'best': 'good',
    'worse': 'bad',
    'worst': 'bad',
  };

  final List<OfflineVocabEntry> _vocab;
  final List<OfflineSentenceEntry> _sentences;

  final Map<String, List<OfflineVocabEntry>> _vocabByEn =
      <String, List<OfflineVocabEntry>>{};
  final Map<String, Map<String, List<OfflineVocabEntry>>> _vocabByLang =
      <String, Map<String, List<OfflineVocabEntry>>>{};
  final Map<String, OfflineSentenceEntry> _sentencesById =
      <String, OfflineSentenceEntry>{};
  final Map<String, List<OfflineSentenceEntry>> _sentencesByEn =
      <String, List<OfflineSentenceEntry>>{};
  final Map<String, Map<String, List<OfflineSentenceEntry>>> _sentencesByLang =
      <String, Map<String, List<OfflineSentenceEntry>>>{};

  int get vocabCount => _vocab.length;
  int get sentenceCount => _sentences.length;

  /// Parses a JSON string map (such as `translationsJson`) into a flat
  /// `Map<String, String>`.
  static Map<String, String> parseTranslationsJson(String jsonStr) {
    final trimmed = jsonStr.trim();
    if (trimmed.isEmpty || !trimmed.startsWith('{')) {
      return const <String, String>{};
    }
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map<Object?, Object?>) {
        return const <String, String>{};
      }
      final result = <String, String>{};
      for (final entry in decoded.entries) {
        final key = normalizeLangCode(entry.key.toString());
        final val = entry.value;
        if (val is String && val.trim().isNotEmpty) {
          result[key] = val.trim();
        }
      }
      return result;
    } on FormatException {
      return const <String, String>{};
    }
  }

  /// Parses `exampleIdsJson` which may contain either a list of sentence IDs
  /// (`["s_0001"]`) or an inline `{"en": "...", "ur": "..."}` object.
  static ({List<String> sentenceIds, List<TranslationExample> inlineExamples})
  parseExampleIdsJson(String jsonStr) {
    final trimmed = jsonStr.trim();
    if (trimmed.isEmpty) {
      return (
        sentenceIds: const <String>[],
        inlineExamples: const <TranslationExample>[],
      );
    }
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is List<Object?>) {
        final ids = <String>[
          for (final item in decoded)
            if (item is String && item.trim().isNotEmpty) item.trim(),
        ];
        return (sentenceIds: ids, inlineExamples: const <TranslationExample>[]);
      }
      if (decoded is Map<Object?, Object?>) {
        final en = (decoded['en'] as String? ?? '').trim();
        if (en.isEmpty) {
          return (
            sentenceIds: const <String>[],
            inlineExamples: const <TranslationExample>[],
          );
        }
        final inline = <TranslationExample>[];
        for (final entry in decoded.entries) {
          final key = normalizeLangCode(entry.key.toString());
          if (key == 'en') {
            continue;
          }
          final val = entry.value;
          if (val is String && val.trim().isNotEmpty) {
            inline.add(
              TranslationExample(
                english: en,
                translated: val.trim(),
                targetLang: key,
              ),
            );
          }
        }
        return (sentenceIds: const <String>[], inlineExamples: inline);
      }
    } on FormatException {
      return (
        sentenceIds: const <String>[],
        inlineExamples: const <TranslationExample>[],
      );
    }
    return (
      sentenceIds: const <String>[],
      inlineExamples: const <TranslationExample>[],
    );
  }

  /// Normalizes locale tags (`ur_PK`, `en-US`) to base lowercase codes.
  static String normalizeLangCode(String code) {
    final trimmed = code.trim().toLowerCase();
    final sepIndex = trimmed.indexOf(RegExp('[-_]'));
    if (sepIndex > 0) {
      return trimmed.substring(0, sepIndex);
    }
    return trimmed;
  }

  void _buildIndexes() {
    for (final sentence in _sentences) {
      _sentencesById[sentence.id] = sentence;
      final normEn = _normalizeText(sentence.english);
      if (normEn.isNotEmpty) {
        _sentencesByEn
            .putIfAbsent(normEn, () => <OfflineSentenceEntry>[])
            .add(sentence);
      }
      for (final entry in sentence.translations.entries) {
        final lang = normalizeLangCode(entry.key);
        final normNative = _normalizeText(entry.value);
        if (normNative.isEmpty) {
          continue;
        }
        final langMap = _sentencesByLang.putIfAbsent(
          lang,
          () => <String, List<OfflineSentenceEntry>>{},
        );
        langMap
            .putIfAbsent(normNative, () => <OfflineSentenceEntry>[])
            .add(sentence);
      }
    }

    for (final item in _vocab) {
      final normEn = _normalizeText(item.word);
      if (normEn.isNotEmpty) {
        _vocabByEn.putIfAbsent(normEn, () => <OfflineVocabEntry>[]).add(item);
      }
      for (final entry in item.translations.entries) {
        final lang = normalizeLangCode(entry.key);
        final rawTranslation = entry.value.trim();
        if (rawTranslation.isEmpty) {
          continue;
        }
        final langMap = _vocabByLang.putIfAbsent(
          lang,
          () => <String, List<OfflineVocabEntry>>{},
        );
        for (final variant in _extractNativeIndexVariants(rawTranslation)) {
          langMap.putIfAbsent(variant, () => <OfflineVocabEntry>[]).add(item);
        }
      }
    }
  }

  /// Translates [query] offline between [sourceLang] and [targetLang].
  List<TranslationMatch> translate({
    required String query,
    required String sourceLang,
    required String targetLang,
    int maxResults = 8,
  }) {
    final trimmed = query.trim();
    if (trimmed.isEmpty || maxResults <= 0) {
      return const <TranslationMatch>[];
    }

    final src = normalizeLangCode(sourceLang);
    final tgt = normalizeLangCode(targetLang);
    final normQuery = _normalizeText(trimmed);
    if (normQuery.isEmpty) {
      return const <TranslationMatch>[];
    }

    if (src == tgt) {
      final isSingleWord = !_whitespacePattern.hasMatch(normQuery);
      return <TranslationMatch>[
        TranslationMatch(
          sourceText: trimmed,
          translatedText: trimmed,
          sourceLang: src,
          targetLang: tgt,
          confidence: 1,
          matchKind: isSingleWord
              ? TranslationMatchKind.vocabExact
              : TranslationMatchKind.exactSentence,
        ),
      ];
    }

    final results = <TranslationMatch>[];
    if (src == 'en') {
      _translateFromEnglish(
        rawQuery: trimmed,
        normQuery: normQuery,
        targetLang: tgt,
        out: results,
      );
    } else if (tgt == 'en') {
      _translateToEnglish(
        rawQuery: trimmed,
        normQuery: normQuery,
        sourceLang: src,
        out: results,
      );
    } else {
      _translateBetweenNativeLanguages(
        rawQuery: trimmed,
        normQuery: normQuery,
        sourceLang: src,
        targetLang: tgt,
        out: results,
      );
    }

    return _dedupeAndRank(results, maxResults: maxResults);
  }

  /// Searches local SQLite vocabulary items by English or native text.
  List<LocalDictionaryEntry> lookupDictionary(
    String query, {
    String preferredLang = 'ur',
    int limit = 20,
  }) {
    final trimmed = query.trim();
    if (trimmed.isEmpty || limit <= 0) {
      return const <LocalDictionaryEntry>[];
    }

    final normQuery = _normalizeText(trimmed);
    if (normQuery.isEmpty) {
      return const <LocalDictionaryEntry>[];
    }
    final lang = normalizeLangCode(preferredLang);

    final scored = <String, ({int score, OfflineVocabEntry entry})>{};

    void record(OfflineVocabEntry entry, int score) {
      final existing = scored[entry.id];
      if (existing == null || score > existing.score) {
        scored[entry.id] = (score: score, entry: entry);
      }
    }

    // 1. Exact English & inflected English lemma matches.
    final candidates = _englishStemCandidates(normQuery);
    for (var i = 0; i < candidates.length; i++) {
      final candidate = candidates[i];
      final exactList = _vocabByEn[candidate];
      if (exactList != null) {
        final score = i == 0 ? 100 : 92 - i;
        for (final entry in exactList) {
          record(entry, score);
        }
      }
    }

    // 2. Exact native matches across preferred language and other supported
    //    languages.
    for (final entry in _vocabByLang.entries) {
      final list = entry.value[normQuery];
      if (list != null) {
        final bonus = entry.key == lang ? 100 : 94;
        for (final item in list) {
          record(item, bonus);
        }
      }
    }

    // 3. Prefix and substring matches across English and native translations.
    for (final item in _vocab) {
      final normWord = _normalizeText(item.word);
      if (normWord.startsWith(normQuery)) {
        record(item, normWord == normQuery ? 100 : 80);
      } else if (normQuery.length >= 2 && normWord.contains(normQuery)) {
        record(item, 65);
      }

      for (final trans in item.translations.entries) {
        final normTrans = _normalizeText(trans.value);
        if (normTrans == normQuery) {
          record(item, trans.key == lang ? 99 : 93);
        } else if (normTrans.startsWith(normQuery)) {
          record(item, 76);
        } else if (normQuery.length >= 2 && normTrans.contains(normQuery)) {
          record(item, 60);
        }
      }
    }

    final sorted = scored.values.toList()
      ..sort((a, b) {
        final scoreCmp = b.score.compareTo(a.score);
        if (scoreCmp != 0) {
          return scoreCmp;
        }
        return a.entry.frequencyRank.compareTo(b.entry.frequencyRank);
      });

    return sorted
        .take(limit)
        .map((s) => _toLocalDictionaryEntry(s.entry, preferredLang: lang))
        .toList();
  }

  void _translateFromEnglish({
    required String rawQuery,
    required String normQuery,
    required String targetLang,
    required List<TranslationMatch> out,
  }) {
    // 1. Exact sentence match.
    final exactSentences = _sentencesByEn[normQuery];
    if (exactSentences != null) {
      for (final sentence in exactSentences) {
        final translated = sentence.translations[targetLang];
        if (translated != null && translated.isNotEmpty) {
          out.add(
            TranslationMatch(
              sourceText: sentence.english,
              translatedText: translated,
              sourceLang: 'en',
              targetLang: targetLang,
              confidence: 1,
              matchKind: TranslationMatchKind.exactSentence,
              examples: <TranslationExample>[
                TranslationExample(
                  english: sentence.english,
                  translated: translated,
                  targetLang: targetLang,
                ),
              ],
            ),
          );
        }
      }
    }

    // 2. Single-word lookup with inflection stripping.
    final tokens = _tokenize(normQuery);
    if (tokens.length == 1) {
      final token = tokens.first;
      final candidates = _englishStemCandidates(token);
      for (var i = 0; i < candidates.length; i++) {
        final entries = _vocabByEn[candidates[i]];
        if (entries == null) {
          continue;
        }
        final isExactBase = i == 0;
        for (final entry in entries) {
          final translated = entry.translations[targetLang];
          if (translated == null || translated.isEmpty) {
            continue;
          }
          out.add(
            TranslationMatch(
              sourceText: entry.word,
              translatedText: translated,
              sourceLang: 'en',
              targetLang: targetLang,
              confidence: isExactBase ? 0.98 : 0.9,
              matchKind: TranslationMatchKind.vocabExact,
              phonetic: entry.phonetic,
              pos: entry.pos,
              examples: _resolveExamplesForVocab(entry, targetLang),
            ),
          );
        }
      }
    }

    // 3. Fuzzy / substring sentence matches.
    _collectFuzzyEnglishSentences(
      normQuery: normQuery,
      queryTokens: tokens,
      targetLang: targetLang,
      out: out,
    );

    // 4. Multi-word word-by-word gloss fallback when no exact sentence matched.
    final hasExactSentence = out.any(
      (m) => m.matchKind == TranslationMatchKind.exactSentence,
    );
    if (!hasExactSentence && tokens.length >= 2) {
      final glossMatch = _buildWordByWordEnglishToNative(
        rawQuery: rawQuery,
        tokens: tokens,
        targetLang: targetLang,
      );
      if (glossMatch != null) {
        out.add(glossMatch);
      }
    }
  }

  void _translateToEnglish({
    required String rawQuery,
    required String normQuery,
    required String sourceLang,
    required List<TranslationMatch> out,
  }) {
    // 1. Exact sentence match in sourceLang.
    final exactSentences = _sentencesByLang[sourceLang]?[normQuery];
    if (exactSentences != null) {
      for (final sentence in exactSentences) {
        final sourceText = sentence.translations[sourceLang] ?? rawQuery;
        out.add(
          TranslationMatch(
            sourceText: sourceText,
            translatedText: sentence.english,
            sourceLang: sourceLang,
            targetLang: 'en',
            confidence: 1,
            matchKind: TranslationMatchKind.exactSentence,
            examples: <TranslationExample>[
              TranslationExample(
                english: sentence.english,
                translated: sourceText,
                targetLang: sourceLang,
              ),
            ],
          ),
        );
      }
    }

    // 2. Single or exact native vocab lookup.
    final nativeVocabMatches = _vocabByLang[sourceLang]?[normQuery];
    if (nativeVocabMatches != null) {
      for (final entry in nativeVocabMatches) {
        final nativeText = entry.translations[sourceLang] ?? rawQuery;
        out.add(
          TranslationMatch(
            sourceText: nativeText,
            translatedText: entry.word,
            sourceLang: sourceLang,
            targetLang: 'en',
            confidence: 0.96,
            matchKind: TranslationMatchKind.vocabExact,
            phonetic: entry.phonetic,
            pos: entry.pos,
            examples: _resolveExamplesForVocab(entry, sourceLang),
          ),
        );
      }
    }

    // 3. Fuzzy / substring native sentence matches.
    final tokens = _tokenize(normQuery);
    _collectFuzzyNativeSentences(
      normQuery: normQuery,
      queryTokens: tokens,
      sourceLang: sourceLang,
      targetLang: 'en',
      out: out,
    );

    // 4. Multi-word word-by-word native -> English gloss fallback.
    final hasExactSentence = out.any(
      (m) => m.matchKind == TranslationMatchKind.exactSentence,
    );
    if (!hasExactSentence && tokens.length >= 2) {
      final glossMatch = _buildWordByWordNativeToEnglish(
        rawQuery: rawQuery,
        tokens: tokens,
        sourceLang: sourceLang,
      );
      if (glossMatch != null) {
        out.add(glossMatch);
      }
    }
  }

  void _translateBetweenNativeLanguages({
    required String rawQuery,
    required String normQuery,
    required String sourceLang,
    required String targetLang,
    required List<TranslationMatch> out,
  }) {
    final exactSentences = _sentencesByLang[sourceLang]?[normQuery];
    if (exactSentences != null) {
      for (final sentence in exactSentences) {
        final translated = sentence.translations[targetLang];
        if (translated != null && translated.isNotEmpty) {
          out.add(
            TranslationMatch(
              sourceText: sentence.translations[sourceLang] ?? rawQuery,
              translatedText: translated,
              sourceLang: sourceLang,
              targetLang: targetLang,
              confidence: 0.98,
              matchKind: TranslationMatchKind.exactSentence,
              examples: <TranslationExample>[
                TranslationExample(
                  english: sentence.english,
                  translated: translated,
                  targetLang: targetLang,
                ),
              ],
            ),
          );
        }
      }
    }

    final vocabMatches = _vocabByLang[sourceLang]?[normQuery];
    if (vocabMatches != null) {
      for (final entry in vocabMatches) {
        final translated = entry.translations[targetLang];
        if (translated != null && translated.isNotEmpty) {
          out.add(
            TranslationMatch(
              sourceText: entry.translations[sourceLang] ?? rawQuery,
              translatedText: translated,
              sourceLang: sourceLang,
              targetLang: targetLang,
              confidence: 0.94,
              matchKind: TranslationMatchKind.vocabExact,
              phonetic: entry.phonetic,
              pos: entry.pos,
              examples: _resolveExamplesForVocab(entry, targetLang),
            ),
          );
        }
      }
    }
  }

  void _collectFuzzyEnglishSentences({
    required String normQuery,
    required List<String> queryTokens,
    required String targetLang,
    required List<TranslationMatch> out,
  }) {
    if (normQuery.length < 2) {
      return;
    }
    final scored = <({double score, OfflineSentenceEntry sentence})>[];
    final queryTokenSet = queryTokens.toSet();

    for (final sentence in _sentences) {
      final translated = sentence.translations[targetLang];
      if (translated == null || translated.isEmpty) {
        continue;
      }
      final normEn = _normalizeText(sentence.english);
      if (normEn == normQuery) {
        continue;
      }

      double? score;
      if (normEn.contains(normQuery)) {
        final ratio = normQuery.length / math.max(1, normEn.length);
        score = 0.74 + 0.14 * ratio;
      } else if (normQuery.contains(normEn) && normEn.length >= 4) {
        final ratio = normEn.length / math.max(1, normQuery.length);
        score = 0.70 + 0.14 * ratio;
      } else if (queryTokenSet.length >= 2) {
        final sentenceTokens = _tokenize(normEn).toSet();
        final overlap = queryTokenSet.intersection(sentenceTokens).length;
        if (overlap >= 2) {
          final union = queryTokenSet.union(sentenceTokens).length;
          final jaccard = overlap / math.max(1, union);
          if (jaccard >= 0.35) {
            score = 0.62 + 0.24 * jaccard;
          }
        }
      }

      if (score != null) {
        scored.add((score: score.clamp(0.55, 0.89), sentence: sentence));
      }
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    for (final item in scored.take(4)) {
      final translated = item.sentence.translations[targetLang]!;
      out.add(
        TranslationMatch(
          sourceText: item.sentence.english,
          translatedText: translated,
          sourceLang: 'en',
          targetLang: targetLang,
          confidence: double.parse(item.score.toStringAsFixed(2)),
          matchKind: TranslationMatchKind.phraseGloss,
          examples: <TranslationExample>[
            TranslationExample(
              english: item.sentence.english,
              translated: translated,
              targetLang: targetLang,
            ),
          ],
        ),
      );
    }
  }

  void _collectFuzzyNativeSentences({
    required String normQuery,
    required List<String> queryTokens,
    required String sourceLang,
    required String targetLang,
    required List<TranslationMatch> out,
  }) {
    if (normQuery.length < 2) {
      return;
    }
    final scored = <({double score, OfflineSentenceEntry sentence})>[];
    final queryTokenSet = queryTokens.toSet();

    for (final sentence in _sentences) {
      final sourceText = sentence.translations[sourceLang];
      if (sourceText == null || sourceText.isEmpty) {
        continue;
      }
      final normNative = _normalizeText(sourceText);
      if (normNative == normQuery) {
        continue;
      }

      double? score;
      if (normNative.contains(normQuery)) {
        final ratio = normQuery.length / math.max(1, normNative.length);
        score = 0.74 + 0.14 * ratio;
      } else if (normQuery.contains(normNative) && normNative.length >= 4) {
        final ratio = normNative.length / math.max(1, normQuery.length);
        score = 0.70 + 0.14 * ratio;
      } else if (queryTokenSet.length >= 2) {
        final sentenceTokens = _tokenize(normNative).toSet();
        final overlap = queryTokenSet.intersection(sentenceTokens).length;
        if (overlap >= 2) {
          final union = queryTokenSet.union(sentenceTokens).length;
          final jaccard = overlap / math.max(1, union);
          if (jaccard >= 0.35) {
            score = 0.62 + 0.24 * jaccard;
          }
        }
      }

      if (score != null) {
        scored.add((score: score.clamp(0.55, 0.89), sentence: sentence));
      }
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    for (final item in scored.take(4)) {
      final sourceText = item.sentence.translations[sourceLang]!;
      out.add(
        TranslationMatch(
          sourceText: sourceText,
          translatedText: item.sentence.english,
          sourceLang: sourceLang,
          targetLang: targetLang,
          confidence: double.parse(item.score.toStringAsFixed(2)),
          matchKind: TranslationMatchKind.phraseGloss,
          examples: <TranslationExample>[
            TranslationExample(
              english: item.sentence.english,
              translated: sourceText,
              targetLang: sourceLang,
            ),
          ],
        ),
      );
    }
  }

  TranslationMatch? _buildWordByWordEnglishToNative({
    required String rawQuery,
    required List<String> tokens,
    required String targetLang,
  }) {
    final glossTokens = <String>[];
    var matchedCount = 0;

    for (final token in tokens) {
      String? translatedToken;
      for (final candidate in _englishStemCandidates(token)) {
        final entries = _vocabByEn[candidate];
        if (entries == null) {
          continue;
        }
        for (final entry in entries) {
          final trans = entry.translations[targetLang];
          if (trans != null && trans.isNotEmpty) {
            translatedToken = _stripParenthetical(trans);
            break;
          }
        }
        if (translatedToken != null) {
          break;
        }
      }
      if (translatedToken != null) {
        glossTokens.add(translatedToken);
        matchedCount++;
      } else {
        glossTokens.add(token);
      }
    }

    if (matchedCount == 0) {
      return null;
    }

    final coverage = matchedCount / tokens.length;
    final confidence = double.parse(
      (0.45 + 0.35 * coverage).clamp(0.45, 0.80).toStringAsFixed(2),
    );
    return TranslationMatch(
      sourceText: rawQuery,
      translatedText: glossTokens.join(' '),
      sourceLang: 'en',
      targetLang: targetLang,
      confidence: confidence,
      matchKind: TranslationMatchKind.wordByWord,
    );
  }

  TranslationMatch? _buildWordByWordNativeToEnglish({
    required String rawQuery,
    required List<String> tokens,
    required String sourceLang,
  }) {
    final glossTokens = <String>[];
    var matchedCount = 0;
    final langMap = _vocabByLang[sourceLang];

    for (final token in tokens) {
      final entries = langMap?[token];
      if (entries != null && entries.isNotEmpty) {
        glossTokens.add(entries.first.word);
        matchedCount++;
      } else {
        glossTokens.add(token);
      }
    }

    if (matchedCount == 0) {
      return null;
    }

    final coverage = matchedCount / tokens.length;
    final confidence = double.parse(
      (0.45 + 0.35 * coverage).clamp(0.45, 0.80).toStringAsFixed(2),
    );
    return TranslationMatch(
      sourceText: rawQuery,
      translatedText: glossTokens.join(' '),
      sourceLang: sourceLang,
      targetLang: 'en',
      confidence: confidence,
      matchKind: TranslationMatchKind.wordByWord,
    );
  }

  LocalDictionaryEntry _toLocalDictionaryEntry(
    OfflineVocabEntry entry, {
    required String preferredLang,
  }) {
    final examples = <TranslationExample>[];
    final seenEnglish = <String>{};

    for (final ex in entry.inlineExamples) {
      if (ex.targetLang == preferredLang && seenEnglish.add(ex.english)) {
        examples.add(ex);
      }
    }
    for (final ex in entry.inlineExamples) {
      if (seenEnglish.add(ex.english)) {
        examples.add(ex);
      }
    }

    for (final sentenceId in entry.exampleSentenceIds) {
      final sentence = _sentencesById[sentenceId];
      if (sentence == null) {
        continue;
      }
      final trans =
          sentence.translations[preferredLang] ??
          sentence.translations['ur'] ??
          '';
      if (trans.isNotEmpty && seenEnglish.add(sentence.english)) {
        examples.add(
          TranslationExample(
            english: sentence.english,
            translated: trans,
            targetLang: sentence.translations.containsKey(preferredLang)
                ? preferredLang
                : 'ur',
          ),
        );
      }
    }

    if (examples.length < 3) {
      final normWord = _normalizeText(entry.word);
      final wordPattern = RegExp('\\b${RegExp.escape(normWord)}\\b');
      for (final sentence in _sentences) {
        if (examples.length >= 3) {
          break;
        }
        final normEn = _normalizeText(sentence.english);
        if (!wordPattern.hasMatch(normEn)) {
          continue;
        }
        final trans =
            sentence.translations[preferredLang] ??
            sentence.translations['ur'] ??
            '';
        if (trans.isNotEmpty && seenEnglish.add(sentence.english)) {
          examples.add(
            TranslationExample(
              english: sentence.english,
              translated: trans,
              targetLang: sentence.translations.containsKey(preferredLang)
                  ? preferredLang
                  : 'ur',
            ),
          );
        }
      }
    }

    return LocalDictionaryEntry(
      id: entry.id,
      word: entry.word,
      pos: entry.pos,
      phonetic: entry.phonetic,
      cefr: entry.cefr,
      translations: entry.translations,
      emoji: entry.emoji,
      examples: examples,
    );
  }

  List<TranslationExample> _resolveExamplesForVocab(
    OfflineVocabEntry entry,
    String targetLang,
  ) {
    final resolved = <TranslationExample>[];
    for (final ex in entry.inlineExamples) {
      if (ex.targetLang == targetLang) {
        resolved.add(ex);
      }
    }
    for (final sentenceId in entry.exampleSentenceIds) {
      final sentence = _sentencesById[sentenceId];
      if (sentence == null) {
        continue;
      }
      final trans = sentence.translations[targetLang];
      if (trans != null && trans.isNotEmpty) {
        resolved.add(
          TranslationExample(
            english: sentence.english,
            translated: trans,
            targetLang: targetLang,
          ),
        );
      }
    }
    return resolved.take(3).toList();
  }

  List<TranslationMatch> _dedupeAndRank(
    List<TranslationMatch> matches, {
    required int maxResults,
  }) {
    final byKey = <String, TranslationMatch>{};
    for (final match in matches) {
      final key =
          '${_normalizeText(match.translatedText)}|${match.matchKind.name}';
      final existing = byKey[key];
      if (existing == null || match.confidence > existing.confidence) {
        byKey[key] = match;
      }
    }

    final sorted = byKey.values.toList()
      ..sort((a, b) {
        final confCmp = b.confidence.compareTo(a.confidence);
        if (confCmp != 0) {
          return confCmp;
        }
        return a.matchKind.index.compareTo(b.matchKind.index);
      });

    return sorted.take(maxResults).toList();
  }

  static String _normalizeText(String raw) {
    var cleaned = raw.trim().toLowerCase();
    // Normalize Arabic Yeh/Kaf variants to standard Urdu/Persian glyphs so
    // keyboard differences match seamlessly.
    cleaned = cleaned
        .replaceAll('\u064A', '\u06CC')
        .replaceAll('\u0643', '\u06A9');
    cleaned = cleaned.replaceAll(_whitespacePattern, ' ');
    cleaned = cleaned.replaceAll(_edgePunctuationPattern, '');
    return cleaned.trim();
  }

  static List<String> _tokenize(String normText) {
    if (normText.isEmpty) {
      return const <String>[];
    }
    final rawTokens = normText.split(_whitespacePattern);
    final tokens = <String>[];
    for (final token in rawTokens) {
      final cleaned = token.replaceAll(_edgePunctuationPattern, '');
      if (cleaned.isNotEmpty) {
        tokens.add(cleaned);
      }
    }
    return tokens;
  }

  static List<String> _extractNativeIndexVariants(String rawTranslation) {
    final variants = <String>{};
    final full = _normalizeText(rawTranslation);
    if (full.isNotEmpty) {
      variants.add(full);
    }

    final withoutParens = _normalizeText(_stripParenthetical(rawTranslation));
    if (withoutParens.isNotEmpty) {
      variants.add(withoutParens);
    }

    for (final part in rawTranslation.split(_splitSeparatorsPattern)) {
      final normPart = _normalizeText(_stripParenthetical(part));
      if (normPart.isNotEmpty) {
        variants.add(normPart);
      }
    }

    return variants.toList();
  }

  static String _stripParenthetical(String text) {
    return text
        .replaceAll(_parentheticalPattern, '')
        .replaceAll(_whitespacePattern, ' ')
        .trim();
  }

  /// Generates ordered English base-form candidates via simple inflection
  /// stripping (`-s`, `-es`, `-ed`, `-ing`, `-ly`) plus common irregular forms.
  static List<String> _englishStemCandidates(String normalizedToken) {
    final candidates = <String>[];

    void add(String candidate) {
      if (candidate.isNotEmpty && !candidates.contains(candidate)) {
        candidates.add(candidate);
      }
    }

    add(normalizedToken);

    final irregular = _irregularEnglishLemmas[normalizedToken];
    if (irregular != null) {
      add(irregular);
    }

    if (normalizedToken.length > 4 && normalizedToken.endsWith('ies')) {
      add('${normalizedToken.substring(0, normalizedToken.length - 3)}y');
    }
    if (normalizedToken.length > 4 && normalizedToken.endsWith('es')) {
      add(normalizedToken.substring(0, normalizedToken.length - 2));
    }
    if (normalizedToken.length > 3 && normalizedToken.endsWith('s')) {
      add(normalizedToken.substring(0, normalizedToken.length - 1));
    }

    if (normalizedToken.length > 5 && normalizedToken.endsWith('ied')) {
      add('${normalizedToken.substring(0, normalizedToken.length - 3)}y');
    }
    if (normalizedToken.length > 4 && normalizedToken.endsWith('ed')) {
      final stem = normalizedToken.substring(0, normalizedToken.length - 2);
      add(stem);
      add('${stem}e');
      if (stem.length >= 2 && stem[stem.length - 1] == stem[stem.length - 2]) {
        add(stem.substring(0, stem.length - 1));
      }
    }

    if (normalizedToken.length > 5 && normalizedToken.endsWith('ing')) {
      final stem = normalizedToken.substring(0, normalizedToken.length - 3);
      add(stem);
      add('${stem}e');
      if (stem.length >= 2 && stem[stem.length - 1] == stem[stem.length - 2]) {
        add(stem.substring(0, stem.length - 1));
      }
    }

    if (normalizedToken.length > 4 && normalizedToken.endsWith('ly')) {
      final stem = normalizedToken.substring(0, normalizedToken.length - 2);
      if (stem.endsWith('i')) {
        add('${stem.substring(0, stem.length - 1)}y');
      }
      add(stem);
      add('${stem}e');
    }

    return candidates;
  }
}
