import 'dart:math' as math;

import 'package:equatable/equatable.dart';

/// Immutable itemized XP breakdown for a completed lesson.
final class XpBreakdown extends Equatable {
  const XpBreakdown({
    required this.baseXp,
    required this.exerciseXp,
    required this.comboBonus,
    required this.perfectBonus,
    required this.dailyFirstBonus,
    required this.speedBonus,
  });

  final int baseXp;
  final int exerciseXp;
  final int comboBonus;
  final int perfectBonus;
  final int dailyFirstBonus;
  final int speedBonus;

  int get totalXp =>
      baseXp +
      exerciseXp +
      comboBonus +
      perfectBonus +
      dailyFirstBonus +
      speedBonus;

  @override
  List<Object?> get props => [
    baseXp,
    exerciseXp,
    comboBonus,
    perfectBonus,
    dailyFirstBonus,
    speedBonus,
  ];

  @override
  bool get stringify => true;
}

/// Pure Dart XP calculation and smooth quadratic level progression engine.
final class XpCalculator {
  const XpCalculator();

  static const int baseLessonXp = 10;
  static const int perExerciseXp = 2;
  static const int comboThreshold = 3;
  static const int maxComboBonus = 20;
  static const int perfectLessonBonus = 10;
  static const int dailyFirstLessonBonus = 15;
  static const int maxSpeedBonus = 10;
  static const int speedSecondsPerExercise = 15;

  /// Computes the itemized XP breakdown for a completed lesson.
  XpBreakdown calculateLessonXp({
    required int correctCount,
    required int totalCount,
    required int maxCombo,
    required bool isDailyFirst,
    int? elapsedSeconds,
    bool speedBonusEnabled = true,
  }) {
    final safeTotal = totalCount < 0 ? 0 : totalCount;
    final safeCorrect = correctCount.clamp(0, safeTotal);
    final safeCombo = maxCombo < 0 ? 0 : maxCombo;

    final exerciseXp = safeCorrect * perExerciseXp;
    final comboBonus = safeCombo >= comboThreshold
        ? math.min((safeCombo - 2) * 2, maxComboBonus)
        : 0;
    final perfectBonus = safeTotal > 0 && safeCorrect == safeTotal
        ? perfectLessonBonus
        : 0;
    final dailyFirstBonus = isDailyFirst ? dailyFirstLessonBonus : 0;

    final qualifiesForSpeed =
        speedBonusEnabled &&
        safeTotal > 0 &&
        elapsedSeconds != null &&
        elapsedSeconds > 0 &&
        elapsedSeconds <= safeTotal * speedSecondsPerExercise;
    final speedBonus = qualifiesForSpeed
        ? math.min(maxSpeedBonus, safeTotal)
        : 0;

    return XpBreakdown(
      baseXp: baseLessonXp,
      exerciseXp: exerciseXp,
      comboBonus: comboBonus,
      perfectBonus: perfectBonus,
      dailyFirstBonus: dailyFirstBonus,
      speedBonus: speedBonus,
    );
  }

  /// Total cumulative XP required to reach [level] (level 1 starts at 0 XP).
  int xpRequiredForLevel(int level) {
    if (level <= 1) {
      return 0;
    }
    return 50 * (level - 1) * level;
  }

  /// Current level (1-based) for [totalXp].
  int levelForXp(int totalXp) {
    if (totalXp <= 0) {
      return 1;
    }

    var level = ((1 + math.sqrt(1 + (4 * totalXp) / 50)) / 2).floor();
    if (level < 1) {
      level = 1;
    }

    while (xpRequiredForLevel(level + 1) <= totalXp) {
      level++;
    }
    while (level > 1 && xpRequiredForLevel(level) > totalXp) {
      level--;
    }

    return level;
  }

  /// Fractional progress `[0.0, 1.0)` toward the next level for [totalXp].
  double progressToNextLevel(int totalXp) {
    if (totalXp <= 0) {
      return 0;
    }

    final currentLevel = levelForXp(totalXp);
    final currentFloor = xpRequiredForLevel(currentLevel);
    final nextFloor = xpRequiredForLevel(currentLevel + 1);
    final span = nextFloor - currentFloor;
    if (span <= 0) {
      return 0;
    }

    return ((totalXp - currentFloor) / span).clamp(0, 1).toDouble();
  }
}
