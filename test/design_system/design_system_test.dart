import 'package:fluento/design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap({
  required Widget child,
  ThemeData? theme,
  TextDirection direction = TextDirection.ltr,
}) {
  return MaterialApp(
    theme: theme ?? AppTheme.light(),
    home: Directionality(
      textDirection: direction,
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  group('AppTheme & Tokens', () {
    test('light theme uses Fluento BLUE primary palette', () {
      final theme = AppTheme.light();
      final palette = theme.extension<FluentoPalette>()!;
      expect(palette.primary, AppColors.primary);
      expect(palette.background, AppColors.backgroundLight);
      expect(palette.success, AppColors.success);
      expect(palette.error, AppColors.error);
    });

    test('dark theme uses deep navy background with consistent accents', () {
      final theme = AppTheme.dark();
      final palette = theme.extension<FluentoPalette>()!;
      expect(palette.background, AppColors.backgroundDark);
      expect(palette.primary, AppColors.primary);
      expect(palette.success, AppColors.success);
    });

    test('Urdu typography applies generous Nastaliq line height', () {
      final style = AppTypography.forLanguage('ur', fontSize: 18);
      expect(style.fontFamily, 'NotoNastaliqUrdu');
      expect(style.height, greaterThanOrEqualTo(1.9));
    });
  });

  group('Design System Components', () {
    testWidgets('ChunkyButton meets 48dp min height and fires callback', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        _wrap(
          child: ChunkyButton(label: 'CHECK', onPressed: () => tapped = true),
        ),
      );

      final size = tester.getSize(find.byType(ChunkyButton));
      expect(size.height, greaterThanOrEqualTo(48));

      await tester.tap(find.text('CHECK'));
      await tester.pumpAndSettle();
      expect(tapped, isTrue);
    });

    testWidgets('ChunkyButton disabled ignores taps', (tester) async {
      const tapped = false;
      await tester.pumpWidget(
        _wrap(child: const ChunkyButton(label: 'DISABLED', onPressed: null)),
      );
      await tester.tap(find.text('DISABLED'));
      await tester.pump();
      expect(tapped, isFalse);
    });

    testWidgets('FeedbackSheet renders incorrect state and Why? details', (
      tester,
    ) async {
      var continued = false;
      await tester.pumpWidget(
        _wrap(
          child: FeedbackSheet(
            isCorrect: false,
            header: 'Not quite right',
            correctAnswer: 'I drink water.',
            nativeExplanation: 'Use base verb "drink" with "I".',
            whyDetails: 'Present simple uses base form for I/you/we/they.',
            onContinue: () => continued = true,
            onReportIssue: () {},
          ),
        ),
      );

      expect(find.text('Not quite right'), findsOneWidget);
      expect(find.text('I drink water.'), findsOneWidget);

      await tester.tap(find.textContaining('Why'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Present simple'), findsOneWidget);

      await tester.tap(find.byType(ChunkyButton));
      await tester.pumpAndSettle();
      expect(continued, isTrue);
    });

    testWidgets('MascotView renders all moods and outfits cleanly', (
      tester,
    ) async {
      for (final mood in MascotMood.values) {
        await tester.pumpWidget(
          _wrap(
            child: MascotView(
              mood: mood,
              outfit: MascotOutfit.scholar,
              animate: false,
            ),
          ),
        );
        expect(find.byType(MascotView), findsOneWidget);
      }
    });

    testWidgets('LessonNode renders all states in both LTR and RTL', (
      tester,
    ) async {
      for (final dir in TextDirection.values) {
        await tester.pumpWidget(
          _wrap(
            direction: dir,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                LessonNode(
                  title: 'Locked',
                  state: LessonNodeState.locked,
                  animate: false,
                  onTap: () {},
                ),
                const SizedBox(width: 12),
                LessonNode(
                  title: 'Active',
                  state: LessonNodeState.active,
                  progress: 0.5,
                  animate: false,
                  onTap: () {},
                ),
                const SizedBox(width: 12),
                LessonNode(
                  title: 'Done',
                  state: LessonNodeState.completed,
                  animate: false,
                  onTap: () {},
                ),
              ],
            ),
          ),
        );
        expect(find.byType(LessonNode), findsNWidgets(3));
      }
    });

    testWidgets('DesignSystemGalleryScreen renders key components', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const DesignSystemGalleryScreen(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(MascotView), findsWidgets);
      await tester.scrollUntilVisible(
        find.byType(UnitHeader),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byType(UnitHeader), findsOneWidget);
    });
  });
}
