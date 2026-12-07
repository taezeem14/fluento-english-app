import 'dart:convert';

import 'package:flutter/services.dart';

/// Local feature flags loaded from `assets/config/feature_flags.json`.
class FeatureFlags {
  const FeatureFlags({
    this.aiTutorTier2Byok = true,
    this.aiTutorTier3OnDeviceLlm = false,
    this.offlineTranslator = true,
    this.onlineDictionaryCache = true,
    this.qrProgressShare = true,
    this.weekendAmulet = true,
    this.speedBonusXp = true,
    this.designSystemGalleryInSettings = true,
    this.speakingExercises = true,
    this.multiProfile = true,
  });

  factory FeatureFlags.fromJson(Map<String, dynamic> json) {
    return FeatureFlags(
      aiTutorTier2Byok: json['aiTutorTier2Byok'] as bool? ?? true,
      aiTutorTier3OnDeviceLlm:
          json['aiTutorTier3OnDeviceLlm'] as bool? ?? false,
      offlineTranslator: json['offlineTranslator'] as bool? ?? true,
      onlineDictionaryCache: json['onlineDictionaryCache'] as bool? ?? true,
      qrProgressShare: json['qrProgressShare'] as bool? ?? true,
      weekendAmulet: json['weekendAmulet'] as bool? ?? true,
      speedBonusXp: json['speedBonusXp'] as bool? ?? true,
      designSystemGalleryInSettings:
          json['designSystemGalleryInSettings'] as bool? ?? true,
      speakingExercises: json['speakingExercises'] as bool? ?? true,
      multiProfile: json['multiProfile'] as bool? ?? true,
    );
  }

  final bool aiTutorTier2Byok;
  final bool aiTutorTier3OnDeviceLlm;
  final bool offlineTranslator;
  final bool onlineDictionaryCache;
  final bool qrProgressShare;
  final bool weekendAmulet;
  final bool speedBonusXp;
  final bool designSystemGalleryInSettings;
  final bool speakingExercises;
  final bool multiProfile;

  static Future<FeatureFlags> load() async {
    try {
      final raw = await rootBundle.loadString(
        'assets/config/feature_flags.json',
      );
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return FeatureFlags.fromJson(map);
    } on Object {
      return const FeatureFlags();
    }
  }
}
