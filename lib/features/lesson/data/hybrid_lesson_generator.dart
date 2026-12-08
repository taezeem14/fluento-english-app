import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/errors/result.dart';
import 'package:fluento/core/logging/app_logger.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

/// Summary returned after fetching and storing an online-generated lesson.
final class GeneratedLessonSummary {
  const GeneratedLessonSummary({
    required this.lessonId,
    required this.skillId,
    required this.topicTitle,
    required this.nativeLanguageCode,
    required this.cefr,
    required this.exerciseCount,
    required this.vocabCount,
    required this.sourceLabel,
  });

  final String lessonId;
  final String skillId;
  final String topicTitle;
  final String nativeLanguageCode;
  final String cefr;
  final int exerciseCount;
  final int vocabCount;
  final String sourceLabel;
}

/// Preset high-demand topics surfaced in the Online Lesson Generator sheet.
const List<({String id, String label, String iconEmoji, String cefr})>
onlineLessonTopicPresets =
    <({String id, String label, String iconEmoji, String cefr})>[
      (id: 'airport', label: 'Airport & Travel', iconEmoji: '✈️', cefr: 'A2'),
      (id: 'hospital', label: 'Doctor & Pharmacy', iconEmoji: '🏥', cefr: 'B1'),
      (id: 'interview', label: 'Job Interview', iconEmoji: '💼', cefr: 'B2'),
      (
        id: 'restaurant',
        label: 'Restaurant & Cafe',
        iconEmoji: '🍽️',
        cefr: 'A1',
      ),
      (
        id: 'shopping',
        label: 'Market & Shopping',
        iconEmoji: '🛍️',
        cefr: 'A2',
      ),
      (id: 'technology', label: 'Software & Tech', iconEmoji: '💻', cefr: 'B1'),
    ];

/// Fetches live vocabulary, IPA phonetics, example sentences, and native
/// translations via open APIs (Datamuse, Free Dictionary, Google Translate, and
/// MyMemory) and persists them permanently into Drift SQLite so every online
/// lesson remains playable 100% offline.
class HybridLessonGeneratorRepository {
  HybridLessonGeneratorRepository({
    required AppDatabase db,
    http.Client? httpClient,
    TtsService? ttsService,
    AppLogger? logger,
  }) : _db = db,
       _http = httpClient ?? http.Client(),
       _tts = ttsService,
       _logger = logger;

  static const String customUnitId = 'unit_online_custom';
  static const String customPackId = 'online_custom_lessons_v1';

  final AppDatabase _db;
  final http.Client _http;
  final TtsService? _tts;
  final AppLogger? _logger;

