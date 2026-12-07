import 'dart:math' as math;

import 'package:equatable/equatable.dart';

/// Immutable state representing a learner's daily streak and protections.
final class StreakState extends Equatable {
  const StreakState({
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.lastActiveLocalDate,
    this.lastRecordedUtc,
    this.freezesAvailable = 0,
    this.weekendAmuletActive = false,
    this.clockTampered = false,
  });

  final int currentStreak;
  final int longestStreak;

  /// Calendar date in `YYYY-MM-DD` format using the learner's local date.
  final String? lastActiveLocalDate;

  /// Last trusted UTC timestamp observed by the streak engine.
  final DateTime? lastRecordedUtc;

  final int freezesAvailable;
  final bool weekendAmuletActive;
  final bool clockTampered;

  StreakState copyWith({
    int? currentStreak,
    int? longestStreak,
    String? lastActiveLocalDate,
    DateTime? lastRecordedUtc,
    int? freezesAvailable,
    bool? weekendAmuletActive,
    bool? clockTampered,
  }) => StreakState(
    currentStreak: currentStreak ?? this.currentStreak,
    longestStreak: longestStreak ?? this.longestStreak,
    lastActiveLocalDate: lastActiveLocalDate ?? this.lastActiveLocalDate,
    lastRecordedUtc: lastRecordedUtc ?? this.lastRecordedUtc,
    freezesAvailable: freezesAvailable ?? this.freezesAvailable,
    weekendAmuletActive: weekendAmuletActive ?? this.weekendAmuletActive,
    clockTampered: clockTampered ?? this.clockTampered,
  );

  @override
  List<Object?> get props => [
    currentStreak,
    longestStreak,
    lastActiveLocalDate,
    lastRecordedUtc,
    freezesAvailable,
    weekendAmuletActive,
    clockTampered,
  ];

  @override
  bool get stringify => true;
}

/// Pure Dart DST-safe streak engine with freeze, weekend amulet, and clock
/// tamper protection.
final class StreakEngine {
  const StreakEngine();

  static const int maxFreezes = 2;
  static const Duration backwardsClockTolerance = Duration(minutes: 5);

