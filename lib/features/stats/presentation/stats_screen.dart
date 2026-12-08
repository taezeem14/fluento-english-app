import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/gamification/domain/streak_engine.dart';
import 'package:fluento/features/gamification/domain/xp_calculator.dart';
import 'package:fluento/features/gamification/presentation/gamification_providers.dart';
import 'package:fluento/features/practice/domain/srs_scheduler.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Aggregated learner statistics displayed on [StatsScreen].
final FutureProvider<StatsSnapshot>
learnerStatsProvider = FutureProvider<StatsSnapshot>((ref) async {
  final profile = ref.watch(activeProfileProvider).valueOrNull;
  if (profile == null) {
    return const StatsSnapshot.empty();
  }
  final gDao = ref.watch(gamificationDaoProvider);
  final pDao = ref.watch(progressDaoProvider);
  final sDao = ref.watch(srsDaoProvider);

  final xpEvents = await gDao.watchXpEvents(profile.id).first;
  final attempts = await pDao.getRecentAttempts(profile.id, limit: 1000);
  final streakDays = await gDao.getStreakDays(profile.id);
  final srsCards = await sDao.getCardsForProfile(profile.id);
  final progress = await pDao.getLessonProgressForProfile(profile.id);

  final totalXp = xpEvents.fold<int>(0, (sum, e) => sum + e.amount);
  final totalAttempts = attempts.length;
  final correctAttempts = attempts.where((a) => a.correct).length;
  final accuracy = totalAttempts > 0 ? correctAttempts / totalAttempts : 1.0;
  final totalMs = attempts.fold<int>(0, (sum, a) => sum + a.responseMs);
  final lessonsCompleted = progress
      .where((entry) => entry.status == 'completed')
      .length;

  final xpByDate = <String, int>{};
  for (final event in xpEvents) {
    xpByDate[event.localDate] = (xpByDate[event.localDate] ?? 0) + event.amount;
  }

  final now = ref.watch(gamificationClockProvider)();
  final cardStates = <SrsCardState>[
    for (final card in srsCards)
      SrsCardState(
        easeFactor: card.ease,
        intervalDays: card.intervalDays,
        repetitions: card.repetitions,
        lapses: card.lapses,
        dueAtUtc: card.dueAt,
      ),
  ];
  final srsForecast = const SrsScheduler().forecastDueCounts(
    cardStates,
    now.toUtc(),
  );

  final streakInfo = ref.watch(streakStateProvider).valueOrNull;

  return StatsSnapshot(
    totalXp: totalXp,
    level: const XpCalculator().levelForXp(totalXp),
    levelProgress: const XpCalculator().progressToNextLevel(totalXp),
    accuracy: accuracy,
    totalMinutes: (totalMs / 60000).round(),
    wordsLearned: srsCards.where((c) => c.itemType == 'vocab').length,
    lessonsCompleted: lessonsCompleted,
    currentStreak: streakInfo?.currentStreak ?? 0,
    longestStreak: streakInfo?.longestStreak ?? 0,
    xpByDate: xpByDate,
    streakDays: streakDays,
    srsForecast: srsForecast,
  );
});

/// Immutable snapshot of all learner statistics and chart series.
class StatsSnapshot {
  const StatsSnapshot({
    required this.totalXp,
    required this.level,
    required this.levelProgress,
    required this.accuracy,
    required this.totalMinutes,
    required this.wordsLearned,
    required this.lessonsCompleted,
    required this.currentStreak,
    required this.longestStreak,
    required this.xpByDate,
    required this.streakDays,
    required this.srsForecast,
  });

  const StatsSnapshot.empty()
    : totalXp = 0,
      level = 1,
      levelProgress = 0,
      accuracy = 1,
      totalMinutes = 0,
      wordsLearned = 0,
      lessonsCompleted = 0,
      currentStreak = 0,
      longestStreak = 0,
      xpByDate = const <String, int>{},
      streakDays = const <StreakDay>[],
      srsForecast = const <int, int>{};

  final int totalXp;
  final int level;
  final double levelProgress;
  final double accuracy;
  final int totalMinutes;
  final int wordsLearned;
  final int lessonsCompleted;
  final int currentStreak;
  final int longestStreak;
  final Map<String, int> xpByDate;
  final List<StreakDay> streakDays;
  final Map<int, int> srsForecast;
}

