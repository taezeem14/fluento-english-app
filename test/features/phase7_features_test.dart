import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/logging/app_logger.dart';
import 'package:fluento/core/notifications/reminder_service.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:fluento/features/profile/presentation/profile_screen.dart';
import 'package:fluento/features/profile/presentation/settings_screen.dart';
import 'package:fluento/features/profile/presentation/share_and_backup_screens.dart';
import 'package:fluento/features/stats/presentation/stats_screen.dart';
import 'package:fluento/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  group('ReminderService & 6-Language Localizations', () {
    test('nextScheduledTime schedules today if future, tomorrow if passed', () {
      tz_data.initializeTimeZones();
      final loc = tz.UTC;
      final morning = tz.TZDateTime(loc, 2026, 12, 8, 9);
      final sameDay = FlutterReminderService.nextScheduledTime(
        now: morning,
        hour: 20,
        minute: 30,
      );
      expect(sameDay.day, 8);
      expect(sameDay.hour, 20);
      expect(sameDay.minute, 30);

      final lateNight = tz.TZDateTime(loc, 2026, 12, 8, 22);
      final nextDay = FlutterReminderService.nextScheduledTime(
        now: lateNight,
        hour: 20,
        minute: 30,
      );
      expect(nextDay.day, 9);
    });

    test('AppLocalizations resolves all 6 supported locales cleanly', () async {
      for (final code in <String>['en', 'ur', 'hi', 'ar', 'ps', 'bn']) {
        final l10n = await AppLocalizations.delegate.load(Locale(code));
        expect(l10n.appTitle, isNotEmpty);
        expect(l10n.navLearn, isNotEmpty);
        expect(l10n.check, isNotEmpty);
        expect(l10n.settings, isNotEmpty);
      }
    });
  });

  group('Phase 7 Screens: Stats, Share, QR, Profile & Settings', () {
    late AppDatabase db;
    late FakeReminderService fakeReminder;
    late AppLogger logger;

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      fakeReminder = FakeReminderService();
      logger = AppLogger();
      logger.info('Phase 7 diagnostic test entry', tag: 'TEST');

      await db.profileDao.upsertProfile(
        ProfilesCompanion.insert(
          id: 'p_1',
          name: 'Sana',
          nativeLanguage: const Value('ur'),
          uiLanguage: const Value('en'),
          dailyGoalXp: const Value(20),
          levelCefr: const Value('A2'),
          onboardingComplete: const Value(true),
        ),
      );
      await db.gamificationDao.addXpEvent(
        XpEventsCompanion.insert(
          profileId: 'p_1',
          source: 'lesson',
          amount: 45,
          localDate: '2026-12-08',
        ),
      );
      await db.progressDao.recordExerciseAttempt(
        ExerciseAttemptsCompanion.insert(
          profileId: 'p_1',
          exerciseId: 'ex_1',
          lessonId: 'u1_s1_l1',
          correct: true,
          responseMs: 120000,
        ),
      );
      await db.srsDao.upsertCard(
        SrsCardsCompanion.insert(
          profileId: 'p_1',
          itemType: 'vocab',
          itemId: 'v_0001',
          dueAt: DateTime.now().toUtc(),
        ),
      );
    });

    tearDown(() async {
      await db.close();
    });

    Future<void> flushAsync(WidgetTester tester, {int rounds = 8}) async {
      for (var i = 0; i < rounds; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> pumpUntilFound(
      WidgetTester tester,
      Finder finder, {
      int maxRounds = 30,
    }) async {
      for (var i = 0; i < maxRounds; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump(const Duration(milliseconds: 100));
        if (finder.evaluate().isNotEmpty) {
          await flushAsync(tester, rounds: 3);
          return;
        }
      }
    }

    Future<void> unmountAndClose(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    }

    Widget wrapScreen(Widget child) {
      return ProviderScope(
        overrides: <Override>[
          appDatabaseProvider.overrideWithValue(db),
          appLoggerProvider.overrideWithValue(logger),
          reminderServiceProvider.overrideWithValue(fakeReminder),
          ttsServiceProvider.overrideWithValue(NoopTtsService()),
          sfxServiceProvider.overrideWithValue(NoopSfxService()),
          activeProfileIdProvider.overrideWith((ref) => 'p_1'),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: child,
        ),
      );
    }

    testWidgets('StatsScreen renders XP/SRS charts, KPIs, and Heatmap', (
      tester,
    ) async {
      await tester.pumpWidget(wrapScreen(const StatsScreen()));
      await pumpUntilFound(tester, find.text('100%'));

      expect(find.text('Learning Stats'), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('2 min'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('XP Last 7 Days'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await flushAsync(tester, rounds: 3);
      expect(find.byType(BarChart), findsAtLeastNWidgets(1));

      await tester.scrollUntilVisible(
        find.textContaining('Streak Heatmap'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await flushAsync(tester, rounds: 3);
      expect(find.textContaining('Streak Heatmap'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('SRS Due Review Forecast'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await flushAsync(tester, rounds: 3);
      expect(find.byType(BarChart), findsAtLeastNWidgets(1));

      await unmountAndClose(tester);
    });

    testWidgets('ShareProgressScreen renders card & QrProgressScreen imports', (
      tester,
    ) async {
      await tester.pumpWidget(wrapScreen(const ShareProgressScreen()));
      await pumpUntilFound(tester, find.text('Sana'));

      expect(find.text('Sana'), findsOneWidget);
      expect(find.textContaining('CEFR A2'), findsOneWidget);
      expect(
        find.byKey(const Key('share_progress_card_button')),
        findsOneWidget,
      );

      await tester.pumpWidget(wrapScreen(const QrProgressScreen()));
      await pumpUntilFound(tester, find.byType(QrImageView));
      expect(find.byType(QrImageView), findsOneWidget);

      await tester.tap(find.text('Import QR'));
      await flushAsync(tester);

      const payload = QrProgressPayload(
        name: 'Bilal',
        cefr: 'B1',
        nativeLanguage: 'ur',
        totalXp: 320,
        streakDays: 5,
        wordsLearned: 40,
        lessonsCompleted: 8,
      );
      await tester.enterText(
        find.byKey(const Key('qr_import_paste_field')),
        payload.toJsonString(),
      );
      await tester.tap(find.byKey(const Key('qr_import_confirm_button')));
      await flushAsync(tester);

      final profiles = await tester.runAsync(db.profileDao.getAllProfiles);
      expect(profiles?.any((p) => p.name == 'Bilal'), isTrue);

      await unmountAndClose(tester);
    });

    testWidgets(
      'ProfileScreen & SettingsScreen toggle reminders, view dev logs & licenses',
      (tester) async {
        await tester.pumpWidget(wrapScreen(const ProfileScreen()));
        await pumpUntilFound(tester, find.text('Sana'));
        expect(find.text('Sana'), findsOneWidget);

        await tester.pumpWidget(wrapScreen(const SettingsScreen()));
        await pumpUntilFound(
          tester,
          find.byKey(const Key('settings_native_lang_dropdown')),
        );

        final reminderSwitch = find.byKey(
          const Key('settings_reminder_switch'),
        );
        await tester.scrollUntilVisible(
          reminderSwitch,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await flushAsync(tester, rounds: 2);
        await tester.tap(reminderSwitch);
        await flushAsync(tester);
        expect(fakeReminder.scheduledHour, 20);
        expect(fakeReminder.scheduledMinute, 0);

        final devLogsTile = find.byKey(
          const Key('settings_developer_logs_tile'),
        );
        await tester.scrollUntilVisible(
          devLogsTile,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await flushAsync(tester, rounds: 2);
        await tester.tap(devLogsTile);
        await pumpUntilFound(
          tester,
          find.textContaining('Phase 7 diagnostic test entry'),
        );
        expect(
          find.textContaining('Phase 7 diagnostic test entry'),
          findsOneWidget,
        );

        await unmountAndClose(tester);
      },
    );
  });
}
