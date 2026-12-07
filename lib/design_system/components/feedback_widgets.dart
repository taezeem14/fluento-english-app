import 'dart:async';

import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_typography.dart';
import 'chunky_button.dart';
import 'mascot_view.dart';

/// Renders mixed English + Urdu/Arabic/Pashto text safely with explicit
/// directionality and generous Nastaliq line height when RTL script is present.
class BidiText extends StatelessWidget {
  const BidiText(
    this.text, {
    this.languageCode,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    super.key,
  });

  /// Text that may contain Latin, Urdu, Arabic, or Pashto characters.
  final String text;

  /// Optional explicit language code (`en`, `ur`, `ar`, `ps`, `hi`, `bn`).
  /// When omitted, direction and script height are inferred from [text].
  final String? languageCode;

  /// Optional base style merged with script-safe font/height overrides.
  final TextStyle? style;

  /// Optional text alignment.
  final TextAlign? textAlign;

  /// Maximum lines before truncation.
  final int? maxLines;

  /// Overflow handling when [maxLines] is exceeded.
  final TextOverflow? overflow;

  static final RegExp _rtlScriptPattern = RegExp(
    r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]',
  );

  bool get _containsRtl => _rtlScriptPattern.hasMatch(text);

  @override
  Widget build(BuildContext context) {
    final inferredLang = languageCode ?? (_containsRtl ? 'ur' : 'en');
    final direction = languageCode != null
        ? AppTypography.textDirectionFor(languageCode!)
        : (_containsRtl ? TextDirection.rtl : TextDirection.ltr);

    final baseStyle = style ?? Theme.of(context).textTheme.bodyLarge;
    final scriptStyle = AppTypography.forLanguage(
      inferredLang,
      fontSize: baseStyle?.fontSize ?? 16,
      fontWeight: baseStyle?.fontWeight ?? FontWeight.w600,
      color: baseStyle?.color,
    );

    final resolvedStyle = baseStyle != null
        ? baseStyle.copyWith(
            fontFamily: scriptStyle.fontFamily,
            fontFamilyFallback: scriptStyle.fontFamilyFallback,
            height: _containsRtl || AppTypography.isRtlLanguage(inferredLang)
                ? AppTypography.lineHeightFor(inferredLang)
                : baseStyle.height ?? scriptStyle.height,
          )
        : scriptStyle;

    return Directionality(
      textDirection: direction,
      child: Text(
        text,
        style: resolvedStyle,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
      ),
    );
  }
}

/// Smooth shimmering placeholder box for loading states.
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    this.width = double.infinity,
    this.height = 16,
    this.borderRadius = AppRadii.mdAll,
    this.animate = true,
    super.key,
  });

  /// Placeholder width.
  final double width;

  /// Placeholder height.
  final double height;

  /// Corner radius for the skeleton box.
  final BorderRadius borderRadius;

  /// Enables shimmer sweep when reduce-motion is off.
  final bool animate;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant SkeletonBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final shouldRun = widget.animate && !AppMotion.reduceMotion(context);
    if (shouldRun) {
      if (!_controller.isAnimating) {
        unawaited(_controller.repeat());
      }
    } else {
      _controller.stop();
      _controller.value = 0.5;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final baseColor = palette.border;
    final highlightColor = palette.surfaceElevated;

    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final slide = _controller.value * 2 - 1;
          return ClipRRect(
            borderRadius: widget.borderRadius,
            child: SizedBox(
              width: widget.width,
              height: widget.height,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment(-1 + slide, 0),
                    end: Alignment(1 + slide, 0),
                    colors: <Color>[baseColor, highlightColor, baseColor],
                    stops: const <double>[0.1, 0.5, 0.9],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Friendly empty-state view featuring **Bolt**, a title, subtitle, and
/// optional chunky CTA button.
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    required this.title,
    required this.subtitle,
    this.mood = MascotMood.thinking,
    this.outfit = MascotOutfit.classic,
    this.actionLabel,
    this.onAction,
    this.animateMascot = true,
    super.key,
  });

  /// Primary heading explaining the empty state.
  final String title;

  /// Supporting explanation or next-step hint.
  final String subtitle;

  /// Mascot expression shown above the text.
  final MascotMood mood;

  /// Mascot outfit shown above the text.
  final MascotOutfit outfit;

  /// Optional CTA button label.
  final String? actionLabel;

  /// Optional CTA callback.
  final VoidCallback? onAction;

  /// Controls whether Bolt animates (disable in golden tests).
  final bool animateMascot;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              MascotView(
                mood: mood,
                outfit: outfit,
                size: 132,
                animate: animateMascot,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                title,
                textAlign: TextAlign.center,
                style: textTheme.headlineSmall?.copyWith(
                  color: palette.textStrong,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(color: palette.muted),
              ),
              if (actionLabel != null && onAction != null) ...<Widget>[
                const SizedBox(height: AppSpacing.lg),
                ChunkyButton(
                  label: actionLabel!,
                  onPressed: onAction,
                  isFullWidth: false,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Lightweight floating toast helper built on [ScaffoldMessenger].
abstract final class FluentoToast {
  /// Displays a floating Fluento toast banner with accessible contrast.
  static void show(
    BuildContext context, {
    required String message,
    bool isError = false,
    Duration duration = const Duration(seconds: 3),
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) {
      return;
    }
    final palette = context.fluentoPalette;
    final background = isError ? palette.error : palette.primaryDark;

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: duration,
          backgroundColor: background,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsetsDirectional.all(AppSpacing.md),
          shape: const RoundedRectangleBorder(borderRadius: AppRadii.mdAll),
          content: Semantics(
            liveRegion: true,
            child: Row(
              children: <Widget>[
                Icon(
                  isError
                      ? Icons.error_outline_rounded
                      : Icons.check_circle_outline_rounded,
                  color: palette.onAccent,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    message,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: palette.onAccent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
  }
}
