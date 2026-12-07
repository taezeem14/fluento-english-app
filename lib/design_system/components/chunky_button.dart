import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_spacing.dart';

/// Visual style variants for [ChunkyButton].
enum ChunkyButtonVariant { primary, success, danger, warning, secondary, ghost }

/// Tactile 3D button with a 4px bottom lip and press-down feedback.
class ChunkyButton extends StatefulWidget {
  const ChunkyButton({
    required this.label,
    required this.onPressed,
    this.variant = ChunkyButtonVariant.primary,
    this.icon,
    this.isLoading = false,
    this.isFullWidth = true,
    this.enableHaptics = true,
    this.minHeight = 50,
    this.padding = const EdgeInsetsDirectional.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.sm,
    ),
    this.semanticsLabel,
    super.key,
  });

  /// Text label displayed inside the button.
  final String label;

  /// Callback invoked when pressed. When null, the button is disabled.
  final VoidCallback? onPressed;

  /// Color & border variant.
  final ChunkyButtonVariant variant;

  /// Optional leading icon displayed before [label].
  final IconData? icon;

  /// Displays a loading indicator and prevents taps while true.
  final bool isLoading;

  /// Whether the button expands to fill available horizontal width.
  final bool isFullWidth;

  /// Whether to trigger light haptic feedback on tap.
  final bool enableHaptics;

  /// Minimum height of the button (defaults to 50dp, >= 48dp accessibility floor).
  final double minHeight;

  /// Internal directional padding for button contents.
  final EdgeInsetsGeometry padding;

  /// Optional accessibility label override.
  final String? semanticsLabel;

  @override
  State<ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<ChunkyButton> {
  static const double _lipDepth = 4;
  bool _isPressed = false;
  bool _isFocused = false;

  bool get _isEnabled => widget.onPressed != null && !widget.isLoading;

  void _setPressed(bool value) {
    if (_isPressed == value) {
      return;
    }
    setState(() => _isPressed = value);
  }

  void _handleActivate() {
    if (!_isEnabled) {
      return;
    }
    if (widget.enableHaptics) {
      unawaited(HapticFeedback.lightImpact());
    }
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final colors = _resolveColors(palette, widget.variant, _isEnabled);
    final hasLip = widget.variant != ChunkyButtonVariant.ghost && _isEnabled;
    final lipHeight = hasLip ? _lipDepth : 0.0;
    final pressOffset = (_isPressed && _isEnabled) ? lipHeight : 0.0;
    final duration = AppMotion.duration(
      context,
      const Duration(milliseconds: 70),
    );
    final effectiveMinHeight = widget.minHeight < AppSpacing.minTapTarget
        ? AppSpacing.minTapTarget
        : widget.minHeight;

    final labelStyle = Theme.of(context).textTheme.labelLarge?.copyWith(
      color: colors.foreground,
      fontWeight: FontWeight.w800,
    );

    final content = Row(
      mainAxisSize: widget.isFullWidth ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (widget.isLoading)
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              valueColor: AlwaysStoppedAnimation<Color>(colors.foreground),
            ),
          )
        else ...<Widget>[
          if (widget.icon != null) ...<Widget>[
            Icon(widget.icon, size: 20, color: colors.foreground),
            const SizedBox(width: AppSpacing.xs),
          ],
          Flexible(
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: labelStyle,
            ),
          ),
        ],
      ],
    );

    return Semantics(
      button: true,
      enabled: _isEnabled,
      label: widget.semanticsLabel ?? widget.label,
      child: FocusableActionDetector(
        enabled: _isEnabled,
        onShowFocusHighlight: (focused) {
          if (_isFocused != focused) {
            setState(() => _isFocused = focused);
          }
        },
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _handleActivate();
              return null;
            },
          ),
        },
        child: MouseRegion(
          cursor: _isEnabled
              ? SystemMouseCursors.click
              : SystemMouseCursors.forbidden,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: _isEnabled ? (_) => _setPressed(true) : null,
            onTapUp: _isEnabled
                ? (_) {
                    _setPressed(false);
                    _handleActivate();
                  }
                : null,
            onTapCancel: _isEnabled ? () => _setPressed(false) : null,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: effectiveMinHeight,
                minWidth: widget.isFullWidth
                    ? double.infinity
                    : AppSpacing.minTapTarget,
              ),
              child: AnimatedContainer(
                duration: duration,
                curve: Curves.easeOut,
                margin: EdgeInsetsDirectional.only(
                  top: pressOffset,
                  bottom: lipHeight - pressOffset,
                ),
                decoration: BoxDecoration(
                  color: colors.background,
                  borderRadius: AppRadii.mdAll,
                  border: Border.all(
                    color: _isFocused ? palette.primaryLight : colors.border,
                    width: _isFocused ? 2.5 : colors.borderWidth,
                  ),
                  boxShadow: hasLip && pressOffset < lipHeight
                      ? <BoxShadow>[
                          BoxShadow(
                            color: colors.lip,
                            offset: Offset(0, lipHeight - pressOffset),
                          ),
                        ]
                      : null,
                ),
                padding: widget.padding,
                alignment: Alignment.center,
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }

  _ButtonColors _resolveColors(
    FluentoPalette palette,
    ChunkyButtonVariant variant,
    bool enabled,
  ) {
    if (!enabled) {
      if (variant == ChunkyButtonVariant.ghost) {
        return _ButtonColors(
          background: Colors.transparent,
          lip: Colors.transparent,
          foreground: palette.muted,
          border: Colors.transparent,
          borderWidth: 0,
        );
      }
      return _ButtonColors(
        background: palette.border,
        lip: palette.border,
        foreground: palette.muted,
        border: palette.border,
        borderWidth: 1.5,
      );
    }

    switch (variant) {
      case ChunkyButtonVariant.primary:
        return _ButtonColors(
          background: palette.primary,
          lip: palette.primaryDark,
          foreground: palette.onAccent,
          border: palette.primaryDark,
          borderWidth: 1,
        );
      case ChunkyButtonVariant.success:
        return _ButtonColors(
          background: palette.success,
          lip: palette.successDark,
          foreground: palette.onAccent,
          border: palette.successDark,
          borderWidth: 1,
        );
      case ChunkyButtonVariant.danger:
        return _ButtonColors(
          background: palette.error,
          lip: palette.errorDark,
          foreground: palette.onAccent,
          border: palette.errorDark,
          borderWidth: 1,
        );
      case ChunkyButtonVariant.warning:
        return _ButtonColors(
          background: palette.warning,
          lip: palette.warningDark,
          foreground: AppColors.textStrongLight,
          border: palette.warningDark,
          borderWidth: 1,
        );
      case ChunkyButtonVariant.secondary:
        return _ButtonColors(
          background: palette.surfaceElevated,
          lip: palette.border,
          foreground: palette.primary,
          border: palette.border,
          borderWidth: 2,
        );
      case ChunkyButtonVariant.ghost:
        return _ButtonColors(
          background: Colors.transparent,
          lip: Colors.transparent,
          foreground: palette.primary,
          border: Colors.transparent,
          borderWidth: 0,
        );
    }
  }
}

class _ButtonColors {
  const _ButtonColors({
    required this.background,
    required this.lip,
    required this.foreground,
    required this.border,
    required this.borderWidth,
  });

  final Color background;
  final Color lip;
  final Color foreground;
  final Color border;
  final double borderWidth;
}
