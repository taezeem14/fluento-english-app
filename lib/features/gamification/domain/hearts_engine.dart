import 'dart:math' as math;

import 'package:equatable/equatable.dart';

/// Immutable snapshot of the learner's hearts state.
final class HeartsSnapshot extends Equatable {
  const HeartsSnapshot({
    required this.hearts,
    required this.lastRegenAtUtc,
    this.maxHearts = HeartsEngine.defaultMaxHearts,
    this.isUnlimited = false,
  });

  final int hearts;
  final int maxHearts;
  final DateTime lastRegenAtUtc;
  final bool isUnlimited;

  bool get isFull => isUnlimited || hearts >= maxHearts;

  bool get isEmpty => !isUnlimited && hearts <= 0;

  HeartsSnapshot copyWith({
    int? hearts,
    int? maxHearts,
    DateTime? lastRegenAtUtc,
    bool? isUnlimited,
  }) => HeartsSnapshot(
    hearts: hearts ?? this.hearts,
    maxHearts: maxHearts ?? this.maxHearts,
    lastRegenAtUtc: lastRegenAtUtc ?? this.lastRegenAtUtc,
    isUnlimited: isUnlimited ?? this.isUnlimited,
  );

  @override
  List<Object?> get props => [hearts, maxHearts, lastRegenAtUtc, isUnlimited];

  @override
  bool get stringify => true;
}

/// Pure Dart hearts regeneration and consumption engine.
final class HeartsEngine {
  const HeartsEngine({
    this.maxHearts = defaultMaxHearts,
    this.regenInterval = defaultRegenInterval,
  });

  static const int defaultMaxHearts = 5;
  static const Duration defaultRegenInterval = Duration(hours: 4);

  final int maxHearts;
  final Duration regenInterval;

  /// Computes the up-to-date hearts snapshot at [nowUtc].
  ///
  /// Regenerates 1 heart per full [regenInterval] elapsed since
  /// [HeartsSnapshot.lastRegenAtUtc]. Ignores backwards clock jumps.
  HeartsSnapshot computeCurrent(HeartsSnapshot snapshot, DateTime nowUtc) {
    final cap = snapshot.maxHearts > 0 ? snapshot.maxHearts : maxHearts;
    final now = nowUtc.toUtc();
    final lastRegen = snapshot.lastRegenAtUtc.toUtc();

    if (snapshot.isUnlimited) {
      return snapshot.copyWith(maxHearts: cap, lastRegenAtUtc: lastRegen);
    }

    final clampedHearts = snapshot.hearts.clamp(0, cap);
    if (clampedHearts >= cap) {
      return snapshot.copyWith(
        hearts: cap,
        maxHearts: cap,
        lastRegenAtUtc: lastRegen,
      );
    }

    final elapsed = now.difference(lastRegen);
    if (elapsed <= Duration.zero || regenInterval <= Duration.zero) {
      return snapshot.copyWith(
        hearts: clampedHearts,
        maxHearts: cap,
        lastRegenAtUtc: lastRegen,
      );
    }

    final gained = elapsed.inMicroseconds ~/ regenInterval.inMicroseconds;
    if (gained <= 0) {
      return snapshot.copyWith(
        hearts: clampedHearts,
        maxHearts: cap,
        lastRegenAtUtc: lastRegen,
      );
    }

    final newHearts = math.min(cap, clampedHearts + gained);
    final newLastRegen = newHearts >= cap
        ? now
        : lastRegen.add(
            Duration(microseconds: gained * regenInterval.inMicroseconds),
          );

    return snapshot.copyWith(
      hearts: newHearts,
      maxHearts: cap,
      lastRegenAtUtc: newLastRegen,
    );
  }

  /// Remaining time until the next heart regenerates, or `null` if full or
  /// unlimited.
  Duration? timeUntilNextHeart(HeartsSnapshot snapshot, DateTime nowUtc) {
    final current = computeCurrent(snapshot, nowUtc);
    if (current.isUnlimited || current.hearts >= current.maxHearts) {
      return null;
    }

    final now = nowUtc.toUtc();
    final elapsed = now.difference(current.lastRegenAtUtc.toUtc());
    if (elapsed <= Duration.zero) {
      return regenInterval;
    }

    final remaining = regenInterval - elapsed;
    return remaining <= Duration.zero ? Duration.zero : remaining;
  }

  /// Deducts one heart, starting the regeneration clock when transitioning
  /// from full hearts to `maxHearts - 1`.
  HeartsSnapshot loseHeart(HeartsSnapshot snapshot, DateTime nowUtc) {
    final current = computeCurrent(snapshot, nowUtc);
    if (current.isUnlimited || current.hearts <= 0) {
      return current;
    }

    final wasFull = current.hearts >= current.maxHearts;
    final newHearts = current.hearts - 1;
    final newLastRegen = wasFull ? nowUtc.toUtc() : current.lastRegenAtUtc;

    return current.copyWith(hearts: newHearts, lastRegenAtUtc: newLastRegen);
  }

  /// Restores one heart up to [HeartsSnapshot.maxHearts].
  HeartsSnapshot refillOne(HeartsSnapshot snapshot, DateTime nowUtc) {
    final current = computeCurrent(snapshot, nowUtc);
    if (current.isUnlimited || current.hearts >= current.maxHearts) {
      return current;
    }

    final newHearts = math.min(current.maxHearts, current.hearts + 1);
    final newLastRegen = newHearts >= current.maxHearts
        ? nowUtc.toUtc()
        : current.lastRegenAtUtc;

    return current.copyWith(hearts: newHearts, lastRegenAtUtc: newLastRegen);
  }

  /// Restores hearts to [HeartsSnapshot.maxHearts].
  HeartsSnapshot refillFull(HeartsSnapshot snapshot, DateTime nowUtc) {
    final cap = snapshot.maxHearts > 0 ? snapshot.maxHearts : maxHearts;
    return snapshot.copyWith(
      hearts: cap,
      maxHearts: cap,
      lastRegenAtUtc: nowUtc.toUtc(),
    );
  }
}
