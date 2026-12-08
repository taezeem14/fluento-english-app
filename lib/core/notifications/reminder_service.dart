import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/logging/app_logger.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Daily local streak reminder abstraction (mockable in tests & cross-platform).
abstract class ReminderService {
  /// Initializes local notification channels & timezone tables.
  Future<void> initialize();

  /// Schedules a daily local reminder at [hour]:[minute].
  Future<bool> scheduleDailyReminder({
    required int hour,
    required int minute,
    String title = 'Keep your Fluento streak glowing!',
    String body = 'Just 3 minutes of English practice keeps Bolt happy.',
  });

  /// Cancels any active daily streak reminder.
  Future<void> cancelDailyReminder();
}

/// Production [ReminderService] backed by `flutter_local_notifications`.
class FlutterReminderService implements ReminderService {
  FlutterReminderService({
    FlutterLocalNotificationsPlugin? plugin,
    AppLogger? logger,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _logger = logger;

  static const int _dailyReminderId = 1001;
  static const String _channelId = 'fluento_daily_streak';

  final FlutterLocalNotificationsPlugin _plugin;
  final AppLogger? _logger;
  bool _initialized = false;

  @override
  Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    try {
      tz_data.initializeTimeZones();
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings();
      const settings = InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
        macOS: darwinInit,
      );
      await _plugin.initialize(settings);
      _initialized = true;
    } on MissingPluginException {
      _logger?.info(
        'Local notifications plugin unavailable on this platform.',
        tag: 'NOTIFY',
      );
    } on PlatformException catch (error) {
      _logger?.warning(
        'Local notifications initialization failed',
        tag: 'NOTIFY',
        error: error,
      );
    } on Object catch (error) {
      _logger?.warning(
        'Unexpected notifications setup error',
        tag: 'NOTIFY',
        error: error,
      );
    }
  }

  @override
  Future<bool> scheduleDailyReminder({
    required int hour,
    required int minute,
    String title = 'Keep your Fluento streak glowing!',
    String body = 'Just 3 minutes of English practice keeps Bolt happy.',
  }) async {
    await initialize();
    if (!_initialized) {
      return false;
    }
    try {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidPlugin?.requestNotificationsPermission();

      final nextTrigger = nextScheduledTime(
        now: tz.TZDateTime.now(tz.local),
        hour: hour,
        minute: minute,
      );

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Daily Streak Reminders',
          channelDescription:
              'Gentle offline reminders to practice English daily.',
        ),
        iOS: DarwinNotificationDetails(),
      );

      await _plugin.zonedSchedule(
        _dailyReminderId,
        title,
        body,
        nextTrigger,
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
      _logger?.info(
        'Scheduled daily streak reminder for $hour:${minute.toString().padLeft(2, '0')}',
        tag: 'NOTIFY',
      );
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (error) {
      _logger?.warning(
        'Could not schedule reminder',
        tag: 'NOTIFY',
        error: error,
      );
      return false;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> cancelDailyReminder() async {
    try {
      await _plugin.cancel(_dailyReminderId);
      _logger?.info('Cancelled daily streak reminder', tag: 'NOTIFY');
    } on MissingPluginException {
      // Ignore on unsupported platforms / tests.
    } on PlatformException {
      // Ignore platform errors safely.
    }
  }

  /// Computes the next future [tz.TZDateTime] matching [hour]:[minute].
  static tz.TZDateTime nextScheduledTime({
    required tz.TZDateTime now,
    required int hour,
    required int minute,
  }) {
    var scheduled = tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day,
      hour.clamp(0, 23),
      minute.clamp(0, 59),
    );
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }
}

/// Test double recording scheduled and cancelled reminder calls deterministically.
class FakeReminderService implements ReminderService {
  bool initialized = false;
  int? scheduledHour;
  int? scheduledMinute;
  String? scheduledTitle;
  int cancelCount = 0;

  @override
  Future<void> initialize() async {
    initialized = true;
  }

  @override
  Future<bool> scheduleDailyReminder({
    required int hour,
    required int minute,
    String title = 'Keep your Fluento streak glowing!',
    String body = 'Just 3 minutes of English practice keeps Bolt happy.',
  }) async {
    scheduledHour = hour;
    scheduledMinute = minute;
    scheduledTitle = title;
    return true;
  }

  @override
  Future<void> cancelDailyReminder() async {
    scheduledHour = null;
    scheduledMinute = null;
    cancelCount++;
  }
}

/// Provides the app-wide [ReminderService].
final Provider<ReminderService> reminderServiceProvider =
    Provider<ReminderService>((ref) {
      return FlutterReminderService(logger: ref.watch(appLoggerProvider));
    });
