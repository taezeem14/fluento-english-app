import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_spacing.dart';

/// Animated pill progress bar with a glossy top highlight streak.
///
/// Uses [AlignmentDirectional.centerStart] so progress grows from right-to-left
/// automatically in RTL locales.
class FluentoProgressBar extends StatelessWidget {
  const FluentoProgressBar({
    required this.value,
    this.height = 16,
    this.fillColor,
    this.trackColor,
    this.semanticsLabel = 'Progress',
    super.key,
  });

  /// Normalized progress between `0.0` and `1.0`.
  final double value;

  /// Bar height in logical pixels.
  final double height;

  /// Fill color; defaults to [FluentoPalette.primary].
  final Color? fillColor;

  /// Track background color; defaults to [FluentoPalette.border].
  final Color? trackColor;

  /// Accessibility label announced with the current percentage.
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final clamped = value.clamp(0.0, 1.0);
    final percent = (clamped * 100).round();
    final activeColor = fillColor ?? palette.primary;
    final background = trackColor ?? palette.border;
    final duration = AppMotion.duration(context, AppMotion.normal);

    return Semantics(
      label: semanticsLabel,
      value: '$percent%',
      child: ClipRRect(
        borderRadius: AppRadii.pillAll,
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: ColoredBox(
            color: background,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: clamped),
              duration: duration,
              curve: AppMotion.smooth,
              builder: (context, animatedValue, _) {
                if (animatedValue <= 0) {
                  return const SizedBox.shrink();
                }
                return FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: animatedValue,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: activeColor,
                      borderRadius: AppRadii.pillAll,
                    ),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: EdgeInsetsDirectional.fromSTEB(
                          height * 0.4,
                          height * 0.18,
                          height * 0.4,
                          0,
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.32),
                            borderRadius: AppRadii.pillAll,
                          ),
                          child: SizedBox(
                            height: height * 0.24,
                            width: double.infinity,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
