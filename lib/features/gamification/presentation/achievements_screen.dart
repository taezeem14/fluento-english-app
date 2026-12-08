import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/gamification/domain/achievements_catalog.dart';
import 'package:fluento/features/gamification/presentation/gamification_providers.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Displays all 47 offline learner achievements with category filter chips,
/// bilingual English + Urdu labels, live progress bars, and Bolt header.
class AchievementsScreen extends ConsumerStatefulWidget {
  const AchievementsScreen({super.key});

  @override
  ConsumerState<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends ConsumerState<AchievementsScreen> {
  AchievementCategory? _selectedCategory;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final uiLang = ref.watch(effectiveUiLanguageProvider);
    final isUrduUi = uiLang == 'ur';

    final achievementsAsync = ref.watch(achievementsStateProvider);
    final outfit = ref.watch(equippedMascotOutfitProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: Text(isUrduUi ? 'کامیابیاں' : 'Achievements')),
      body: achievementsAsync.when(
        data: (snapshot) {
          final filtered = _selectedCategory == null
              ? snapshot.items
              : snapshot.items
                    .where((item) => item.def.category == _selectedCategory)
                    .toList();

          return CustomScrollView(
            slivers: <Widget>[
              SliverPadding(
                padding: const EdgeInsetsDirectional.all(AppSpacing.md),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      // Header with Bolt + Unlocked Count Badge
                      ExerciseCard(
                        backgroundColor: palette.warningTint.withValues(
                          alpha: 0.45,
                        ),
                        borderColor: palette.warningDark,
                        child: Row(
                          children: <Widget>[
                            MascotView(
                              mood: snapshot.unlockedCount > 0
                                  ? MascotMood.celebrating
                                  : MascotMood.happy,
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
                                      Expanded(
                                        child: Text(
                                          isUrduUi
                                              ? 'آپ کے تمغے'
                                              : 'Trophy Case',
                                          style: textTheme.headlineSmall,
                                        ),
                                      ),
                                      DecoratedBox(
                                        key: const Key(
                                          'achievements_count_badge',
                                        ),
                                        decoration: BoxDecoration(
                                          color: palette.warning,
                                          borderRadius: AppRadii.pillAll,
                                        ),
                                        child: Padding(
                                          padding:
                                              const EdgeInsetsDirectional.symmetric(
                                                horizontal: AppSpacing.sm,
                                                vertical: 4,
                                              ),
                                          child: Text(
                                            '${snapshot.unlockedCount} / ${snapshot.totalCount}',
                                            style: textTheme.labelLarge
                                                ?.copyWith(
                                                  color:
                                                      AppColors.textStrongLight,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  FluentoProgressBar(
                                    value: snapshot.totalCount == 0
                                        ? 0
                                        : snapshot.unlockedCount /
                                              snapshot.totalCount,
                                    height: 12,
                                    fillColor: palette.warningDark,
                                    semanticsLabel:
                                        '${snapshot.unlockedCount} of ${snapshot.totalCount} achievements unlocked',
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Category Filter Chips
                      SizedBox(
                        height: 48,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: <Widget>[
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                end: AppSpacing.xs,
                              ),
                              child: FilterChip(
                                key: const Key('achievement_filter_all'),
                                label: const Text('All'),
                                selected: _selectedCategory == null,
                                onSelected: (_) =>
                                    setState(() => _selectedCategory = null),
                              ),
                            ),
                            for (final category
                                in AchievementCategory.values) ...<Widget>[
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  end: AppSpacing.xs,
                                ),
                                child: FilterChip(
                                  key: Key(
                                    'achievement_filter_${category.name}',
                                  ),
                                  label: Text(_categoryLabel(category)),
                                  selected: _selectedCategory == category,
                                  onSelected: (_) => setState(
                                    () => _selectedCategory = category,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              SliverPadding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.xl,
                ),
                sliver: SliverList.builder(
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    return Padding(
                      padding: const EdgeInsetsDirectional.only(
                        bottom: AppSpacing.sm,
                      ),
                      child: _AchievementCard(item: item),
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
            SkeletonBox(height: 108),
            SizedBox(height: AppSpacing.md),
            SkeletonBox(height: 48),
            SizedBox(height: AppSpacing.md),
            SkeletonBox(height: 96),
            SizedBox(height: AppSpacing.sm),
            SkeletonBox(height: 96),
          ],
        ),
        error: (err, _) => EmptyStateView(
          title: 'Could not load achievements',
          subtitle: '$err',
        ),
      ),
    );
  }

  static String _categoryLabel(AchievementCategory category) {
    switch (category) {
      case AchievementCategory.streak:
        return 'Streak';
      case AchievementCategory.lessons:
        return 'Lessons';
      case AchievementCategory.vocab:
        return 'Vocab';
      case AchievementCategory.accuracy:
        return 'Accuracy';
      case AchievementCategory.speaking:
        return 'Speaking';
      case AchievementCategory.listening:
        return 'Listening';
      case AchievementCategory.league:
        return 'League';
      case AchievementCategory.xp:
        return 'XP';
      case AchievementCategory.explorer:
        return 'Explorer';
    }
  }
}

class _AchievementCard extends StatelessWidget {
  const _AchievementCard({required this.item});

  final AchievementView item;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final def = item.def;
    final unlocked = item.isUnlocked;
    final accent = _accentForCategory(def.category, palette);

    return Semantics(
      label:
          '${def.title}, ${def.description}, '
          '${unlocked ? 'unlocked' : '${item.currentProgress} of ${def.target}'}, '
          'reward ${def.gemReward} gems',
      child: ExerciseCard(
        key: Key('achievement_card_${def.id}'),
        borderColor: unlocked ? accent : palette.border,
        backgroundColor: unlocked
            ? accent.withValues(alpha: 0.08)
            : palette.surfaceElevated,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                color: unlocked
                    ? accent.withValues(alpha: 0.2)
                    : palette.surface,
                borderRadius: AppRadii.mdAll,
                border: Border.all(
                  color: unlocked ? accent : palette.border,
                  width: 1.5,
                ),
              ),
              child: SizedBox(
                width: 54,
                height: 54,
                child: Icon(
                  _iconForCategory(def.category),
                  color: unlocked ? accent : palette.muted,
                  size: 28,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          def.title,
                          style: textTheme.titleMedium?.copyWith(
                            color: unlocked ? palette.textStrong : palette.text,
                          ),
                        ),
                      ),
                      if (unlocked)
                        Icon(
                          Icons.verified_rounded,
                          color: palette.success,
                          size: 20,
                        )
                      else
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: AppRadii.pillAll,
                            border: Border.all(color: palette.border),
                          ),
                          child: Padding(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: AppSpacing.xs,
                              vertical: 2,
                            ),
                            child: Text(
                              '+${def.gemReward} 💎',
                              style: textTheme.labelSmall?.copyWith(
                                color: palette.primaryDark,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  BidiText(
                    def.titleUr,
                    languageCode: 'ur',
                    style: AppTypography.forLanguage(
                      'ur',
                      fontSize: 13,
                      color: unlocked ? accent : palette.primaryDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    def.description,
                    style: textTheme.bodySmall?.copyWith(color: palette.muted),
                  ),
                  BidiText(
                    def.descriptionUr,
                    languageCode: 'ur',
                    style: AppTypography.forLanguage(
                      'ur',
                      fontSize: 12,
                      color: palette.muted,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: FluentoProgressBar(
                          value: item.progress01,
                          height: 10,
                          fillColor: unlocked ? palette.success : accent,
                          semanticsLabel:
                              '${item.currentProgress} of ${def.target}',
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        '${item.currentProgress}/${def.target}',
                        style: textTheme.labelSmall?.copyWith(
                          color: palette.textStrong,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Color _accentForCategory(
    AchievementCategory category,
    FluentoPalette palette,
  ) {
    switch (category) {
      case AchievementCategory.streak:
        return palette.warningDark;
      case AchievementCategory.lessons:
        return palette.primary;
      case AchievementCategory.vocab:
        return palette.success;
      case AchievementCategory.accuracy:
        return palette.error;
      case AchievementCategory.speaking:
        return palette.purple;
      case AchievementCategory.listening:
        return palette.primaryDark;
      case AchievementCategory.league:
        return palette.warningDark;
      case AchievementCategory.xp:
        return palette.warning;
      case AchievementCategory.explorer:
        return palette.purpleDark;
    }
  }

  static IconData _iconForCategory(AchievementCategory category) {
    switch (category) {
      case AchievementCategory.streak:
        return Icons.local_fire_department_rounded;
      case AchievementCategory.lessons:
        return Icons.menu_book_rounded;
      case AchievementCategory.vocab:
        return Icons.style_rounded;
      case AchievementCategory.accuracy:
        return Icons.gps_fixed_rounded;
      case AchievementCategory.speaking:
        return Icons.mic_rounded;
      case AchievementCategory.listening:
        return Icons.headphones_rounded;
      case AchievementCategory.league:
        return Icons.emoji_events_rounded;
      case AchievementCategory.xp:
        return Icons.bolt_rounded;
      case AchievementCategory.explorer:
        return Icons.explore_rounded;
    }
  }
}
