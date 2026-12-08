import 'dart:async';

import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/gamification/presentation/achievements_screen.dart';
import 'package:fluento/features/gamification/presentation/gamification_providers.dart';
import 'package:fluento/features/gamification/presentation/shop_screen.dart';
import 'package:fluento/features/gamification/presentation/streak_hearts_hub_screen.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Daily Quests & Monthly Challenge screen with Gem reward claims, confetti
/// celebration, and quick navigation to Shop, Achievements, and Streak Hub.
class QuestsScreen extends ConsumerStatefulWidget {
  const QuestsScreen({super.key});

  @override
  ConsumerState<QuestsScreen> createState() => _QuestsScreenState();
}

class _QuestsScreenState extends ConsumerState<QuestsScreen> {
  bool _showConfetti = false;
  String? _claimingQuestId;

  static const List<String> _monthNames = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  Future<void> _claimQuest(DailyQuestView quest) async {
    if (_claimingQuestId != null || !quest.canClaim) {
      return;
    }
    setState(() => _claimingQuestId = quest.id);
    try {
      final reward = await ref
          .read(gamificationActionsProvider)
          .claimQuestReward(quest.id);
      if (!mounted) {
        return;
      }
      if (reward > 0) {
        unawaited(ref.read(sfxServiceProvider).play(SfxType.celebrate));
        setState(() => _showConfetti = true);
        FluentoToast.show(context, message: '+$reward gems claimed!');
      }
    } finally {
      if (mounted) {
        setState(() => _claimingQuestId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final uiLang = ref.watch(effectiveUiLanguageProvider);
    final isUrduUi = uiLang == 'ur';

    final questsAsync = ref.watch(dailyQuestsProvider);
    final monthlyAsync = ref.watch(monthlyChallengeProvider);
    final wallet = ref.watch(gemsWalletProvider).valueOrNull;
    final outfit = ref.watch(equippedMascotOutfitProvider);
    final gems = wallet?.balance ?? 0;

    return Stack(
      children: <Widget>[
        Scaffold(
          backgroundColor: palette.background,
          appBar: AppBar(
            title: Text(isUrduUi ? 'روزانہ اہداف' : 'Daily Quests'),
            actions: <Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
                child: Center(
                  child: GemCounter(
                    gems: gems,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ShopScreen(),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsetsDirectional.all(AppSpacing.md),
            children: <Widget>[
              // Quick Links Strip to Achievements, Shop, Streak & Hearts Hub
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  _QuickNavChip(
                    key: const Key('quests_open_shop_button'),
                    icon: Icons.storefront_rounded,
                    label: isUrduUi ? 'دکان' : 'Gem Shop',
                    color: palette.primary,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ShopScreen(),
                      ),
                    ),
                  ),
                  _QuickNavChip(
                    key: const Key('quests_open_achievements_button'),
                    icon: Icons.military_tech_rounded,
                    label: isUrduUi ? 'کامیابیاں' : 'Achievements',
                    color: palette.warningDark,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AchievementsScreen(),
                      ),
                    ),
                  ),
                  _QuickNavChip(
                    key: const Key('quests_open_streak_hub_button'),
                    icon: Icons.local_fire_department_rounded,
                    label: isUrduUi ? 'تسلسل اور دل' : 'Streak & Hearts',
                    color: palette.error,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const StreakHeartsHubScreen(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Monthly Challenge Badge Card
              monthlyAsync.when(
                data: (monthly) {
                  final monthLabel =
                      _monthNames[(monthly.month - 1).clamp(0, 11)];
                  return ExerciseCard(
                    key: const Key('monthly_challenge_card'),
                    backgroundColor: palette.purple.withValues(alpha: 0.1),
                    borderColor: palette.purple,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            MascotView(
                              mood: monthly.isCompleted
                                  ? MascotMood.celebrating
                                  : MascotMood.happy,
                              outfit: outfit,
                              size: 64,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '$monthLabel Challenge',
                                    style: textTheme.titleLarge?.copyWith(
                                      color: palette.textStrong,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  BidiText(
                                    'ماہانہ بیج حاصل کرنے کے لیے اہداف مکمل کریں',
                                    languageCode: 'ur',
                                    style: AppTypography.forLanguage(
                                      'ur',
                                      fontSize: 13,
                                      color: palette.purpleDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: palette.purple,
                                borderRadius: AppRadii.pillAll,
                              ),
                              child: Padding(
                                padding: const EdgeInsetsDirectional.symmetric(
                                  horizontal: AppSpacing.sm,
                                  vertical: AppSpacing.xxs,
                                ),
                                child: Text(
                                  '${monthly.completedCount} / ${monthly.targetCount}',
                                  style: textTheme.labelMedium?.copyWith(
                                    color: palette.onAccent,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        FluentoProgressBar(
                          value: monthly.progress01,
                          height: 14,
                          fillColor: palette.purple,
                          semanticsLabel:
                              'Monthly challenge ${monthly.completedCount} of ${monthly.targetCount} quests',
                        ),
                      ],
                    ),
                  );
                },
                loading: () => const SkeletonBox(height: 120),
                error: (_, _) => const SizedBox.shrink(),
              ),

              const SizedBox(height: AppSpacing.lg),
              Text(
                isUrduUi ? 'آج کے 3 اہداف' : "Today's 3 Quests",
                style: textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.sm),

              questsAsync.when(
                data: (quests) {
                  if (quests.isEmpty) {
                    return const EmptyStateView(
                      title: 'No quests generated yet',
                      subtitle: 'Complete a lesson to start today’s quests.',
                    );
                  }
                  return Column(
                    children: <Widget>[
                      for (final quest in quests) ...<Widget>[
                        _DailyQuestCard(
                          quest: quest,
                          isClaiming: _claimingQuestId == quest.id,
                          onClaim: () => _claimQuest(quest),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                    ],
                  );
                },
                loading: () => const Column(
                  children: <Widget>[
                    SkeletonBox(height: 112),
                    SizedBox(height: AppSpacing.sm),
                    SkeletonBox(height: 112),
                    SizedBox(height: AppSpacing.sm),
                    SkeletonBox(height: 112),
                  ],
                ),
                error: (err, _) => EmptyStateView(
                  title: 'Could not load quests',
                  subtitle: '$err',
                ),
              ),
            ],
          ),
        ),
        Positioned.fill(
          child: FluentoConfetti(
            isPlaying: _showConfetti,
            onComplete: () {
              if (mounted) {
                setState(() => _showConfetti = false);
              }
            },
          ),
        ),
      ],
    );
  }
}

class _DailyQuestCard extends StatelessWidget {
  const _DailyQuestCard({
    required this.quest,
    required this.isClaiming,
    required this.onClaim,
  });

  final DailyQuestView quest;
  final bool isClaiming;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      label:
          '${quest.titleEn}, progress ${quest.progress} of ${quest.target}, '
          'reward ${quest.gemReward} gems',
      child: ExerciseCard(
        key: Key('quest_card_${quest.id}'),
        borderColor: quest.claimed
            ? palette.success.withValues(alpha: 0.5)
            : quest.canClaim
            ? palette.warningDark
            : palette.border,
        backgroundColor: quest.canClaim
            ? palette.warningTint.withValues(alpha: 0.4)
            : palette.surfaceElevated,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: quest.isCompleted
                        ? palette.successTint
                        : palette.primary.withValues(alpha: 0.12),
                    borderRadius: AppRadii.mdAll,
                  ),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Icon(
                      _iconForQuestType(quest.type),
                      color: quest.isCompleted
                          ? palette.successDark
                          : palette.primary,
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(quest.titleEn, style: textTheme.titleMedium),
                      if (quest.titleUr.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 2),
                        BidiText(
                          quest.titleUr,
                          languageCode: 'ur',
                          style: AppTypography.forLanguage(
                            'ur',
                            fontSize: 13,
                            color: palette.muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                GemCounter(gems: quest.gemReward),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <Widget>[
                Expanded(
                  child: FluentoProgressBar(
                    value: quest.progress01,
                    height: 14,
                    fillColor: quest.isCompleted
                        ? palette.success
                        : palette.primary,
                    semanticsLabel: '${quest.progress} of ${quest.target}',
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '${quest.progress}/${quest.target}',
                  style: textTheme.labelMedium?.copyWith(
                    color: palette.textStrong,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: ChunkyButton(
                key: Key('quest_claim_${quest.id}'),
                isFullWidth: false,
                minHeight: 48,
                isLoading: isClaiming,
                variant: quest.claimed
                    ? ChunkyButtonVariant.secondary
                    : quest.canClaim
                    ? ChunkyButtonVariant.success
                    : ChunkyButtonVariant.secondary,
                icon: quest.claimed
                    ? Icons.check_circle_rounded
                    : Icons.card_giftcard_rounded,
                label: quest.claimed
                    ? 'CLAIMED'
                    : quest.canClaim
                    ? 'CLAIM +${quest.gemReward} 💎'
                    : 'IN PROGRESS',
                onPressed: quest.canClaim ? onClaim : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static IconData _iconForQuestType(String type) {
    switch (type) {
      case 'earnXp':
        return Icons.bolt_rounded;
      case 'completeLessons':
        return Icons.menu_book_rounded;
      case 'perfectAnswers':
        return Icons.verified_rounded;
      case 'practiceSpeaking':
        return Icons.mic_rounded;
      case 'reviewFlashcards':
        return Icons.style_rounded;
      case 'listeningDrills':
        return Icons.headphones_rounded;
      case 'maintainCombo':
        return Icons.local_fire_department_rounded;
      default:
        return Icons.emoji_events_rounded;
    }
  }
}

class _QuickNavChip extends StatelessWidget {
  const _QuickNavChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: palette.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.pillAll,
          side: BorderSide(color: palette.border, width: 1.5),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.pillAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTapTarget,
              minWidth: AppSpacing.minTapTarget,
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(icon, color: color, size: 20),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    label,
                    style: Theme.of(
                      context,
                    ).textTheme.labelLarge?.copyWith(color: palette.textStrong),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
