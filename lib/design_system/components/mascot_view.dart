import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_spacing.dart';

/// Emotional expressions for **Bolt**, the original BLUE Fluento mascot.
enum MascotMood { idle, happy, sad, celebrating, thinking, sleeping }

/// Optional collectible outfits for **Bolt**.
enum MascotOutfit { classic, scholar, astronaut, cricket, royal }

/// Renders **Bolt**, the original BLUE Fluento cyber-companion mascot.
///
/// Bolt is a friendly blue cyber-bird/robot blob with a glowing cyan
/// arc-reactor chest core, expressive eyes, bouncy wings, antenna crest, and
/// swappable outfits drawn cleanly with [CustomPainter].
class MascotView extends StatefulWidget {
  const MascotView({
    this.mood = MascotMood.idle,
    this.outfit = MascotOutfit.classic,
    this.size = 120,
    this.animate = true,
    this.semanticsLabel,
    super.key,
  });

  /// Current facial expression and posture.
  final MascotMood mood;

  /// Optional outfit accessory worn by Bolt.
  final MascotOutfit outfit;

  /// Square bounding dimension of the mascot widget.
  final double size;

  /// Enables gentle idle floating/glow animation when reduce-motion is off.
  /// Set to `false` for deterministic golden tests.
  final bool animate;

  /// Optional accessibility label describing Bolt's mood.
  final String? semanticsLabel;

  @override
  State<MascotView> createState() => _MascotViewState();
}

class _MascotViewState extends State<MascotView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant MascotView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate || oldWidget.mood != widget.mood) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final shouldAnimate = widget.animate && !AppMotion.reduceMotion(context);
    if (shouldAnimate) {
      if (!_controller.isAnimating) {
        unawaited(_controller.repeat());
      }
    } else {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label =
        widget.semanticsLabel ?? 'Bolt mascot feeling ${widget.mood.name}';

    return Semantics(
      image: true,
      label: label,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _BoltMascotPainter(
                mood: widget.mood,
                outfit: widget.outfit,
                phase: _controller.value,
              ),
              size: Size.square(widget.size),
            );
          },
        ),
      ),
    );
  }
}

class _BoltMascotPainter extends CustomPainter {
  const _BoltMascotPainter({
    required this.mood,
    required this.outfit,
    required this.phase,
  });

  final MascotMood mood;
  final MascotOutfit outfit;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final cx = size.width / 2;
    final cy = size.height / 2;
    final wave = math.sin(phase * math.pi * 2);
    final bobAmplitude = mood == MascotMood.celebrating
        ? s * 0.045
        : mood == MascotMood.sleeping
        ? s * 0.01
        : s * 0.02;
    final bobY = wave * bobAmplitude;

