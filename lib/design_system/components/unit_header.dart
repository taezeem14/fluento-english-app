import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_spacing.dart';

/// Full-width rounded BLUE/accent banner introducing a course unit with a
/// chunky Guidebook action button.
class UnitHeader extends StatelessWidget {
  const UnitHeader({
    required this.unitBadge,
    required this.title,
    required this.subtitle,
    this.onGuidebookTap,
    this.guidebookLabel = 'Guidebook',
    this.accentColor,
    this.accentDarkColor,
    super.key,
  });

  /// Short unit badge text (e.g. `UNIT 1` or localized equivalent).
  final String unitBadge;

  /// Primary unit title.
  final String title;

  /// Secondary description of what the unit teaches.
  final String subtitle;

  /// Callback when the Guidebook button is pressed.
  final VoidCallback? onGuidebookTap;

  /// Semantics & tooltip label for the Guidebook button.
  final String guidebookLabel;

  /// Optional custom banner fill color (defaults to [FluentoPalette.primary]).
  final Color? accentColor;

  /// Optional custom 3D bottom lip color (defaults to [FluentoPalette.primaryDark]).
  final Color? accentDarkColor;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final fill = accentColor ?? palette.primary;
    final lip = accentDarkColor ?? palette.primaryDark;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      header: true,
      label: '$unitBadge: $title. $subtitle',
      child: Padding(
        padding: const EdgeInsetsDirectional.only(bottom: 4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: AppRadii.lgAll,
            boxShadow: <BoxShadow>[
              BoxShadow(color: lip, offset: const Offset(0, 4)),
            ],
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.all(AppSpacing.md),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: AppRadii.smAll,
                        ),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: 2,
                          ),
                          child: Text(
                            unitBadge,
                            style: textTheme.labelSmall?.copyWith(
                              color: palette.onAccent,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        title,
                        style: textTheme.headlineSmall?.copyWith(
                          color: palette.onAccent,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: textTheme.bodyMedium?.copyWith(
                          color: palette.onAccent.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                ),
                if (onGuidebookTap != null) ...<Widget>[
                  const SizedBox(width: AppSpacing.sm),
                  _GuidebookButton(
                    label: guidebookLabel,
                    fill: fill,
                    lip: lip,
                    onTap: onGuidebookTap!,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GuidebookButton extends StatefulWidget {
  const _GuidebookButton({
    required this.label,
    required this.fill,
    required this.lip,
    required this.onTap,
  });

  final String label;
  final Color fill;
  final Color lip;
  final VoidCallback onTap;

  @override
  State<_GuidebookButton> createState() => _GuidebookButtonState();
}

class _GuidebookButtonState extends State<_GuidebookButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final pressOffset = _isPressed ? 3.0 : 0.0;

    return Semantics(
      button: true,
      label: widget.label,
      child: Tooltip(
        message: widget.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _isPressed = true),
          onTapUp: (_) {
            setState(() => _isPressed = false);
            unawaited(HapticFeedback.lightImpact());
            widget.onTap();
          },
          onTapCancel: () => setState(() => _isPressed = false),
          child: AnimatedContainer(
            duration: AppMotion.duration(
              context,
              const Duration(milliseconds: 70),
            ),
            margin: EdgeInsetsDirectional.only(
              top: pressOffset,
              bottom: 3 - pressOffset,
            ),
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTapTarget,
              minHeight: AppSpacing.minTapTarget,
            ),
            decoration: BoxDecoration(
              color: widget.fill,
              borderRadius: AppRadii.mdAll,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.45),
                width: 2,
              ),
              boxShadow: pressOffset < 3
                  ? <BoxShadow>[
                      BoxShadow(
                        color: widget.lip,
                        offset: Offset(0, 3 - pressOffset),
                      ),
                    ]
                  : null,
            ),
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            child: const Icon(
              Icons.menu_book_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
      ),
    );
  }
}
