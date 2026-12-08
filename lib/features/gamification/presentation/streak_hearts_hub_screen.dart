import 'dart:async';

import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/gamification/domain/hearts_engine.dart';
import 'package:fluento/features/gamification/domain/streak_engine.dart';
import 'package:fluento/features/gamification/presentation/gamification_providers.dart';
import 'package:fluento/features/gamification/presentation/shop_screen.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Hub displaying live Streak status, 7-day activity calendar, Streak Freezes,
/// Weekend Amulet protection, and 5-heart regeneration & refill controls.
class StreakHeartsHubScreen extends ConsumerWidget {
  const StreakHeartsHubScreen({super.key});

  static const HeartsEngine _heartsEngine = HeartsEngine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final uiLang = ref.watch(effectiveUiLanguageProvider);
    final isUrduUi = uiLang == 'ur';

    final streakState =
        ref.watch(streakStateProvider).valueOrNull ?? const StreakState();
    final streakDays =
        ref.watch(streakDaysStreamProvider).valueOrNull ?? const [];
    final hearts = ref.watch(heartsSnapshotProvider).valueOrNull;
    final wallet = ref.watch(gemsWalletProvider).valueOrNull;
    final outfit = ref.watch(equippedMascotOutfitProvider);
    final nowLocal = ref.watch(gamificationClockProvider)();
    final nowUtc = nowLocal.toUtc();

    final currentHearts = hearts?.hearts ?? HeartsEngine.defaultMaxHearts;
    final maxHearts = hearts?.maxHearts ?? HeartsEngine.defaultMaxHearts;
    final isUnlimited = hearts?.isUnlimited ?? false;
    final nextHeartIn = hearts == null
        ? null
        : _heartsEngine.timeUntilNextHeart(hearts, nowUtc);
    final gems = wallet?.balance ?? 0;

