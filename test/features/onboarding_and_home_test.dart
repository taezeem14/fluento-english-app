import 'package:drift/native.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/content_seed_service.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/home/presentation/guidebook_screen.dart';
import 'package:fluento/features/home/presentation/home_path_screen.dart';
import 'package:fluento/features/home/presentation/profile_switcher_screen.dart';
import 'package:fluento/features/onboarding/domain/placement_engine.dart';
import 'package:fluento/features/onboarding/presentation/onboarding_screen.dart';
import 'package:fluento/features/onboarding/presentation/placement_test_screen.dart';
import 'package:fluento/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _SeededTestContentService extends ContentSeedService {
  _SeededTestContentService(super.db);

  @override
  Future<ContentSeedResult> seedFromBundle({
    String packAssetPrefix = ContentSeedService.defaultPackAssetPrefix,
    AssetBundle? bundle,
  }) {
    final units = <Map<String, Object?>>[
      _unitMap(
        index: 0,
        id: 'unit_1',
        cefr: 'A1',
        accent: '#1CB0F6',
        titleEn: 'Everyday Greetings & Introductions',
        titleUr: 'روزمرہ سلام اور تعارف',
      ),
      _unitMap(
        index: 1,
        id: 'unit_2',
        cefr: 'A1',
        accent: '#58CC02',
        titleEn: 'Family, Food & Daily Routine',
        titleUr: 'خاندان، کھانا اور روزمرہ معمول',
      ),
      _unitMap(
        index: 2,
        id: 'unit_3',
        cefr: 'A2',
        accent: '#FF9600',
        titleEn: 'Travel, Shopping & Directions',
        titleUr: 'سفر، خریداری اور راستے',
      ),
    ];

    final vocab = <Map<String, Object?>>[
      const <String, Object?>{
        'id': 'v_1',
        'word': 'hello',
        'pos': 'interjection',
        'phonetic': '/həˈloʊ/',
        'translations': <String, Object?>{'ur': 'سلام', 'hi': 'नमस्ते'},
        'cefr': 'A1',
        'frequency_rank': 1,
        'unit_id': 'unit_1',
        'emoji': '👋',
        'example_en': 'Hello, nice to meet you!',
        'example_ur': 'سلام، آپ سے مل کر خوشی ہوئی!',
      },
      const <String, Object?>{
        'id': 'v_2',
        'word': 'thanks',
        'pos': 'interjection',
        'phonetic': '/θæŋks/',
        'translations': <String, Object?>{'ur': 'شکریہ', 'hi': 'धन्यवाद'},
        'cefr': 'A1',
        'frequency_rank': 2,
        'unit_id': 'unit_1',
        'emoji': '🙌',
      },
    ];

    return seedFromMaps(
      manifest: const <String, Object?>{
        'schema_version': 1,
        'pack_id': 'core_test_v1',
        'version': '1.0.0',
        'content_hash': 'hash_phase2_tests',
      },
      units: units,
      lessons: const <Map<String, Object?>>[],
      vocabItems: vocab,
    );
  }

  static Map<String, Object?> _unitMap({
    required int index,
    required String id,
    required String cefr,
    required String accent,
    required String titleEn,
    required String titleUr,
  }) {
    final prefix = 'u${index + 1}';
    return <String, Object?>{
      'id': id,
      'order_index': index,
      'cefr': cefr,
      'accent_hex': accent,
      'title': <String, Object?>{'en': titleEn, 'ur': titleUr},
      'subtitle': <String, Object?>{
        'en': 'Master key phrases for $titleEn.',
        'ur': '$titleUr کے اہم جملے سیکھیں۔',
      },
      'guidebook': <String, Object?>{
        'en':
            '### Key Grammar: SVO Word Order\n'
            '- English uses **Subject + Verb + Object** (`I am Ali`).',
        'ur':
            '### اہم گرامر: جملے کی ترتیب\n'
            '- انگریزی میں ترتیب **فاعل + فعل + مفعول** ہوتی ہے۔',
      },
      'skills': <Map<String, Object?>>[
        <String, Object?>{
          'id': '${prefix}_s1',
          'order_index': 0,
          'icon': 'handshake',
          'title': <String, Object?>{
            'en': 'Skill ${index + 1}.1',
            'ur': 'مہارت ${index + 1}.1',
          },
          'lessons': <Map<String, Object?>>[
            <String, Object?>{
              'id': '${prefix}_s1_l1',
              'order_index': 0,
              'title': <String, Object?>{
                'en': 'Basics Lesson 1',
                'ur': 'بنیادی سبق 1',
              },
              'exercises': <Map<String, Object?>>[
                <String, Object?>{
                  'id': '${prefix}_s1_l1_e1',
                  'order_index': 0,
                  'type': 'multiple_choice',
                  'prompt': <String, Object?>{
                    'en': 'Choose hello',
                    'ur': 'hello منتخب کریں',
                  },
                  'payload': <String, Object?>{
                    'options': <Map<String, Object?>>[
                      <String, Object?>{'id': 'opt_correct', 'text': 'hello'},
                      <String, Object?>{'id': 'opt_1', 'text': 'goodbye'},
                    ],
                    'correct_option_id': 'opt_correct',
                  },
                },
              ],
            },
          ],
        },
        <String, Object?>{
          'id': '${prefix}_s2',
          'order_index': 1,
          'icon': 'badge',
          'title': <String, Object?>{
            'en': 'Skill ${index + 1}.2',
            'ur': 'مہارت ${index + 1}.2',
          },
          'lessons': <Map<String, Object?>>[
            <String, Object?>{
              'id': '${prefix}_s2_l1',
              'order_index': 0,
              'title': <String, Object?>{
                'en': 'Intro Lesson 1',
                'ur': 'تعارف سبق 1',
              },
            },
          ],
        },
      ],
    };
  }
}

