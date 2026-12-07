import 'package:flutter/material.dart';

import '../tokens/app_colors.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_typography.dart';

/// Material 3 theme factory for the BLUE Fluento design system.
abstract final class AppTheme {
  /// Light mode theme with bright white/surface canvas and BLUE Fluento accents.
  static ThemeData light({String languageCode = 'en'}) {
    return _buildTheme(
      brightness: Brightness.light,
      palette: FluentoPalette.light,
      languageCode: languageCode,
    );
  }

  /// Dark mode theme with deep navy canvas and vibrant Fluento accents.
  static ThemeData dark({String languageCode = 'en'}) {
    return _buildTheme(
      brightness: Brightness.dark,
      palette: FluentoPalette.dark,
      languageCode: languageCode,
    );
  }

  static ThemeData _buildTheme({
    required Brightness brightness,
    required FluentoPalette palette,
    required String languageCode,
  }) {
    final isDark = brightness == Brightness.dark;
    final textTheme = AppTypography.textTheme(
      languageCode: languageCode,
      textColor: palette.text,
      strongColor: palette.textStrong,
      mutedColor: palette.muted,
    );

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: palette.primary,
      onPrimary: palette.onAccent,
      primaryContainer: isDark
          ? palette.primaryDark.withValues(alpha: 0.25)
          : palette.primaryLight.withValues(alpha: 0.3),
      onPrimaryContainer: isDark ? palette.primaryLight : palette.primaryDark,
      secondary: palette.purple,
      onSecondary: palette.onAccent,
      secondaryContainer: palette.purpleDark.withValues(
        alpha: isDark ? 0.25 : 0.16,
      ),
      onSecondaryContainer: isDark ? palette.purple : palette.purpleDark,
      tertiary: palette.warning,
      onTertiary: AppColors.textStrongLight,
      tertiaryContainer: palette.warningTint,
      onTertiaryContainer: isDark ? palette.warning : palette.warningDark,
      error: palette.error,
      onError: palette.onAccent,
      errorContainer: palette.errorTint,
      onErrorContainer: isDark ? palette.error : palette.errorDark,
      surface: palette.background,
      onSurface: palette.text,
      surfaceContainerLowest: palette.background,
      surfaceContainerLow: palette.surface,
      surfaceContainer: palette.surface,
      surfaceContainerHigh: palette.surfaceElevated,
      surfaceContainerHighest: palette.surfaceElevated,
      onSurfaceVariant: palette.muted,
      outline: palette.border,
      outlineVariant: palette.border.withValues(alpha: 0.6),
      shadow: const Color(0xFF000000),
      scrim: const Color(0xFF000000),
      inverseSurface: isDark
          ? AppColors.backgroundLight
          : AppColors.backgroundDark,
      onInverseSurface: isDark ? AppColors.textLight : AppColors.textDark,
      inversePrimary: palette.primaryLight,
    );

    OutlineInputBorder inputBorder(Color color, {double width = 2}) {
      return OutlineInputBorder(
        borderRadius: AppRadii.mdAll,
        borderSide: BorderSide(color: color, width: width),
      );
    }

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      visualDensity: VisualDensity.standard,
      scaffoldBackgroundColor: palette.background,
      textTheme: textTheme,
      fontFamily: AppTypography.fontFamilyFor(languageCode),
      extensions: <ThemeExtension<dynamic>>[palette],
      appBarTheme: AppBarTheme(
        backgroundColor: palette.background,
        foregroundColor: palette.textStrong,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.headlineMedium,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: palette.surfaceElevated,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.lgAll,
          side: BorderSide(color: palette.border, width: 2),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 2,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: palette.muted),
        border: inputBorder(palette.border),
        enabledBorder: inputBorder(palette.border),
        focusedBorder: inputBorder(palette.primary),
        errorBorder: inputBorder(palette.error),
        focusedErrorBorder: inputBorder(palette.error),
        disabledBorder: inputBorder(palette.border.withValues(alpha: 0.5)),
      ),
      dividerTheme: DividerThemeData(
        color: palette.border,
        thickness: 2,
        space: 1,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.background,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.xl),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.textStrong,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: palette.background,
        ),
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.mdAll),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(
            AppSpacing.minTapTarget,
            AppSpacing.minTapTarget,
          ),
        ),
      ),
    );
  }
}
