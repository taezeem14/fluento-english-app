import 'package:flutter/material.dart';

/// Core BLUE Fluento color tokens for light and dark themes.
abstract final class AppColors {
  // Brand & vibrant accents (shared across light and dark modes)
  static const Color primary = Color(0xFF1CB0F6);
  static const Color primaryDark = Color(0xFF1899D6);
  static const Color primaryLight = Color(0xFF84D8FF);

  static const Color success = Color(0xFF58CC02);
  static const Color successDark = Color(0xFF58A700);
  static const Color successTintLight = Color(0xFFD7FFB8);
  static const Color successTintDark = Color(0xFF1A3312);

  static const Color error = Color(0xFFFF4B4B);
  static const Color errorDark = Color(0xFFEA2B2B);
  static const Color errorTintLight = Color(0xFFFFDFE0);
  static const Color errorTintDark = Color(0xFF3A1A1E);

  static const Color warning = Color(0xFFFFC800);
  static const Color warningDark = Color(0xFFE5A900);
  static const Color warningTintLight = Color(0xFFFFF4CC);
  static const Color warningTintDark = Color(0xFF3A3114);

  static const Color purple = Color(0xFFCE82FF);
  static const Color purpleDark = Color(0xFFA560E8);

  // Light mode neutrals
  static const Color backgroundLight = Color(0xFFFFFFFF);
  static const Color surfaceLight = Color(0xFFF7F7F7);
  static const Color surfaceElevatedLight = Color(0xFFFFFFFF);
  static const Color borderLight = Color(0xFFE5E5E5);
  static const Color textLight = Color(0xFF4B4B4B);
  static const Color textStrongLight = Color(0xFF2B2B2B);
  static const Color mutedLight = Color(0xFFAFAFAF);

  // Dark mode neutrals (deep navy)
  static const Color backgroundDark = Color(0xFF131F24);
  static const Color surfaceDark = Color(0xFF1D2B32);
  static const Color surfaceElevatedDark = Color(0xFF243640);
  static const Color borderDark = Color(0xFF37464F);
  static const Color textDark = Color(0xFFF1F5F9);
  static const Color textStrongDark = Color(0xFFFFFFFF);
  static const Color mutedDark = Color(0xFF8FA3AD);

  // Convenience light-default aliases
  static const Color background = backgroundLight;
  static const Color surface = surfaceLight;
  static const Color border = borderLight;
  static const Color text = textLight;
  static const Color textStrong = textStrongLight;
  static const Color muted = mutedLight;
}

/// Theme-aware semantic color palette for Fluento.
@immutable
class FluentoPalette extends ThemeExtension<FluentoPalette> {
  const FluentoPalette({
    required this.primary,
    required this.primaryDark,
    required this.primaryLight,
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.border,
    required this.success,
    required this.successDark,
    required this.successTint,
    required this.error,
    required this.errorDark,
    required this.errorTint,
    required this.warning,
    required this.warningDark,
    required this.warningTint,
    required this.purple,
    required this.purpleDark,
    required this.text,
    required this.textStrong,
    required this.muted,
    required this.onAccent,
  });

  final Color primary;
  final Color primaryDark;
  final Color primaryLight;
  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color border;
  final Color success;
  final Color successDark;
  final Color successTint;
  final Color error;
  final Color errorDark;
  final Color errorTint;
  final Color warning;
  final Color warningDark;
  final Color warningTint;
  final Color purple;
  final Color purpleDark;
  final Color text;
  final Color textStrong;
  final Color muted;
  final Color onAccent;

  /// Light mode BLUE Fluento palette.
  static const FluentoPalette light = FluentoPalette(
    primary: AppColors.primary,
    primaryDark: AppColors.primaryDark,
    primaryLight: AppColors.primaryLight,
    background: AppColors.backgroundLight,
    surface: AppColors.surfaceLight,
    surfaceElevated: AppColors.surfaceElevatedLight,
    border: AppColors.borderLight,
    success: AppColors.success,
    successDark: AppColors.successDark,
    successTint: AppColors.successTintLight,
    error: AppColors.error,
    errorDark: AppColors.errorDark,
    errorTint: AppColors.errorTintLight,
    warning: AppColors.warning,
    warningDark: AppColors.warningDark,
    warningTint: AppColors.warningTintLight,
    purple: AppColors.purple,
    purpleDark: AppColors.purpleDark,
    text: AppColors.textLight,
    textStrong: AppColors.textStrongLight,
    muted: AppColors.mutedLight,
    onAccent: Color(0xFFFFFFFF),
  );

