import 'package:flutter/material.dart';

/// Standard spacing scale for Fluento layouts.
abstract final class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  /// Minimum interactive tap target dimension (Material & WCAG AAA compliant).
  static const double minTapTarget = 48;
}

/// Corner radius tokens for Fluento surfaces and controls.
abstract final class AppRadii {
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 18;
  static const double xl = 24;
  static const double pill = 999;

  static const BorderRadius smAll = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdAll = BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgAll = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius xlAll = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius pillAll = BorderRadius.all(Radius.circular(pill));
}

/// Motion timing and reduced-motion utilities for Fluento.
abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 120);
  static const Duration normal = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 360);

  /// Playful bouncy spring curve for celebratory & tactile transitions.
  static const Curve spring = Curves.easeOutBack;

  /// Smooth deceleration curve for progress and layout transitions.
  static const Curve smooth = Curves.easeOutCubic;

  /// Returns whether animations should be reduced for accessibility.
  static bool reduceMotion(BuildContext context) {
    return MediaQuery.disableAnimationsOf(context);
  }

  /// Returns [Duration.zero] when reduce-motion is enabled, otherwise [base].
  static Duration duration(BuildContext context, Duration base) {
    return reduceMotion(context) ? Duration.zero : base;
  }
}
