import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_spacing.dart';

/// Displays remaining hearts and an optional regeneration countdown.
class HeartCounter extends StatelessWidget {
  const HeartCounter({
    required this.hearts,
    this.maxHearts = 5,
    this.isUnlimited = false,
    this.regenCountdown,
    this.onTap,
    super.key,
  });

  /// Current number of hearts.
  final int hearts;

  /// Maximum heart capacity (used for semantics).
  final int maxHearts;

  /// Whether unlimited hearts are active.
  final bool isUnlimited;

  /// Optional short countdown string (e.g. `14:32`) until the next heart.
  final String? regenCountdown;

  /// Optional tap handler (e.g. open hearts modal).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final hasHearts = isUnlimited || hearts > 0;
    final accent = hasHearts ? palette.error : palette.muted;
    final displayText = isUnlimited ? '∞' : '$hearts';
    final semanticText = isUnlimited
        ? 'Unlimited hearts'
        : regenCountdown != null
        ? '$hearts of $maxHearts hearts, next in $regenCountdown'
        : '$hearts of $maxHearts hearts';

    return _CounterContainer(
      semanticsLabel: semanticText,
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            hasHearts ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: accent,
            size: 22,
          ),
          const SizedBox(width: AppSpacing.xxs),
          Text(
            displayText,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: accent,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (!isUnlimited && regenCountdown != null) ...<Widget>[
            const SizedBox(width: AppSpacing.xxs),
            Text(
              regenCountdown!,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: palette.muted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Displays the user's daily streak flame and count.
class StreakFlame extends StatelessWidget {
  const StreakFlame({
    required this.days,
    this.isActiveToday = true,
    this.onTap,
    super.key,
  });

  /// Current streak length in days.
  final int days;

  /// Highlights the flame in warm amber when today's goal is completed.
  final bool isActiveToday;

  /// Optional tap handler.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final color = isActiveToday && days > 0
        ? palette.warningDark
        : palette.muted;
    final flameColor = isActiveToday && days > 0
        ? palette.warning
        : palette.muted;
    final semanticLabel = isActiveToday
        ? '$days day streak active today'
        : '$days day streak, complete a lesson today';

    return _CounterContainer(
      semanticsLabel: semanticLabel,
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.local_fire_department_rounded,
            color: flameColor,
            size: 23,
          ),
          const SizedBox(width: AppSpacing.xxs),
          Text(
            '$days',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Displays the user's blue Fluento gem balance.
class GemCounter extends StatelessWidget {
  const GemCounter({required this.gems, this.onTap, super.key});

  /// Current gem count.
  final int gems;

  /// Optional tap handler.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;

    return _CounterContainer(
      semanticsLabel: '$gems gems',
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.diamond_rounded, color: palette.primary, size: 22),
          const SizedBox(width: AppSpacing.xxs),
          Text(
            '$gems',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: palette.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact pill chip displaying earned or total XP with a lightning bolt.
class XpChip extends StatelessWidget {
  const XpChip({
    required this.xp,
    this.showPlus = false,
    this.onTap,
    super.key,
  });

  /// Experience point value.
  final int xp;

  /// Prefixes the label with `+` (useful for lesson rewards).
  final bool showPlus;

  /// Optional tap handler.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final label = showPlus ? '+$xp XP' : '$xp XP';

    return Semantics(
      button: onTap != null,
      label: '$xp experience points',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.pillAll,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: onTap != null ? AppSpacing.minTapTarget : 34,
            ),
            child: Center(
              widthFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.warningTint,
                  borderRadius: AppRadii.pillAll,
                  border: Border.all(
                    color: palette.warning.withValues(alpha: 0.7),
                    width: 1.5,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xxs + 1,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.bolt_rounded,
                        color: palette.warningDark,
                        size: 18,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        label,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: palette.warningDark,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CounterContainer extends StatelessWidget {
  const _CounterContainer({
    required this.semanticsLabel,
    required this.child,
    this.onTap,
  });

  final String semanticsLabel;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xxs,
      ),
      child: child,
    );

    if (onTap == null) {
      return Semantics(label: semanticsLabel, child: content);
    }

    return Semantics(
      button: true,
      label: semanticsLabel,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.mdAll,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTapTarget,
            minHeight: AppSpacing.minTapTarget,
          ),
          child: Center(widthFactor: 1, child: content),
        ),
      ),
    );
  }
}
