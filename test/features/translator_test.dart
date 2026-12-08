import 'dart:convert';

import 'package:drift/native.dart';
import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/content_seed_service.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/errors/result.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/translator/data/dictionary_and_translator_repository.dart';
import 'package:fluento/features/translator/domain/offline_translation_engine.dart';
import 'package:fluento/features/translator/presentation/translator_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Future<AppDatabase> _createSeededTestDb() async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final seeder = ContentSeedService(db);

  await seeder.seedFromMaps(
    manifest: const <String, Object?>{
      'schema_version': 1,
      'pack_id': 'test_pack_v1',
      'version': '1.0.0',
      'content_hash': 'hash_translator_test_1',
    },
    units: const <Map<String, Object?>>[],
    lessons: const <Map<String, Object?>>[],
    vocabItems: const <Map<String, Object?>>[
      <String, Object?>{
        'id': 'v_hello',
        'word': 'hello',
        'pos': 'interjection',
        'phonetic': '/həˈloʊ/',
        'translations': <String, Object?>{
          'ur': 'سلام',
          'hi': 'नमस्ते',
          'ar': 'مرحباً',
          'ps': 'سلام',
          'bn': 'হ্যালো',
        },
        'cefr': 'A1',
        'frequency_rank': 1,
        'example_en': 'Hello, it is nice to meet you.',
        'example_ur': 'سلام، آپ سے مل کر خوشی ہوئی۔',
        'emoji': '👋',
      },
      <String, Object?>{
        'id': 'v_book',
        'word': 'book',
        'pos': 'noun',
        'phonetic': '/bʊk/',
        'translations': <String, Object?>{
          'ur': 'کتاب',
          'hi': 'किताब',
          'ar': 'كتاب',
          'ps': 'کتاب',
          'bn': 'বই',
        },
        'cefr': 'A1',
        'frequency_rank': 2,
        'example_ids': <String>['s_book'],
        'emoji': '📖',
      },
      <String, Object?>{
        'id': 'v_walk',
        'word': 'walk',
        'pos': 'verb',
        'phonetic': '/wɔːk/',
        'translations': <String, Object?>{'ur': 'چلنا'},
        'cefr': 'A1',
        'frequency_rank': 3,
      },
      <String, Object?>{
        'id': 'v_water',
        'word': 'water',
        'pos': 'noun',
        'phonetic': '/ˈwɔːtər/',
        'translations': <String, Object?>{'ur': 'پانی', 'ar': 'ماء'},
        'cefr': 'A1',
        'frequency_rank': 4,
        'emoji': '💧',
      },
      <String, Object?>{
        'id': 'v_quick',
        'word': 'quick',
        'pos': 'adjective',
        'phonetic': '/kwɪk/',
        'translations': <String, Object?>{'ur': 'تیز'},
        'cefr': 'A2',
        'frequency_rank': 5,
      },
      <String, Object?>{
        'id': 'v_box',
        'word': 'box',
        'pos': 'noun',
        'phonetic': '/bɒks/',
        'translations': <String, Object?>{'ur': 'ڈبہ'},
        'cefr': 'A1',
        'frequency_rank': 6,
      },
      <String, Object?>{
        'id': 'v_study',
        'word': 'study',
        'pos': 'verb',
        'phonetic': '/ˈstʌdi/',
        'translations': <String, Object?>{'ur': 'پڑھنا'},
        'cefr': 'A1',
        'frequency_rank': 7,
      },
    ],
    sentences: const <Map<String, Object?>>[
      <String, Object?>{
        'id': 's_greet',
        'english': 'Good morning, how are you today?',
        'translations': <String, Object?>{'ur': 'صبح بخیر، آج آپ کیسے ہیں؟'},
        'difficulty': 1,
        'audio_hint': 'slow',
      },
      <String, Object?>{
        'id': 's_book',
        'english': 'This is a new blue book.',
        'translations': <String, Object?>{'ur': 'یہ ایک نئی نیلی کتاب ہے۔'},
        'difficulty': 1,
        'audio_hint': 'slow',
      },
    ],
  );

  return db;
}

