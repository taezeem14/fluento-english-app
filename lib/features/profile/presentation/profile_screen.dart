import 'package:fluento/core/router/app_router.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/gamification/domain/achievements_catalog.dart';
import 'package:fluento/features/gamification/domain/xp_calculator.dart';
import 'package:fluento/features/gamification/presentation/gamification_providers.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:fluento/features/stats/presentation/stats_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Full Profile tab showcasing Bolt in equipped outfit, level progress,
/// quick metrics, and navigation to Stats, Achievements, Shop, Share/QR, and
/// Settings.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final profile = ref.watch(activeProfileProvider).valueOrNull;
    final outfit = ref.watch(equippedMascotOutfitProvider);
    final stats =
        ref.watch(learnerStatsProvider).valueOrNull ??
        const StatsSnapshot.empty();
    final achievements = ref.watch(achievementsStateProvider).valueOrNull;
    final unlockedCount = achievements?.unlockedCount ?? 0;
    final totalAchievements =
        achievements?.totalCount ?? AchievementsCatalog.all.length;
    final gems = ref.watch(gemsWalletProvider).valueOrNull?.balance ?? 0;

    final nativeLang = SupportedLanguage.fromCode(
      profile?.nativeLanguage ?? 'ur',
    );
    final levelProgress = const XpCalculator().progressToNextLevel(
      stats.totalXp,
    );

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('Profile'),
        actions: <Widget>[
          IconButton(
            key: const Key('profile_switch_button'),
            tooltip: 'Switch learner profile',
            onPressed: () => context.push(AppRoutes.profiles),
            icon: const Icon(Icons.switch_account_rounded),
          ),
          IconButton(
            key: const Key('profile_settings_button'),
            tooltip: 'Settings',
            onPressed: () => context.push(AppRoutes.settings),
            icon: const Icon(Icons.settings_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.md),
        children: <Widget>[
          ExerciseCard(
            borderColor: palette.primary.withValues(alpha: 0.45),
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    MascotView(
                      mood: MascotMood.happy,
                      outfit: outfit,
                      size: 80,
                      animate: false,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            profile?.name ?? 'Learner',
                            style: textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'CEFR ${profile?.levelCefr ?? 'A1'} • '
                            '${nativeLang.flagEmoji} ${nativeLang.englishName} • '
                            '${profile?.dailyGoalXp ?? 20} XP/day',
                            style: textTheme.bodySmall?.copyWith(
                              color: palette.muted,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: <Widget>[
                              StreakFlame(days: stats.currentStreak),
                              GemCounter(gems: gems),
                              XpChip(xp: stats.totalXp),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: <Widget>[
                    Text(
                      'Level ${stats.level}',
                      style: textTheme.labelLarge?.copyWith(
                        color: palette.primaryDark,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: FluentoProgressBar(
                        value: levelProgress,
                        height: 10,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: _ProfileActionTile(
                  key: const Key('profile_stats_tile'),
                  icon: Icons.bar_chart_rounded,
                  color: palette.primary,
                  title: 'Stats & Heatmaps',
                  subtitle: '${stats.lessonsCompleted} lessons done',
                  onTap: () => context.push(AppRoutes.stats),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _ProfileActionTile(
                  key: const Key('profile_achievements_tile'),
                  icon: Icons.military_tech_rounded,
                  color: palette.warningDark,
                  title: 'Achievements',
                  subtitle: '$unlockedCount / $totalAchievements badges',
                  onTap: () => context.push(AppRoutes.achievements),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              Expanded(
                child: _ProfileActionTile(
                  key: const Key('profile_shop_tile'),
                  icon: Icons.storefront_rounded,
                  color: palette.purpleDark,
                  title: 'Gem Shop',
                  subtitle: '$gems gems • Outfits',
                  onTap: () => context.push(AppRoutes.shop),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _ProfileActionTile(
                  key: const Key('profile_words_tile'),
                  icon: Icons.menu_book_rounded,
                  color: palette.successDark,
                  title: 'Words Bank',
                  subtitle: '${stats.wordsLearned} learned',
                  onTap: () => context.push(AppRoutes.words),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ChunkyButton(
            key: const Key('profile_share_button'),
            label: 'SHARE PROGRESS CARD',
            icon: Icons.share_rounded,
            onPressed: () => context.push(AppRoutes.shareProgress),
          ),
          const SizedBox(height: AppSpacing.sm),
          ChunkyButton(
            key: const Key('profile_qr_button'),
            label: 'QR PROGRESS EXPORT / IMPORT',
            variant: ChunkyButtonVariant.secondary,
            icon: Icons.qr_code_2_rounded,
            onPressed: () => context.push(AppRoutes.qrTransfer),
          ),
          const SizedBox(height: AppSpacing.sm),
          ChunkyButton(
            key: const Key('profile_switch_cta'),
            label: 'SWITCH / ADD LEARNER PROFILE',
            variant: ChunkyButtonVariant.secondary,
            icon: Icons.people_alt_rounded,
            onPressed: () => context.push(AppRoutes.profiles),
          ),
          const SizedBox(height: AppSpacing.sm),
          ChunkyButton(
            key: const Key('profile_settings_cta'),
            label: 'SETTINGS, BACKUP & LICENSES',
            variant: ChunkyButtonVariant.ghost,
            icon: Icons.settings_outlined,
            onPressed: () => context.push(AppRoutes.settings),
          ),
        ],
      ),
    );
  }
}

class _ProfileActionTile extends StatelessWidget {
  const _ProfileActionTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      label: '$title, $subtitle',
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.lgAll,
        child: ExerciseCard(
          padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(icon, color: color, size: 26),
              const SizedBox(height: AppSpacing.xs),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelLarge?.copyWith(
                  color: palette.textStrong,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(color: palette.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
