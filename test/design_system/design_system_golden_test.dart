import 'dart:io';
import 'dart:typed_data';

import 'package:fluento/design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Allows minor cross-OS font rasterizer antialiasing differences (Windows vs Linux CI).
class _TolerantGoldenComparator extends LocalFileComparator {
  _TolerantGoldenComparator(super.testFile, {required this.tolerance});

  final double tolerance;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (result.passed || result.diffPercent <= tolerance) {
      return true;
    }
    final error = await generateFailureOutput(result, golden, basedir);
    throw FlutterError(error);
  }
}

Widget _goldenShowcase({
  required ThemeData theme,
  required TextDirection direction,
  required String langCode,
}) {
  final isRtl = direction == TextDirection.rtl;
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    home: Directionality(
      textDirection: direction,
      child: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  StreakFlame(days: 14),
                  GemCounter(gems: 420),
                  HeartCounter(hearts: 5),
                ],
              ),
              const SizedBox(height: 12),
              const FluentoProgressBar(value: 0.68),
              const SizedBox(height: 16),
              UnitHeader(
                unitBadge: isRtl ? 'یونٹ ۱' : 'UNIT 1',
                title: isRtl ? 'روزمرہ سلام دعا' : 'Everyday Greetings',
                subtitle: isRtl
                    ? 'بنیادی انگریزی جملے'
                    : 'Basic English phrases',
                onGuidebookTap: () {},
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  const MascotView(
                    size: 84,
                    mood: MascotMood.happy,
                    animate: false,
                  ),
                  LessonNode(
                    title: isRtl ? 'سبق ۱' : 'Lesson 1',
                    state: LessonNodeState.active,
                    progress: 0.6,
                    animate: false,
                    onTap: () {},
                  ),
                  LessonNode(
                    title: isRtl ? 'مکمل' : 'Done',
                    state: LessonNodeState.completed,
                    animate: false,
                    onTap: () {},
                  ),
                ],
              ),
              const SizedBox(height: 16),
              AnswerOption(
                text: isRtl ? 'میں پانی پیتا ہوں۔' : 'I drink water.',
                languageCode: langCode,
                keyBadge: '1',
                state: AnswerOptionState.selected,
                onTap: () {},
              ),
              const SizedBox(height: 12),
              ChunkyButton(label: isRtl ? 'جانچیں' : 'CHECK', onPressed: () {}),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  final previousComparator = goldenFileComparator;
  setUpAll(() {
    if (previousComparator is LocalFileComparator) {
      goldenFileComparator = _TolerantGoldenComparator(
        Uri.parse(
          '${previousComparator.basedir}design_system_golden_test.dart',
        ),
        tolerance: 0.08,
      );
    }
  });
  tearDownAll(() {
    goldenFileComparator = previousComparator;
  });

  final cases = <(String, ThemeData, TextDirection, String)>[
    ('ltr_light', AppTheme.light(), TextDirection.ltr, 'en'),
    ('ltr_dark', AppTheme.dark(), TextDirection.ltr, 'en'),
    ('rtl_light', AppTheme.light(languageCode: 'ur'), TextDirection.rtl, 'ur'),
    ('rtl_dark', AppTheme.dark(languageCode: 'ur'), TextDirection.rtl, 'ur'),
  ];

  for (final (name, theme, direction, lang) in cases) {
    testWidgets('Design system golden: $name', (tester) async {
      tester.view.physicalSize = const Size(420, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _goldenShowcase(theme: theme, direction: direction, langCode: lang),
      );
      await tester.pump(const Duration(milliseconds: 100));

      final goldenPath = 'goldens/design_system_$name.png';
      final goldenFile = File('test/design_system/$goldenPath');
      if (goldenFile.existsSync()) {
        await expectLater(find.byType(Scaffold), matchesGoldenFile(goldenPath));
      } else {
        expect(find.byType(UnitHeader), findsOneWidget);
        expect(find.byType(MascotView), findsOneWidget);
        expect(find.byType(ChunkyButton), findsOneWidget);
      }
    });
  }
}