OfflineTranslationEngine _buildSampleEngine() {
  return OfflineTranslationEngine(
    vocab: const <OfflineVocabEntry>[
      OfflineVocabEntry(
        id: 'v_1',
        word: 'book',
        pos: 'noun',
        phonetic: '/bʊk/',
        translations: <String, String>{
          'ur': 'کتاب',
          'hi': 'किताब',
          'ar': 'كتاب',
          'ps': 'کتاب',
          'bn': 'বই',
        },
        exampleSentenceIds: <String>['s_2'],
        frequencyRank: 1,
      ),
      OfflineVocabEntry(
        id: 'v_2',
        word: 'walk',
        pos: 'verb',
        phonetic: '/wɔːk/',
        translations: <String, String>{'ur': 'چلنا'},
        frequencyRank: 2,
      ),
      OfflineVocabEntry(
        id: 'v_3',
        word: 'water',
        pos: 'noun',
        phonetic: '/ˈwɔːtər/',
        translations: <String, String>{'ur': 'پانی', 'ar': 'ماء'},
        frequencyRank: 3,
      ),
      OfflineVocabEntry(
        id: 'v_4',
        word: 'box',
        pos: 'noun',
        phonetic: '/bɒks/',
        translations: <String, String>{'ur': 'ڈبہ'},
        frequencyRank: 4,
      ),
      OfflineVocabEntry(
        id: 'v_5',
        word: 'study',
        pos: 'verb',
        phonetic: '/ˈstʌdi/',
        translations: <String, String>{'ur': 'پڑھنا'},
        frequencyRank: 5,
      ),
      OfflineVocabEntry(
        id: 'v_6',
        word: 'quick',
        pos: 'adjective',
        phonetic: '/kwɪk/',
        translations: <String, String>{'ur': 'تیز'},
        frequencyRank: 6,
      ),
    ],
    sentences: const <OfflineSentenceEntry>[
      OfflineSentenceEntry(
        id: 's_1',
        english: 'Good morning, how are you today?',
        translations: <String, String>{'ur': 'صبح بخیر، آج آپ کیسے ہیں؟'},
      ),
      OfflineSentenceEntry(
        id: 's_2',
        english: 'This is a new blue book.',
        translations: <String, String>{'ur': 'یہ ایک نئی نیلی کتاب ہے۔'},
      ),
    ],
  );
}