  /// Generates a complete 7-exercise interactive lesson on [topic] for
  /// [nativeLanguageCode] (`ur`, `hi`, `ar`, `ps`, `bn`) and saves it to
  /// SQLite for offline reuse.
  Future<Result<GeneratedLessonSummary>> generateAndStoreLesson({
    required String profileId,
    required String topic,
    required String nativeLanguageCode,
    String cefr = 'A2',
  }) async {
    final trimmedTopic = topic.trim();
    if (trimmedTopic.isEmpty) {
      return const Err<GeneratedLessonSummary>(
        ValidationFailure(message: 'Please enter a topic name first.'),
      );
    }

    final nativeLang =
        SupportedLanguage.fromCode(nativeLanguageCode).code == 'en'
        ? 'ur'
        : SupportedLanguage.fromCode(nativeLanguageCode).code;

    try {
      final englishTopic = await _ensureEnglishTopic(trimmedTopic, nativeLang);
      final candidates = await _fetchTopicWords(englishTopic);
      if (candidates.isEmpty) {
        return const Err<GeneratedLessonSummary>(
          NetworkFailure(
            message:
                'Could not reach online lesson APIs. Check your internet connection — '
                'all downloaded & bundled lessons still work offline.',
          ),
        );
      }

      final enriched = await _enrichWithDictionaryAndTranslations(
        candidates: candidates.take(4).toList(growable: false),
        englishTopic: englishTopic,
        nativeLang: nativeLang,
      );
      if (enriched.length < 3) {
        return Err<GeneratedLessonSummary>(
          NetworkFailure(
            message:
                'Not enough online results returned for "$trimmedTopic". Try a broader topic like Travel, Food, or Office.',
          ),
        );
      }

      final slug = _slugify(englishTopic);
      final stamp = DateTime.now().toUtc().millisecondsSinceEpoch;
      final skillId = 'skill_online_${slug}_$stamp';
      final lessonId = 'lesson_online_${slug}_$stamp';
      final existingSkills = await _db.contentDao.getSkillsForUnit(
        customUnitId,
      );
      final displayTitle = _titleCase(englishTopic);
      final nativeTopicTitle = await _translateSingle(
        displayTitle,
        sourceLang: 'en',
        targetLang: nativeLang,
      );

      final vocabIds = <String>[];
      final sentenceIds = <String>[];
      final spokenLines = <String>[];

      await _db.transaction(() async {
        await _ensureCustomUnitExists();

        await _db
            .into(_db.skills)
            .insertOnConflictUpdate(
              SkillsCompanion.insert(
                id: skillId,
                unitId: customUnitId,
                orderIndex: existingSkills.length,
                titleJson: jsonEncode(<String, String>{
                  'en': displayTitle,
                  nativeLang: nativeTopicTitle ?? displayTitle,
                }),
                iconName: const Value('auto_awesome'),
              ),
            );

        for (var i = 0; i < enriched.length; i++) {
          final entry = enriched[i];
          final vid = 'v_online_${stamp}_$i';
          final sid = 's_online_${stamp}_$i';
          vocabIds.add(vid);
          sentenceIds.add(sid);
          spokenLines.add(entry.word);
          spokenLines.add(entry.exampleEn);

          await _db
              .into(_db.vocabItems)
              .insertOnConflictUpdate(
                VocabItemsCompanion.insert(
                  id: vid,
                  packId: customPackId,
                  word: entry.word,
                  pos: entry.pos,
                  phonetic: Value(entry.phonetic),
                  translationsJson: jsonEncode(<String, String>{
                    nativeLang: entry.meaningNative,
                    if (nativeLang != 'ur') 'ur': entry.meaningNative,
                  }),
                  exampleIdsJson: Value(jsonEncode(<String>[sid])),
                  cefr: Value(cefr),
                  frequencyRank: Value(9000 + existingSkills.length * 10 + i),
                  unitId: const Value(customUnitId),
                ),
              );

          await _db
              .into(_db.sentences)
              .insertOnConflictUpdate(
                SentencesCompanion.insert(
                  id: sid,
                  packId: customPackId,
                  english: entry.exampleEn,
                  translationsJson: jsonEncode(<String, String>{
                    nativeLang: entry.exampleNative,
                    if (nativeLang != 'ur') 'ur': entry.exampleNative,
                  }),
                  audioHint: Value(cefr == 'A1' ? 'slow' : 'normal'),
                  difficulty: Value(cefr == 'B2' ? 3 : 2),
                  tagsJson: Value(jsonEncode(<String>[slug, 'online_saved'])),
                ),
              );
        }

        await _db
            .into(_db.lessons)
            .insertOnConflictUpdate(
              LessonsCompanion.insert(
                id: lessonId,
                unitId: customUnitId,
                skillId: skillId,
                orderIndex: 0,
                titleJson: jsonEncode(<String, String>{
                  'en': '$displayTitle (Saved)',
                  nativeLang: '${nativeTopicTitle ?? displayTitle} (محفوظ)',
                }),
                objectivesJson: Value(
                  jsonEncode(<String>[
                    'Master live vocabulary for $displayTitle',
                    'Practice pronunciation and contextual sentences offline',
                  ]),
                ),
                grammarNoteJson: Value(
                  jsonEncode(<String, String>{
                    'en':
                        'Live API lesson fetched & saved offline: $displayTitle ($cefr).',
                    nativeLang:
                        'آن لائن حاصل کردہ سبق اب آپ کے پاس آف لائن محفوظ ہے: '
                        '${nativeTopicTitle ?? displayTitle}',
                  }),
                ),
                xpReward: const Value(15),
              ),
            );

        final exercises = _buildExercises(
          lessonId: lessonId,
          topicTitle: displayTitle,
          nativeLang: nativeLang,
          entries: enriched,
        );
        for (var i = 0; i < exercises.length; i++) {
          await _db.into(_db.exercises).insertOnConflictUpdate(exercises[i]);
        }

        await _db.progressDao.upsertLessonProgress(
          LessonProgressCompanion.insert(
            profileId: profileId,
            lessonId: lessonId,
            status: const Value('available'),
          ),
        );
      });

      final tts = _tts;
      if (tts is HybridNeuralTtsService) {
        unawaited(tts.prefetch(spokenLines));
      }

      return Success<GeneratedLessonSummary>(
        GeneratedLessonSummary(
          lessonId: lessonId,
          skillId: skillId,
          topicTitle: displayTitle,
          nativeLanguageCode: nativeLang,
          cefr: cefr,
          exerciseCount: 7,
          vocabCount: enriched.length,
          sourceLabel:
              'Datamuse + Free Dictionary + Live Translation (Saved Offline)',
        ),
      );
    } on Object catch (error) {
      _logger?.warning(
        'Failed generating online lesson for "$trimmedTopic"',
        tag: 'HYBRID_LESSON',
        error: error,
      );
      return Err<GeneratedLessonSummary>(
        NetworkFailure(message: 'Could not create online lesson: $error'),
      );
    }
  }

