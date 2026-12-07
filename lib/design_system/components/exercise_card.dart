import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_typography.dart';

/// Crisp bordered container used to frame exercise prompts and content.
class ExerciseCard extends StatelessWidget {
  const ExerciseCard({
    required this.child,
    this.padding = const EdgeInsetsDirectional.all(AppSpacing.md),
    this.borderColor,
    this.backgroundColor,
    super.key,
  });

  /// Content displayed inside the card.
  final Widget child;

  /// Internal directional padding.
  final EdgeInsetsGeometry padding;

  /// Optional custom border color.
  final Color? borderColor;

  /// Optional custom background fill color.
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor ?? palette.surfaceElevated,
        borderRadius: AppRadii.lgAll,
        border: Border.all(color: borderColor ?? palette.border, width: 2),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Visual state for a [WordTile] in a word-bank sentence builder.
enum WordTileState { normal, selected, placeholder }

/// Tactile 3D word-bank chip with `>= 48dp` tap height and RTL/Urdu support.
class WordTile extends StatefulWidget {
  const WordTile({
    required this.word,
    required this.onTap,
    this.state = WordTileState.normal,
    this.languageCode = 'en',
    this.semanticsLabel,
    super.key,
  });

  /// Word text rendered on the tile.
  final String word;

  /// Callback when tapped. Ignored in [WordTileState.placeholder] state.
  final VoidCallback? onTap;

  /// Visual state of the tile.
  final WordTileState state;

  /// Language code for script-aware typography (e.g. `en`, `ur`).
  final String languageCode;

  /// Optional accessibility label override.
  final String? semanticsLabel;

  @override
  State<WordTile> createState() => _WordTileState();
}

class _WordTileState extends State<WordTile> {
  static const double _lipDepth = 3;
  bool _isPressed = false;

  bool get _isInteractive =>
      widget.state != WordTileState.placeholder && widget.onTap != null;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final isPlaceholder = widget.state == WordTileState.placeholder;
    final isSelected = widget.state == WordTileState.selected;
    final pressOffset = _isPressed && _isInteractive ? _lipDepth : 0.0;

    final background = isPlaceholder
        ? palette.surface
        : isSelected
        ? palette.primary.withValues(alpha: 0.14)
        : palette.surfaceElevated;
    final borderColor = isPlaceholder
        ? palette.border
        : isSelected
        ? palette.primary
        : palette.border;
    final lipColor = isSelected ? palette.primaryDark : palette.border;
    final textColor = isPlaceholder
        ? Colors.transparent
        : isSelected
        ? palette.primaryDark
        : palette.textStrong;

    final style = AppTypography.forLanguage(
      widget.languageCode,
      fontWeight: FontWeight.w700,
      color: textColor,
    );