    final activeDateSet = <String>{
      for (final d in streakDays)
        if (d.xpEarned > 0 || d.lessonsCount > 0 || d.usedFreeze) d.localDate,
    };
    final todayKey = StreakEngine.formatLocalDate(nowLocal);
    final activeToday = activeDateSet.contains(todayKey);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: Text(isUrduUi ? 'تسلسل اور دل' : 'Streak & Hearts Hub'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
            child: Center(
              child: GemCounter(
                gems: gems,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const ShopScreen()),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.md),
        children: <Widget>[
          // Streak Hero Card
          ExerciseCard(
            backgroundColor: palette.warningTint,
            borderColor: palette.warningDark,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    MascotView(
                      mood: streakState.currentStreak > 0
                          ? MascotMood.happy
                          : MascotMood.idle,
                      outfit: outfit,
                      size: 76,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              StreakFlame(
                                days: streakState.currentStreak,
                                isActiveToday: activeToday,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  '${streakState.currentStreak} Day Streak',
                                  style: textTheme.headlineSmall?.copyWith(
                                    color: palette.textStrong,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(
                            'Longest streak: ${streakState.longestStreak} days',
                            style: textTheme.bodySmall?.copyWith(
                              color: palette.text,
                            ),
                          ),
                          BidiText(
                            activeToday
                                ? 'آج کا ہدف مکمل! تسلسل محفوظ ہے۔'
                                : 'آج کا تسلسل برقرار رکھنے کے لیے ایک سبق مکمل کریں۔',
                            languageCode: 'ur',
                            style: AppTypography.forLanguage(
                              'ur',
                              fontSize: 13,
                              color: palette.warningDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                // Last 7 days strip
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    for (var offset = 6; offset >= 0; offset--)
                      _WeekDayPill(
                        date: nowLocal.subtract(Duration(days: offset)),
                        isActive: activeDateSet.contains(
                          StreakEngine.formatLocalDate(
                            nowLocal.subtract(Duration(days: offset)),
                          ),
                        ),
                        isToday: offset == 0,
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _ProtectionChip(
                        icon: Icons.ac_unit_rounded,
                        color: palette.primary,
                        label:
                            'Freezes: ${streakState.freezesAvailable}/${StreakEngine.maxFreezes}',
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: _ProtectionChip(
                        icon: Icons.shield_rounded,
                        color: streakState.weekendAmuletActive
                            ? palette.purple
                            : palette.muted,
                        label: streakState.weekendAmuletActive
                            ? 'Weekend Amulet ON'
                            : 'Amulet OFF',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.lg),

          // Hearts Section
          ExerciseCard(
            borderColor: palette.error.withValues(alpha: 0.45),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.favorite_rounded,
                      color: palette.error,
                      size: 28,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        isUrduUi ? 'آپ کے دل' : 'Hearts & Energy',
                        style: textTheme.headlineSmall,
                      ),
                    ),
                    HeartCounter(
                      hearts: currentHearts,
                      maxHearts: maxHearts,
                      isUnlimited: isUnlimited,
                      regenCountdown: _formatDuration(nextHeartIn),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    for (var i = 0; i < maxHearts; i++)
                      Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: AppSpacing.xxs,
                        ),
                        child: Icon(
                          isUnlimited || i < currentHearts
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: isUnlimited || i < currentHearts
                              ? palette.error
                              : palette.muted,
                          size: 36,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  isUnlimited
                      ? 'Unlimited hearts active!'
                      : currentHearts >= maxHearts
                      ? 'Your hearts are completely full! Ready for lessons.'
                      : 'Next heart regenerates in ${_formatDuration(nextHeartIn) ?? '4h'}.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(color: palette.muted),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: ChunkyButton(
                        label: 'REFILL (${ShopPrices.heartRefill} 💎)',
                        icon: Icons.favorite_rounded,
                        variant: ChunkyButtonVariant.danger,
                        onPressed:
                            (hearts?.isFull ?? true) ||
                                gems < ShopPrices.heartRefill
                            ? null
                            : () async {
                                final ok = await ref
                                    .read(gamificationActionsProvider)
                                    .buyHeartRefill();
                                if (!context.mounted) {
                                  return;
                                }
                                if (ok) {
                                  unawaited(
                                    ref
                                        .read(sfxServiceProvider)
                                        .play(SfxType.celebrate),
                                  );
                                  FluentoToast.show(
                                    context,
                                    message: 'Hearts refilled to full!',
                                  );
                                }
                              },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: ChunkyButton(
                        label: 'OPEN SHOP',
                        icon: Icons.storefront_rounded,
                        variant: ChunkyButtonVariant.secondary,
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const ShopScreen(),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String? _formatDuration(Duration? duration) {
    if (duration == null) {
      return null;
    }
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    return '${minutes}m';
  }
}

class _WeekDayPill extends StatelessWidget {
  const _WeekDayPill({
    required this.date,
    required this.isActive,
    required this.isToday,
  });

  final DateTime date;
  final bool isActive;
  final bool isToday;

  static const List<String> _dayLetters = <String>[
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
    'S',
  ];

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final label = _dayLetters[(date.weekday - 1).clamp(0, 6)];

    return Semantics(
      label: '${date.month}/${date.day} ${isActive ? 'completed' : 'missed'}',
      child: Column(
        children: <Widget>[
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: isToday ? palette.textStrong : palette.muted,
              fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive ? palette.warning : palette.surfaceElevated,
              border: Border.all(
                color: isToday
                    ? palette.primary
                    : isActive
                    ? palette.warningDark
                    : palette.border,
                width: isToday ? 2.5 : 1.5,
              ),
            ),
            child: SizedBox(
              width: 34,
              height: 34,
              child: Icon(
                isActive
                    ? Icons.local_fire_department_rounded
                    : Icons.circle_outlined,
                size: 18,
                color: isActive ? palette.onAccent : palette.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProtectionChip extends StatelessWidget {
  const _ProtectionChip({
    required this.icon,
    required this.color,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: AppRadii.mdAll,
        border: Border.all(color: palette.border),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, color: color, size: 18),
            const SizedBox(width: AppSpacing.xxs),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: palette.textStrong,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