  Future<void> _ensureCustomUnitExists() async {
    final existing = await _db.contentDao.getUnitById(customUnitId);
    if (existing != null) {
      return;
    }
    await _db
        .into(_db.units)
        .insertOnConflictUpdate(
          UnitsCompanion.insert(
            id: customUnitId,
            packId: customPackId,
            orderIndex: 99,
            cefr: 'A1–B2',
            titleJson: jsonEncode(const <String, String>{
              'en': 'Online & Saved Topic Lessons',
              'ur': 'آن لائن اور محفوظ موضوعاتی اسباق',
              'hi': 'ऑनलाइन और सहेजे गए विषय पाठ',
              'ar': 'دروس المواضيع المحفوظة من الإنترنت',
              'ps': 'آنلاین او خوندي موضوعي درسونه',
              'bn': 'অনলাইন ও সংরক্ষিত বিষয়ের পাঠ',
            }),
            subtitleJson: Value(
              jsonEncode(const <String, String>{
                'en':
                    'Custom lessons fetched from live APIs and stored offline on your device.',
                'ur':
                    'لائیو API سے حاصل کردہ اسباق جو اب ہمیشہ آف لائن دستیاب ہیں۔',
                'hi': 'लाइव API से बने पाठ अब हमेशा ऑफ़लाइन उपलब्ध हैं।',
                'ar': 'دروس مولّدة عبر الإنترنت ومحفوظة للعمل دون اتصال.',
                'ps':
                    'له انټرنیټه اخیستل شوي درسونه اوس په بشپړ ډول آفلاین دي.',
                'bn': 'অনলাইন API থেকে আনা পাঠ এখন অফলাইনেও চিরদিন সংরক্ষিত।',
              }),
            ),
            guidebookJson: Value(
              jsonEncode(const <String, String>{
                'en':
                    '### Hybrid Online + Offline Learning\n- Generate fresh topics anytime you have internet.\n- Every lesson, word, and neural voice clip stays stored locally in SQLite.',
                'ur':
                    '### آن لائن اور آف لائن امتزاج\n- انٹرنیٹ ہونے پر نئے موضوعات بنائیں۔\n- ہر سبق اور تلفظ آپ کے فون میں ہمیشہ کے لیے محفوظ ہو جاتا ہے۔',
              }),
            ),
            accentColorHex: const Value('#CE82FF'),
          ),
        );
  }

  Future<String> _ensureEnglishTopic(String topic, String nativeLang) async {
    final isAscii = RegExp(r'^[\x00-\x7F]+$').hasMatch(topic);
    if (isAscii) {
      return topic;
    }
    final translated = await _translateSingle(
      topic,
      sourceLang: nativeLang,
      targetLang: 'en',
    );
    return (translated != null && translated.isNotEmpty) ? translated : topic;
  }