    return Semantics(
      button: _isInteractive,
      enabled: _isInteractive,
      selected: isSelected,
      label:
          widget.semanticsLabel ??
          (isPlaceholder ? '${widget.word}, placed' : widget.word),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _isInteractive
            ? (_) => setState(() => _isPressed = true)
            : null,
        onTapUp: _isInteractive
            ? (_) {
                setState(() => _isPressed = false);
                unawaited(HapticFeedback.selectionClick());
                widget.onTap?.call();
              }
            : null,
        onTapCancel: _isInteractive
            ? () => setState(() => _isPressed = false)
            : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTapTarget,
            minWidth: AppSpacing.minTapTarget,
          ),
          child: AnimatedContainer(
            duration: AppMotion.duration(
              context,
              const Duration(milliseconds: 70),
            ),
            margin: EdgeInsetsDirectional.only(
              top: isPlaceholder ? _lipDepth : pressOffset,
              bottom: isPlaceholder ? 0 : _lipDepth - pressOffset,
            ),
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: background,
              borderRadius: AppRadii.mdAll,
              border: Border.all(color: borderColor, width: 2),
              boxShadow: !isPlaceholder && pressOffset < _lipDepth
                  ? <BoxShadow>[
                      BoxShadow(
                        color: lipColor,
                        offset: Offset(0, _lipDepth - pressOffset),
                      ),
                    ]
                  : null,
            ),
            child: Directionality(
              textDirection: AppTypography.textDirectionFor(
                widget.languageCode,
              ),
              child: Center(
                widthFactor: 1,
                child: Text(widget.word, style: style),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Visual evaluation state of an [AnswerOption].
enum AnswerOptionState { idle, selected, correct, incorrect }

/// Selectable multiple-choice answer card with optional numeric shortcut badge
/// (`1`..`4`), primary text, optional subtitle, and feedback states.
class AnswerOption extends StatefulWidget {
  const AnswerOption({
    required this.text,
    required this.onTap,
    this.subtitle,
    this.keyBadge,
    this.state = AnswerOptionState.idle,
    this.languageCode = 'en',
    this.subtitleLanguageCode = 'ur',
    this.enabled = true,
    this.semanticsLabel,
    super.key,
  });

  /// Main answer label.
  final String text;

  /// Callback when selected.
  final VoidCallback? onTap;

  /// Optional secondary translation or phonetic hint.
  final String? subtitle;

  /// Optional shortcut key badge (e.g. `1`, `2`, `3`, `4`).
  final String? keyBadge;

  /// Visual selection / grading state.
  final AnswerOptionState state;

  /// Language code for [text].
  final String languageCode;

  /// Language code for [subtitle].
  final String subtitleLanguageCode;

  /// Whether taps are accepted.
  final bool enabled;

  /// Optional accessibility label override.
  final String? semanticsLabel;

  @override
  State<AnswerOption> createState() => _AnswerOptionState();
}

class _AnswerOptionState extends State<AnswerOption> {
  static const double _lipDepth = 3;
  bool _isPressed = false;

  bool get _isInteractive => widget.enabled && widget.onTap != null;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final colors = _resolveColors(palette);
    final pressOffset = _isPressed && _isInteractive ? _lipDepth : 0.0;

    final resolvedSemantics =
        widget.semanticsLabel ??
        '${widget.keyBadge != null ? 'Option ${widget.keyBadge}: ' : ''}'
            '${widget.text}'
            '${widget.subtitle != null ? ', ${widget.subtitle}' : ''}, '
            '${widget.state.name}';

    return Semantics(
      button: true,
      enabled: _isInteractive,
      selected: widget.state == AnswerOptionState.selected,
      label: resolvedSemantics,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _isInteractive
            ? (_) => setState(() => _isPressed = true)
            : null,
        onTapUp: _isInteractive
            ? (_) {
                setState(() => _isPressed = false);
                unawaited(HapticFeedback.selectionClick());
                widget.onTap?.call();
              }
            : null,
        onTapCancel: _isInteractive
            ? () => setState(() => _isPressed = false)
            : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: 56,
            minWidth: double.infinity,
          ),
          child: AnimatedContainer(
            duration: AppMotion.duration(
              context,
              const Duration(milliseconds: 90),
            ),
            margin: EdgeInsetsDirectional.only(
              top: pressOffset,
              bottom: _lipDepth - pressOffset,
            ),
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: colors.background,
              borderRadius: AppRadii.mdAll,
              border: Border.all(color: colors.border, width: 2),
              boxShadow: pressOffset < _lipDepth
                  ? <BoxShadow>[
                      BoxShadow(
                        color: colors.lip,
                        offset: Offset(0, _lipDepth - pressOffset),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              children: <Widget>[
                if (widget.keyBadge != null) ...<Widget>[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.badgeBg,
                      borderRadius: AppRadii.smAll,
                      border: Border.all(color: colors.badgeBorder, width: 1.5),
                    ),
                    child: SizedBox(
                      width: 30,
                      height: 30,
                      child: Center(
                        child: Text(
                          widget.keyBadge!,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: colors.badgeText,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Directionality(
                        textDirection: AppTypography.textDirectionFor(
                          widget.languageCode,
                        ),
                        child: Text(
                          widget.text,
                          style: AppTypography.forLanguage(
                            widget.languageCode,
                            fontWeight: FontWeight.w700,
                            color: colors.text,
                          ),
                        ),
                      ),
                      if (widget.subtitle != null) ...<Widget>[
                        const SizedBox(height: 2),
                        Directionality(
                          textDirection: AppTypography.textDirectionFor(
                            widget.subtitleLanguageCode,
                          ),
                          child: Text(
                            widget.subtitle!,
                            style: AppTypography.forLanguage(
                              widget.subtitleLanguageCode,
                              fontSize: 13,
                              color: palette.muted,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (colors.trailingIcon != null) ...<Widget>[
                  const SizedBox(width: AppSpacing.xs),
                  Icon(colors.trailingIcon, color: colors.border, size: 24),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  _OptionColors _resolveColors(FluentoPalette palette) {
    switch (widget.state) {
      case AnswerOptionState.idle:
        return _OptionColors(
          background: palette.surfaceElevated,
          border: palette.border,
          lip: palette.border,
          text: palette.textStrong,
          badgeBg: palette.surface,
          badgeBorder: palette.border,
          badgeText: palette.muted,
        );
      case AnswerOptionState.selected:
        return _OptionColors(
          background: palette.primary.withValues(alpha: 0.12),
          border: palette.primary,
          lip: palette.primaryDark,
          text: palette.primaryDark,
          badgeBg: palette.primary,
          badgeBorder: palette.primary,
          badgeText: palette.onAccent,
        );
      case AnswerOptionState.correct:
        return _OptionColors(
          background: palette.successTint,
          border: palette.success,
          lip: palette.successDark,
          text: palette.successDark,
          badgeBg: palette.success,
          badgeBorder: palette.success,
          badgeText: palette.onAccent,
          trailingIcon: Icons.check_circle_rounded,
        );
      case AnswerOptionState.incorrect:
        return _OptionColors(
          background: palette.errorTint,
          border: palette.error,
          lip: palette.errorDark,
          text: palette.errorDark,
          badgeBg: palette.error,
          badgeBorder: palette.error,
          badgeText: palette.onAccent,
          trailingIcon: Icons.cancel_rounded,
        );
    }
  }
}

class _OptionColors {
  const _OptionColors({
    required this.background,
    required this.border,
    required this.lip,
    required this.text,
    required this.badgeBg,
    required this.badgeBorder,
    required this.badgeText,
    this.trailingIcon,
  });

  final Color background;
  final Color border;
  final Color lip;
  final Color text;
  final Color badgeBg;
  final Color badgeBorder;
  final Color badgeText;
  final IconData? trailingIcon;
}
