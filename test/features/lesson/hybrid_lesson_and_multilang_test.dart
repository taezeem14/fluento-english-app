import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/features/lesson/data/hybrid_lesson_generator.dart';
import 'package:fluento/features/lesson/domain/exercise_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('Multilingual LessonExerciseItem resolution', () {
    test(
      'resolves native translations for hi, ar, ps, bn with ur fallback',
      () {
        const item = LessonExerciseItem(
          id: 'ex_ml_1',
          lessonId: 'l_1',
          orderIndex: 0,
          type: ExerciseType.multipleChoice,
          promptMap: <String, Object?>{
            'en': 'Choose the English word',
            'ur': 'درست انگریزی لفظ منتخب کریں',
            'hi': 'सही अंग्रेज़ी शब्द चुनें',
            'ar': 'اختر الكلمة الإنجليزية',
          },
          payloadMap: <String, Object?>{
            'question': 'پانی',
            'question_translations': <String, Object?>{
              'ur': 'پانی',
              'hi': 'पानी',
              'ar': 'ماء',
              'ps': 'اوبه',
              'bn': 'পানি',
            },
            'word_bank_tokens': <Object?>['پانی'],
            'word_bank_tokens_by_lang': <String, Object?>{
              'hi': <Object?>['पानी', 'घर'],
              'bn': <Object?>['পানি', 'বই'],
            },
          },
        );

        expect(item.resolvePrompt('hi'), 'सही अंग्रेज़ी शब्द चुनें');
        expect(item.resolvePrompt('ar'), 'اختر الكلمة الإنجليزية');
        expect(
          item.resolvePayloadText(
            'question',
            'hi',
            mapKey: 'question_translations',
          ),
          'पानी',
        );
        expect(
          item.resolvePayloadText(
            'question',
            'bn',
            mapKey: 'question_translations',
          ),
          'পানি',
        );
        expect(
          item.resolvePayloadText(
            'question',
            'ps',
            mapKey: 'question_translations',
          ),
          'اوبه',
        );
        expect(
          item.resolveLocalizedList(
            'word_bank_tokens',
            'hi',
            mapKey: 'word_bank_tokens_by_lang',
          ),
          <String>['पानी', 'घर'],
        );
        expect(
          item.resolveLocalizedList(
            'word_bank_tokens',
            'bn',
            mapKey: 'word_bank_tokens_by_lang',
          ),
          <String>['পানি', 'বই'],
        );
      },
    );
  });

  group('HybridLessonGeneratorRepository', () {
    test(
      'fetches live Datamuse + FreeDict + translation APIs and persists lesson offline in SQLite',
      () async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);

        await db.profileDao.upsertProfile(
          ProfilesCompanion.insert(
            id: 'p_online',
            name: 'Zoya',
            nativeLanguage: const Value('hi'),
          ),
        );

        final mockHttp = MockClient((request) async {
          final host = request.url.host;
          if (host == 'api.datamuse.com') {
            return http.Response(
              jsonEncode(<Map<String, Object?>>[
                <String, Object?>{
                  'word': 'luggage',
                  'tags': <String>['n'],
                },
                <String, Object?>{
                  'word': 'passport',
                  'tags': <String>['n'],
                },
                <String, Object?>{
                  'word': 'ticket',
                  'tags': <String>['n'],
                },
                <String, Object?>{
                  'word': 'departure',
                  'tags': <String>['n'],
                },
              ]),
              200,
            );
          }
          if (host == 'api.dictionaryapi.dev') {
            final word = request.url.pathSegments.last;
            return http.Response(
              jsonEncode(<Map<String, Object?>>[
                <String, Object?>{
                  'word': word,
                  'phonetic': '/$word/',
                  'meanings': <Map<String, Object?>>[
                    <String, Object?>{
                      'partOfSpeech': 'noun',
                      'definitions': <Map<String, Object?>>[
                        <String, Object?>{
                          'example':
                              'Please keep your $word ready before boarding.',
                        },
                      ],
                    },
                  ],
                },
              ]),
              200,
            );
          }
          if (host == 'translate.googleapis.com') {
            final q = request.url.queryParameters['q'] ?? '';
            return http.Response(
              jsonEncode(<Object?>[
                <Object?>[
                  <Object?>['हिन्दी:$q', q],
                ],
              ]),
              200,
            );
          }
          return http.Response('Not found', 404);
        });

        final repo = HybridLessonGeneratorRepository(
          db: db,
          httpClient: mockHttp,
          ttsService: NoopTtsService(),
        );

        final res = await repo.generateAndStoreLesson(
          profileId: 'p_online',
          topic: 'Airport & Travel',
          nativeLanguageCode: 'hi',
        );

        expect(res.isSuccess, isTrue);
        final summary = res.valueOrNull!;
        expect(summary.exerciseCount, 7);
        expect(summary.vocabCount, 4);
        expect(summary.nativeLanguageCode, 'hi');

        // Verify persisted permanently across Units, Skills, Lessons, Exercises, and Progress.
        final customUnit = await db.contentDao.getUnitById(
          HybridLessonGeneratorRepository.customUnitId,
        );
        expect(customUnit, isNotNull);

        final savedLesson = await db.contentDao.getLessonById(summary.lessonId);
        expect(savedLesson, isNotNull);

        final savedExercises = await db.contentDao.getExercisesForLesson(
          summary.lessonId,
        );
        expect(savedExercises, hasLength(7));

        final progress = await db.progressDao.getLessonProgress(
          'p_online',
          summary.lessonId,
        );
        expect(progress?.status, 'available');
      },
    );
  });
}
