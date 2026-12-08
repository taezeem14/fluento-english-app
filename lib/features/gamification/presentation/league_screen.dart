import 'dart:async';

import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/gamification/domain/league_simulator.dart';
import 'package:fluento/features/gamification/presentation/gamification_providers.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Offline weekly competitive league leaderboard across 10 tiers
/// (`Bronze` -> `Diamond`) with 29 deterministic rivals, promotion/demotion
/// zones, countdown timer, and weekly rollover result banner.
class LeagueScreen extends ConsumerWidget {
  const LeagueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final uiLang = ref.watch(effectiveUiLanguageProvider);
    final isUrduUi = uiLang == 'ur';

    final standingsAsync = ref.watch(leagueStandingsProvider);
    final outfit = ref.watch(equippedMascotOutfitProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: Text(isUrduUi ? 'ہفتہ وار لیگ' : 'Weekly League')),
      body: standingsAsync.when(
        data: (snapshot) {
          if (snapshot == null) {
            return const EmptyStateView(
              title: 'No active profile',
              subtitle: 'Create or select a learner profile to join a league.',
            );
          }

          final tier = snapshot.tier;
          final tierColor = Color(tier.accentHex);
          final countdownText = _formatCountdown(snapshot.timeRemaining);
          final pending = snapshot.pendingResult;

          return CustomScrollView(
            slivers: <Widget>[
              SliverPadding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      // Weekly Rollover Result Banner (when a new week starts)
                      if (pending != null) ...<Widget>[
                        _WeeklyResultBanner(
                          result: pending,
                          onDismiss: () async {
                            unawaited(
                              ref
                                  .read(sfxServiceProvider)
                                  .play(SfxType.celebrate),
                            );
                            await ref
                                .read(gamificationActionsProvider)
                                .acknowledgeWeeklyLeagueResult();
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],

                      // 10-Tier Strip
                      SizedBox(
                        height: 68,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: LeagueTier.values.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(width: AppSpacing.xs),
                          itemBuilder: (context, index) {
                            final item = LeagueTier.values[index];
                            final isCurrent = item == tier;
                            final isUnlocked = item.index <= tier.index;
                            final itemColor = Color(item.accentHex);

                            return Semantics(
                              label:
                                  '${item.displayName} league'
                                  '${isCurrent ? ', current tier' : ''}',
                              child: DecoratedBox(
                                key: Key('league_tier_badge_${item.name}'),
                                decoration: BoxDecoration(
                                  color: isCurrent
                                      ? itemColor.withValues(alpha: 0.18)
                                      : palette.surface,
                                  borderRadius: AppRadii.mdAll,
                                  border: Border.all(
                                    color: isCurrent
                                        ? itemColor
                                        : palette.border,
                                    width: isCurrent ? 2.5 : 1.5,
                                  ),
                                ),
                                child: Padding(
                                  padding:
                                      const EdgeInsetsDirectional.symmetric(
                                        horizontal: AppSpacing.sm,
                                        vertical: AppSpacing.xs,
                                      ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: <Widget>[
                                      Icon(
                                        isUnlocked
                                            ? Icons.shield_rounded
                                            : Icons.lock_outline_rounded,
                                        size: 22,
                                        color: isUnlocked
                                            ? itemColor
                                            : palette.muted,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.displayName,
                                        style: textTheme.labelSmall?.copyWith(
                                          color: isCurrent
                                              ? palette.textStrong
                                              : palette.muted,
                                          fontWeight: isCurrent
                                              ? FontWeight.w800
                                              : FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Active Tier Summary Banner
                      ExerciseCard(
                        borderColor: tierColor,
                        backgroundColor: tierColor.withValues(alpha: 0.10),
                        child: Row(
                          children: <Widget>[
                            MascotView(
                              mood:
                                  snapshot.currentUserZone ==
                                      LeagueZone.promotion
                                  ? MascotMood.celebrating
                                  : MascotMood.happy,
                              outfit: outfit,
                              size: 68,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '${tier.displayName} League',
                                    style: textTheme.headlineSmall?.copyWith(
                                      color: palette.textStrong,
                                    ),
                                  ),
                                  BidiText(
                                    '${tier.displayNameUr} لیگ • رینک #${snapshot.currentUserRank}',
                                    languageCode: 'ur',
                                    style: AppTypography.forLanguage(
                                      'ur',
                                      fontSize: 14,
                                      color: palette.primaryDark,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xxs),
                                  Row(
                                    children: <Widget>[
                                      Icon(
                                        Icons.timer_outlined,
                                        size: 16,
                                        color: palette.muted,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        countdownText,
                                        key: const Key('league_countdown_text'),
                                        style: textTheme.labelMedium?.copyWith(
                                          color: palette.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            XpChip(xp: snapshot.weeklyXp),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Zone Legend Strip
                      Row(
                        children: <Widget>[
                          if (tier != LeagueTier.diamond)
                            Expanded(
                              child: _ZoneLegendPill(
                                color: palette.success,
                                tint: palette.successTint,
                                icon: Icons.arrow_upward_rounded,
                                label: 'Top 10 Promote',
                              ),
                            ),
                          if (tier != LeagueTier.diamond &&
                              tier != LeagueTier.bronze)
                            const SizedBox(width: AppSpacing.xs),
                          if (tier != LeagueTier.bronze)
                            Expanded(
                              child: _ZoneLegendPill(
                                color: palette.error,
                                tint: palette.errorTint,
                                icon: Icons.arrow_downward_rounded,
                                label: 'Bottom 5 Demote',
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                  ),
                ),
              ),

              // 30-Row Leaderboard
              SliverPadding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.xl,
                ),
                sliver: SliverList.builder(
                  itemCount: snapshot.participants.length,
                  itemBuilder: (context, index) {
                    final participant = snapshot.participants[index];
                    final prevZone = index > 0
                        ? snapshot.participants[index - 1].zone
                        : null;
                    final showZoneHeader = prevZone != participant.zone;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        if (showZoneHeader)
                          _ZoneDividerHeader(zone: participant.zone),
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            bottom: AppSpacing.xs,
                          ),
                          child: _LeaderboardRow(participant: participant),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          );
        },
        loading: () => ListView(
          padding: const EdgeInsetsDirectional.all(AppSpacing.md),
          children: const <Widget>[
            SkeletonBox(height: 68),
            SizedBox(height: AppSpacing.md),
            SkeletonBox(height: 112),
            SizedBox(height: AppSpacing.md),
            SkeletonBox(height: 64),
            SizedBox(height: AppSpacing.xs),
            SkeletonBox(height: 64),
            SizedBox(height: AppSpacing.xs),
            SkeletonBox(height: 64),
          ],
        ),
        error: (err, _) =>
            EmptyStateView(title: 'League unavailable', subtitle: '$err'),
      ),
    );
  }

  static String _formatCountdown(Duration remaining) {
    final days = remaining.inDays;
    final hours = remaining.inHours.remainder(24);
    final minutes = remaining.inMinutes.remainder(60);
    if (days > 0) {
      return '${days}d ${hours}h left';
    }
    if (hours > 0) {
      return '${hours}h ${minutes}m left';
    }
    return '${minutes}m left';
  }
}

class _WeeklyResultBanner extends StatelessWidget {
  const _WeeklyResultBanner({required this.result, required this.onDismiss});

  final LeagueWeekResult result;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    final promoted = result.zone == LeagueZone.promotion;
    final demoted = result.zone == LeagueZone.demotion;
    final bannerColor = promoted
        ? palette.success
        : demoted
        ? palette.error
        : palette.primary;
    final tint = promoted
        ? palette.successTint
        : demoted
        ? palette.errorTint
        : palette.primary.withValues(alpha: 0.12);

    final headline = promoted
        ? 'Promoted to ${result.nextTier.displayName} League!'
        : demoted
        ? 'Moved to ${result.nextTier.displayName} League'
        : 'Stayed in ${result.nextTier.displayName} League';

    return Semantics(
      label: '$headline, finished rank ${result.finalRank}',
      child: ExerciseCard(
        key: const Key('league_weekly_result_banner'),
        backgroundColor: tint,
        borderColor: bannerColor,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.emoji_events_rounded, color: bannerColor, size: 30),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        headline,
                        style: textTheme.titleMedium?.copyWith(
                          color: palette.textStrong,
                        ),
                      ),
                      Text(
                        'Last week rank #${result.finalRank}'
                        '${result.gemsReward > 0 ? ' • +${result.gemsReward} gems earned!' : ''}',
                        style: textTheme.bodySmall?.copyWith(
                          color: palette.text,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: ChunkyButton(
                key: const Key('league_ack_result_button'),
                label: 'CONTINUE',
                isFullWidth: false,
                minHeight: 48,
                variant: promoted
                    ? ChunkyButtonVariant.success
                    : ChunkyButtonVariant.primary,
                onPressed: onDismiss,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoneLegendPill extends StatelessWidget {
  const _ZoneLegendPill({
    required this.color,
    required this.tint,
    required this.icon,
    required this.label,
  });

  final Color color;
  final Color tint;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tint,
        borderRadius: AppRadii.pillAll,
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xxs + 2,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoneDividerHeader extends StatelessWidget {
  const _ZoneDividerHeader({required this.zone});

  final LeagueZone zone;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final (label, color, icon) = switch (zone) {
      LeagueZone.promotion => (
        'PROMOTION ZONE (TOP 10)',
        palette.successDark,
        Icons.keyboard_double_arrow_up_rounded,
      ),
      LeagueZone.safe => ('SAFE ZONE', palette.muted, Icons.remove_rounded),
      LeagueZone.demotion => (
        'DEMOTION ZONE (BOTTOM 5)',
        palette.errorDark,
        Icons.keyboard_double_arrow_down_rounded,
      ),
    };

    return Padding(
      key: Key('league_zone_${zone.name}'),
      padding: const EdgeInsetsDirectional.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: color),
          const SizedBox(width: AppSpacing.xxs),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Divider(color: color.withValues(alpha: 0.4), thickness: 1.5),
          ),
        ],
      ),
    );
  }
}

class _LeaderboardRow extends StatelessWidget {
  const _LeaderboardRow({required this.participant});

  final LeagueParticipant participant;

  static const List<Color> _avatarColors = <Color>[
    AppColors.primary,
    AppColors.success,
    AppColors.purple,
    AppColors.warningDark,
    Color(0xFF00B8A9),
    Color(0xFFE85D75),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final isUser = participant.isCurrentUser;

    final Color bgColor;
    final Color borderColor;
    final double borderWidth;

    if (isUser) {
      bgColor = palette.primary.withValues(alpha: 0.12);
      borderColor = palette.primary;
      borderWidth = 2.5;
    } else if (participant.zone == LeagueZone.promotion) {
      bgColor = palette.successTint.withValues(alpha: 0.42);
      borderColor = palette.success.withValues(alpha: 0.35);
      borderWidth = 1.5;
    } else if (participant.zone == LeagueZone.demotion) {
      bgColor = palette.errorTint.withValues(alpha: 0.42);
      borderColor = palette.error.withValues(alpha: 0.35);
      borderWidth = 1.5;
    } else {
      bgColor = palette.surfaceElevated;
      borderColor = palette.border;
      borderWidth = 1.5;
    }

    final avatarColor = isUser
        ? palette.primary
        : _avatarColors[participant.avatarSeed % _avatarColors.length];
    final initial = participant.name.trim().isEmpty
        ? 'L'
        : participant.name.trim()[0].toUpperCase();

    return Semantics(
      label:
          'Rank ${participant.rank}, ${participant.name}, '
          '${participant.xp} XP, ${participant.zone.name} zone',
      child: DecoratedBox(
        key: isUser
            ? const Key('league_current_user_row')
            : Key('league_row_${participant.rank}'),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: AppRadii.mdAll,
          border: Border.all(color: borderColor, width: borderWidth),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs + 2,
          ),
          child: Row(
            children: <Widget>[
              SizedBox(
                width: 34,
                child: Center(child: _RankBadge(rank: participant.rank)),
              ),
              const SizedBox(width: AppSpacing.xs),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: avatarColor,
                  shape: BoxShape.circle,
                ),
                child: SizedBox(
                  width: 38,
                  height: 38,
                  child: Center(
                    child: Text(
                      initial,
                      style: textTheme.titleSmall?.copyWith(
                        color: palette.onAccent,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        participant.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          color: isUser
                              ? palette.primaryDark
                              : palette.textStrong,
                          fontWeight: isUser
                              ? FontWeight.w800
                              : FontWeight.w700,
                        ),
                      ),
                    ),
                    if (isUser) ...<Widget>[
                      const SizedBox(width: AppSpacing.xxs),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: palette.primary,
                          borderRadius: AppRadii.pillAll,
                        ),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: 1,
                          ),
                          child: Text(
                            'YOU',
                            style: textTheme.labelSmall?.copyWith(
                              color: palette.onAccent,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                '${participant.xp} XP',
                style: textTheme.labelLarge?.copyWith(
                  color: isUser ? palette.primaryDark : palette.textStrong,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RankBadge extends StatelessWidget {
  const _RankBadge({required this.rank});

  final int rank;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    return switch (rank) {
      1 => const Text('🥇', style: TextStyle(fontSize: 20)),
      2 => const Text('🥈', style: TextStyle(fontSize: 20)),
      3 => const Text('🥉', style: TextStyle(fontSize: 20)),
      _ => Text(
        '$rank',
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: palette.muted,
          fontWeight: FontWeight.w800,
        ),
      ),
    };
  }
}
