import 'package:drift/native.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/content_seed_service.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/features/onboarding/presentation/onboarding_screen.dart';
import 'package:fluento/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestContentSeedService extends ContentSeedService {
  _TestContentSeedService(super.db);

  @override
  Future<ContentSeedResult> seedFromBundle({
    String packAssetPrefix = ContentSeedService.defaultPackAssetPrefix,
    AssetBundle? bundle,
  }) {
    return seedFromMaps(
      manifest: const <String, Object?>{
        'schema_version': 1,
        'pack_id': 'test_pack',
        'version': '1.0.0',
        'content_hash': 'hash_widget_test',
      },
      units: const <Map<String, Object?>>[
        <String, Object?>{
          'id': 'unit_1',
          'order_index': 0,
          'cefr': 'A1',
          'accent_hex': '#1CB0F6',
          'title': <String, Object?>{
            'en': 'Everyday Greetings',
            'ur': 'روزمرہ سلام',
          },
          'subtitle': <String, Object?>{
            'en': 'Greet politely and introduce yourself.',
            'ur': 'شائستہ سلام کریں اور اپنا تعارف کرائیں۔',
          },
          'guidebook': <String, Object?>{
            'en': '### Basics\n- Use **Hello** to greet people.',
            'ur': '### بنیادی باتیں\n- سلام کے لیے **Hello** استعمال کریں۔',
          },
          'skills': <Map<String, Object?>>[
            <String, Object?>{
              'id': 'u1_s1',
              'order_index': 0,
              'icon': 'handshake',
              'title': <String, Object?>{'en': 'Hello', 'ur': 'سلام'},
              'lessons': <Map<String, Object?>>[
                <String, Object?>{
                  'id': 'u1_s1_l1',
                  'order_index': 0,
                  'title': <String, Object?>{'en': 'Lesson 1', 'ur': 'سبق 1'},
                },
              ],
            },
          ],
        },
      ],
      lessons: const <Map<String, Object?>>[],
    );
  }
}

void main() {
  testWidgets('FluentoApp boots via GoRouter Splash into Onboarding', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          appDatabaseProvider.overrideWithValue(db),
          contentSeedServiceProvider.overrideWithValue(
            _TestContentSeedService(db),
          ),
        ],
        child: const FluentoApp(),
      ),
    );

    await tester.pump();
    for (
      var i = 0;
      i < 60 && find.byType(OnboardingScreen).evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text('Choose your native language'), findsOneWidget);

    // Cleanly unmount ProviderScope & flush Drift StreamQueryStore cleanup timers.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
    await db.close();
    await tester.pump(const Duration(milliseconds: 100));
  });
}
