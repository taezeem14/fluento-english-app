import 'package:flutter/material.dart';

/// Script-aware rounded typography tokens for Fluento.
///
/// Uses bundled `Fredoka` (rounded geometric display headings & chunky CTAs)
/// paired with static-weight `Nunito` for crisp Latin UI readability, plus
/// `NotoNastaliqUrdu` (Urdu), `NotoSansArabic` (Arabic/Pashto),
/// `NotoSansDevanagari` (Hindi), and `NotoSansBengali` (Bengali).
abstract final class AppTypography {
  static const String displayFontFamily = 'Fredoka';
  static const String latinFontFamily = 'Nunito';
  static const String urduFontFamily = 'NotoNastaliqUrdu';
  static const String arabicFontFamily = 'NotoSansArabic';
  static const String devanagariFontFamily = 'NotoSansDevanagari';
  static const String bengaliFontFamily = 'NotoSansBengali';
  static const double urduLineHeight = 2;

  static const List<String> _fallbackFamilies = <String>[
    latinFontFamily,
    displayFontFamily,
    arabicFontFamily,
    urduFontFamily,
    devanagariFontFamily,
    bengaliFontFamily,
  ];

  static const Set<String> _rtlLanguages = <String>{
    'ur',
    'ar',
    'ps',
    'fa',
    'he',
    'sd',
  };

  /// Returns true when [langCode] uses a right-to-left writing system.
  static bool isRtlLanguage(String langCode) {
    final normalized = _normalizeCode(langCode);
    return _rtlLanguages.contains(normalized);
  }

  /// Returns the [TextDirection] for [langCode].
  static TextDirection textDirectionFor(String langCode) {
    return isRtlLanguage(langCode) ? TextDirection.rtl : TextDirection.ltr;
  }

  /// Returns the preferred font family for [langCode].
  static String? fontFamilyFor(String langCode, {bool display = false}) {
    switch (_normalizeCode(langCode)) {
      case 'ur':
        return urduFontFamily;
      case 'ps':
      case 'ar':
        return arabicFontFamily;
      case 'hi':
        return devanagariFontFamily;
      case 'bn':
        return bengaliFontFamily;
      case 'en':
      default:
        return display ? displayFontFamily : latinFontFamily;
    }
  }

  /// Returns a comfortable default line height multiplier for [langCode].
  static double lineHeightFor(String langCode) {
    switch (_normalizeCode(langCode)) {
      case 'ur':
        return urduLineHeight;
      case 'ps':
        return 1.7;
      case 'ar':
        return 1.6;
      case 'hi':
        return 1.5;
      case 'bn':
        return 1.5;
      case 'en':
      default:
        return 1.35;
    }
  }

  /// Builds a script-aware [TextStyle] for `ur`, `ar`, `ps`, `hi`, `bn`, or `en`.
  static TextStyle forLanguage(
    String langCode, {
    double fontSize = 16,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
    double? height,
    double? letterSpacing,
    bool display = false,
  }) {
    final normalized = _normalizeCode(langCode);
    final family = fontFamilyFor(normalized, display: display);
    final resolvedHeight = height ?? lineHeightFor(normalized);
    final resolvedLetterSpacing =
        letterSpacing ?? (isRtlLanguage(normalized) ? 0 : null);

    return TextStyle(
      fontFamily: family,
      fontFamilyFallback: _fallbackFamilies,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: resolvedHeight,
      letterSpacing: resolvedLetterSpacing,
    );
  }

  /// Builds the Material 3 [TextTheme] tailored for [languageCode].
  static TextTheme textTheme({
    required Color textColor,
    required Color strongColor,
    required Color mutedColor,
    String languageCode = 'en',
  }) {
    final normalized = _normalizeCode(languageCode);
    final isUrdu = normalized == 'ur';
    final isRtl = isRtlLanguage(normalized);
    final bodyFamily = fontFamilyFor(normalized);
    final displayFamily = fontFamilyFor(normalized, display: true);
    final headingHeight = isUrdu ? urduLineHeight : 1.25;
    final bodyHeight = lineHeightFor(normalized);

    TextStyle buildStyle({
      required double size,
      required FontWeight weight,
      required Color color,
      required double height,
      double? letterSpacing,
      bool isDisplay = false,
    }) {
      return TextStyle(
        fontFamily: isDisplay ? displayFamily : bodyFamily,
        fontFamilyFallback: _fallbackFamilies,
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        letterSpacing: isRtl ? 0 : letterSpacing,
      );
    }

    return TextTheme(
      displayLarge: buildStyle(
        size: 32,
        weight: FontWeight.w700,
        color: strongColor,
        height: headingHeight,
        letterSpacing: -0.3,
        isDisplay: true,
      ),
      displayMedium: buildStyle(
        size: 28,
        weight: FontWeight.w700,
        color: strongColor,
        height: headingHeight,
        letterSpacing: -0.2,
        isDisplay: true,
      ),
      displaySmall: buildStyle(
        size: 24,
        weight: FontWeight.w700,
        color: strongColor,
        height: headingHeight,
        isDisplay: true,
      ),
      headlineLarge: buildStyle(
        size: 24,
        weight: FontWeight.w700,
        color: strongColor,
        height: headingHeight,
        isDisplay: true,
      ),
      headlineMedium: buildStyle(
        size: 20,
        weight: FontWeight.w700,
        color: strongColor,
        height: headingHeight,
        isDisplay: true,
      ),
      headlineSmall: buildStyle(
        size: 18,
        weight: FontWeight.w600,
        color: strongColor,
        height: headingHeight,
        isDisplay: true,
      ),
      titleLarge: buildStyle(
        size: 18,
        weight: FontWeight.w700,
        color: strongColor,
        height: bodyHeight,
        isDisplay: true,
      ),
      titleMedium: buildStyle(
        size: 16,
        weight: FontWeight.w700,
        color: strongColor,
        height: bodyHeight,
      ),
      titleSmall: buildStyle(
        size: 14,
        weight: FontWeight.w700,
        color: textColor,
        height: bodyHeight,
      ),
      bodyLarge: buildStyle(
        size: 16,
        weight: FontWeight.w600,
        color: textColor,
        height: bodyHeight,
      ),
      bodyMedium: buildStyle(
        size: 14,
        weight: FontWeight.w600,
        color: textColor,
        height: bodyHeight,
      ),
      bodySmall: buildStyle(
        size: 12,
        weight: FontWeight.w600,
        color: mutedColor,
        height: bodyHeight,
      ),
      labelLarge: buildStyle(
        size: 15,
        weight: FontWeight.w700,
        color: strongColor,
        height: isUrdu ? urduLineHeight : 1.2,
        letterSpacing: 0.4,
        isDisplay: true,
      ),
      labelMedium: buildStyle(
        size: 13,
        weight: FontWeight.w700,
        color: textColor,
        height: isUrdu ? urduLineHeight : 1.2,
        letterSpacing: 0.3,
      ),
      labelSmall: buildStyle(
        size: 11,
        weight: FontWeight.w700,
        color: mutedColor,
        height: isUrdu ? urduLineHeight : 1.2,
        letterSpacing: 0.4,
      ),
    );
  }

  static String _normalizeCode(String langCode) {
    final trimmed = langCode.trim().toLowerCase();
    final separatorIndex = trimmed.indexOf(RegExp('[-_]'));
    if (separatorIndex > 0) {
      return trimmed.substring(0, separatorIndex);
    }
    return trimmed;
  }
}