  /// Formats [localDate] as `YYYY-MM-DD` using its local year/month/day fields.
  static String formatLocalDate(DateTime localDate) {
    final year = localDate.year.toString().padLeft(4, '0');
    final month = localDate.month.toString().padLeft(2, '0');
    final day = localDate.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Parses `YYYY-MM-DD` into a DST-free UTC midnight date for exact calendar
  /// day arithmetic.
  static DateTime? parseLocalDate(String? ymd) {
    if (ymd == null) {
      return null;
    }
    final parts = ymd.split('-');
    if (parts.length != 3) {
      return null;
    }
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) {
      return null;
    }
    if (month < 1 || month > 12 || day < 1 || day > 31) {
      return null;
    }
    final date = DateTime.utc(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return date;
  }

  /// Records learner activity for today and advances, preserves, or resets the
  /// streak accordingly.
  StreakState recordActivity({
    required StreakState state,
    required int todayXp,
    required int dailyGoalXp,
    required int lessonsCompletedToday,
    required DateTime nowLocal,
    required DateTime nowUtc,
  }) {
    final utcNow = nowUtc.toUtc();
    if (_isBackwardsClockJump(state.lastRecordedUtc, utcNow)) {
      return state.copyWith(clockTampered: true);
    }

    final qualifies =
        (dailyGoalXp > 0 && todayXp >= dailyGoalXp) ||
        lessonsCompletedToday >= 1;
    if (!qualifies) {
      return evaluateStatus(state, nowLocal, utcNow);
    }

    final todayKey = formatLocalDate(nowLocal);
    final todayCalendar = DateTime.utc(
      nowLocal.year,
      nowLocal.month,
      nowLocal.day,
    );
    final lastActiveCalendar = parseLocalDate(state.lastActiveLocalDate);

    if (lastActiveCalendar == null) {
      const nextStreak = 1;
      return state.copyWith(
        currentStreak: nextStreak,
        longestStreak: math.max(state.longestStreak, nextStreak),
        lastActiveLocalDate: todayKey,
        lastRecordedUtc: utcNow,
        clockTampered: false,
      );
    }

    final gapDays = todayCalendar.difference(lastActiveCalendar).inDays;
    if (gapDays < 0) {
      return state.copyWith(clockTampered: true);
    }

    if (gapDays == 0) {
      final nextStreak = state.currentStreak <= 0 ? 1 : state.currentStreak;
      return state.copyWith(
        currentStreak: nextStreak,
        longestStreak: math.max(state.longestStreak, nextStreak),
        lastActiveLocalDate: todayKey,
        lastRecordedUtc: utcNow,
        clockTampered: false,
      );
    }

    if (gapDays == 1) {
      final nextStreak = state.currentStreak + 1;
      return state.copyWith(
        currentStreak: nextStreak,
        longestStreak: math.max(state.longestStreak, nextStreak),
        lastActiveLocalDate: todayKey,
        lastRecordedUtc: utcNow,
        clockTampered: false,
      );
    }

    final freezesNeeded = _countUncoveredMissedDays(
      lastActiveCalendar: lastActiveCalendar,
      gapDays: gapDays,
      weekendAmuletActive: state.weekendAmuletActive,
    );

    if (freezesNeeded <= state.freezesAvailable) {
      final nextStreak = state.currentStreak + 1;
      return state.copyWith(
        currentStreak: nextStreak,
        longestStreak: math.max(state.longestStreak, nextStreak),
        lastActiveLocalDate: todayKey,
        lastRecordedUtc: utcNow,
        freezesAvailable: state.freezesAvailable - freezesNeeded,
        clockTampered: false,
      );
    }

    const resetStreak = 1;
    return state.copyWith(
      currentStreak: resetStreak,
      longestStreak: math.max(state.longestStreak, resetStreak),
      lastActiveLocalDate: todayKey,
      lastRecordedUtc: utcNow,
      clockTampered: false,
    );
  }

  /// Non-mutating check of whether the learner's streak is still alive or has
  /// broken as of [nowLocal] / [nowUtc].
  StreakState evaluateStatus(
    StreakState state,
    DateTime nowLocal,
    DateTime nowUtc,
  ) {
    final utcNow = nowUtc.toUtc();
    if (_isBackwardsClockJump(state.lastRecordedUtc, utcNow)) {
      return state.copyWith(clockTampered: true);
    }

    final lastActiveCalendar = parseLocalDate(state.lastActiveLocalDate);
    if (lastActiveCalendar == null || state.currentStreak <= 0) {
      return state.copyWith(clockTampered: false);
    }

    final todayCalendar = DateTime.utc(
      nowLocal.year,
      nowLocal.month,
      nowLocal.day,
    );
    final gapDays = todayCalendar.difference(lastActiveCalendar).inDays;
    if (gapDays < 0) {
      return state.copyWith(clockTampered: true);
    }

    if (gapDays <= 1) {
      return state.copyWith(clockTampered: false);
    }

    final freezesNeeded = _countUncoveredMissedDays(
      lastActiveCalendar: lastActiveCalendar,
      gapDays: gapDays,
      weekendAmuletActive: state.weekendAmuletActive,
    );

    if (freezesNeeded <= state.freezesAvailable) {
      return state.copyWith(clockTampered: false);
    }

    return state.copyWith(currentStreak: 0, clockTampered: false);
  }

  /// Adds one streak freeze up to [maxFreezes].
  StreakState buyFreeze(StreakState state) {
    final nextFreezes = math.min(maxFreezes, state.freezesAvailable + 1);
    return state.copyWith(freezesAvailable: nextFreezes);
  }

  bool _isBackwardsClockJump(DateTime? lastRecordedUtc, DateTime nowUtc) {
    if (lastRecordedUtc == null) {
      return false;
    }
    final threshold = lastRecordedUtc.toUtc().subtract(backwardsClockTolerance);
    return nowUtc.isBefore(threshold);
  }

  int _countUncoveredMissedDays({
    required DateTime lastActiveCalendar,
    required int gapDays,
    required bool weekendAmuletActive,
  }) {
    var freezesNeeded = 0;
    for (var offset = 1; offset < gapDays; offset++) {
      final missedDay = lastActiveCalendar.add(Duration(days: offset));
      final isWeekend =
          missedDay.weekday == DateTime.saturday ||
          missedDay.weekday == DateTime.sunday;
      if (weekendAmuletActive && isWeekend) {
        continue;
      }
      freezesNeeded++;
    }
    return freezesNeeded;
  }
}