/// Pumps frames until [finder] matches or [maxAttempts] elapses, then settles.
Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  int maxAttempts = 60,
}) async {
  for (var i = 0; i < maxAttempts && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await _flushAsync(tester);
}

Future<AppDatabase> _pumpFluentoApp(WidgetTester tester) async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());

  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        appDatabaseProvider.overrideWithValue(db),
        contentSeedServiceProvider.overrideWithValue(
          _SeededTestContentService(db),
        ),
      ],
      child: const FluentoApp(),
    ),
  );

  await _pumpUntilFound(tester, find.byType(OnboardingScreen));
  return db;
}

/// Pumps multiple frames so Drift stream queries and GoRouter transitions settle.
Future<void> _flushAsync(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Disposes widget tree and flushes Drift's StreamQueryStore zero-timers cleanly.
Future<void> _disposeAppAndDb(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 100));
  await db.close();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  testWidgets(
    'Onboarding switches directionality to RTL for Urdu UI and completes into '
    'HomePathScreen',
    (tester) async {
      final db = await _pumpFluentoApp(tester);
      expect(find.byType(OnboardingScreen), findsOneWidget);

      // Initially English UI -> LTR
      final initialDir = Directionality.of(
        tester.element(find.byType(OnboardingScreen)),
      );
      expect(initialDir, TextDirection.ltr);

      // Toggle UI language to native (Urdu is default native language) -> RTL!
      await tester.tap(find.byKey(const Key('ui_lang_native_toggle')));
      await _flushAsync(tester);

      final rtlDir = Directionality.of(
        tester.element(find.byType(OnboardingScreen)),
      );
      expect(rtlDir, TextDirection.rtl);
      expect(find.text('RTL Live'), findsOneWidget);

      // Switch back to English UI for readable English button labels
      await tester.tap(find.byKey(const Key('ui_lang_english_toggle')));
      await _flushAsync(tester);

      // Step 1 -> Step 2 (Carousel)
      await tester.tap(find.byKey(const Key('onboarding_continue_button')));
      await _flushAsync(tester);
      expect(find.text('100% Offline Forever'), findsOneWidget);

      // Step 2 -> Step 3 (Name & Daily Goal)
      await tester.tap(find.byKey(const Key('onboarding_continue_button')));
      await _flushAsync(tester);
      await tester.enterText(
        find.byKey(const Key('onboarding_name_field')),
        'Ali',
      );
      await tester.tap(find.byKey(const Key('goal_option_30')));
      await _flushAsync(tester);

      // Step 3 -> Step 4 (Starting Point)
      await tester.tap(find.byKey(const Key('onboarding_continue_button')));
      await _flushAsync(tester);
      expect(find.text('Ready to start, Ali?'), findsOneWidget);

      // Start at Unit 1 -> lands on HomePathScreen
      await tester.tap(find.byKey(const Key('start_unit_1_button')));
      await _flushAsync(tester);

      expect(find.byType(HomePathScreen), findsOneWidget);
      expect(find.text('Ali'), findsOneWidget);
      expect(find.byType(UnitHeader), findsWidgets);
      expect(find.byType(LessonNode), findsWidgets);

      await _disposeAppAndDb(tester, db);
    },
  );

  testWidgets(
    'Placement test steps through 15 adaptive questions and awards CEFR result',
    (tester) async {
      final db = await _pumpFluentoApp(tester);

      // Step through onboarding to Step 4 -> Take Placement Test
      await tester.tap(find.byKey(const Key('onboarding_continue_button')));
      await _flushAsync(tester);
      await tester.tap(find.byKey(const Key('onboarding_continue_button')));
      await _flushAsync(tester);
      await tester.enterText(
        find.byKey(const Key('onboarding_name_field')),
        'Zara',
      );
      await tester.tap(find.byKey(const Key('onboarding_continue_button')));
      await _flushAsync(tester);

      final placementBtn = find.byKey(const Key('take_placement_test_button'));
      await tester.ensureVisible(placementBtn);
      await tester.tap(placementBtn);
      await _flushAsync(tester);

      expect(find.byType(PlacementTestScreen), findsOneWidget);

      // Answer all 15 adaptive questions by tapping option 1, CHECK, CONTINUE
      for (var i = 0; i < PlacementEngine.testLength; i++) {
        final option0 = find.byKey(const Key('placement_option_0'));
        await tester.ensureVisible(option0);
        await tester.tap(option0);
        await tester.pump(const Duration(milliseconds: 100));

        await tester.tap(find.byKey(const Key('placement_check_button')));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(FeedbackSheet), findsOneWidget);

        await tester.tap(find.text('CONTINUE'));
        await tester.pump(const Duration(milliseconds: 200));
      }

      // Final CEFR result screen appears
      expect(find.text('Placement Complete!'), findsOneWidget);
      expect(find.byKey(const Key('placement_result_cefr')), findsOneWidget);

      // Tap START LEARNING -> saves CEFR and routes to HomePathScreen
      await tester.tap(
        find.byKey(const Key('placement_start_learning_button')),
      );
      await _flushAsync(tester);

      expect(find.byType(HomePathScreen), findsOneWidget);
      expect(find.byType(UnitHeader), findsWidgets);

      await _disposeAppAndDb(tester, db);
    },
  );

  testWidgets(
    'HomePathScreen opens Unit Guidebook and supports creating & switching '
    'between 2 local profiles',
    (tester) async {
      final db = await _pumpFluentoApp(tester);

      // Fast-path onboarding for Profile 1 ("Amina")
      await tester.tap(find.byKey(const Key('onboarding_continue_button')));
      await _flushAsync(tester);
      await tester.tap(find.byKey(const Key('onboarding_continue_button')));
      await _flushAsync(tester);
      await tester.enterText(
        find.byKey(const Key('onboarding_name_field')),
        'Amina',
      );
      await tester.tap(find.byKey(const Key('onboarding_continue_button')));
      await _flushAsync(tester);
      await tester.tap(find.byKey(const Key('start_unit_1_button')));
      await _flushAsync(tester);

      expect(find.byType(HomePathScreen), findsOneWidget);

      // Tap Unit 1 Guidebook button inside UnitHeader -> navigates to GuidebookScreen
      final unit1Header = find.byKey(const Key('unit_header_unit_1'));
      expect(unit1Header, findsOneWidget);
      final guidebookButton = find.descendant(
        of: unit1Header,
        matching: find.byIcon(Icons.menu_book_rounded),
      );
      await tester.tap(guidebookButton);
      await _flushAsync(tester);

      expect(find.byType(GuidebookScreen), findsOneWidget);
      expect(find.text('Unit 1 Guidebook'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Key Vocabulary'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Key Vocabulary'), findsOneWidget);
      expect(find.text('hello'), findsOneWidget);

      // Go back to HomePathScreen
      await tester.tap(find.byType(BackButton));
      await _flushAsync(tester);
      expect(find.byType(HomePathScreen), findsOneWidget);

      // Open Profile Switcher from status bar pill
      await tester.tap(find.byKey(const Key('home_profile_switcher_pill')));
      await _flushAsync(tester);
      expect(find.byType(ProfileSwitcherScreen), findsOneWidget);
      expect(find.text('Amina'), findsOneWidget);

      // Add second local profile ("Hamza")
      await tester.tap(find.byKey(const Key('add_learner_profile_button')));
      await _flushAsync(tester);
      await tester.enterText(
        find.byKey(const Key('add_profile_name_field')),
        'Hamza',
      );
      await tester.tap(find.byKey(const Key('confirm_add_profile_button')));
      await _flushAsync(tester);

      // Both local profiles are visible and Hamza is now active
      expect(find.text('Amina'), findsOneWidget);
      expect(find.text('Hamza'), findsOneWidget);

      // Switch back to Amina
      await tester.tap(find.text('Amina'));
      await _flushAsync(tester);

      // Return to HomePathScreen and verify active profile pill shows Amina
      await tester.tap(find.byType(BackButton));
      await _flushAsync(tester);
      expect(find.byType(HomePathScreen), findsOneWidget);
      expect(find.text('Amina'), findsOneWidget);

      await _disposeAppAndDb(tester, db);
    },
  );

  test(
    'L10nMap and SupportedLanguage resolve fallbacks and RTL accurately',
    () {
      expect(SupportedLanguage.fromCode('ur_PK'), SupportedLanguage.ur);
      expect(SupportedLanguage.ur.isRtl, isTrue);
      expect(SupportedLanguage.ar.isRtl, isTrue);
      expect(SupportedLanguage.ps.isRtl, isTrue);
      expect(SupportedLanguage.hi.isRtl, isFalse);
      expect(SupportedLanguage.bn.isRtl, isFalse);
      expect(SupportedLanguage.en.isRtl, isFalse);

      const json = '{"ur":"سلام","en":"Hello","hi":"नमस्ते"}';
      expect(L10nMap.resolve(json, 'hi'), 'नमस्ते');
      expect(L10nMap.resolve(json, 'ps'), 'سلام');
      expect(L10nMap.resolve('{"en":"Hello"}', 'ps'), 'Hello');
      expect(L10nMap.resolve('{"fr":"Bonjour"}', 'ps'), 'Bonjour');
      expect(L10nMap.resolve('{}', 'ur', fallback: 'N/A'), 'N/A');
    },
  );
}
