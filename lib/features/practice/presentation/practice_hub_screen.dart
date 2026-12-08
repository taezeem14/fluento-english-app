import 'dart:async';

import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/gamification/presentation/gamification_providers.dart';
import 'package:fluento/features/lesson/presentation/online_lesson_creator_sheet.dart';
import 'package:fluento/features/practice/presentation/practice_providers.dart';
import 'package:fluento/features/practice/presentation/srs_review_screen.dart';
import 'package:fluento/features/practice/presentation/words_collection_screen.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Practice Hub featuring Smart SM-2 Review, Mistakes Review, Listening &
/// Speaking drills, Words Collection, AI Tutor & Offline Translator quick tools,
/// and a 7-day SRS due forecast.
class PracticeHubScreen extends ConsumerWidget {
  const PracticeHubScreen({super.key});

  static String _smartReviewSubtitleFor(String langCode) {
    switch (SupportedLanguage.normalizeCode(langCode)) {
      case 'hi':
        return 'स्मार्ट रिव्यू से अपने अंग्रेज़ी शब्द मज़बूत करें।';
      case 'ar':
        return 'عزز مفرداتك الإنجليزية بالمراجعة الذكية المتباعدة.';
      case 'ps':
        return 'د هوښیارې بیاکتنې له لارې خپل لغتونه پیاوړي کړئ.';
      case 'bn':
        return 'স্মার্ট রিভিউয়ের মাধ্যমে আপনার ইংরেজি শব্দভান্ডার মজবুত করুন।';
      case 'ur':
      default:
        return 'سمارٹ ریویو کے ذریعے اپنے الفاظ مضبوط بنائیں۔';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final uiLang = ref.watch(effectiveUiLanguageProvider);
    final nativeLang = ref.watch(effectiveNativeLanguageProvider);
    final isUrduUi = uiLang == 'ur';

    final dueCards =
        ref.watch(dueSrsCardsProvider).valueOrNull ?? const <SrsCard>[];
    final allCards =
        ref.watch(allSrsCardsProvider).valueOrNull ?? const <SrsCard>[];
    final mistakes =
        ref.watch(mistakeExercisesProvider).valueOrNull ?? const [];
    final vocabList =
        ref.watch(vocabCollectionProvider).valueOrNull ??
        const <VocabCollectionEntry>[];
    final forecast =
        ref.watch(srsForecastProvider).valueOrNull ?? const <int, int>{};
    final outfit = ref.watch(equippedMascotOutfitProvider);

    final learnedCount = vocabList.where((v) => v.isLearned).length;

    void openDrill(String mode) {
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => SrsReviewScreen(mode: mode)),
        ),
      );
    }

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: Text(isUrduUi ? 'مشق مرکز' : 'Practice Hub')),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.md),
        children: <Widget>[
          // Smart Review Hero Card
          ExerciseCard(
            key: const Key('practice_smart_review_card'),
            backgroundColor: palette.primary.withValues(alpha: 0.09),
            borderColor: palette.primary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    MascotView(
                      mood: dueCards.isNotEmpty
                          ? MascotMood.thinking
                          : MascotMood.happy,
                      outfit: outfit,
                      size: 80,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            isUrduUi ? 'اسمارٹ دہرائی' : 'Smart Review (SM-2)',
                            style: textTheme.headlineSmall?.copyWith(
                              color: palette.textStrong,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            dueCards.isEmpty
                                ? 'All caught up! ${allCards.length} cards in memory deck.'
                                : '${dueCards.length} cards due for review right now',
                            style: textTheme.bodyMedium?.copyWith(
                              color: dueCards.isNotEmpty
                                  ? palette.primaryDark
                                  : palette.muted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          BidiText(
                            _smartReviewSubtitleFor(nativeLang),
                            languageCode: nativeLang,
                            style: AppTypography.forLanguage(
                              nativeLang,
                              fontSize: 13,
                              color: palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                ChunkyButton(
                  key: const Key('practice_start_smart_review_button'),
                  label: dueCards.isEmpty
                      ? 'PRACTICE DECK'
                      : 'START REVIEW (${dueCards.length} DUE)',
                  icon: Icons.psychology_rounded,
                  onPressed: () => openDrill(PracticeDrillModes.smart),
                ),
                const SizedBox(height: AppSpacing.xs),
                ChunkyButton(
                  key: const Key('practice_create_online_lesson_button'),
                  label: 'CREATE ONLINE TOPIC LESSON',
                  variant: ChunkyButtonVariant.secondary,
                  icon: Icons.cloud_download_rounded,
                  onPressed: () =>
                      unawaited(showOnlineLessonCreatorSheet(context)),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.md),

          // Mistakes Review Card
          ExerciseCard(
            key: const Key('practice_mistakes_card'),
            borderColor: mistakes.isNotEmpty
                ? palette.error.withValues(alpha: 0.55)
                : palette.border,
            child: Row(
              children: <Widget>[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.errorTint,
                    borderRadius: AppRadii.mdAll,
                  ),
                  child: SizedBox(
                    width: 52,
                    height: 52,
                    child: Icon(
                      Icons.build_circle_rounded,
                      color: palette.error,
                      size: 28,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        isUrduUi ? 'غلطیوں کی دہرائی' : 'Mistakes Review',
                        style: textTheme.titleMedium,
                      ),
                      Text(
                        mistakes.isEmpty
                            ? 'No recent mistakes — great accuracy!'
                            : '${mistakes.length} tricky exercises waiting',
                        style: textTheme.bodySmall?.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                ChunkyButton(
                  key: const Key('practice_start_mistakes_button'),
                  label: 'FIX',
                  isFullWidth: false,
                  minHeight: 48,
                  variant: mistakes.isNotEmpty
                      ? ChunkyButtonVariant.danger
                      : ChunkyButtonVariant.secondary,
                  onPressed: () => openDrill(PracticeDrillModes.mistakes),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.md),

          // Listening & Speaking Drills Row
          Row(
            children: <Widget>[
              Expanded(
                child: _DrillTileCard(
                  cardKey: const Key('practice_listening_card'),
                  icon: Icons.headphones_rounded,
                  color: palette.primary,
                  tint: palette.primary.withValues(alpha: 0.12),
                  title: isUrduUi ? 'سننے کی مشق' : 'Listening Drills',
                  subtitle: '5 audio cards',
                  onTap: () => openDrill(PracticeDrillModes.listening),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _DrillTileCard(
                  cardKey: const Key('practice_speaking_card'),
                  icon: Icons.mic_rounded,
                  color: palette.purple,
                  tint: palette.purple.withValues(alpha: 0.14),
                  title: isUrduUi ? 'بولنے کی مشق' : 'Speaking Drills',
                  subtitle: '5 speech prompts',
                  onTap: () => openDrill(PracticeDrillModes.speaking),
                ),
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.md),

          // Words Collection Entry Card
          ExerciseCard(
            key: const Key('practice_words_collection_card'),
            borderColor: palette.success.withValues(alpha: 0.5),
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const WordsCollectionScreen(),
                ),
              ),
              borderRadius: AppRadii.mdAll,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSpacing.minTapTarget,
                ),
                child: Row(
                  children: <Widget>[
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.successTint,
                        borderRadius: AppRadii.mdAll,
                      ),
                      child: SizedBox(
                        width: 52,
                        height: 52,
                        child: Icon(
                          Icons.menu_book_rounded,
                          color: palette.successDark,
                          size: 28,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            isUrduUi ? 'الفاظ کا ذخیرہ' : 'Words Collection',
                            style: textTheme.titleMedium,
                          ),
                          Text(
                            '${vocabList.length} total words • $learnedCount in SRS deck',
                            style: textTheme.bodySmall?.copyWith(
                              color: palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 18,
                      color: palette.muted,
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: AppSpacing.md),

          // AI Tutor & Offline Translator Quick Launch Tiles
          Row(
            children: <Widget>[
              Expanded(
                child: _DrillTileCard(
                  cardKey: const Key('practice_translator_tile'),
                  icon: Icons.translate_rounded,
                  color: palette.warningDark,
                  tint: palette.warningTint,
                  title: isUrduUi ? 'آف لائن مترجم' : 'Offline Translator',
                  subtitle:
                      '${SupportedLanguage.fromCode(nativeLang == 'en' ? 'ur' : nativeLang).englishName} ↔ English',
                  onTap: () => _showOfflineTranslatorSheet(context, ref),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _DrillTileCard(
                  cardKey: const Key('practice_ai_tutor_tile'),
                  icon: Icons.smart_toy_rounded,
                  color: palette.successDark,
                  tint: palette.successTint,
                  title: isUrduUi ? 'بولٹ استاد' : 'Bolt AI Tutor',
                  subtitle: 'Tips & coach',
                  onTap: () => _showBoltTutorSheet(context, ref),
                ),
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.lg),

          // 7-Day SRS Forecast Mini Preview
          ExerciseCard(
            key: const Key('practice_srs_forecast_card'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.calendar_view_week_rounded,
                      color: palette.primary,
                      size: 22,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      isUrduUi
                          ? 'آئندہ 7 دن کا شیڈول'
                          : '7-Day SRS Review Forecast',
                      style: textTheme.titleMedium,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _SevenDayForecastChart(forecast: forecast),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showOfflineTranslatorSheet(BuildContext context, WidgetRef ref) {
    unawaited(ref.read(gamificationActionsProvider).recordTranslatorUsed());
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const _OfflineTranslatorSheet(),
      ),
    );
  }

  void _showBoltTutorSheet(BuildContext context, WidgetRef ref) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final outfit = ref.read(equippedMascotOutfitProvider);

    unawaited(
      showModalBottomSheet<void>(
        context: context,
        builder: (sheetContext) {
          return Padding(
            padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    MascotView(
                      mood: MascotMood.happy,
                      outfit: outfit,
                      size: 64,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Bolt Offline Coach',
                            style: textTheme.headlineSmall,
                          ),
                          BidiText(
                            'انگریزی جملوں کی ترتیب: فاعل + فعل + مفعول',
                            languageCode: 'ur',
                            style: AppTypography.forLanguage(
                              'ur',
                              fontSize: 14,
                              color: palette.primaryDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                ExerciseCard(
                  backgroundColor: palette.surface,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Quick Study Strategy', style: textTheme.titleSmall),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        '1. Clear due SM-2 flashcards daily before starting new units.\n'
                        '2. Use 0.65x slow audio in Listening Drills for tricky words.\n'
                        '3. Speak phrases aloud to lock in pronunciation.',
                        style: textTheme.bodySmall?.copyWith(
                          color: palette.text,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                ChunkyButton(
                  label: 'GOT IT!',
                  onPressed: () => Navigator.of(sheetContext).pop(),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DrillTileCard extends StatelessWidget {
  const _DrillTileCard({
    required this.cardKey,
    required this.icon,
    required this.color,
    required this.tint,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Key cardKey;
  final IconData icon;
  final Color color;
  final Color tint;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      label: '$title, $subtitle',
      child: ExerciseCard(
        key: cardKey,
        padding: EdgeInsetsDirectional.zero,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.lgAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 118),
            child: Padding(
              padding: const EdgeInsetsDirectional.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: tint,
                      borderRadius: AppRadii.mdAll,
                    ),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(icon, color: color, size: 24),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(
                      color: palette.textStrong,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(color: palette.muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SevenDayForecastChart extends StatelessWidget {
  const _SevenDayForecastChart({required this.forecast});

  final Map<int, int> forecast;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    var maxCount = 1;
    for (var day = 0; day < 7; day++) {
      final count = forecast[day] ?? 0;
      if (count > maxCount) {
        maxCount = count;
      }
    }

    return SizedBox(
      height: 110,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          for (var day = 0; day < 7; day++) ...<Widget>[
            Expanded(
              child: _ForecastBar(
                label: day == 0 ? 'Now' : '+${day}d',
                count: forecast[day] ?? 0,
                maxCount: maxCount,
                isToday: day == 0,
                palette: palette,
                textTheme: textTheme,
              ),
            ),
            if (day < 6) const SizedBox(width: AppSpacing.xs),
          ],
        ],
      ),
    );
  }
}

class _ForecastBar extends StatelessWidget {
  const _ForecastBar({
    required this.label,
    required this.count,
    required this.maxCount,
    required this.isToday,
    required this.palette,
    required this.textTheme,
  });

  final String label;
  final int count;
  final int maxCount;
  final bool isToday;
  final FluentoPalette palette;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    final barHeight = count <= 0 ? 6.0 : 12.0 + (48.0 * (count / maxCount));
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: <Widget>[
        Text(
          '$count',
          style: textTheme.labelSmall?.copyWith(
            color: count > 0 ? palette.textStrong : palette.muted,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        DecoratedBox(
          decoration: BoxDecoration(
            color: count > 0
                ? (isToday ? palette.primary : palette.primaryLight)
                : palette.border,
            borderRadius: AppRadii.smAll,
          ),
          child: SizedBox(width: 24, height: barHeight),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(
            color: isToday ? palette.primaryDark : palette.muted,
          ),
        ),
      ],
    );
  }
}

class _OfflineTranslatorSheet extends ConsumerStatefulWidget {
  const _OfflineTranslatorSheet();

  @override
  ConsumerState<_OfflineTranslatorSheet> createState() =>
      _OfflineTranslatorSheetState();
}

class _OfflineTranslatorSheetState
    extends ConsumerState<_OfflineTranslatorSheet> {
  final TextEditingController _controller = TextEditingController();
  List<VocabItem> _vocabHits = const <VocabItem>[];
  List<Sentence> _sentenceHits = const <Sentence>[];
  bool _searching = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _vocabHits = const <VocabItem>[];
        _sentenceHits = const <Sentence>[];
      });
      return;
    }
    setState(() => _searching = true);
    final contentDao = ref.read(contentDaoProvider);
    final vocab = await contentDao.getVocabItems(query: trimmed);
    final sentences = await contentDao.searchSentences(trimmed, limit: 8);
    if (!mounted) {
      return;
    }
    setState(() {
      _vocabHits = vocab.take(6).toList();
      _sentenceHits = sentences;
      _searching = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final nativeLang = ref.watch(effectiveNativeLanguageProvider);
    final tts = ref.read(ttsServiceProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            MediaQuery.viewInsetsOf(context).bottom + AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Offline Urdu ↔ English Translator',
                style: textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _controller,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'Search an English or Urdu word/phrase...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _controller.text.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _controller.clear();
                            unawaited(_search(''));
                          },
                          icon: const Icon(Icons.clear_rounded),
                        )
                      : null,
                ),
                onChanged: (value) => unawaited(_search(value)),
              ),
              const SizedBox(height: AppSpacing.md),
              if (_searching)
                const LinearProgressIndicator()
              else
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    children: <Widget>[
                      if (_vocabHits.isEmpty && _sentenceHits.isEmpty)
                        Text(
                          _controller.text.trim().isEmpty
                              ? 'Type any word (e.g. hello, thanks, سلام) for instant offline lookup.'
                              : 'No matching words or sentences found offline.',
                          style: textTheme.bodyMedium?.copyWith(
                            color: palette.muted,
                          ),
                        ),
                      for (final v in _vocabHits) ...<Widget>[
                        ExerciseCard(
                          padding: const EdgeInsetsDirectional.all(
                            AppSpacing.sm,
                          ),
                          child: Row(
                            children: <Widget>[
                              Text(
                                v.imageAsset ?? '📘',
                                style: const TextStyle(fontSize: 26),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      '${v.word} ${v.phonetic}',
                                      style: textTheme.titleSmall,
                                    ),
                                    BidiText(
                                      L10nMap.resolve(
                                        v.translationsJson,
                                        nativeLang,
                                      ),
                                      languageCode: nativeLang,
                                      style: AppTypography.forLanguage(
                                        nativeLang,
                                        fontSize: 15,
                                        color: palette.primaryDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Listen',
                                onPressed: () => unawaited(tts.speak(v.word)),
                                icon: Icon(
                                  Icons.volume_up_rounded,
                                  color: palette.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                      ],
                      for (final s in _sentenceHits) ...<Widget>[
                        ExerciseCard(
                          padding: const EdgeInsetsDirectional.all(
                            AppSpacing.sm,
                          ),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      s.english,
                                      style: textTheme.bodyMedium,
                                    ),
                                    BidiText(
                                      L10nMap.resolve(
                                        s.translationsJson,
                                        nativeLang,
                                      ),
                                      languageCode: nativeLang,
                                      style: AppTypography.forLanguage(
                                        nativeLang,
                                        fontSize: 14,
                                        color: palette.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Listen',
                                onPressed: () =>
                                    unawaited(tts.speak(s.english)),
                                icon: Icon(
                                  Icons.volume_up_rounded,
                                  color: palette.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