  /// Dark mode deep-navy Fluento palette.
  static const FluentoPalette dark = FluentoPalette(
    primary: AppColors.primary,
    primaryDark: AppColors.primaryDark,
    primaryLight: AppColors.primaryLight,
    background: AppColors.backgroundDark,
    surface: AppColors.surfaceDark,
    surfaceElevated: AppColors.surfaceElevatedDark,
    border: AppColors.borderDark,
    success: AppColors.success,
    successDark: AppColors.successDark,
    successTint: AppColors.successTintDark,
    error: AppColors.error,
    errorDark: AppColors.errorDark,
    errorTint: AppColors.errorTintDark,
    warning: AppColors.warning,
    warningDark: AppColors.warningDark,
    warningTint: AppColors.warningTintDark,
    purple: AppColors.purple,
    purpleDark: AppColors.purpleDark,
    text: AppColors.textDark,
    textStrong: AppColors.textStrongDark,
    muted: AppColors.mutedDark,
    onAccent: Color(0xFFFFFFFF),
  );

  @override
  FluentoPalette copyWith({
    Color? primary,
    Color? primaryDark,
    Color? primaryLight,
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? border,
    Color? success,
    Color? successDark,
    Color? successTint,
    Color? error,
    Color? errorDark,
    Color? errorTint,
    Color? warning,
    Color? warningDark,
    Color? warningTint,
    Color? purple,
    Color? purpleDark,
    Color? text,
    Color? textStrong,
    Color? muted,
    Color? onAccent,
  }) {
    return FluentoPalette(
      primary: primary ?? this.primary,
      primaryDark: primaryDark ?? this.primaryDark,
      primaryLight: primaryLight ?? this.primaryLight,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      border: border ?? this.border,
      success: success ?? this.success,
      successDark: successDark ?? this.successDark,
      successTint: successTint ?? this.successTint,
      error: error ?? this.error,
      errorDark: errorDark ?? this.errorDark,
      errorTint: errorTint ?? this.errorTint,
      warning: warning ?? this.warning,
      warningDark: warningDark ?? this.warningDark,
      warningTint: warningTint ?? this.warningTint,
      purple: purple ?? this.purple,
      purpleDark: purpleDark ?? this.purpleDark,
      text: text ?? this.text,
      textStrong: textStrong ?? this.textStrong,
      muted: muted ?? this.muted,
      onAccent: onAccent ?? this.onAccent,
    );
  }

  @override
  FluentoPalette lerp(
    covariant ThemeExtension<FluentoPalette>? other,
    double t,
  ) {
    if (other is! FluentoPalette) {
      return this;
    }
    return FluentoPalette(
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      primaryDark: Color.lerp(primaryDark, other.primaryDark, t) ?? primaryDark,
      primaryLight:
          Color.lerp(primaryLight, other.primaryLight, t) ?? primaryLight,
      background: Color.lerp(background, other.background, t) ?? background,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceElevated:
          Color.lerp(surfaceElevated, other.surfaceElevated, t) ??
          surfaceElevated,
      border: Color.lerp(border, other.border, t) ?? border,
      success: Color.lerp(success, other.success, t) ?? success,
      successDark: Color.lerp(successDark, other.successDark, t) ?? successDark,
      successTint: Color.lerp(successTint, other.successTint, t) ?? successTint,
      error: Color.lerp(error, other.error, t) ?? error,
      errorDark: Color.lerp(errorDark, other.errorDark, t) ?? errorDark,
      errorTint: Color.lerp(errorTint, other.errorTint, t) ?? errorTint,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      warningDark: Color.lerp(warningDark, other.warningDark, t) ?? warningDark,
      warningTint: Color.lerp(warningTint, other.warningTint, t) ?? warningTint,
      purple: Color.lerp(purple, other.purple, t) ?? purple,
      purpleDark: Color.lerp(purpleDark, other.purpleDark, t) ?? purpleDark,
      text: Color.lerp(text, other.text, t) ?? text,
      textStrong: Color.lerp(textStrong, other.textStrong, t) ?? textStrong,
      muted: Color.lerp(muted, other.muted, t) ?? muted,
      onAccent: Color.lerp(onAccent, other.onAccent, t) ?? onAccent,
    );
  }
}

/// Convenience accessor for [FluentoPalette] from a [BuildContext].
extension FluentoPaletteContext on BuildContext {
  /// Returns the current [FluentoPalette], falling back to light/dark defaults
  /// if the theme does not register the extension.
  FluentoPalette get fluentoPalette {
    final theme = Theme.of(this);
    final extension = theme.extension<FluentoPalette>();
    if (extension != null) {
      return extension;
    }
    return theme.brightness == Brightness.dark
        ? FluentoPalette.dark
        : FluentoPalette.light;
  }
}
