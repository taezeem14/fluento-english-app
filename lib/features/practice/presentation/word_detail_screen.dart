import 'dart:async';

import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/gamification/presentation/gamification_providers.dart';
import 'package:fluento/features/lesson/presentation/exercises/exercise_shared.dart';
import 'package:fluento/features/practice/presentation/practice_providers.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Detailed vocabulary card showing Bolt mascot, normal & slow TTS playback,
/// translations across supported native languages, POS/CEFR/frequency badges,
/// example sentence EN+UR with audio, and live SRS strength + "Mark Reviewed".
class WordDetailScreen extends ConsumerStatefulWidget {
  const WordDetailScreen({required this.vocabId, super.key});

  /// Identifier of the [VocabItem] to inspect.
  final String vocabId;

  @override
  ConsumerState<WordDetailScreen> createState() => _WordDetailScreenState();
}

class _WordDetailScreenState extends ConsumerState<WordDetailScreen> {
  late Future<List<VocabExampleSentence>> _examplesFuture;
  bool _markingReviewed = false;

  @override
  void initState() {
    super.initState();
    _examplesFuture = _loadExamples();
  }

  Future<List<VocabExampleSentence>> _loadExamples() async {
    final contentDao = ref.read(contentDaoProvider);
    final vocab = await contentDao.getVocabById(widget.vocabId);
    if (vocab == null) {
      return const <VocabExampleSentence>[];
    }
    return resolveExamplesForVocab(contentDao, vocab);
  }

