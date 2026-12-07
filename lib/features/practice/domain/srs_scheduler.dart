import 'dart:math' as math;

import 'package:equatable/equatable.dart';

/// Immutable SM-2 spaced repetition state for a single vocabulary or grammar
/// card.
final class SrsCardState extends Equatable {
  const SrsCardState({
    required this.easeFactor,
    required this.intervalDays,
    required this.repetitions,
    required this.lapses,
    required this.dueAtUtc,
  });

  final double easeFactor;
  final int intervalDays;
  final int repetitions;
  final int lapses;
  final DateTime dueAtUtc;

  SrsCardState copyWith({
    double? easeFactor,
    int? intervalDays,
    int? repetitions,
    int? lapses,
    DateTime? dueAtUtc,
  }) => SrsCardState(
    easeFactor: easeFactor ?? this.easeFactor,
    intervalDays: intervalDays ?? this.intervalDays,
    repetitions: repetitions ?? this.repetitions,
    lapses: lapses ?? this.lapses,
    dueAtUtc: dueAtUtc ?? this.dueAtUtc,
  );

  @override
  List<Object?> get props => [
    easeFactor,
    intervalDays,
    repetitions,
    lapses,
    dueAtUtc,
  ];

  @override
  bool get stringify => true;
}

/// Pure Dart SuperMemo SM-2 spaced repetition scheduler.
final class SrsScheduler {
  const SrsScheduler();

  static const double defaultEaseFactor = 2.5;
  static const double minEaseFactor = 1.3;

  /// Creates a brand-new card immediately due at [nowUtc].
  SrsCardState initialCard(DateTime nowUtc) => SrsCardState(
    easeFactor: defaultEaseFactor,
    intervalDays: 0,
    repetitions: 0,
    lapses: 0,
    dueAtUtc: nowUtc.toUtc(),
  );

  /// Applies an SM-2 review with [quality] in `0..5` at [nowUtc].
  SrsCardState review(
    SrsCardState card, {
    required int quality,
    required DateTime nowUtc,
  }) {
    final q = quality.clamp(0, 5);
    final now = nowUtc.toUtc();

    if (q < 3) {
      return SrsCardState(
        easeFactor: math.max(minEaseFactor, card.easeFactor),
        intervalDays: 1,
        repetitions: 0,
        lapses: card.lapses + 1,
        dueAtUtc: now.add(const Duration(days: 1)),
      );
    }

    final diff = 5 - q;
    final updatedEase = math.max(
      minEaseFactor,
      card.easeFactor + (0.1 - diff * (0.08 + diff * 0.02)),
    );
    final nextReps = card.repetitions + 1;

    final int nextInterval;
    if (nextReps == 1) {
      nextInterval = 1;
    } else if (nextReps == 2) {
      nextInterval = 6;
    } else {
      nextInterval = math.max(1, (card.intervalDays * updatedEase).round());
    }

    return SrsCardState(
      easeFactor: updatedEase,
      intervalDays: nextInterval,
      repetitions: nextReps,
      lapses: card.lapses,
      dueAtUtc: now.add(Duration(days: nextInterval)),
    );
  }

  /// Records a mistake during a lesson or practice drill, creating a card if
  /// none exists yet.
  SrsCardState recordMistake(SrsCardState? existing, DateTime nowUtc) =>
      review(existing ?? initialCard(nowUtc), quality: 1, nowUtc: nowUtc);

  /// Estimates memory strength in `[0.0, 1.0]` for [card] at [nowUtc].
  double strengthPercent(SrsCardState card, DateTime nowUtc) {
    if (card.repetitions == 0 && card.intervalDays == 0) {
      return 0;
    }

    final now = nowUtc.toUtc();
    final due = card.dueAtUtc.toUtc();
    final effectiveIntervalHours = math.max(1, card.intervalDays) * 24;

    if (now.isBefore(due)) {
      final remainingHours = due.difference(now).inMinutes / 60;
      final fractionRemaining = (remainingHours / effectiveIntervalHours)
          .clamp(0, 1)
          .toDouble();
      // Decays smoothly from 1.0 immediately after review to 0.6 at due time.
      return (0.6 + 0.4 * fractionRemaining).clamp(0, 1).toDouble();
    }

    final overdueDays = now.difference(due).inMinutes / (60 * 24);
    final decayRate = overdueDays / math.max(1, card.intervalDays);
    return (0.6 * math.exp(-decayRate)).clamp(0, 1).toDouble();
  }

  /// Counts how many [cards] are due on each UTC day offset `0..(days - 1)`
  /// starting from [nowUtc]. Overdue cards are grouped into day offset `0`.
  Map<int, int> forecastDueCounts(
    List<SrsCardState> cards,
    DateTime nowUtc, {
    int days = 7,
  }) {
    if (days <= 0) {
      return const {};
    }

    final counts = <int, int>{
      for (var offset = 0; offset < days; offset++) offset: 0,
    };

    final now = nowUtc.toUtc();
    final todayUtc = DateTime.utc(now.year, now.month, now.day);

    for (final card in cards) {
      final due = card.dueAtUtc.toUtc();
      final dueDayUtc = DateTime.utc(due.year, due.month, due.day);
      final dayOffset = dueDayUtc.difference(todayUtc).inDays;

      if (dayOffset <= 0) {
        counts[0] = (counts[0] ?? 0) + 1;
      } else if (dayOffset < days) {
        counts[dayOffset] = (counts[dayOffset] ?? 0) + 1;
      }
    }

    return counts;
  }
}
