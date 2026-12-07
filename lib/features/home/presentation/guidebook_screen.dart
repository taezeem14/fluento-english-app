import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Displays a curriculum unit's multilingual grammar guidebook (rendered with
/// structured headings and bullet points in both the learner's native language
/// and English) plus key vocabulary cards from that unit.
class GuidebookScreen extends ConsumerStatefulWidget {
  const GuidebookScreen({required this.unitId, super.key});

  /// Identifier of the unit whose guidebook is being viewed.
  final String unitId;

  @override
  ConsumerState<GuidebookScreen> createState() => _GuidebookScreenState();
}

class _GuidebookScreenState extends ConsumerState<GuidebookScreen> {
  late Future<_GuidebookData> _dataFuture;

  @override
  void initState() {
    super.initState();
    _dataFuture = _loadGuidebook();
  }

  Future<_GuidebookData> _loadGuidebook() async {
    final contentDao = ref.read(contentDaoProvider);
    final unit = await contentDao.getUnitById(widget.unitId);
    final skills = await contentDao.getSkillsForUnit(widget.unitId);
    final vocab = await contentDao.getVocabItems(unitId: widget.unitId);
    return _GuidebookData(
      unit: unit,
      skills: skills,
      vocab: vocab.take(24).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final uiLang = ref.watch(effectiveUiLanguageProvider);
    final nativeLang = ref.watch(effectiveNativeLanguageProvider);
    final nativeInfo = SupportedLanguage.fromCode(nativeLang);

    return FutureBuilder<_GuidebookData>(
      future: _dataFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Scaffold(
            backgroundColor: palette.background,
            appBar: AppBar(title: const Text('Guidebook')),
            body: const Padding(
              padding: EdgeInsetsDirectional.all(AppSpacing.md),
              child: Column(
                children: <Widget>[
                  SkeletonBox(height: 120),
                  SizedBox(height: AppSpacing.md),
                  SkeletonBox(height: 180),
                ],
              ),
            ),
          );
        }

        final data = snapshot.data;
        final unit = data?.unit;
        if (unit == null) {
          return Scaffold(
            backgroundColor: palette.background,
            appBar: AppBar(title: const Text('Guidebook')),
            body: const EmptyStateView(
              title: 'Unit not found',
              subtitle: 'Return to the learning path and select a unit.',
            ),
          );
        }

        final accent = L10nMap.parseHexColor(unit.accentColorHex);
        final accentDark = L10nMap.darkenColor(accent);
        final unitTitle = L10nMap.resolve(
          unit.titleJson,
          uiLang,
          fallback: 'Unit ${unit.orderIndex + 1}',
        );
        final unitSubtitle = L10nMap.resolve(unit.subtitleJson, uiLang);
        final nativeGuideText = L10nMap.resolve(unit.guidebookJson, nativeLang);
        final englishGuideText = L10nMap.resolve(unit.guidebookJson, 'en');
        final textTheme = Theme.of(context).textTheme;

        return Scaffold(
          backgroundColor: palette.background,
          appBar: AppBar(
            backgroundColor: accent,
            foregroundColor: Colors.white,
            title: Text(
              'Unit ${unit.orderIndex + 1} Guidebook',
              style: textTheme.titleLarge?.copyWith(color: Colors.white),
            ),
          ),
          body: ListView(
            padding: const EdgeInsetsDirectional.all(AppSpacing.md),
            children: <Widget>[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: AppRadii.lgAll,
                  boxShadow: <BoxShadow>[
                    BoxShadow(color: accentDark, offset: const Offset(0, 4)),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.all(AppSpacing.md),
                  child: Row(
                    children: <Widget>[
                      const MascotView(outfit: MascotOutfit.scholar, size: 72),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'UNIT ${unit.orderIndex + 1} • ${unit.cefr}',
                              style: textTheme.labelSmall?.copyWith(
                                color: Colors.white.withValues(alpha: 0.9),
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 2),
                            BidiText(
                              unitTitle,
                              languageCode: uiLang,
                              style: textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            BidiText(
                              unitSubtitle,
                              languageCode: uiLang,
                              style: textTheme.bodySmall?.copyWith(
                                color: Colors.white.withValues(alpha: 0.92),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (nativeLang != 'en' && nativeGuideText.isNotEmpty) ...<Widget>[
                _GuidebookSectionCard(
                  badge: '${nativeInfo.flagEmoji} ${nativeInfo.nativeName}',
                  content: nativeGuideText,
                  languageCode: nativeLang,
                  accent: accent,
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              if (englishGuideText.isNotEmpty) ...<Widget>[
                _GuidebookSectionCard(
                  badge: '🇬🇧 English Grammar Notes',
                  content: englishGuideText,
                  languageCode: 'en',
                  accent: accent,
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              if (data!.skills.isNotEmpty) ...<Widget>[
                Text('Skills in this Unit', style: textTheme.headlineSmall),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: <Widget>[
                    for (final skill in data.skills)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: AppRadii.pillAll,
                          border: Border.all(color: palette.border, width: 1.5),
                        ),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          child: BidiText(
                            L10nMap.resolve(skill.titleJson, uiLang),
                            languageCode: uiLang,
                            style: textTheme.labelMedium,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              Text('Key Vocabulary', style: textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.xs),
              if (data.vocab.isEmpty)
                ExerciseCard(
                  child: Text(
                    'Vocabulary cards for this unit will appear here once '
                    'seeded.',
                    style: textTheme.bodyMedium?.copyWith(color: palette.muted),
                  ),
                )
              else
                for (final item in data.vocab) ...<Widget>[
                  _GuidebookVocabCard(item: item, nativeLang: nativeLang),
                  const SizedBox(height: AppSpacing.xs),
                ],
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        );
      },
    );
  }
}

class _GuidebookSectionCard extends StatelessWidget {
  const _GuidebookSectionCard({
    required this.badge,
    required this.content,
    required this.languageCode,
    required this.accent,
  });

  final String badge;
  final String content;
  final String languageCode;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final lines = content
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    return ExerciseCard(
      borderColor: accent.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: AppRadii.pillAll,
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xxs,
                ),
                child: Text(
                  badge,
                  style: textTheme.labelMedium?.copyWith(
                    color: L10nMap.darkenColor(accent, 0.2),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Directionality(
            textDirection: AppTypography.textDirectionFor(languageCode),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final line in lines) ...<Widget>[
                  _buildLine(context, line, palette),
                  const SizedBox(height: AppSpacing.xs),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLine(BuildContext context, String line, FluentoPalette palette) {
    if (line.startsWith('###')) {
      final heading = line.replaceFirst(RegExp(r'^#+\s*'), '');
      return Text(
        heading,
        style: AppTypography.forLanguage(
          languageCode,
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: palette.textStrong,
        ),
      );
    }

    final isBullet = line.startsWith('- ') || line.startsWith('• ');
    final cleanText = isBullet ? line.substring(2).trim() : line;
    final baseStyle = AppTypography.forLanguage(
      languageCode,
      fontSize: 15,
      color: palette.text,
    );

    final richText = Text.rich(
      TextSpan(
        style: baseStyle,
        children: _parseInlineSpans(cleanText, baseStyle, palette),
      ),
    );

    if (!isBullet) {
      return richText;
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.only(top: 8, end: AppSpacing.xs),
          child: DecoratedBox(
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
            child: const SizedBox(width: 7, height: 7),
          ),
        ),
        Expanded(child: richText),
      ],
    );
  }

  List<InlineSpan> _parseInlineSpans(
    String input,
    TextStyle baseStyle,
    FluentoPalette palette,
  ) {
    final pattern = RegExp(r'\*\*([^*]+)\*\*|`([^`]+)`');
    final spans = <InlineSpan>[];
    var lastEnd = 0;

    for (final match in pattern.allMatches(input)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: input.substring(lastEnd, match.start)));
      }
      final boldText = match.group(1);
      final codeText = match.group(2);
      if (boldText != null) {
        spans.add(
          TextSpan(
            text: boldText,
            style: baseStyle.copyWith(
              fontWeight: FontWeight.w800,
              color: palette.textStrong,
            ),
          ),
        );
      } else if (codeText != null) {
        spans.add(
          TextSpan(
            text: ' $codeText ',
            style: baseStyle.copyWith(
              fontWeight: FontWeight.w800,
              color: palette.primaryDark,
              backgroundColor: palette.primary.withValues(alpha: 0.12),
            ),
          ),
        );
      }
      lastEnd = match.end;
    }

    if (lastEnd < input.length) {
      spans.add(TextSpan(text: input.substring(lastEnd)));
    }
    return spans;
  }
}

class _GuidebookVocabCard extends StatelessWidget {
  const _GuidebookVocabCard({required this.item, required this.nativeLang});

  final VocabItem item;
  final String nativeLang;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final translation = L10nMap.resolve(item.translationsJson, nativeLang);
    final exampleMap = L10nMap.decodeJsonObject(item.exampleIdsJson);
    final exampleEn = exampleMap['en'] is String
        ? exampleMap['en']! as String
        : null;
    final exampleNative = exampleMap[nativeLang] is String
        ? exampleMap[nativeLang]! as String
        : (exampleMap['ur'] is String ? exampleMap['ur']! as String : null);

    return ExerciseCard(
      padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (item.imageAsset != null &&
                  item.imageAsset!.isNotEmpty) ...<Widget>[
                Text(item.imageAsset!, style: const TextStyle(fontSize: 26)),
                const SizedBox(width: AppSpacing.sm),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            item.word,
                            style: textTheme.titleMedium?.copyWith(
                              color: palette.textStrong,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: AppRadii.pillAll,
                            border: Border.all(color: palette.border),
                          ),
                          child: Padding(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: AppSpacing.xs,
                              vertical: 1,
                            ),
                            child: Text(
                              item.pos,
                              style: textTheme.labelSmall?.copyWith(
                                color: palette.muted,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (item.phonetic.isNotEmpty)
                      Text(
                        item.phonetic,
                        style: textTheme.bodySmall?.copyWith(
                          color: palette.muted,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              BidiText(
                translation,
                languageCode: nativeLang,
                style: AppTypography.forLanguage(
                  nativeLang,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: palette.primaryDark,
                ),
              ),
            ],
          ),
          if (exampleEn != null && exampleEn.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Divider(height: 1, color: palette.border),
            const SizedBox(height: AppSpacing.xs),
            Text(
              exampleEn,
              style: textTheme.bodySmall?.copyWith(color: palette.text),
            ),
            if (exampleNative != null && exampleNative.isNotEmpty)
              BidiText(
                exampleNative,
                languageCode: nativeLang,
                style: AppTypography.forLanguage(
                  nativeLang,
                  fontSize: 13,
                  color: palette.muted,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _GuidebookData {
  const _GuidebookData({
    required this.unit,
    required this.skills,
    required this.vocab,
  });

  final Unit? unit;
  final List<Skill> skills;
  final List<VocabItem> vocab;
}
