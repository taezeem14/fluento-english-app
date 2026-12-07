import 'dart:convert';
import 'dart:ui';

/// Languages supported by Fluento for native instruction and UI localization.
enum SupportedLanguage {
  ur(
    code: 'ur',
    englishName: 'Urdu',
    nativeName: 'اردو',
    isRtl: true,
    flagEmoji: '🇵🇰',
  ),
  hi(
    code: 'hi',
    englishName: 'Hindi',
    nativeName: 'हिन्दी',
    isRtl: false,
    flagEmoji: '🇮🇳',
  ),
  ar(
    code: 'ar',
    englishName: 'Arabic',
    nativeName: 'العربية',
    isRtl: true,
    flagEmoji: '🇸🇦',
  ),
  ps(
    code: 'ps',
    englishName: 'Pashto',
    nativeName: 'پښتو',
    isRtl: true,
    flagEmoji: '🇦🇫',
  ),
  bn(
    code: 'bn',
    englishName: 'Bengali',
    nativeName: 'বাংলা',
    isRtl: false,
    flagEmoji: '🇧🇩',
  ),
  en(
    code: 'en',
    englishName: 'English',
    nativeName: 'English',
    isRtl: false,
    flagEmoji: '🇬🇧',
  );

  const SupportedLanguage({
    required this.code,
    required this.englishName,
    required this.nativeName,
    required this.isRtl,
    required this.flagEmoji,
  });

  /// ISO 639-1 two-letter language code.
  final String code;

  /// English display name for the language.
  final String englishName;

  /// Endonym rendered in the language's native script.
  final String nativeName;

  /// Whether the language uses right-to-left script layout.
  final bool isRtl;

  /// Representative flag emoji for quick visual scanning.
  final String flagEmoji;

  /// Native learner languages offered during onboarding (Urdu featured first).
  static const List<SupportedLanguage> nativeLanguages = <SupportedLanguage>[
    SupportedLanguage.ur,
    SupportedLanguage.hi,
    SupportedLanguage.ar,
    SupportedLanguage.ps,
    SupportedLanguage.bn,
  ];

  /// Text direction corresponding to [isRtl].
  TextDirection get textDirection =>
      isRtl ? TextDirection.rtl : TextDirection.ltr;

  /// Resolves a [SupportedLanguage] from a raw locale or language [code].
  ///
  /// Handles region-suffixed tags such as `ur_PK` or `en-US` and defaults to
  /// [SupportedLanguage.en] for unrecognized codes.
  static SupportedLanguage fromCode(String code) {
    final normalized = normalizeCode(code);
    for (final lang in SupportedLanguage.values) {
      if (lang.code == normalized) {
        return lang;
      }
    }
    return SupportedLanguage.en;
  }

  /// Normalizes a raw language or locale tag to its lowercase base code.
  static String normalizeCode(String code) {
    final trimmed = code.trim().toLowerCase();
    final sepIndex = trimmed.indexOf(RegExp('[-_]'));
    if (sepIndex > 0) {
      return trimmed.substring(0, sepIndex);
    }
    return trimmed;
  }
}

/// Safe JSON localization resolver for multilingual content pack strings.
abstract final class L10nMap {
  /// Decodes a JSON localization map [jsonStr] and returns the best string for
  /// [langCode], falling back through `langCode -> 'ur' -> 'en' -> first ->
  /// [fallback]`.
  static String resolve(
    String jsonStr,
    String langCode, {
    String fallback = '',
  }) {
    final trimmed = jsonStr.trim();
    if (trimmed.isEmpty) {
      return fallback;
    }

    if (!trimmed.startsWith('{')) {
      return trimmed;
    }

    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map<Object?, Object?>) {
        final typedMap = <String, dynamic>{
          for (final entry in decoded.entries)
            entry.key.toString(): entry.value,
        };
        return resolveMap(typedMap, langCode, fallback: fallback);
      }
      if (decoded is String && decoded.trim().isNotEmpty) {
        return decoded.trim();
      }
    } on FormatException {
      return fallback.isNotEmpty ? fallback : trimmed;
    }

    return fallback;
  }

  /// Resolves the best localized string from [map] using the priority order:
  /// `[langCode] -> 'ur' -> 'en' -> first non-empty value -> [fallback]`.
  static String resolveMap(
    Map<String, dynamic> map,
    String langCode, {
    String fallback = '',
  }) {
    if (map.isEmpty) {
      return fallback;
    }

    final normalized = SupportedLanguage.normalizeCode(langCode);
    final priority = <String>[normalized, 'ur', 'en'];

    for (final key in priority) {
      final value = _extractNonEmptyString(map[key]);
      if (value != null) {
        return value;
      }
    }

    for (final entry in map.entries) {
      final value = _extractNonEmptyString(entry.value);
      if (value != null) {
        return value;
      }
    }

    return fallback;
  }

  /// Decodes a JSON object safely into a `Map<String, Object?>`, returning an
  /// empty map if [jsonStr] is invalid or not a JSON object.
  static Map<String, Object?> decodeJsonObject(String jsonStr) {
    final trimmed = jsonStr.trim();
    if (trimmed.isEmpty || !trimmed.startsWith('{')) {
      return const <String, Object?>{};
    }
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map<Object?, Object?>) {
        return <String, Object?>{
          for (final entry in decoded.entries)
            entry.key.toString(): entry.value,
        };
      }
    } on FormatException {
      return const <String, Object?>{};
    }
    return const <String, Object?>{};
  }

  /// Decodes a JSON array safely into a `List<Object?>`.
  static List<Object?> decodeJsonList(String jsonStr) {
    final trimmed = jsonStr.trim();
    if (trimmed.isEmpty || !trimmed.startsWith('[')) {
      return const <Object?>[];
    }
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is List<Object?>) {
        return decoded;
      }
    } on FormatException {
      return const <Object?>[];
    }
    return const <Object?>[];
  }

  /// Parses a `#RRGGBB` or `#AARRGGBB` hex string into a [Color].
  static Color parseHexColor(
    String hex, {
    Color fallback = const Color(0xFF1CB0F6),
  }) {
    final cleaned = hex.trim().replaceFirst('#', '');
    if (cleaned.length == 6) {
      final value = int.tryParse('FF$cleaned', radix: 16);
      if (value != null) {
        return Color(value);
      }
    } else if (cleaned.length == 8) {
      final value = int.tryParse(cleaned, radix: 16);
      if (value != null) {
        return Color(value);
      }
    }
    return fallback;
  }

  /// Returns a darker shade of [color] suitable for 3D bottom lip shadows.
  static Color darkenColor(Color color, [double amount = 0.16]) {
    final factor = (1 - amount).clamp(0.0, 1.0);
    return Color.from(
      alpha: color.a,
      red: (color.r * factor).clamp(0.0, 1.0),
      green: (color.g * factor).clamp(0.0, 1.0),
      blue: (color.b * factor).clamp(0.0, 1.0),
    );
  }

  static String? _extractNonEmptyString(Object? value) {
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isNotEmpty) {
        return trimmed;
      }
    }
    return null;
  }
}