    // Soft ground shadow
    final shadowWidth = s * (0.52 - wave * 0.03);
    final shadowPaint = Paint()
      ..color = const Color(0xFF0E3A53).withValues(alpha: 0.16);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, cy + s * 0.42),
        width: shadowWidth,
        height: s * 0.085,
      ),
      shadowPaint,
    );

    canvas.save();
    canvas.translate(0, bobY);

    _paintWings(canvas, cx, cy, s, wave);
    _paintAntenna(canvas, cx, cy, s, wave);
    _paintBody(canvas, cx, cy, s);
    _paintArcReactor(canvas, cx, cy, s, wave);
    _paintFace(canvas, cx, cy, s, wave);
    _paintOutfit(canvas, cx, cy, s);
    _paintMoodAccents(canvas, cx, cy, s, wave);

    canvas.restore();
  }

  void _paintWings(Canvas canvas, double cx, double cy, double s, double wave) {
    final wingPaint = Paint()..color = AppColors.primaryDark;
    final wingHighlight = Paint()..color = AppColors.primary;

    final baseAngle = switch (mood) {
      MascotMood.celebrating => -0.75 + wave * 0.25,
      MascotMood.happy => -0.35 + wave * 0.12,
      MascotMood.sad => 0.45,
      MascotMood.sleeping => 0.3,
      MascotMood.thinking => -0.15,
      MascotMood.idle => 0.1 + wave * 0.08,
    };

    for (final side in const <double>[-1, 1]) {
      canvas.save();
      canvas.translate(cx + side * s * 0.29, cy + s * 0.08);
      final angle = mood == MascotMood.thinking && side > 0
          ? -0.55
          : side * baseAngle;
      canvas.rotate(angle);
      final wingRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(side * s * 0.06, 0),
          width: s * 0.16,
          height: s * 0.24,
        ),
        Radius.circular(s * 0.08),
      );
      canvas.drawRRect(wingRect, wingPaint);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(side * s * 0.05, -s * 0.02),
            width: s * 0.11,
            height: s * 0.17,
          ),
          Radius.circular(s * 0.06),
        ),
        wingHighlight,
      );
      canvas.restore();
    }
  }

  void _paintAntenna(
    Canvas canvas,
    double cx,
    double cy,
    double s,
    double wave,
  ) {
    if (outfit == MascotOutfit.astronaut) {
      return;
    }
    final sway = wave * s * 0.025;
    final stemPaint = Paint()
      ..color = AppColors.primaryDark
      ..strokeWidth = s * 0.036
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final tipOffset = Offset(cx + sway, cy - s * 0.42);
    final path = Path()
      ..moveTo(cx, cy - s * 0.27)
      ..quadraticBezierTo(
        cx + sway * 0.5,
        cy - s * 0.35,
        tipOffset.dx,
        tipOffset.dy,
      );
    canvas.drawPath(path, stemPaint);

    // Glowing cyan antenna orb
    final glowPaint = Paint()
      ..color = AppColors.primaryLight.withValues(
        alpha: 0.45 + 0.2 * wave.abs(),
      );
    canvas.drawCircle(tipOffset, s * 0.075, glowPaint);

    final orbPaint = Paint()..color = AppColors.primaryLight;
    canvas.drawCircle(tipOffset, s * 0.048, orbPaint);

    final corePaint = Paint()..color = Colors.white;
    canvas.drawCircle(
      Offset(tipOffset.dx - s * 0.012, tipOffset.dy - s * 0.012),
      s * 0.018,
      corePaint,
    );
  }

  void _paintBody(Canvas canvas, double cx, double cy, double s) {
    final bodyRect = Rect.fromCenter(
      center: Offset(cx, cy + s * 0.03),
      width: s * 0.64,
      height: s * 0.68,
    );

    // Main rounded cyber-blob body
    final bodyRRect = RRect.fromRectAndCorners(
      bodyRect,
      topLeft: Radius.circular(s * 0.30),
      topRight: Radius.circular(s * 0.30),
      bottomLeft: Radius.circular(s * 0.26),
      bottomRight: Radius.circular(s * 0.26),
    );

    final bodyGradient = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[AppColors.primary, AppColors.primaryDark],
      ).createShader(bodyRect);
    canvas.drawRRect(bodyRRect, bodyGradient);

    // Crisp rim outline
    final rimPaint = Paint()
      ..color = const Color(0xFF0E7CB3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.022;
    canvas.drawRRect(bodyRRect, rimPaint);

    // Glossy sky-blue crown highlight
    final glossPaint = Paint()
      ..color = AppColors.primaryLight.withValues(alpha: 0.55);
    canvas.save();
    canvas.translate(cx - s * 0.14, cy - s * 0.21);
    canvas.rotate(-0.45);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: s * 0.15, height: s * 0.06),
      glossPaint,
    );
    canvas.restore();

    // Little rounded feet
    final footPaint = Paint()..color = AppColors.warning;
    final footStroke = Paint()
      ..color = AppColors.warningDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.016;
    for (final side in const <double>[-1, 1]) {
      final footRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx + side * s * 0.13, cy + s * 0.365),
          width: s * 0.13,
          height: s * 0.07,
        ),
        Radius.circular(s * 0.04),
      );
      canvas.drawRRect(footRect, footPaint);
      canvas.drawRRect(footRect, footStroke);
    }
  }

  void _paintArcReactor(
    Canvas canvas,
    double cx,
    double cy,
    double s,
    double wave,
  ) {
    final center = Offset(cx, cy + s * 0.21);
    final pulse = 0.85 + 0.15 * wave.abs();

    // Outer metallic ring
    final ringPaint = Paint()..color = const Color(0xFF0D4E73);
    canvas.drawCircle(center, s * 0.095, ringPaint);

    // Glowing cyan halo
    final haloPaint = Paint()
      ..color = AppColors.primaryLight.withValues(alpha: 0.5 * pulse);
    canvas.drawCircle(center, s * 0.08 * pulse, haloPaint);

    // Bright cyan inner ring
    final cyanPaint = Paint()..color = AppColors.primaryLight;
    canvas.drawCircle(center, s * 0.062, cyanPaint);

    // White core with mini bolt detail
    final whiteCore = Paint()..color = Colors.white;
    canvas.drawCircle(center, s * 0.036, whiteCore);

    // 3 tiny radial notches for arc-reactor tech look
    final notchPaint = Paint()
      ..color = AppColors.primaryDark
      ..strokeWidth = s * 0.012
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      final angle = (i * 2 * math.pi / 3) - math.pi / 2;
      final start = Offset(
        center.dx + math.cos(angle) * s * 0.042,
        center.dy + math.sin(angle) * s * 0.042,
      );
      final end = Offset(
        center.dx + math.cos(angle) * s * 0.072,
        center.dy + math.sin(angle) * s * 0.072,
      );
      canvas.drawLine(start, end, notchPaint);
    }
  }

  void _paintFace(Canvas canvas, double cx, double cy, double s, double wave) {
    // Sleek cyber faceplate
    final visorRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, cy - s * 0.03),
        width: s * 0.48,
        height: s * 0.27,
      ),
      Radius.circular(s * 0.13),
    );
    final visorPaint = Paint()..color = const Color(0xFFECF8FF);
    canvas.drawRRect(visorRect, visorPaint);

    final visorBorder = Paint()
      ..color = const Color(0xFF0E7CB3).withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.014;
    canvas.drawRRect(visorRect, visorBorder);

    final leftEye = Offset(cx - s * 0.115, cy - s * 0.045);
    final rightEye = Offset(cx + s * 0.115, cy - s * 0.045);

    switch (mood) {
      case MascotMood.sleeping:
        final sleepPaint = Paint()
          ..color = const Color(0xFF132A3A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.026
          ..strokeCap = StrokeCap.round;
        for (final eye in <Offset>[leftEye, rightEye]) {
          canvas.drawArc(
            Rect.fromCenter(center: eye, width: s * 0.11, height: s * 0.07),
            0.15,
            math.pi - 0.3,
            false,
            sleepPaint,
          );
        }
      case MascotMood.happy:
      case MascotMood.celebrating:
        final happyPaint = Paint()
          ..color = const Color(0xFF132A3A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.028
          ..strokeCap = StrokeCap.round;
        for (final eye in <Offset>[leftEye, rightEye]) {
          canvas.drawArc(
            Rect.fromCenter(
              center: Offset(eye.dx, eye.dy + s * 0.015),
              width: s * 0.11,
              height: s * 0.085,
            ),
            math.pi + 0.2,
            math.pi - 0.4,
            false,
            happyPaint,
          );
        }
      case MascotMood.idle:
      case MascotMood.sad:
      case MascotMood.thinking:
        final eyeBg = Paint()..color = const Color(0xFF132A3A);
        final eyeShine = Paint()..color = Colors.white;
        final pupilShiftX = mood == MascotMood.thinking ? s * 0.018 : 0.0;
        final pupilShiftY = mood == MascotMood.thinking
            ? -s * 0.015
            : mood == MascotMood.sad
            ? s * 0.012
            : 0.0;

        for (final eye in <Offset>[leftEye, rightEye]) {
          canvas.drawCircle(eye, s * 0.058, eyeBg);
          canvas.drawCircle(
            Offset(
              eye.dx - s * 0.016 + pupilShiftX,
              eye.dy - s * 0.018 + pupilShiftY,
            ),
            s * 0.02,
            eyeShine,
          );
          canvas.drawCircle(
            Offset(
              eye.dx + s * 0.018 + pupilShiftX,
              eye.dy + s * 0.016 + pupilShiftY,
            ),
            s * 0.009,
            eyeShine,
          );
        }

        if (mood == MascotMood.sad) {
          final browPaint = Paint()
            ..color = const Color(0xFF132A3A)
            ..strokeWidth = s * 0.02
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(
            Offset(leftEye.dx - s * 0.055, leftEye.dy - s * 0.065),
            Offset(leftEye.dx + s * 0.04, leftEye.dy - s * 0.09),
            browPaint,
          );
          canvas.drawLine(
            Offset(rightEye.dx + s * 0.055, rightEye.dy - s * 0.065),
            Offset(rightEye.dx - s * 0.04, rightEye.dy - s * 0.09),
            browPaint,
          );
        } else if (mood == MascotMood.thinking) {
          final browPaint = Paint()
            ..color = const Color(0xFF132A3A)
            ..strokeWidth = s * 0.02
            ..strokeCap = StrokeCap.round;
          canvas.drawLine(
            Offset(leftEye.dx - s * 0.045, leftEye.dy - s * 0.085),
            Offset(leftEye.dx + s * 0.045, leftEye.dy - s * 0.08),
            browPaint,
          );
          canvas.drawLine(
            Offset(rightEye.dx - s * 0.045, rightEye.dy - s * 0.095),
            Offset(rightEye.dx + s * 0.045, rightEye.dy - s * 0.11),
            browPaint,
          );
        }
    }

    // Rosy/cyan tech cheeks
    if (mood == MascotMood.happy ||
        mood == MascotMood.celebrating ||
        mood == MascotMood.idle) {
      final cheekPaint = Paint()
        ..color = AppColors.primaryLight.withValues(alpha: 0.65);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx - s * 0.17, cy + s * 0.025),
          width: s * 0.065,
          height: s * 0.036,
        ),
        cheekPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx + s * 0.17, cy + s * 0.025),
          width: s * 0.065,
          height: s * 0.036,
        ),
        cheekPaint,
      );
    }

    // Mouth expression
    final mouthCenter = Offset(cx, cy + s * 0.035);
    final mouthPaint = Paint()
      ..color = const Color(0xFF132A3A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.022
      ..strokeCap = StrokeCap.round;

    switch (mood) {
      case MascotMood.idle:
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(mouthCenter.dx, mouthCenter.dy - s * 0.015),
            width: s * 0.09,
            height: s * 0.055,
          ),
          0.2,
          math.pi - 0.4,
          false,
          mouthPaint,
        );
      case MascotMood.happy:
      case MascotMood.celebrating:
        final openMouth = Paint()..color = const Color(0xFF132A3A);
        final rect = Rect.fromCenter(
          center: Offset(mouthCenter.dx, mouthCenter.dy - s * 0.01),
          width: s * 0.11,
          height: s * 0.085,
        );
        canvas.drawArc(rect, 0, math.pi, true, openMouth);
        final tongue = Paint()..color = AppColors.error;
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(mouthCenter.dx, mouthCenter.dy + s * 0.015),
            width: s * 0.06,
            height: s * 0.035,
          ),
          0,
          math.pi,
          true,
          tongue,
        );
      case MascotMood.sad:
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(mouthCenter.dx, mouthCenter.dy + s * 0.03),
            width: s * 0.09,
            height: s * 0.06,
          ),
          math.pi + 0.3,
          math.pi - 0.6,
          false,
          mouthPaint,
        );
      case MascotMood.thinking:
        canvas.drawLine(
          Offset(mouthCenter.dx - s * 0.035, mouthCenter.dy + s * 0.008),
          Offset(mouthCenter.dx + s * 0.035, mouthCenter.dy - s * 0.004),
          mouthPaint,
        );
      case MascotMood.sleeping:
        canvas.drawCircle(
          Offset(mouthCenter.dx, mouthCenter.dy + s * 0.005),
          s * (0.02 + 0.005 * wave.abs()),
          mouthPaint,
        );
    }
  }

  void _paintOutfit(Canvas canvas, double cx, double cy, double s) {
    switch (outfit) {
      case MascotOutfit.classic:
        return;
      case MascotOutfit.scholar:
        // Graduation mortarboard cap
        final capPaint = Paint()..color = const Color(0xFF1D2B32);
        final diamond = Path()
          ..moveTo(cx, cy - s * 0.42)
          ..lineTo(cx + s * 0.25, cy - s * 0.32)
          ..lineTo(cx, cy - s * 0.23)
          ..lineTo(cx - s * 0.25, cy - s * 0.32)
          ..close();
        canvas.drawPath(diamond, capPaint);
        final tassel = Paint()
          ..color = AppColors.warning
          ..strokeWidth = s * 0.018
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(cx + s * 0.19, cy - s * 0.30),
          Offset(cx + s * 0.22, cy - s * 0.20),
          tassel,
        );
        canvas.drawCircle(
          Offset(cx + s * 0.22, cy - s * 0.19),
          s * 0.022,
          Paint()..color = AppColors.warning,
        );
        // Smart round glasses
        final glassPaint = Paint()
          ..color = const Color(0xFF1D2B32)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.018;
        canvas.drawCircle(
          Offset(cx - s * 0.115, cy - s * 0.045),
          s * 0.082,
          glassPaint,
        );
        canvas.drawCircle(
          Offset(cx + s * 0.115, cy - s * 0.045),
          s * 0.082,
          glassPaint,
        );
        canvas.drawLine(
          Offset(cx - s * 0.033, cy - s * 0.045),
          Offset(cx + s * 0.033, cy - s * 0.045),
          glassPaint,
        );
      case MascotOutfit.astronaut:
        // Translucent bubble helmet
        final helmetRim = Paint()
          ..color = AppColors.primaryLight.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.028;
        final helmetFill = Paint()
          ..color = Colors.white.withValues(alpha: 0.14);
        final helmetCenter = Offset(cx, cy - s * 0.03);
        canvas.drawCircle(helmetCenter, s * 0.38, helmetFill);
        canvas.drawCircle(helmetCenter, s * 0.38, helmetRim);
        // Specular arc on bubble
        final glare = Paint()
          ..color = Colors.white.withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.02
          ..strokeCap = StrokeCap.round;
        canvas.drawArc(
          Rect.fromCircle(center: helmetCenter, radius: s * 0.32),
          -2.4,
          0.7,
          false,
          glare,
        );
      case MascotOutfit.cricket:
        // Green & gold cricket cap
        final capDome = Paint()..color = const Color(0xFF0F7B43);
        final capTrim = Paint()..color = AppColors.warning;
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(cx, cy - s * 0.24),
            width: s * 0.44,
            height: s * 0.26,
          ),
          math.pi,
          math.pi,
          true,
          capDome,
        );
        // Cap brim
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(cx + s * 0.06, cy - s * 0.24),
              width: s * 0.42,
              height: s * 0.055,
            ),
            Radius.circular(s * 0.03),
          ),
          capDome,
        );
        // Gold emblem star dot
        canvas.drawCircle(Offset(cx, cy - s * 0.30), s * 0.032, capTrim);
      case MascotOutfit.royal:
        // Golden 3-point crown
        final crownPaint = Paint()..color = AppColors.warning;
        final crownStroke = Paint()
          ..color = AppColors.warningDark
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.016
          ..strokeJoin = StrokeJoin.round;
        final crown = Path()
          ..moveTo(cx - s * 0.17, cy - s * 0.26)
          ..lineTo(cx - s * 0.20, cy - s * 0.40)
          ..lineTo(cx - s * 0.08, cy - s * 0.32)
          ..lineTo(cx, cy - s * 0.43)
          ..lineTo(cx + s * 0.08, cy - s * 0.32)
          ..lineTo(cx + s * 0.20, cy - s * 0.40)
          ..lineTo(cx + s * 0.17, cy - s * 0.26)
          ..close();
        canvas.drawPath(crown, crownPaint);
        canvas.drawPath(crown, crownStroke);
        // Purple gem in crown center
        canvas.drawCircle(
          Offset(cx, cy - s * 0.305),
          s * 0.026,
          Paint()..color = AppColors.purple,
        );
    }
  }

  void _paintMoodAccents(
    Canvas canvas,
    double cx,
    double cy,
    double s,
    double wave,
  ) {
    switch (mood) {
      case MascotMood.celebrating:
        final sparklePaint = Paint()..color = AppColors.warning;
        _drawSparkle(
          canvas,
          Offset(cx - s * 0.38, cy - s * 0.26 - wave * s * 0.03),
          s * 0.055,
          sparklePaint,
        );
        _drawSparkle(
          canvas,
          Offset(cx + s * 0.38, cy - s * 0.22 + wave * s * 0.03),
          s * 0.05,
          Paint()..color = AppColors.success,
        );
        _drawSparkle(
          canvas,
          Offset(cx + s * 0.32, cy - s * 0.36),
          s * 0.035,
          Paint()..color = AppColors.purple,
        );
      case MascotMood.thinking:
        final dotPaint = Paint()
          ..color = AppColors.primaryLight.withValues(alpha: 0.9);
        canvas.drawCircle(
          Offset(cx + s * 0.32, cy - s * 0.20),
          s * 0.025,
          dotPaint,
        );
        canvas.drawCircle(
          Offset(cx + s * 0.38, cy - s * 0.29),
          s * 0.038,
          dotPaint,
        );
      case MascotMood.sad:
        final tearPaint = Paint()..color = AppColors.primaryLight;
        final tearCenter = Offset(
          cx + s * 0.17,
          cy + s * 0.02 + wave.abs() * s * 0.03,
        );
        canvas.drawCircle(tearCenter, s * 0.024, tearPaint);
      case MascotMood.sleeping:
        final zPaint = Paint()
          ..color = AppColors.primaryLight
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.02
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        final zx = cx + s * 0.30;
        final zy = cy - s * 0.28 - wave * s * 0.02;
        final zPath = Path()
          ..moveTo(zx - s * 0.04, zy - s * 0.04)
          ..lineTo(zx + s * 0.04, zy - s * 0.04)
          ..lineTo(zx - s * 0.04, zy + s * 0.04)
          ..lineTo(zx + s * 0.04, zy + s * 0.04);
        canvas.drawPath(zPath, zPaint);
      case MascotMood.idle:
      case MascotMood.happy:
        return;
    }
  }

  void _drawSparkle(Canvas canvas, Offset center, double radius, Paint paint) {
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + radius, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + radius)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - radius, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - radius)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _BoltMascotPainter oldDelegate) {
    return oldDelegate.mood != mood ||
        oldDelegate.outfit != outfit ||
        oldDelegate.phase != phase;
  }
}