  Future<List<({String word, String pos})>> _fetchTopicWords(
    String englishTopic,
  ) async {
    try {
      final uri = Uri.https('api.datamuse.com', '/words', <String, String>{
        'ml': englishTopic,
        'md': 'p',
        'max': '18',
      });
      final resp = await _http
          .get(
            uri,
            headers: const <String, String>{'User-Agent': 'Fluento/1.1'},
          )
          .timeout(const Duration(seconds: 7));
      if (resp.statusCode != 200) {
        return const <({String word, String pos})>[];
      }
      final decoded = jsonDecode(resp.body);
      if (decoded is! List<Object?>) {
        return const <({String word, String pos})>[];
      }

      final picked = <({String word, String pos})>[];
      final seen = <String>{};
      for (final raw in decoded) {
        if (raw is! Map<Object?, Object?>) {
          continue;
        }
        final word = (raw['word'] ?? '').toString().trim().toLowerCase();
        if (word.length < 3 ||
            word.contains(' ') ||
            !RegExp(r'^[a-z]+$').hasMatch(word) ||
            !seen.add(word)) {
          continue;
        }
        final tags = raw['tags'];
        var pos = 'noun';
        if (tags is List<Object?>) {
          if (tags.contains('v')) {
            pos = 'verb';
          } else if (tags.contains('adj')) {
            pos = 'adjective';
          } else if (tags.contains('adv')) {
            pos = 'adverb';
          }
        }
        picked.add((word: word, pos: pos));
        if (picked.length >= 8) {
          break;
        }
      }
      return picked;
    } on Object {
      return const <({String word, String pos})>[];
    }
  }

  Future<List<_OnlineWordEntry>> _enrichWithDictionaryAndTranslations({
    required List<({String word, String pos})> candidates,
    required String englishTopic,
    required String nativeLang,
  }) async {
    final entries = <_OnlineWordEntry>[];
    for (final item in candidates) {
      var phonetic = '/${item.word}/';
      var pos = item.pos;
      var exampleEn =
          'We practice the word ${item.word} when discussing $englishTopic.';

      try {
        final uri = Uri.https(
          'api.dictionaryapi.dev',
          '/api/v2/entries/en/${Uri.encodeComponent(item.word)}',
        );
        final resp = await _http
            .get(
              uri,
              headers: const <String, String>{'User-Agent': 'Fluento/1.1'},
            )
            .timeout(const Duration(seconds: 5));
        if (resp.statusCode == 200) {
          final parsed = jsonDecode(resp.body);
          if (parsed is List<Object?> &&
              parsed.isNotEmpty &&
              parsed.first is Map<Object?, Object?>) {
            final root = Map<String, Object?>.from(
              parsed.first! as Map<Object?, Object?>,
            );
            final pRaw = (root['phonetic'] ?? '').toString().trim();
            if (pRaw.isNotEmpty) {
              phonetic = pRaw;
            }
            final meanings = root['meanings'];
            if (meanings is List<Object?>) {
              outer:
              for (final m in meanings) {
                if (m is! Map<Object?, Object?>) {
                  continue;
                }
                final part = (m['partOfSpeech'] ?? '').toString().trim();
                if (part.isNotEmpty) {
                  pos = part;
                }
                final defs = m['definitions'];
                if (defs is List<Object?>) {
                  for (final d in defs) {
                    if (d is Map<Object?, Object?>) {
                      final ex = (d['example'] ?? '').toString().trim();
                      final wordCount = ex.split(RegExp(r'\s+')).length;
                      if (ex.isNotEmpty && wordCount >= 3 && wordCount <= 12) {
                        exampleEn = ex;
                        break outer;
                      }
                    }
                  }
                }
              }
            }
          }
        }
      } on Object {
        // Fallback phonetic/example above remains valid.
      }

      final nativeWord =
          await _translateSingle(
            item.word,
            sourceLang: 'en',
            targetLang: nativeLang,
          ) ??
          item.word;
      final nativeExample =
          await _translateSingle(
            exampleEn,
            sourceLang: 'en',
            targetLang: nativeLang,
          ) ??
          nativeWord;

      entries.add(
        _OnlineWordEntry(
          word: item.word,
          pos: pos,
          phonetic: phonetic,
          meaningNative: nativeWord,
          exampleEn: exampleEn,
          exampleNative: nativeExample,
        ),
      );
    }
    return entries;
  }

