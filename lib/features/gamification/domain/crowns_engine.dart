import 'dart:math' as math;

/// Pure Dart engine for per-skill crown progression and review decay cracking.
final class CrownsEngine {
  const CrownsEngine();

  static const int maxCrowns = 5;
  static const int defaultLessonsPerCrown = 3;
  static const int baseDecayDays = 7;
  static const int perCrownDecayDays = 4;

  /// Computes the crown level (`0..5`) earned from [completedLessons] in a
  /// skill.
  int computeCrowns({
    required int completedLessons,
    int lessonsPerCrown = defaultLessonsPerCrown,
  }) {
    if (completedLessons <= 0 || lessonsPerCrown <= 0) {
      return 0;
    }
    return math.min(maxCrowns, completedLessons ~/ lessonsPerCrown);
  }

  /// Number of inactive days before a skill at [crowns] cracks and needs
  /// review (`7 + crowns * 4`).
  int decayThresholdDays(int crowns) {
    final clamped = crowns.clamp(0, maxCrowns);
    return baseDecayDays + clamped * perCrownDecayDays;
  }

  /// Returns `true` when a mastered skill (`crowns > 0`) has gone at least
  /// `7 + crowns * 4` days without practice.
  bool needsReviewDecay({
    required int crowns,
    required DateTime lastPracticedUtc,
    required DateTime nowUtc,
  }) {
    if (crowns <= 0) {
      return false;
    }

    final elapsed = nowUtc.toUtc().difference(lastPracticedUtc.toUtc());
    if (elapsed <= Duration.zero) {
      return false;
    }

    final threshold = Duration(days: decayThresholdDays(crowns));
    return elapsed >= threshold;
  }

  /// Continuous skill freshness in `[0.0, 1.0]` before/after decay threshold.
  double skillStrength({
    required int crowns,
    required DateTime lastPracticedUtc,
    required DateTime nowUtc,
  }) {
    if (crowns <= 0) {
      return 0;
    }

    final elapsed = nowUtc.toUtc().difference(lastPracticedUtc.toUtc());
    if (elapsed <= Duration.zero) {
      return 1;
    }

    final thresholdHours = decayThresholdDays(crowns) * 24;
    final elapsedHours = elapsed.inMinutes / 60;
    return (1 - (elapsedHours / thresholdHours)).clamp(0, 1).toDouble();
  }
}
