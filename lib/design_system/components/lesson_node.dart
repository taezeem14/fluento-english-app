import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_spacing.dart';

/// Progression state of a lesson node on the learning path.
enum LessonNodeState { locked, active, completed, legendary }

/// 3D circular path node (72x72 touch target) with progress arc, active pulse,
/// and crown badge for completed or legendary levels.
class LessonNode extends StatefulWidget {
  const LessonNode({
    required this.state,
    required this.onTap,
    this.icon = Icons.star_rounded,
    this.progress = 0,
    this.accentColor,
    this.accentDarkColor,
    this.title,
    this.animate = true,
    this.semanticsLabel,
    super.key,
  });

  /// Current unlock / completion state of the node.
  final LessonNodeState state;

  /// Callback when tapped (disabled automatically when [state] is locked).
  final VoidCallback? onTap;

  /// Center glyph icon.
  final IconData icon;

  /// Optional progress ring value from `0.0` to `1.0`.
  final double progress;

  /// Optional override accent color (defaults to BLUE primary / purple for legendary).
  final Color? accentColor;

  /// Optional override 3D bottom lip color.
  final Color? accentDarkColor;

  /// Optional caption rendered beneath the node.
  final String? title;

  /// Enables pulsing outer ring on active nodes when reduce-motion is off.
  final bool animate;

  /// Optional accessibility label override.
  final String? semanticsLabel;

  @override
  State<LessonNode> createState() => _LessonNodeState();
}

class _LessonNodeState extends State<LessonNode>
    with SingleTickerProviderStateMixin {
  static const double _nodeSize = 72;
  static const double _lipDepth = 6;
  late final AnimationController _pulseController;
  bool _isPressed = false;

  bool get _isInteractive =>
      widget.state != LessonNodeState.locked && widget.onTap != null;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  @override
  void didUpdateWidget(covariant LessonNode oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state ||
        oldWidget.animate != widget.animate) {
      _syncPulse();
    }
  }

  void _syncPulse() {
    final shouldPulse =
        widget.state == LessonNodeState.active &&
        widget.animate &&
        !AppMotion.reduceMotion(context);
    if (shouldPulse) {
      if (!_pulseController.isAnimating) {
        unawaited(_pulseController.repeat());
      }
    } else {
      _pulseController.stop();
      _pulseController.value = 0;
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final colors = _resolveColors(palette);
    final pressOffset = _isPressed && _isInteractive ? _lipDepth : 0.0;
    final clampedProgress = widget.progress.clamp(0.0, 1.0);
    final showProgressArc =
        widget.state == LessonNodeState.active ||
        (clampedProgress > 0 && clampedProgress < 1);
    final showCrown =
        widget.state == LessonNodeState.completed ||
        widget.state == LessonNodeState.legendary;

    final resolvedSemantics =
        widget.semanticsLabel ??
        '${widget.title ?? 'Lesson'}, ${widget.state.name}';

    return Semantics(
      button: true,
      enabled: _isInteractive,
      label: resolvedSemantics,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: _isInteractive
                ? (_) => setState(() => _isPressed = true)
                : null,
            onTapUp: _isInteractive
                ? (_) {
                    setState(() => _isPressed = false);
                    unawaited(HapticFeedback.lightImpact());
                    widget.onTap?.call();
                  }
                : null,
            onTapCancel: _isInteractive
                ? () => setState(() => _isPressed = false)
                : null,
            child: SizedBox(
              width: _nodeSize + 24,
              height: _nodeSize + 24,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: <Widget>[
                  if (widget.state == LessonNodeState.active)
                    AnimatedBuilder(
                      animation: _pulseController,
                      builder: (context, _) {
                        final t = _pulseController.value;
                        final scale = 1 + t * 0.24;
                        final opacity = widget.animate
                            ? (1 - t).clamp(0.0, 1.0) * 0.45
                            : 0.28;
                        return Transform.scale(
                          scale: scale,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: colors.fill.withValues(alpha: opacity),
                                width: 4,
                              ),
                            ),
                            child: const SizedBox(
                              width: _nodeSize + 10,
                              height: _nodeSize + 10,
                            ),
                          ),
                        );
                      },
                    ),
                  if (showProgressArc)
                    CustomPaint(
                      size: const Size.square(_nodeSize + 16),
                      painter: _ProgressRingPainter(
                        progress: clampedProgress,
                        trackColor: palette.border,
                        progressColor: colors.fill,
                      ),
                    ),
                  AnimatedContainer(
                    duration: AppMotion.duration(
                      context,
                      const Duration(milliseconds: 70),
                    ),
                    margin: EdgeInsetsDirectional.only(
                      top: pressOffset,
                      bottom: _lipDepth - pressOffset,
                    ),
                    width: _nodeSize,
                    height: _nodeSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.fill,
                      boxShadow: pressOffset < _lipDepth
                          ? <BoxShadow>[
                              BoxShadow(
                                color: colors.lip,
                                offset: Offset(0, _lipDepth - pressOffset),
                              ),
                            ]
                          : null,
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: <Widget>[
                        // Subtle top specular highlight
                        Positioned(
                          top: 8,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(
                                alpha: widget.state == LessonNodeState.locked
                                    ? 0.08
                                    : 0.22,
                              ),
                              borderRadius: AppRadii.pillAll,
                            ),
                            child: const SizedBox(width: 28, height: 8),
                          ),
                        ),
                        Icon(
                          widget.state == LessonNodeState.locked
                              ? Icons.lock_rounded
                              : widget.state == LessonNodeState.completed
                              ? Icons.check_rounded
                              : widget.icon,
                          size: 32,
                          color: colors.icon,
                        ),
                      ],
                    ),
                  ),
                  if (showCrown)
                    PositionedDirectional(
                      top: 2,
                      end: 2,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: widget.state == LessonNodeState.legendary
                              ? palette.purple
                              : palette.warning,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: palette.background,
                            width: 2.5,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.all(4),
                          child: Icon(
                            Icons.workspace_premium_rounded,
                            size: 16,
                            color: widget.state == LessonNodeState.legendary
                                ? palette.onAccent
                                : AppColors.textStrongLight,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (widget.title != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xxs),
            Text(
              widget.title!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: widget.state == LessonNodeState.locked
                    ? palette.muted
                    : palette.textStrong,
              ),
            ),
          ],
        ],
      ),
    );
  }

  _NodeColors _resolveColors(FluentoPalette palette) {
    switch (widget.state) {
      case LessonNodeState.locked:
        return _NodeColors(
          fill: palette.border,
          lip: palette.muted.withValues(alpha: 0.55),
          icon: palette.muted,
        );
      case LessonNodeState.active:
        return _NodeColors(
          fill: widget.accentColor ?? palette.primary,
          lip: widget.accentDarkColor ?? palette.primaryDark,
          icon: palette.onAccent,
        );
      case LessonNodeState.completed:
        return _NodeColors(
          fill: widget.accentColor ?? palette.warning,
          lip: widget.accentDarkColor ?? palette.warningDark,
          icon: AppColors.textStrongLight,
        );
      case LessonNodeState.legendary:
        return _NodeColors(
          fill: palette.purple,
          lip: palette.purpleDark,
          icon: palette.onAccent,
        );
    }
  }
}

class _NodeColors {
  const _NodeColors({
    required this.fill,
    required this.lip,
    required this.icon,
  });

  final Color fill;
  final Color lip;
  final Color icon;
}

class _ProgressRingPainter extends CustomPainter {
  const _ProgressRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 5.0;
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0) {
      final arcPaint = Paint()
        ..color = progressColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ProgressRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor;
  }
}