  Future<String?> _translateSingle(
    String text, {
    required String sourceLang,
    required String targetLang,
  }) async {
    final cleaned = text.trim();
    if (cleaned.isEmpty) {
      return null;
    }
    try {
      final uri = Uri.https(
        'translate.googleapis.com',
        '/translate_a/single',
        <String, String>{
          'client': 'gtx',
          'sl': sourceLang,
          'tl': targetLang,
          'dt': 't',
          'q': cleaned,
        },
      );
      final resp = await _http
          .get(
            uri,
            headers: const <String, String>{'User-Agent': 'Mozilla/5.0'},
          )
          .timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body);
        if (decoded is List<Object?> &&
            decoded.isNotEmpty &&
            decoded.first is List<Object?>) {
          final segments = decoded.first! as List<Object?>;
          final buffer = StringBuffer();
          for (final seg in segments) {
            if (seg is List<Object?> && seg.isNotEmpty && seg.first != null) {
              buffer.write(seg.first.toString());
            }
          }
          final out = buffer.toString().trim();
          if (out.isNotEmpty) {
            return out;
          }
        }
      }
    } on Object {
      // Fall through to MyMemory.
    }

    try {
      final uri = Uri.https(
        'api.mymemory.translated.net',
        '/get',
        <String, String>{'q': cleaned, 'langpair': '$sourceLang|$targetLang'},
      );
      final resp = await _http
          .get(
            uri,
            headers: const <String, String>{'User-Agent': 'Fluento/1.1'},
          )
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body);
        if (decoded is Map<Object?, Object?> &&
            decoded['responseData'] is Map<Object?, Object?>) {
          final tr =
              (decoded['responseData']!
                      as Map<Object?, Object?>)['translatedText']
                  ?.toString()
                  .trim();
          if (tr != null && tr.isNotEmpty) {
            return tr;
          }
        }
      }
    } on Object {
      return null;
    }
    return null;
  }

  List<ExercisesCompanion> _buildExercises({
    required String lessonId,
    required String topicTitle,
    required String nativeLang,
    required List<_OnlineWordEntry> entries,
  }) {
    final primary = entries.first;
    final secondary = entries.length > 1 ? entries[1] : primary;
    final result = <ExercisesCompanion>[];

    // 1. Flashcard
    result.add(
      ExercisesCompanion.insert(
        id: '${lessonId}_e1',
        lessonId: lessonId,
        orderIndex: 0,
        type: 'flashcard',
        promptJson: jsonEncode(<String, String>{
          'en': 'Learn this new $topicTitle word and tap to hear it',
          nativeLang: '${primary.word} — ${primary.meaningNative}',
        }),
        payloadJson: jsonEncode(<String, Object?>{
          'vocab_id': '${lessonId}_v0',
          'word': primary.word,
          'pos': primary.pos,
          'phonetic': primary.phonetic,
          'translation_ur': primary.meaningNative,
          'translations': <String, String>{nativeLang: primary.meaningNative},
          'emoji': '✨',
          'example_en': primary.exampleEn,
          'example_ur': primary.exampleNative,
          'example_translations': <String, String>{
            nativeLang: primary.exampleNative,
          },
        }),
        hintsJson: Value(
          jsonEncode(<Map<String, String>>[
            <String, String>{'en': '${primary.pos} • ${primary.phonetic}'},
          ]),
        ),
        explanationJson: Value(
          jsonEncode(<String, String>{
            'en': "'${primary.word}' means '${primary.meaningNative}'.",
          }),
        ),
      ),
    );

    // 2. Multiple Choice
    final mcOptions = <Map<String, Object?>>[
      <String, Object?>{'id': 'opt_correct', 'text': primary.word},
      for (var i = 1; i < entries.length && i <= 3; i++)
        <String, Object?>{'id': 'opt_$i', 'text': entries[i].word},
    ];
    result.add(
      ExercisesCompanion.insert(
        id: '${lessonId}_e2',
        lessonId: lessonId,
        orderIndex: 1,
        type: 'multiple_choice',
        promptJson: jsonEncode(<String, String>{
          'en': 'Select the matching English word',
          nativeLang: '${primary.meaningNative} — درست انگریزی لفظ منتخب کریں',
        }),
        payloadJson: jsonEncode(<String, Object?>{
          'mode': 'text',
          'question': primary.meaningNative,
          'question_translations': <String, String>{
            nativeLang: primary.meaningNative,
          },
          'question_emoji': '📘',
          'options': mcOptions,
          'correct_option_id': 'opt_correct',
        }),
        hintsJson: Value(
          jsonEncode(<Map<String, String>>[
            <String, String>{'en': 'Phonetic hint: ${primary.phonetic}'},
          ]),
        ),
        explanationJson: Value(
          jsonEncode(<String, String>{
            'en': "'${primary.word}' = '${primary.meaningNative}'.",
          }),
        ),
      ),
    );

    // 3. Match Pairs
    result.add(
      ExercisesCompanion.insert(
        id: '${lessonId}_e3',
        lessonId: lessonId,
        orderIndex: 2,
        type: 'match_pairs',
        promptJson: jsonEncode(<String, String>{
          'en': 'Match each $topicTitle word to its translation',
          nativeLang: topicTitle,
        }),
        payloadJson: jsonEncode(<String, Object?>{
          'pairs': <Map<String, Object?>>[
            for (var i = 0; i < entries.length && i < 4; i++)
              <String, Object?>{
                'id': 'p_${i + 1}',
                'left': entries[i].word,
                'right': entries[i].meaningNative,
                'right_translations': <String, String>{
                  nativeLang: entries[i].meaningNative,
                },
                'emoji': '🌐',
              },
          ],
        }),
        hintsJson: Value(
          jsonEncode(<Map<String, String>>[
            const <String, String>{'en': 'Tap matching pairs on both sides.'},
          ]),
        ),
        explanationJson: Value(
          jsonEncode(<String, String>{'en': 'All $topicTitle words matched!'}),
        ),
      ),
    );

    // 4. Fill Blank
    final tokens = primary.exampleEn
        .replaceAll(RegExp(r'[.,!?;:]+$'), '')
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    var blankWord = tokens.isNotEmpty ? tokens.last : primary.word;
    var template =
        '${tokens.take(tokens.length > 1 ? tokens.length - 1 : 0).join(' ')} ___.'
            .trim();
    for (var i = 0; i < tokens.length; i++) {
      if (tokens[i].toLowerCase().contains(primary.word.toLowerCase())) {
        blankWord = tokens[i];
        final copy = List<String>.of(tokens);
        copy[i] = '___';
        template = '${copy.join(' ')}.';
        break;
      }
    }
    final blankOptions = <String>{
      blankWord,
      for (final e in entries) e.word,
    }.take(4).toList();
    result.add(
      ExercisesCompanion.insert(
        id: '${lessonId}_e4',
        lessonId: lessonId,
        orderIndex: 3,
        type: 'fill_blank',
        promptJson: jsonEncode(const <String, String>{
          'en': 'Complete this sentence from the online dictionary',
        }),
        payloadJson: jsonEncode(<String, Object?>{
          'sentence_template': template,
          'blank_answer': blankWord,
          'options': blankOptions,
          'accepted_answers': <String>[blankWord, blankWord.toLowerCase()],
          'translation_ur': primary.exampleNative,
          'translations': <String, String>{nativeLang: primary.exampleNative},
          'allow_typing': true,
        }),
        hintsJson: Value(
          jsonEncode(<Map<String, String>>[
            <String, String>{'en': 'Meaning: ${primary.exampleNative}'},
          ]),
        ),
        explanationJson: Value(
          jsonEncode(<String, String>{
            'en': '${primary.exampleEn} — ${primary.exampleNative}',
          }),
        ),
      ),
    );

    // 5. Word Bank
    final secTokens = secondary.exampleEn
        .replaceAll(RegExp(r'[.,!?;:]+$'), '')
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    final safeCorrect = secTokens.length >= 2
        ? secTokens
        : <String>['We', 'practice', secondary.word, 'today'];
    result.add(
      ExercisesCompanion.insert(
        id: '${lessonId}_e5',
        lessonId: lessonId,
        orderIndex: 4,
        type: 'word_bank',
        promptJson: jsonEncode(const <String, String>{
          'en': 'Arrange the English sentence',
        }),
        payloadJson: jsonEncode(<String, Object?>{
          'source_text': secondary.exampleNative,
          'source_translations': <String, String>{
            nativeLang: secondary.exampleNative,
          },
          'source_lang': nativeLang,
          'target_lang': 'en',
          'correct_tokens': safeCorrect,
          'distractor_tokens': <String>[
            if (primary.word == secondary.word) 'quickly' else primary.word,
            'always',
          ],
          'accepted_answers': <String>[
            secondary.exampleEn,
            safeCorrect.join(' '),
          ],
        }),
        hintsJson: Value(
          jsonEncode(<Map<String, String>>[
            <String, String>{'en': 'First word: ${safeCorrect.first}'},
          ]),
        ),
        explanationJson: Value(
          jsonEncode(<String, String>{'en': secondary.exampleEn}),
        ),
      ),
    );

    // 6. Listening
    final listenTokens = primary.exampleEn
        .replaceAll(RegExp(r'[.,!?;:]+$'), '')
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    final safeListen = listenTokens.length >= 2
        ? listenTokens
        : <String>['Practice', primary.word, 'today'];
    result.add(
      ExercisesCompanion.insert(
        id: '${lessonId}_e6',
        lessonId: lessonId,
        orderIndex: 5,
        type: 'listening',
        promptJson: jsonEncode(const <String, String>{
          'en': 'Listen and arrange what you hear',
        }),
        payloadJson: jsonEncode(<String, Object?>{
          'audio_text': primary.exampleEn,
          'normal_rate': 1.0,
          'slow_rate': 0.65,
          'accepted_answers': <String>[primary.exampleEn, safeListen.join(' ')],
          'word_bank_tokens': <String>[...safeListen, 'tomorrow'],
          'translation_ur': primary.exampleNative,
          'translations': <String, String>{nativeLang: primary.exampleNative},
        }),
        hintsJson: Value(
          jsonEncode(<Map<String, String>>[
            <String, String>{'en': primary.exampleNative},
          ]),
        ),
        explanationJson: Value(
          jsonEncode(<String, String>{'en': primary.exampleEn}),
        ),
      ),
    );

    // 7. Speaking
    result.add(
      ExercisesCompanion.insert(
        id: '${lessonId}_e7',
        lessonId: lessonId,
        orderIndex: 6,
        type: 'speaking',
        promptJson: jsonEncode(const <String, String>{
          'en': 'Speak this topic sentence aloud',
        }),
        payloadJson: jsonEncode(<String, Object?>{
          'target_text': secondary.exampleEn,
          'phonetic': secondary.phonetic,
          'translation_ur': secondary.exampleNative,
          'translations': <String, String>{nativeLang: secondary.exampleNative},
          'min_similarity': 0.72,
          'keywords': secTokens.take(4).toList(),
          'allow_skip_without_heart_loss': true,
        }),
        hintsJson: Value(
          jsonEncode(<Map<String, String>>[
            const <String, String>{'en': 'Tap the mic and speak clearly.'},
          ]),
        ),
        explanationJson: Value(
          jsonEncode(<String, String>{
            'en': '${secondary.exampleEn} — ${secondary.exampleNative}',
          }),
        ),
      ),
    );

    return result;
  }

  static String _slugify(String input) {
    final cleaned = input
        .toLowerCase()
        .replaceAll(RegExp('[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return cleaned.isEmpty ? 'topic' : cleaned;
  }

  static String _titleCase(String input) {
    return input
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .map((p) => '${p[0].toUpperCase()}${p.substring(1)}')
        .join(' ');
  }
}

class _OnlineWordEntry {
  const _OnlineWordEntry({
    required this.word,
    required this.pos,
    required this.phonetic,
    required this.meaningNative,
    required this.exampleEn,
    required this.exampleNative,
  });

  final String word;
  final String pos;
  final String phonetic;
  final String meaningNative;
  final String exampleEn;
  final String exampleNative;
}

/// Riverpod provider for [HybridLessonGeneratorRepository].
final Provider<HybridLessonGeneratorRepository> hybridLessonGeneratorProvider =
    Provider<HybridLessonGeneratorRepository>((ref) {
      return HybridLessonGeneratorRepository(
        db: ref.watch(appDatabaseProvider),
        ttsService: ref.watch(ttsServiceProvider),
      );
    });
