import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_spacing.dart';

/// Lightweight 60fps pure-Flutter confetti burst overlay.
///
/// Automatically suppresses motion when [MediaQuery.disableAnimationsOf] is
/// enabled. Wrap inside a [Stack] above celebratory content.
class FluentoConfetti extends StatefulWidget {
  const FluentoConfetti({
    required this.isPlaying,
    this.particleCount = 48,
    this.duration = const Duration(milliseconds: 1800),
    this.colors = _defaultColors,
    this.seed = 42,
    this.onComplete,
    super.key,
  });

  /// Triggers a burst whenever transitioned from `false` to `true` (or mounted `true`).
  final bool isPlaying;

  /// Number of confetti particles to emit.
  final int particleCount;

  /// Total flight duration of the confetti burst.
  final Duration duration;

  /// Palette used to color the confetti shapes.
  final List<Color> colors;

  /// Deterministic random seed for repeatable particle layouts.
  final int seed;

  /// Optional callback invoked when the burst finishes.
  final VoidCallback? onComplete;

  static const List<Color> _defaultColors = <Color>[
    AppColors.primary,
    AppColors.primaryLight,
    AppColors.success,
    AppColors.warning,
    AppColors.purple,
    AppColors.error,
  ];

  @override
  State<FluentoConfetti> createState() => _FluentoConfettiState();
}

class _FluentoConfettiState extends State<FluentoConfetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late List<_ConfettiParticle> _particles;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _controller.addStatusListener(_handleStatus);
    _particles = _generateParticles();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.isPlaying &&
        !_controller.isAnimating &&
        _controller.value == 0) {
      _startBurst();
    }
  }

  @override
  void didUpdateWidget(covariant FluentoConfetti oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.particleCount != widget.particleCount ||
        oldWidget.seed != widget.seed ||
        oldWidget.colors != widget.colors) {
      _particles = _generateParticles();
    }
    if (widget.isPlaying && !oldWidget.isPlaying) {
      _startBurst();
    } else if (!widget.isPlaying && oldWidget.isPlaying) {
      _controller.stop();
      _controller.reset();
    }
  }

  void _startBurst() {
    if (AppMotion.reduceMotion(context)) {
      widget.onComplete?.call();
      return;
    }
    _controller.reset();
    unawaited(_controller.forward());
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      widget.onComplete?.call();
    }
  }

  List<_ConfettiParticle> _generateParticles() {
    final rng = math.Random(widget.seed);
    final colors = widget.colors.isEmpty
        ? FluentoConfetti._defaultColors
        : widget.colors;
    return List<_ConfettiParticle>.generate(widget.particleCount, (index) {
      final angle = -math.pi * (0.15 + rng.nextDouble() * 0.7);
      final speed = 0.45 + rng.nextDouble() * 0.9;
      return _ConfettiParticle(
        originX: 0.2 + rng.nextDouble() * 0.6,
        velocityX: math.cos(angle) * speed,
        velocityY: math.sin(angle) * speed - 0.15,
        size: 6 + rng.nextDouble() * 7,
        rotationSpeed: (rng.nextDouble() - 0.5) * 14,
        initialRotation: rng.nextDouble() * math.pi * 2,
        color: colors[index % colors.length],
        isCircle: index % 3 == 0,
      );
    });
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleStatus);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isPlaying || AppMotion.reduceMotion(context)) {
      return const SizedBox.shrink();
    }

    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            if (_controller.value == 0 || _controller.isCompleted) {
              return const SizedBox.shrink();
            }
            return CustomPaint(
              painter: _ConfettiPainter(
                particles: _particles,
                progress: _controller.value,
              ),
              size: Size.infinite,
            );
          },
        ),
      ),
    );
  }
}

class _ConfettiParticle {
  const _ConfettiParticle({
    required this.originX,
    required this.velocityX,
    required this.velocityY,
    required this.size,
    required this.rotationSpeed,
    required this.initialRotation,
    required this.color,
    required this.isCircle,
  });

  final double originX;
  final double velocityX;
  final double velocityY;
  final double size;
  final double rotationSpeed;
  final double initialRotation;
  final Color color;
  final bool isCircle;
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({required this.particles, required this.progress});

  final List<_ConfettiParticle> particles;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress;
    final fade = t > 0.7 ? ((1 - t) / 0.3).clamp(0.0, 1.0) : 1.0;
    const gravity = 1.65;
    final paint = Paint();

    for (final p in particles) {
      final x = size.width * (p.originX + p.velocityX * t * 0.65);
      final y = size.height * (0.28 + p.velocityY * t + 0.5 * gravity * t * t);
      if (y > size.height + 24 || x < -24 || x > size.width + 24) {
        continue;
      }

      paint.color = p.color.withValues(alpha: fade);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.initialRotation + p.rotationSpeed * t);
      if (p.isCircle) {
        canvas.drawCircle(Offset.zero, p.size * 0.45, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.size,
              height: p.size * 0.55,
            ),
            const Radius.circular(2),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.particles != particles;
  }
}