  Future<void> _markReviewed(VocabItem vocab) async {
    if (_markingReviewed) {
      return;
    }
    setState(() => _markingReviewed = true);
    try {
      final updated = await ref
          .read(practiceActionsProvider)
          .reviewSrsCard('vocab', vocab.id, 4);
      if (!mounted) {
        return;
      }
      unawaited(ref.read(sfxServiceProvider).play(SfxType.correct));
      final days = updated?.intervalDays ?? 1;
      FluentoToast.show(
        context,
        message:
            'Marked reviewed! Next review in $days ${days == 1 ? 'day' : 'days'}.',
      );
    } finally {
      if (mounted) {
        setState(() => _markingReviewed = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final nativeLang = ref.watch(effectiveNativeLanguageProvider);
    final outfit = ref.watch(equippedMascotOutfitProvider);
    final tts = ref.read(ttsServiceProvider);

    final collectionAsync = ref.watch(vocabCollectionProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('Word Details')),
      body: collectionAsync.when(
        data: (entries) {
          VocabCollectionEntry? entry;
          for (final item in entries) {
            if (item.vocab.id == widget.vocabId) {
              entry = item;
              break;
            }
          }
          if (entry == null) {
            return const EmptyStateView(
              title: 'Word not found',
              subtitle: 'This vocabulary item is not in the installed pack.',
            );
          }

          final vocab = entry.vocab;
          final translationsMap = L10nMap.decodeJsonObject(
            vocab.translationsJson,
          );
          final srsCard = entry.srsCard;
          final nextReviewText = srsCard == null
              ? 'Not reviewed yet'
              : _formatDueDate(srsCard.dueAt);

          return ListView(
            padding: const EdgeInsetsDirectional.all(AppSpacing.md),
            children: <Widget>[
              // Hero Word Card with Bolt & Normal/Slow TTS
              ExerciseCard(
                borderColor: palette.primary.withValues(alpha: 0.45),
                child: Column(
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        MascotView(
                          mood: MascotMood.happy,
                          outfit: outfit,
                          size: 68,
                        ),
                        if ((vocab.imageAsset ?? '').isNotEmpty) ...<Widget>[
                          const SizedBox(width: AppSpacing.md),
                          Text(
                            vocab.imageAsset!,
                            style: const TextStyle(fontSize: 48),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      vocab.word,
                      textAlign: TextAlign.center,
                      style: AppTypography.forLanguage(
                        'en',
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: palette.textStrong,
                      ),
                    ),
                    if (vocab.phonetic.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        vocab.phonetic,
                        style: textTheme.titleMedium?.copyWith(
                          color: palette.primaryDark,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      alignment: WrapAlignment.center,
                      children: <Widget>[
                        _MetadataBadge(
                          label: vocab.pos,
                          color: palette.purpleDark,
                          bg: palette.purple.withValues(alpha: 0.14),
                        ),
                        _MetadataBadge(
                          label: 'CEFR ${vocab.cefr}',
                          color: palette.primaryDark,
                          bg: palette.primary.withValues(alpha: 0.14),
                        ),
                        if (vocab.frequencyRank > 0)
                          _MetadataBadge(
                            label: 'Rank #${vocab.frequencyRank}',
                            color: palette.warningDark,
                            bg: palette.warningTint,
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TtsAudioControls(text: vocab.word, ttsService: tts),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.md),

              // Native Translations Across Supported Languages
              ExerciseCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text('Translations', style: textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.sm),
                    for (final lang
                        in SupportedLanguage.nativeLanguages) ...<Widget>[
                      if (_extractLangText(translationsMap, lang.code)
                          case final text?) ...<Widget>[
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            bottom: AppSpacing.xs,
                          ),
                          child: Row(
                            children: <Widget>[
                              Text(
                                '${lang.flagEmoji} ${lang.englishName}',
                                style: textTheme.labelLarge?.copyWith(
                                  color: lang.code == nativeLang
                                      ? palette.primaryDark
                                      : palette.muted,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: BidiText(
                                  text,
                                  languageCode: lang.code,
                                  textAlign: TextAlign.end,
                                  style: AppTypography.forLanguage(
                                    lang.code,
                                    fontSize: lang.code == nativeLang ? 20 : 17,
                                    fontWeight: FontWeight.w700,
                                    color: palette.textStrong,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.md),

              // Example Sentence EN + UR with Audio
              FutureBuilder<List<VocabExampleSentence>>(
                future: _examplesFuture,
                builder: (context, snapshot) {
                  final examples =
                      snapshot.data ?? const <VocabExampleSentence>[];
                  if (examples.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      ExerciseCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text(
                              'Example Sentence',
                              style: textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            for (final ex in examples) ...<Widget>[
                              Text(
                                ex.english,
                                style: AppTypography.forLanguage(
                                  'en',
                                  fontWeight: FontWeight.w700,
                                  color: palette.textStrong,
                                ),
                              ),
                              if (ex
                                  .resolveTranslation(nativeLang)
                                  .isNotEmpty) ...<Widget>[
                                const SizedBox(height: AppSpacing.xxs),
                                BidiText(
                                  ex.resolveTranslation(nativeLang),
                                  languageCode: nativeLang,
                                  style: AppTypography.forLanguage(
                                    nativeLang,
                                    fontSize: 15,
                                    color: palette.muted,
                                  ),
                                ),
                              ],
                              const SizedBox(height: AppSpacing.sm),
                              TtsAudioControls(
                                text: ex.english,
                                ttsService: tts,
                                compact: true,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                  );
                },
              ),

              // SRS Strength & Mark Reviewed Card
              ExerciseCard(
                backgroundColor: palette.surface,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.psychology_rounded,
                          color: palette.primary,
                          size: 22,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            'Spaced Repetition (SM-2)',
                            style: textTheme.titleMedium,
                          ),
                        ),
                        Text(
                          '${(entry.strength * 100).round()}% strength',
                          style: textTheme.labelLarge?.copyWith(
                            color: palette.primaryDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    FluentoProgressBar(
                      value: entry.strength,
                      height: 12,
                      fillColor: entry.strength >= 0.75
                          ? palette.success
                          : palette.primary,
                      semanticsLabel:
                          'Memory strength ${(entry.strength * 100).round()}%',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Next review due: $nextReviewText'
                      '${srsCard != null ? ' • Interval ${srsCard.intervalDays}d • Reps ${srsCard.repetitions}' : ''}',
                      key: const Key('word_srs_due_label'),
                      style: textTheme.bodySmall?.copyWith(
                        color: palette.muted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    ChunkyButton(
                      key: const Key('word_mark_reviewed_button'),
                      label: 'MARK REVIEWED',
                      icon: Icons.check_circle_rounded,
                      variant: ChunkyButtonVariant.success,
                      isLoading: _markingReviewed,
                      onPressed: () => unawaited(_markReviewed(vocab)),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
        loading: () => const Padding(
          padding: EdgeInsetsDirectional.all(AppSpacing.md),
          child: SkeletonBox(height: 220),
        ),
        error: (err, _) => EmptyStateView(
          title: 'Could not load word details',
          subtitle: '$err',
        ),
      ),
    );
  }

  static String? _extractLangText(Map<String, Object?> map, String langCode) {
    final raw = map[langCode]?.toString().trim();
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return raw;
  }

  static String _formatDueDate(DateTime dueUtc) {
    final local = dueUtc.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(local.year, local.month, local.day);
    final diff = dueDay.difference(today).inDays;
    if (diff <= 0) {
      return 'Due now';
    }
    if (diff == 1) {
      return 'Tomorrow';
    }
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
  }
}

class _MetadataBadge extends StatelessWidget {
  const _MetadataBadge({
    required this.label,
    required this.color,
    required this.bg,
  });

  final String label;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: bg, borderRadius: AppRadii.pillAll),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 4,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