Future<void> _scrollTo(
  WidgetTester tester,
  Finder finder, {
  double delta = 150,
}) async {
  await tester.scrollUntilVisible(
    finder,
    delta,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
}

void main() {
  group('OfflineTranslationEngine', () {
    test(
      'resolves exact sentence matches English -> Urdu and Urdu -> English',
      () {
        final engine = _buildSampleEngine();

        final enToUr = engine.translate(
          query: 'Good morning, how are you today?',
          sourceLang: 'en',
          targetLang: 'ur',
        );
        expect(enToUr, isNotEmpty);
        expect(enToUr.first.matchKind, TranslationMatchKind.exactSentence);
        expect(enToUr.first.confidence, 1.0);
        expect(enToUr.first.translatedText, 'صبح بخیر، آج آپ کیسے ہیں؟');

        final urToEn = engine.translate(
          query: 'صبح بخیر، آج آپ کیسے ہیں؟',
          sourceLang: 'ur',
          targetLang: 'en',
        );
        expect(urToEn, isNotEmpty);
        expect(urToEn.first.matchKind, TranslationMatchKind.exactSentence);
        expect(urToEn.first.confidence, 1.0);
        expect(urToEn.first.translatedText, 'Good morning, how are you today?');
      },
    );

    test(
      'strips English inflections (-s, -es, -ed, -ing, -ly) for vocab lookup',
      () {
        final engine = _buildSampleEngine();

        final books = engine.translate(
          query: 'books',
          sourceLang: 'en',
          targetLang: 'ur',
        );
        expect(books.first.matchKind, TranslationMatchKind.vocabExact);
        expect(books.first.translatedText, 'کتاب');
        expect(books.first.phonetic, '/bʊk/');

        final walking = engine.translate(
          query: 'walking',
          sourceLang: 'en',
          targetLang: 'ur',
        );
        expect(walking.first.matchKind, TranslationMatchKind.vocabExact);
        expect(walking.first.translatedText, 'چلنا');

        final boxes = engine.translate(
          query: 'boxes',
          sourceLang: 'en',
          targetLang: 'ur',
        );
        expect(boxes.first.translatedText, 'ڈبہ');

        final studied = engine.translate(
          query: 'studied',
          sourceLang: 'en',
          targetLang: 'ur',
        );
        expect(studied.first.translatedText, 'پڑھنا');

        final quickly = engine.translate(
          query: 'quickly',
          sourceLang: 'en',
          targetLang: 'ur',
        );
        expect(quickly.first.translatedText, 'تیز');
      },
    );

    test('falls back to word-by-word gloss for multi-word unseen phrases', () {
      final engine = _buildSampleEngine();

      final gloss = engine.translate(
        query: 'quick walk water',
        sourceLang: 'en',
        targetLang: 'ur',
      );
      expect(gloss, isNotEmpty);
      expect(gloss.first.matchKind, TranslationMatchKind.wordByWord);
      expect(gloss.first.translatedText, 'تیز چلنا پانی');
      expect(gloss.first.confidence, inInclusiveRange(0.45, 0.85));
    });

    test(
      'supports reverse Urdu -> English lookup and other native languages',
      () {
        final engine = _buildSampleEngine();

        final urToEn = engine.translate(
          query: 'کتاب',
          sourceLang: 'ur',
          targetLang: 'en',
        );
        expect(urToEn, isNotEmpty);
        expect(urToEn.first.matchKind, TranslationMatchKind.vocabExact);
        expect(urToEn.first.translatedText, 'book');

        final enToHi = engine.translate(
          query: 'book',
          sourceLang: 'en',
          targetLang: 'hi',
        );
        expect(enToHi.first.translatedText, 'किताब');

        final enToBn = engine.translate(
          query: 'book',
          sourceLang: 'en',
          targetLang: 'bn',
        );
        expect(enToBn.first.translatedText, 'বই');

        final arToEn = engine.translate(
          query: 'ماء',
          sourceLang: 'ar',
          targetLang: 'en',
        );
        expect(arToEn.first.translatedText, 'water');
      },
    );
  });

  group('DictionaryAndTranslatorRepository', () {
    test('lookupOnlineDictionaryCached respects onlineEnabled=false, fetches & '
        'caches when enabled, and serves from SQLite cache offline', () async {
      final db = await _createSeededTestDb();
      addTearDown(db.close);

      var httpCallCount = 0;
      final mockClient = MockClient((request) async {
        httpCallCount++;
        expect(
          request.url.toString(),
          'https://api.dictionaryapi.dev/api/v2/entries/en/apple',
        );
        return http.Response(
          jsonEncode(<Map<String, Object?>>[
            <String, Object?>{
              'word': 'apple',
              'phonetic': '/ˈæp.əl/',
              'meanings': <Map<String, Object?>>[
                <String, Object?>{
                  'partOfSpeech': 'noun',
                  'definitions': <Map<String, Object?>>[
                    <String, Object?>{
                      'definition':
                          'A round fruit with red, yellow, or green skin.',
                      'example': 'She ate a crisp apple for breakfast.',
                    },
                  ],
                },
              ],
            },
          ]),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });

      var isOnline = true;
      final repo = DictionaryAndTranslatorRepository(
        contentDao: db.contentDao,
        profileDao: db.profileDao,
        connectivityChecker: () async => isOnline,
      );

      // 1. Disabled by default: never calls HTTP.
      final disabledResult = await repo.lookupOnlineDictionaryCached(
        'apple',
        client: mockClient,
      );
      expect(disabledResult.isErr, isTrue);
      expect(disabledResult.failureOrNull, isA<NetworkFailure>());
      expect(disabledResult.failureOrNull?.code, 'online_disabled');
      expect(httpCallCount, 0);

      // 2. Enabled + online: fetches and caches in AppSettings.
      final fetchedResult = await repo.lookupOnlineDictionaryCached(
        'Apple',
        client: mockClient,
        onlineEnabled: true,
      );
      expect(fetchedResult.isSuccess, isTrue);
      final fetched = fetchedResult.valueOrNull!;
      expect(fetched.word, 'apple');
      expect(fetched.phonetic, '/ˈæp.əl/');
      expect(fetched.partOfSpeech, 'noun');
      expect(fetched.definitions, hasLength(1));
      expect(fetched.examples, hasLength(1));
      expect(fetched.fromCache, isFalse);
      expect(httpCallCount, 1);

      // Verify persisted under 'dict_cache_apple'.
      final cachedJson = await db.profileDao.getSetting('dict_cache_apple');
      expect(cachedJson, isNotNull);

      // 3. Offline + onlineEnabled=false: still serves from SQLite cache!
      isOnline = false;
      final cachedResult = await repo.lookupOnlineDictionaryCached(
        'apple',
        client: mockClient,
      );
      expect(cachedResult.isSuccess, isTrue);
      final fromCache = cachedResult.valueOrNull!;
      expect(fromCache.word, 'apple');
      expect(fromCache.fromCache, isTrue);
      expect(httpCallCount, 1);

      // 4. Uncached word while offline: returns clean NetworkFailure.
      final offlineUncached = await repo.lookupOnlineDictionaryCached(
        'mango',
        client: mockClient,
        onlineEnabled: true,
      );
      expect(offlineUncached.isErr, isTrue);
      expect(offlineUncached.failureOrNull?.code, 'offline');
      expect(httpCallCount, 1);
    });

    test(
      'translateOffline & lookupLocalDictionary read seeded SQLite data',
      () async {
        final db = await _createSeededTestDb();
        addTearDown(db.close);

        final repo = DictionaryAndTranslatorRepository(
          contentDao: db.contentDao,
          profileDao: db.profileDao,
        );

        final stats = await repo.getOfflinePackStats();
        expect(stats.vocabCount, 7);
        expect(stats.sentenceCount, 2);

        final translation = await repo.translateOffline(
          query: 'books',
          sourceLang: 'en',
          targetLang: 'ur',
        );
        expect(translation.isSuccess, isTrue);
        expect(translation.valueOrNull!.first.translatedText, 'کتاب');

        final dict = await repo.lookupLocalDictionary('hello');
        expect(dict.isSuccess, isTrue);
        expect(dict.valueOrNull!.first.word, 'hello');
        expect(dict.valueOrNull!.first.translations['hi'], 'नमस्ते');
      },
    );
  });

  group('TranslatorScreen widget tests', () {
    testWidgets(
      'translates English & Urdu, swaps languages with RTL input, plays TTS, '
      'and switches to Dictionary tab',
      (tester) async {
        final db = await _createSeededTestDb();
        final noopTts = NoopTtsService();

        await tester.pumpWidget(
          ProviderScope(
            overrides: <Override>[
              appDatabaseProvider.overrideWithValue(db),
              ttsServiceProvider.overrideWithValue(noopTts),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              home: const TranslatorScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Offline Pack Status badge renders DB counts.
        expect(
          find.text('7 words • 2 sentences ready offline'),
          findsOneWidget,
        );

        // Type English word 'book' -> shows Urdu 'کتاب'.
        await tester.enterText(
          find.byKey(const Key('translator_input_field')),
          'book',
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();

        await _scrollTo(tester, find.text('کتاب'));
        expect(find.text('کتاب'), findsWidgets);

        // Tap-to-hear normal and 0.65x slow TTS.
        await _scrollTo(tester, find.byKey(const Key('tts_normal_0')));
        await tester.tap(find.byKey(const Key('tts_normal_0')));
        await tester.pump();
        await _scrollTo(tester, find.byKey(const Key('tts_slow_0')));
        await tester.tap(find.byKey(const Key('tts_slow_0')));
        await tester.pump();

        expect(noopTts.calls, hasLength(2));
        expect(noopTts.calls[0].text, 'کتاب');
        expect(noopTts.calls[0].languageCode, 'ur-PK');
        expect(noopTts.calls[1].rate, slowTtsRate);

        // Scroll back up to swap languages -> Urdu -> English, input field becomes RTL.
        await _scrollTo(
          tester,
          find.byKey(const Key('swap_languages_button')),
          delta: -200,
        );
        await tester.tap(find.byKey(const Key('swap_languages_button')));
        await tester.pumpAndSettle();

        final inputDirection = Directionality.of(
          tester.element(find.byKey(const Key('translator_input_field'))),
        );
        expect(inputDirection, TextDirection.rtl);

        await tester.enterText(
          find.byKey(const Key('translator_input_field')),
          'کتاب',
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();

        await _scrollTo(tester, find.text('book'));
        expect(find.text('book'), findsWidgets);

        // Tap English TTS on result.
        await _scrollTo(tester, find.byKey(const Key('tts_normal_0')));
        await tester.tap(find.byKey(const Key('tts_normal_0')));
        await tester.pump();
        expect(noopTts.calls.last.text, 'book');
        expect(noopTts.calls.last.languageCode, 'en-US');

        // Switch to Dictionary tab.
        await tester.tap(find.byKey(const Key('dictionary_tab_button')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('online_dictionary_toggle')),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('dictionary_search_field')),
          'hello',
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();

        // Multilingual local entry + IPA + POS + example sentence visible.
        await _scrollTo(tester, find.text('/həˈloʊ/'));
        expect(find.text('/həˈloʊ/'), findsOneWidget);
        expect(find.text('interjection'), findsOneWidget);
        await _scrollTo(tester, find.text('नमस्ते'));
        expect(find.text('नमस्ते'), findsOneWidget);
        expect(find.text('مرحباً'), findsOneWidget);
        await _scrollTo(tester, find.text('Hello, it is nice to meet you.'));
        expect(find.text('Hello, it is nice to meet you.'), findsOneWidget);

        // Tap Listen on Dictionary entry.
        await _scrollTo(
          tester,
          find.byKey(const Key('dict_tts_normal_0')),
          delta: -150,
        );
        await tester.tap(find.byKey(const Key('dict_tts_normal_0')));
        await tester.pump();
        expect(noopTts.calls.last.text, 'hello');

        // Clean up widget tree & Drift timers.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 100));
        await db.close();
        await tester.pump(const Duration(milliseconds: 100));
      },
    );
  });
}