/// Full learner analytics screen: KPI cards, 7-day XP chart, 84-day streak
/// heatmap calendar, and 7-day SRS due review forecast.
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final statsAsync = ref.watch(learnerStatsProvider);
    final clock = ref.watch(gamificationClockProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('Learning Stats')),
      body: statsAsync.when(
        loading: () => ListView(
          padding: const EdgeInsetsDirectional.all(AppSpacing.md),
          children: const <Widget>[
            SkeletonBox(height: 110),
            SizedBox(height: AppSpacing.md),
            SkeletonBox(height: 220),
            SizedBox(height: AppSpacing.md),
            SkeletonBox(height: 180),
          ],
        ),
        error: (err, _) => EmptyStateView(
          title: 'Could not load stats',
          subtitle: '$err',
          animateMascot: false,
        ),
        data: (stats) {
          final nowLocal = clock();
          return ListView(
            padding: const EdgeInsetsDirectional.all(AppSpacing.md),
            children: <Widget>[
              _LevelSummaryCard(stats: stats),
              const SizedBox(height: AppSpacing.md),
              _KpiGrid(stats: stats),
              const SizedBox(height: AppSpacing.lg),
              Text('XP Last 7 Days', style: textTheme.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              _WeeklyXpBarChart(xpByDate: stats.xpByDate, nowLocal: nowLocal),
              const SizedBox(height: AppSpacing.lg),
              Text(
                'Streak Heatmap (Last 12 Weeks)',
                style: textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              _StreakHeatmapCalendar(
                streakDays: stats.streakDays,
                xpByDate: stats.xpByDate,
                nowLocal: nowLocal,
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('SRS Due Review Forecast', style: textTheme.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              _SrsForecastBarChart(
                forecast: stats.srsForecast,
                nowLocal: nowLocal,
              ),
              const SizedBox(height: AppSpacing.xl),
            ],
          );
        },
      ),
    );
  }
}

class _LevelSummaryCard extends StatelessWidget {
  const _LevelSummaryCard({required this.stats});

  final StatsSnapshot stats;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return ExerciseCard(
      borderColor: palette.primary.withValues(alpha: 0.45),
      child: Row(
        children: <Widget>[
          const MascotView(
            mood: MascotMood.happy,
            outfit: MascotOutfit.scholar,
            size: 68,
            animate: false,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      'Level ${stats.level}',
                      style: textTheme.titleLarge?.copyWith(
                        color: palette.primaryDark,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    XpChip(xp: stats.totalXp),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                FluentoProgressBar(
                  value: stats.levelProgress,
                  height: 12,
                  semanticsLabel: 'Progress to next level',
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  '${(stats.levelProgress * 100).round()}% to Level ${stats.level + 1}',
                  style: textTheme.labelSmall?.copyWith(color: palette.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.stats});

  final StatsSnapshot stats;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final accuracyPct = (stats.accuracy * 100).round();

    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: AppSpacing.sm,
      mainAxisSpacing: AppSpacing.sm,
      childAspectRatio: 1.75,
      children: <Widget>[
        _KpiTile(
          icon: Icons.verified_rounded,
          color: palette.success,
          label: 'Accuracy',
          value: '$accuracyPct%',
        ),
        _KpiTile(
          icon: Icons.timer_outlined,
          color: palette.primary,
          label: 'Time Focused',
          value: '${stats.totalMinutes} min',
        ),
        _KpiTile(
          icon: Icons.menu_book_rounded,
          color: palette.purpleDark,
          label: 'Words Learned',
          value: '${stats.wordsLearned}',
        ),
        _KpiTile(
          icon: Icons.local_fire_department_rounded,
          color: palette.warningDark,
          label: 'Best Streak',
          value: '${stats.longestStreak} days',
        ),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return ExerciseCard(
      padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
      child: Row(
        children: <Widget>[
          DecoratedBox(
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: AppRadii.mdAll,
            ),
            child: SizedBox(
              width: 40,
              height: 40,
              child: Icon(icon, color: color, size: 22),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(
                    color: palette.textStrong,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(color: palette.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyXpBarChart extends StatelessWidget {
  const _WeeklyXpBarChart({required this.xpByDate, required this.nowLocal});

  final Map<String, int> xpByDate;
  final DateTime nowLocal;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final days = <DateTime>[
      for (var i = 6; i >= 0; i--) nowLocal.subtract(Duration(days: i)),
    ];
    final values = <int>[
      for (final d in days) xpByDate[StreakEngine.formatLocalDate(d)] ?? 0,
    ];
    final maxY = math.max<double>(
      20,
      values.fold<int>(0, math.max).toDouble() * 1.2,
    );

    const weekdayShort = <String>['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return ExerciseCard(
      child: SizedBox(
        height: 190,
        child: BarChart(
          BarChartData(
            maxY: maxY,
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              drawVerticalLine: false,
              getDrawingHorizontalLine: (_) =>
                  FlLine(color: palette.border, strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 34,
                  getTitlesWidget: (val, _) => Text(
                    val.round().toString(),
                    style: Theme.of(
                      context,
                    ).textTheme.labelSmall?.copyWith(color: palette.muted),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (val, _) {
                    final idx = val.toInt();
                    if (idx < 0 || idx >= days.length) {
                      return const SizedBox.shrink();
                    }
                    final wd = weekdayShort[days[idx].weekday - 1];
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        wd,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: palette.textStrong,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            barGroups: <BarChartGroupData>[
              for (var i = 0; i < values.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: <BarChartRodData>[
                    BarChartRodData(
                      toY: values[i].toDouble(),
                      width: 20,
                      color: values[i] > 0 ? palette.primary : palette.border,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(6),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StreakHeatmapCalendar extends StatelessWidget {
  const _StreakHeatmapCalendar({
    required this.streakDays,
    required this.xpByDate,
    required this.nowLocal,
  });

  final List<StreakDay> streakDays;
  final Map<String, int> xpByDate;
  final DateTime nowLocal;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final streakMap = <String, StreakDay>{
      for (final day in streakDays) day.localDate: day,
    };

    // 12 weeks x 7 days = 84 cells ending today
    const weeks = 12;
    const totalDays = weeks * 7;
    final start = nowLocal.subtract(const Duration(days: totalDays - 1));

    return ExerciseCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                for (var w = 0; w < weeks; w++)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: Column(
                      children: <Widget>[
                        for (var d = 0; d < 7; d++)
                          Builder(
                            builder: (context) {
                              final date = start.add(Duration(days: w * 7 + d));
                              final key = StreakEngine.formatLocalDate(date);
                              final sDay = streakMap[key];
                              final xp = sDay?.xpEarned ?? xpByDate[key] ?? 0;
                              final usedFreeze = sDay?.usedFreeze ?? false;

                              final Color cellColor;
                              if (usedFreeze) {
                                cellColor = palette.primaryLight;
                              } else if (xp >= 40) {
                                cellColor = palette.successDark;
                              } else if (xp >= 20) {
                                cellColor = palette.success;
                              } else if (xp > 0) {
                                cellColor = palette.success.withValues(
                                  alpha: 0.45,
                                );
                              } else {
                                cellColor = palette.surface;
                              }

                              return Tooltip(
                                message: '$key: $xp XP',
                                child: Container(
                                  width: 18,
                                  height: 18,
                                  margin: const EdgeInsets.only(bottom: 6),
                                  decoration: BoxDecoration(
                                    color: cellColor,
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: palette.border,
                                      width: 0.8,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              Text(
                'Less',
                style: Theme.of(
                  context,
                ).textTheme.labelSmall?.copyWith(color: palette.muted),
              ),
              const SizedBox(width: 6),
              for (final color in <Color>[
                palette.surface,
                palette.success.withValues(alpha: 0.45),
                palette.success,
                palette.successDark,
              ])
                Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(color: palette.border, width: 0.6),
                  ),
                ),
              const SizedBox(width: 6),
              Text(
                'More',
                style: Theme.of(
                  context,
                ).textTheme.labelSmall?.copyWith(color: palette.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SrsForecastBarChart extends StatelessWidget {
  const _SrsForecastBarChart({required this.forecast, required this.nowLocal});

  final Map<int, int> forecast;
  final DateTime nowLocal;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final counts = <int>[for (var i = 0; i < 7; i++) forecast[i] ?? 0];
    final maxY = math.max<double>(
      5,
      counts.fold<int>(0, math.max).toDouble() * 1.25,
    );

    return ExerciseCard(
      child: SizedBox(
        height: 170,
        child: BarChart(
          BarChartData(
            maxY: maxY,
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              drawVerticalLine: false,
              getDrawingHorizontalLine: (_) =>
                  FlLine(color: palette.border, strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 30,
                  getTitlesWidget: (val, _) => Text(
                    val.round().toString(),
                    style: Theme.of(
                      context,
                    ).textTheme.labelSmall?.copyWith(color: palette.muted),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (val, _) {
                    final offset = val.toInt();
                    if (offset < 0 || offset >= 7) {
                      return const SizedBox.shrink();
                    }
                    final label = offset == 0 ? 'Now' : '+${offset}d';
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        label,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: palette.textStrong,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            barGroups: <BarChartGroupData>[
              for (var i = 0; i < counts.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: <BarChartRodData>[
                    BarChartRodData(
                      toY: counts[i].toDouble(),
                      width: 20,
                      color: i == 0 ? palette.warningDark : palette.purple,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(6),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
