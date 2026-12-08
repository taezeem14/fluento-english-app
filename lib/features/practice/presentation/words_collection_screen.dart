import 'dart:async';

import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/practice/presentation/practice_providers.dart';
import 'package:fluento/features/practice/presentation/word_detail_screen.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Filter options for mastery state in [WordsCollectionScreen].
enum _MasteryFilter { all, learned, due, mastered, isNew }

/// Searchable, filterable vocabulary browser joining seeded [VocabItems] with
/// SM-2 SRS memory strength and offline TTS pronunciation.
class WordsCollectionScreen extends ConsumerStatefulWidget {
  const WordsCollectionScreen({super.key});

  @override
  ConsumerState<WordsCollectionScreen> createState() =>
      _WordsCollectionScreenState();
}

class _WordsCollectionScreenState extends ConsumerState<WordsCollectionScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String _selectedCefr = 'All';
  _MasteryFilter _masteryFilter = _MasteryFilter.all;

  static const List<String> _cefrOptions = <String>[
    'All',
    'A1',
    'A2',
    'B1',
    'B2',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final uiLang = ref.watch(effectiveUiLanguageProvider);
    final nativeLang = ref.watch(effectiveNativeLanguageProvider);
    final isUrduUi = uiLang == 'ur';

    final collectionAsync = ref.watch(vocabCollectionProvider);
    final tts = ref.read(ttsServiceProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: Text(isUrduUi ? 'الفاظ کا ذخیرہ' : 'Words Collection'),
      ),
      body: collectionAsync.when(
        data: (entries) {
          final lowerQuery = _query.trim().toLowerCase();
          final filtered = entries.where((entry) {
            if (_selectedCefr != 'All' &&
                entry.vocab.cefr.toUpperCase() != _selectedCefr) {
              return false;
            }
            switch (_masteryFilter) {
              case _MasteryFilter.all:
                break;
              case _MasteryFilter.learned:
                if (!entry.isLearned) {
                  return false;
                }
              case _MasteryFilter.due:
                if (!entry.isDue) {
                  return false;
                }
              case _MasteryFilter.mastered:
                if (entry.mastery != VocabMasteryStatus.mastered) {
                  return false;
                }
              case _MasteryFilter.isNew:
                if (entry.isLearned) {
                  return false;
                }
            }
            if (lowerQuery.isNotEmpty) {
              final wordMatches = entry.vocab.word.toLowerCase().contains(
                lowerQuery,
              );
              final nativeTranslation = L10nMap.resolve(
                entry.vocab.translationsJson,
                nativeLang,
              ).toLowerCase();
              final jsonMatches = entry.vocab.translationsJson
                  .toLowerCase()
                  .contains(lowerQuery);
              if (!wordMatches &&
                  !nativeTranslation.contains(lowerQuery) &&
                  !jsonMatches) {
                return false;
              }
            }
            return true;
          }).toList();

          return CustomScrollView(
            slivers: <Widget>[
              SliverPadding(
                padding: const EdgeInsetsDirectional.all(AppSpacing.md),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      // Search Field
                      Semantics(
                        textField: true,
                        label: 'Search vocabulary words',
                        child: TextField(
                          key: const Key('words_search_field'),
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: 'Search English or Urdu word...',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _query.isNotEmpty
                                ? IconButton(
                                    tooltip: 'Clear search',
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _query = '');
                                    },
                                    icon: const Icon(Icons.clear_rounded),
                                  )
                                : null,
                          ),
                          onChanged: (value) => setState(() => _query = value),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // CEFR Filter Chips
                      SizedBox(
                        height: 44,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: <Widget>[
                            for (final cefr in _cefrOptions) ...<Widget>[
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  end: AppSpacing.xs,
                                ),
                                child: FilterChip(
                                  key: Key('words_cefr_filter_$cefr'),
                                  label: Text(cefr),
                                  selected: _selectedCefr == cefr,
                                  onSelected: (_) =>
                                      setState(() => _selectedCefr = cefr),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),

                      // Mastery Filter Chips
                      SizedBox(
                        height: 44,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: <Widget>[
                            for (final m in _MasteryFilter.values) ...<Widget>[
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  end: AppSpacing.xs,
                                ),
                                child: FilterChip(
                                  key: Key('words_mastery_filter_${m.name}'),
                                  label: Text(_masteryLabel(m)),
                                  selected: _masteryFilter == m,
                                  onSelected: (_) =>
                                      setState(() => _masteryFilter = m),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '${filtered.length} words shown',
                        style: textTheme.labelMedium?.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              if (filtered.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyStateView(
                    title: 'No matching words',
                    subtitle:
                        'Try clearing a filter or searching another word.',
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.xl,
                  ),
                  sliver: SliverList.builder(
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final entry = filtered[index];
                      final vocab = entry.vocab;
                      final translation = L10nMap.resolve(
                        vocab.translationsJson,
                        nativeLang,
                      );

                      return Padding(
                        padding: const EdgeInsetsDirectional.only(
                          bottom: AppSpacing.sm,
                        ),
                        child: Semantics(
                          button: true,
                          label:
                              '${vocab.word}, $translation, CEFR ${vocab.cefr}',
                          child: ExerciseCard(
                            key: Key('vocab_row_${vocab.id}'),
                            padding: EdgeInsetsDirectional.zero,
                            borderColor: entry.isDue
                                ? palette.warningDark
                                : entry.isLearned
                                ? palette.primary.withValues(alpha: 0.45)
                                : palette.border,
                            child: InkWell(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      WordDetailScreen(vocabId: vocab.id),
                                ),
                              ),
                              borderRadius: AppRadii.lgAll,
                              child: Padding(
                                padding: const EdgeInsetsDirectional.all(
                                  AppSpacing.md,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Text(
                                          vocab.imageAsset ?? '📘',
                                          style: const TextStyle(fontSize: 30),
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Row(
                                                children: <Widget>[
                                                  Flexible(
                                                    child: Text(
                                                      vocab.word,
                                                      style: textTheme
                                                          .titleMedium
                                                          ?.copyWith(
                                                            color: palette
                                                                .textStrong,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                          ),
                                                    ),
                                                  ),
                                                  const SizedBox(
                                                    width: AppSpacing.xs,
                                                  ),
                                                  DecoratedBox(
                                                    decoration: BoxDecoration(
                                                      color: palette.surface,
                                                      borderRadius:
                                                          AppRadii.pillAll,
                                                      border: Border.all(
                                                        color: palette.border,
                                                      ),
                                                    ),
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsetsDirectional.symmetric(
                                                            horizontal:
                                                                AppSpacing.xs,
                                                            vertical: 1,
                                                          ),
                                                      child: Text(
                                                        vocab.cefr,
                                                        style: textTheme
                                                            .labelSmall
                                                            ?.copyWith(
                                                              color: palette
                                                                  .primaryDark,
                                                            ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              if (vocab
                                                  .phonetic
                                                  .isNotEmpty) ...<Widget>[
                                                Text(
                                                  vocab.phonetic,
                                                  style: textTheme.bodySmall
                                                      ?.copyWith(
                                                        color: palette.muted,
                                                      ),
                                                ),
                                              ],
                                              if (translation
                                                  .isNotEmpty) ...<Widget>[
                                                BidiText(
                                                  translation,
                                                  languageCode: nativeLang,
                                                  style:
                                                      AppTypography.forLanguage(
                                                        nativeLang,
                                                        color:
                                                            palette.primaryDark,
                                                      ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          key: Key('vocab_tts_${vocab.id}'),
                                          tooltip: 'Listen to ${vocab.word}',
                                          onPressed: () =>
                                              unawaited(tts.speak(vocab.word)),
                                          icon: Icon(
                                            Icons.volume_up_rounded,
                                            color: palette.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: FluentoProgressBar(
                                            value: entry.strength,
                                            height: 8,
                                            fillColor: entry.strength >= 0.75
                                                ? palette.success
                                                : entry.strength > 0
                                                ? palette.primary
                                                : palette.muted,
                                            semanticsLabel:
                                                'Memory strength ${(entry.strength * 100).round()}%',
                                          ),
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        Text(
                                          entry.isLearned
                                              ? '${(entry.strength * 100).round()}%'
                                              : 'New',
                                          style: textTheme.labelSmall?.copyWith(
                                            color: palette.muted,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          );
        },
        loading: () => ListView(
          padding: const EdgeInsetsDirectional.all(AppSpacing.md),
          children: const <Widget>[
            SkeletonBox(height: 52),
            SizedBox(height: AppSpacing.md),
            SkeletonBox(height: 96),
            SizedBox(height: AppSpacing.sm),
            SkeletonBox(height: 96),
          ],
        ),
        error: (err, _) => EmptyStateView(
          title: 'Could not load vocabulary',
          subtitle: '$err',
        ),
      ),
    );
  }

  static String _masteryLabel(_MasteryFilter filter) {
    switch (filter) {
      case _MasteryFilter.all:
        return 'All';
      case _MasteryFilter.learned:
        return 'Learned';
      case _MasteryFilter.due:
        return 'Due';
      case _MasteryFilter.mastered:
        return 'Mastered';
      case _MasteryFilter.isNew:
        return 'New';
    }
  }
}
