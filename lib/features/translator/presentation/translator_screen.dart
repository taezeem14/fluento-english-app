import 'dart:async';

import 'package:fluento/core/audio/audio.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:fluento/features/translator/data/dictionary_and_translator_repository.dart';
import 'package:fluento/features/translator/domain/offline_translation_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;

/// Offline Translator (`en <-> ur / hi / ar / ps / bn`) and Local SQLite
/// Dictionary with optional cached online English definitions.
class TranslatorScreen extends ConsumerStatefulWidget {
  const TranslatorScreen({this.initialTabIndex = 0, super.key});

  /// `0` opens the Offline Translator tab; `1` opens the Dictionary tab.
  final int initialTabIndex;

  @override
  ConsumerState<TranslatorScreen> createState() => _TranslatorScreenState();
}

class _TranslatorScreenState extends ConsumerState<TranslatorScreen> {
  static const List<String> _englishSamples = <String>[
    'Good morning, how are you today?',
    'book',
    'Where is the nearest book shop?',
    'Thank you very much',
  ];

  static const Map<String, List<String>> _nativeSamples =
      <String, List<String>>{
        'ur': <String>['سلام', 'پانی', 'کتاب', 'میں لاہور سے ہوں۔'],
        'hi': <String>['नमस्ते', 'पानी', 'किताब', 'धन्यवाद'],
        'ar': <String>['مرحباً', 'ماء', 'كتاب', 'شكراً'],
        'ps': <String>['سلام', 'اوبه', 'کتاب', 'مننه'],
        'bn': <String>['হ্যালো', 'পানি', 'বই', 'ধন্যবাদ'],
      };

  static const List<String> _dictionarySamples = <String>[
    'hello',
    'book',
    'water',
    'کتاب',
  ];

  late int _activeTab;
  late TextEditingController _translatorController;
  late TextEditingController _dictionaryController;

  String _nativeLang = 'ur';
  bool _isEnglishToNative = true;
  bool _hasInitializedNativeLang = false;

  List<TranslationMatch> _translationMatches = const <TranslationMatch>[];
  String? _translationError;
  bool _isTranslating = false;
  int _translateSeq = 0;

  List<LocalDictionaryEntry> _dictionaryEntries =
      const <LocalDictionaryEntry>[];
  String? _dictionaryError;
  bool _isSearchingDictionary = false;
  int _dictionarySeq = 0;

  bool _onlineEnabled = false;
  bool _isLoadingOnline = false;
  OnlineDictionaryEntry? _onlineEntry;
  String? _onlineStatusMessage;
  bool _onlineStatusIsError = false;

  String get _sourceLang => _isEnglishToNative ? 'en' : _nativeLang;
  String get _targetLang => _isEnglishToNative ? _nativeLang : 'en';

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTabIndex.clamp(0, 1);
    _translatorController = TextEditingController();
    _dictionaryController = TextEditingController();
    unawaited(_loadInitialPreferences());
  }

  Future<void> _loadInitialPreferences() async {
    final repo = ref.read(dictionaryAndTranslatorRepositoryProvider);
    final optedIn = await repo.isOnlineLookupOptedIn();
    if (!mounted) {
      return;
    }
    setState(() {
      _onlineEnabled = optedIn;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hasInitializedNativeLang) {
      _hasInitializedNativeLang = true;
      final profileNative = ref.read(effectiveNativeLanguageProvider);
      if (profileNative != 'en') {
        _nativeLang = profileNative;
      }
    }
  }

  @override
  void dispose() {
    _translatorController.dispose();
    _dictionaryController.dispose();
    super.dispose();
  }

  Future<void> _runOfflineTranslation(String rawQuery) async {
    final seq = ++_translateSeq;
    final trimmed = rawQuery.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _translationMatches = const <TranslationMatch>[];
        _translationError = null;
        _isTranslating = false;
      });
      return;
    }

    setState(() {
      _isTranslating = true;
      _translationError = null;
    });

    final repo = ref.read(dictionaryAndTranslatorRepositoryProvider);
    final result = await repo.translateOffline(
      query: trimmed,
      sourceLang: _sourceLang,
      targetLang: _targetLang,
    );

    if (!mounted || seq != _translateSeq) {
      return;
    }

    result.when(
      success: (matches) {
        setState(() {
          _translationMatches = matches;
          _translationError = null;
          _isTranslating = false;
        });
      },
      err: (failure) {
        setState(() {
          _translationMatches = const <TranslationMatch>[];
          _translationError = failure.message;
          _isTranslating = false;
        });
      },
    );
  }

  Future<void> _runLocalDictionarySearch(String rawQuery) async {
    final seq = ++_dictionarySeq;
    final trimmed = rawQuery.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _dictionaryEntries = const <LocalDictionaryEntry>[];
        _dictionaryError = null;
        _isSearchingDictionary = false;
        _onlineEntry = null;
        _onlineStatusMessage = null;
        _onlineStatusIsError = false;
      });
      return;
    }

    setState(() {
      _isSearchingDictionary = true;
      _dictionaryError = null;
      _onlineEntry = null;
      _onlineStatusMessage = null;
      _onlineStatusIsError = false;
    });

    final repo = ref.read(dictionaryAndTranslatorRepositoryProvider);
    final result = await repo.lookupLocalDictionary(
      trimmed,
      preferredLang: _nativeLang,
    );
    final cachedWord = _resolveOnlineLookupWord(trimmed, result.valueOrNull);
    final cachedOnline = cachedWord == null
        ? null
        : await repo.getCachedOnlineDefinition(cachedWord);

    if (!mounted || seq != _dictionarySeq) {
      return;
    }

    result.when(
      success: (entries) {
        setState(() {
          _dictionaryEntries = entries;
          _dictionaryError = null;
          _isSearchingDictionary = false;
          _onlineEntry = cachedOnline;
        });
      },
      err: (failure) {
        setState(() {
          _dictionaryEntries = const <LocalDictionaryEntry>[];
          _dictionaryError = failure.message;
          _isSearchingDictionary = false;
          _onlineEntry = cachedOnline;
        });
      },
    );
  }

  String? _resolveOnlineLookupWord(
    String rawQuery,
    List<LocalDictionaryEntry>? localEntries,
  ) {
    final trimmed = rawQuery.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final isAsciiWord = RegExp(r'^[A-Za-z\-]+$').hasMatch(trimmed);
    if (isAsciiWord) {
      return trimmed.toLowerCase();
    }
    if (localEntries != null && localEntries.isNotEmpty) {
      return localEntries.first.word.trim().toLowerCase();
    }
    return null;
  }

  Future<void> _fetchOnlineDefinition() async {
    final targetWord = _resolveOnlineLookupWord(
      _dictionaryController.text,
      _dictionaryEntries,
    );
    if (targetWord == null || targetWord.isEmpty) {
      setState(() {
        _onlineStatusMessage =
            'Enter a single English word (or select an Urdu entry with an '
            'English match) to fetch extra definitions.';
        _onlineStatusIsError = true;
      });
      return;
    }

    setState(() {
      _isLoadingOnline = true;
      _onlineStatusMessage = null;
      _onlineStatusIsError = false;
    });

    final repo = ref.read(dictionaryAndTranslatorRepositoryProvider);
    final result = await repo.lookupOnlineDictionaryCached(
      targetWord,
      onlineEnabled: _onlineEnabled,
    );

    if (!mounted) {
      return;
    }

    result.when(
      success: (entry) {
        setState(() {
          _onlineEntry = entry;
          _onlineStatusMessage = entry.fromCache
              ? 'Loaded "$targetWord" from offline cache.'
              : 'Fetched "$targetWord" and saved offline for future use.';
          _onlineStatusIsError = false;
          _isLoadingOnline = false;
        });
      },
      err: (failure) {
        setState(() {
          _onlineStatusMessage = failure.message;
          _onlineStatusIsError = true;
          _isLoadingOnline = false;
        });
      },
    );
  }

  void _swapLanguages() {
    setState(() {
      _isEnglishToNative = !_isEnglishToNative;
    });
    if (_translatorController.text.trim().isNotEmpty) {
      unawaited(_runOfflineTranslation(_translatorController.text));
    }
  }

  void _selectNativeLanguage(String langCode) {
    setState(() {
      _nativeLang = langCode;
    });
    if (_activeTab == 0 && _translatorController.text.trim().isNotEmpty) {
      unawaited(_runOfflineTranslation(_translatorController.text));
    } else if (_activeTab == 1 &&
        _dictionaryController.text.trim().isNotEmpty) {
      unawaited(_runLocalDictionarySearch(_dictionaryController.text));
    }
  }

  Future<void> _pasteIntoTranslator() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (!mounted) {
      return;
    }
    if (text.isEmpty) {
      FluentoToast.show(context, message: 'Clipboard is empty.');
      return;
    }
    _translatorController.text = text;
    _translatorController.selection = TextSelection.collapsed(
      offset: text.length,
    );
    unawaited(_runOfflineTranslation(text));
  }

  Future<void> _copyText(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) {
      return;
    }
    FluentoToast.show(context, message: 'Copied translation to clipboard.');
  }

  static String _ttsLocaleFor(String langCode) {
    switch (OfflineTranslationEngine.normalizeLangCode(langCode)) {
      case 'ur':
        return 'ur-PK';
      case 'hi':
        return 'hi-IN';
      case 'ar':
        return 'ar-SA';
      case 'ps':
        return 'ps-AF';
      case 'bn':
        return 'bn-BD';
      case 'en':
      default:
        return 'en-US';
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final packStatsAsync = ref.watch(offlinePackStatsProvider);
    final ttsService = ref.watch(ttsServiceProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('Translator & Dictionary'),
        centerTitle: false,
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: _SegmentedTabBar(
              activeIndex: _activeTab,
              onChanged: (index) {
                setState(() => _activeTab = index);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xxs,
            ),
            child: _OfflinePackStatusBadge(statsAsync: packStatsAsync),
          ),
          Expanded(
            child: _activeTab == 0
                ? _buildTranslatorTab(palette, textTheme, ttsService)
                : _buildDictionaryTab(palette, textTheme, ttsService),
          ),
        ],
      ),
    );
  }

  Widget _buildTranslatorTab(
    FluentoPalette palette,
    TextTheme textTheme,
    TtsService ttsService,
  ) {
    final sourceInfo = SupportedLanguage.fromCode(_sourceLang);
    final targetInfo = SupportedLanguage.fromCode(_targetLang);
    final samples = _sourceLang == 'en'
        ? _englishSamples
        : (_nativeSamples[_sourceLang] ?? _nativeSamples['ur']!);

    return ListView(
      key: const PageStorageKey<String>('translator_tab_list'),
      padding: const EdgeInsetsDirectional.all(AppSpacing.md),
      children: <Widget>[
        _LanguageSwapperBar(
          sourceInfo: sourceInfo,
          targetInfo: targetInfo,
          selectedNativeCode: _nativeLang,
          onSwap: _swapLanguages,
          onNativeLanguageSelected: _selectNativeLanguage,
        ),
        const SizedBox(height: AppSpacing.md),
        ExerciseCard(
          borderColor: palette.primary.withValues(alpha: 0.45),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${sourceInfo.flagEmoji} ${sourceInfo.englishName} '
                      '(${sourceInfo.nativeName})',
                      style: textTheme.labelLarge?.copyWith(
                        color: palette.primaryDark,
                      ),
                    ),
                  ),
                  _AccessibleIconButton(
                    key: const Key('translator_paste_button'),
                    icon: Icons.content_paste_rounded,
                    tooltip: 'Paste text from clipboard',
                    semanticsLabel: 'Paste text into translator',
                    onPressed: () => unawaited(_pasteIntoTranslator()),
                  ),
                  if (_translatorController.text.isNotEmpty)
                    _AccessibleIconButton(
                      key: const Key('translator_clear_button'),
                      icon: Icons.clear_rounded,
                      tooltip: 'Clear input text',
                      semanticsLabel: 'Clear translator text',
                      onPressed: () {
                        _translatorController.clear();
                        unawaited(_runOfflineTranslation(''));
                      },
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Directionality(
                textDirection: sourceInfo.textDirection,
                child: TextField(
                  key: const Key('translator_input_field'),
                  controller: _translatorController,
                  maxLines: 4,
                  minLines: 2,
                  textInputAction: TextInputAction.search,
                  style: AppTypography.forLanguage(
                    _sourceLang,
                    fontSize: 18,
                    color: palette.textStrong,
                  ),
                  decoration: InputDecoration(
                    hintText: _sourceLang == 'en'
                        ? 'Type an English word or sentence...'
                        : 'ترجمہ کے لیے یہاں لکھیں...',
                    hintStyle: AppTypography.forLanguage(
                      _sourceLang,
                      fontWeight: FontWeight.w500,
                      color: palette.muted,
                    ),
                    filled: true,
                    fillColor: palette.surface,
                    contentPadding: const EdgeInsetsDirectional.all(
                      AppSpacing.sm,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: AppRadii.mdAll,
                      borderSide: BorderSide(color: palette.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppRadii.mdAll,
                      borderSide: BorderSide(color: palette.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: AppRadii.mdAll,
                      borderSide: BorderSide(color: palette.primary, width: 2),
                    ),
                  ),
                  onChanged: (value) {
                    unawaited(_runOfflineTranslation(value));
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Quick samples',
                style: textTheme.labelMedium?.copyWith(color: palette.muted),
              ),
              const SizedBox(height: AppSpacing.xs),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    for (final sample in samples)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          end: AppSpacing.xs,
                        ),
                        child: _QuickSampleChip(
                          label: sample,
                          languageCode: _sourceLang,
                          onTap: () {
                            _translatorController.text = sample;
                            _translatorController.selection =
                                TextSelection.collapsed(offset: sample.length);
                            unawaited(_runOfflineTranslation(sample));
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_isTranslating)
          const Column(
            children: <Widget>[
              SkeletonBox(height: 112),
              SizedBox(height: AppSpacing.sm),
              SkeletonBox(height: 92),
            ],
          )
        else if (_translationError != null)
          ExerciseCard(
            borderColor: palette.error,
            backgroundColor: palette.errorTint,
            child: Text(
              _translationError!,
              style: textTheme.bodyMedium?.copyWith(color: palette.errorDark),
            ),
          )
        else if (_translatorController.text.trim().isEmpty)
          const EmptyStateView(
            title: '100% Offline Translator',
            subtitle:
                'Translate between English and Urdu, Hindi, Arabic, Pashto, '
                'or Bengali instantly using your on-device SQLite pack.',
            mood: MascotMood.happy,
            outfit: MascotOutfit.scholar,
            animateMascot: false,
          )
        else if (_translationMatches.isEmpty)
          ExerciseCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'No exact offline match found yet',
                  style: textTheme.titleMedium?.copyWith(
                    color: palette.textStrong,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'Try a single root word, a shorter phrase, or switch to the '
                  'Dictionary tab to search related vocabulary.',
                  style: textTheme.bodyMedium?.copyWith(color: palette.muted),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < _translationMatches.length; i++) ...<Widget>[
            _TranslationMatchCard(
              index: i,
              match: _translationMatches[i],
              ttsService: ttsService,
              onCopy: () =>
                  unawaited(_copyText(_translationMatches[i].translatedText)),
            ),
            if (i < _translationMatches.length - 1)
              const SizedBox(height: AppSpacing.sm),
          ],
      ],
    );
  }

  Widget _buildDictionaryTab(
    FluentoPalette palette,
    TextTheme textTheme,
    TtsService ttsService,
  ) {
    final queryTrimmed = _dictionaryController.text.trim();

    return ListView(
      key: const PageStorageKey<String>('dictionary_tab_list'),
      padding: const EdgeInsetsDirectional.all(AppSpacing.md),
      children: <Widget>[
        ExerciseCard(
          borderColor: palette.primary.withValues(alpha: 0.45),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Search English or Native Word',
                      style: textTheme.labelLarge?.copyWith(
                        color: palette.primaryDark,
                      ),
                    ),
                  ),
                  if (_dictionaryController.text.isNotEmpty)
                    _AccessibleIconButton(
                      key: const Key('dictionary_clear_button'),
                      icon: Icons.clear_rounded,
                      tooltip: 'Clear dictionary search',
                      semanticsLabel: 'Clear dictionary search',
                      onPressed: () {
                        _dictionaryController.clear();
                        unawaited(_runLocalDictionarySearch(''));
                      },
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              BidiTextFieldWrapper(
                text: _dictionaryController.text,
                child: TextField(
                  key: const Key('dictionary_search_field'),
                  controller: _dictionaryController,
                  textInputAction: TextInputAction.search,
                  style: textTheme.titleMedium?.copyWith(
                    color: palette.textStrong,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search e.g. hello, book, کتاب, पानी...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: palette.surface,
                    border: OutlineInputBorder(
                      borderRadius: AppRadii.mdAll,
                      borderSide: BorderSide(color: palette.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppRadii.mdAll,
                      borderSide: BorderSide(color: palette.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: AppRadii.mdAll,
                      borderSide: BorderSide(color: palette.primary, width: 2),
                    ),
                  ),
                  onChanged: (value) {
                    unawaited(_runLocalDictionarySearch(value));
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  for (final sample in _dictionarySamples)
                    _QuickSampleChip(
                      label: sample,
                      languageCode: RegExp(r'^[A-Za-z]+$').hasMatch(sample)
                          ? 'en'
                          : 'ur',
                      onTap: () {
                        _dictionaryController.text = sample;
                        _dictionaryController.selection =
                            TextSelection.collapsed(offset: sample.length);
                        unawaited(_runLocalDictionarySearch(sample));
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _OnlineLookupCard(
          onlineEnabled: _onlineEnabled,
          isLoading: _isLoadingOnline,
          hasSearchWord: queryTrimmed.isNotEmpty,
          onlineEntry: _onlineEntry,
          statusMessage: _onlineStatusMessage,
          statusIsError: _onlineStatusIsError,
          onToggleOnline: (enabled) async {
            setState(() {
              _onlineEnabled = enabled;
              _onlineStatusMessage = null;
            });
            await ref
                .read(dictionaryAndTranslatorRepositoryProvider)
                .setOnlineLookupOptedIn(enabled);
          },
          onFetchOnline: () => unawaited(_fetchOnlineDefinition()),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_isSearchingDictionary)
          const Column(
            children: <Widget>[
              SkeletonBox(height: 120),
              SizedBox(height: AppSpacing.sm),
              SkeletonBox(height: 120),
            ],
          )
        else if (_dictionaryError != null)
          ExerciseCard(
            borderColor: palette.error,
            backgroundColor: palette.errorTint,
            child: Text(
              _dictionaryError!,
              style: textTheme.bodyMedium?.copyWith(color: palette.errorDark),
            ),
          )
        else if (queryTrimmed.isEmpty)
          const EmptyStateView(
            title: 'Offline SQLite Dictionary',
            subtitle:
                'Look up English or Urdu words to view IPA phonetics, part of '
                'speech, multilingual meanings, and example sentences.',
            outfit: MascotOutfit.scholar,
            animateMascot: false,
          )
        else if (_dictionaryEntries.isEmpty)
          ExerciseCard(
            child: Text(
              'No local SQLite vocabulary entries matched "$queryTrimmed". '
              'You can enable online lookup above to fetch English definitions.',
              style: textTheme.bodyMedium?.copyWith(color: palette.muted),
            ),
          )
        else
          for (var i = 0; i < _dictionaryEntries.length; i++) ...<Widget>[
            _LocalDictionaryCard(
              index: i,
              entry: _dictionaryEntries[i],
              ttsService: ttsService,
            ),
            if (i < _dictionaryEntries.length - 1)
              const SizedBox(height: AppSpacing.sm),
          ],
      ],
    );
  }
}

class _SegmentedTabBar extends StatelessWidget {
  const _SegmentedTabBar({required this.activeIndex, required this.onChanged});

  final int activeIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadii.mdAll,
        border: Border.all(color: palette.border, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(4),
        child: Row(
          children: <Widget>[
            Expanded(
              child: _SegmentButton(
                key: const Key('translator_tab_button'),
                label: 'Offline Translator',
                icon: Icons.translate_rounded,
                selected: activeIndex == 0,
                onTap: () => onChanged(0),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _SegmentButton(
                key: const Key('dictionary_tab_button'),
                label: 'Dictionary',
                icon: Icons.menu_book_rounded,
                selected: activeIndex == 1,
                onTap: () => onChanged(1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? palette.primary : Colors.transparent,
        borderRadius: AppRadii.smAll,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadii.smAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTapTarget,
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    icon,
                    size: 18,
                    color: selected ? palette.onAccent : palette.text,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: selected ? palette.onAccent : palette.textStrong,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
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

class _OfflinePackStatusBadge extends StatelessWidget {
  const _OfflinePackStatusBadge({required this.statsAsync});

  final AsyncValue<OfflinePackStats> statsAsync;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final formatter = NumberFormat.decimalPattern();

    final statusText = statsAsync.when(
      data: (stats) =>
          '${formatter.format(stats.vocabCount)} words • '
          '${formatter.format(stats.sentenceCount)} sentences ready offline',
      loading: () => 'Indexing offline SQLite pack...',
      error: (err, stack) => 'Offline SQLite pack ready',
    );

    return Semantics(
      label: 'Offline Pack Status: $statusText',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.successTint,
          borderRadius: AppRadii.pillAll,
          border: Border.all(color: palette.success.withValues(alpha: 0.45)),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 6,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.offline_pin_rounded,
                size: 16,
                color: palette.successDark,
              ),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  statusText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: palette.successDark,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageSwapperBar extends StatelessWidget {
  const _LanguageSwapperBar({
    required this.sourceInfo,
    required this.targetInfo,
    required this.selectedNativeCode,
    required this.onSwap,
    required this.onNativeLanguageSelected,
  });

  final SupportedLanguage sourceInfo;
  final SupportedLanguage targetInfo;
  final String selectedNativeCode;
  final VoidCallback onSwap;
  final ValueChanged<String> onNativeLanguageSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return ExerciseCard(
      padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: _LanguageDirectionPill(
                  key: const Key('source_language_pill'),
                  language: sourceInfo,
                  caption: 'From',
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Semantics(
                button: true,
                label:
                    'Swap source and target languages, currently '
                    '${sourceInfo.englishName} to ${targetInfo.englishName}',
                child: Material(
                  color: palette.primary.withValues(alpha: 0.12),
                  shape: const CircleBorder(),
                  child: InkWell(
                    key: const Key('swap_languages_button'),
                    customBorder: const CircleBorder(),
                    onTap: onSwap,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: AppSpacing.minTapTarget,
                        minHeight: AppSpacing.minTapTarget,
                      ),
                      child: Icon(
                        Icons.swap_horiz_rounded,
                        color: palette.primaryDark,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: _LanguageDirectionPill(
                  key: const Key('target_language_pill'),
                  language: targetInfo,
                  caption: 'To',
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Native pack language',
            style: textTheme.labelSmall?.copyWith(color: palette.muted),
          ),
          const SizedBox(height: AppSpacing.xxs),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                for (final lang
                    in SupportedLanguage.nativeLanguages) ...<Widget>[
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      end: AppSpacing.xs,
                    ),
                    child: _NativeLangChip(
                      language: lang,
                      selected: lang.code == selectedNativeCode,
                      onTap: () => onNativeLanguageSelected(lang.code),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LanguageDirectionPill extends StatelessWidget {
  const _LanguageDirectionPill({
    required this.language,
    required this.caption,
    super.key,
  });

  final SupportedLanguage language;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadii.mdAll,
        border: Border.all(color: palette.border),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              caption,
              style: textTheme.labelSmall?.copyWith(color: palette.muted),
            ),
            const SizedBox(height: 2),
            Text(
              '${language.flagEmoji} ${language.englishName}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleSmall?.copyWith(
                color: palette.textStrong,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NativeLangChip extends StatelessWidget {
  const _NativeLangChip({
    required this.language,
    required this.selected,
    required this.onTap,
  });

  final SupportedLanguage language;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;

    return Semantics(
      button: true,
      selected: selected,
      label: 'Select ${language.englishName}',
      child: Material(
        color: selected
            ? palette.primary.withValues(alpha: 0.14)
            : palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.pillAll,
          side: BorderSide(
            color: selected ? palette.primary : palette.border,
            width: 1.5,
          ),
        ),
        child: InkWell(
          key: Key('native_lang_chip_${language.code}'),
          borderRadius: AppRadii.pillAll,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTapTarget,
              minWidth: AppSpacing.minTapTarget,
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(language.flagEmoji),
                  const SizedBox(width: 6),
                  Text(
                    language.englishName,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: selected ? palette.primaryDark : palette.text,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    ),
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

class _QuickSampleChip extends StatelessWidget {
  const _QuickSampleChip({
    required this.label,
    required this.languageCode,
    required this.onTap,
  });

  final String label;
  final String languageCode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;

    return Semantics(
      button: true,
      label: 'Try sample: $label',
      child: Material(
        color: palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.pillAll,
          side: BorderSide(color: palette.border),
        ),
        child: InkWell(
          borderRadius: AppRadii.pillAll,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTapTarget,
              minWidth: AppSpacing.minTapTarget,
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: Center(
                widthFactor: 1,
                child: BidiText(
                  label,
                  languageCode: languageCode,
                  style: AppTypography.forLanguage(
                    languageCode,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.textStrong,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TranslationMatchCard extends StatelessWidget {
  const _TranslationMatchCard({
    required this.index,
    required this.match,
    required this.ttsService,
    required this.onCopy,
  });

  final int index;
  final TranslationMatch match;
  final TtsService ttsService;
  final VoidCallback onCopy;

  String _matchKindLabel(TranslationMatchKind kind) {
    switch (kind) {
      case TranslationMatchKind.exactSentence:
        return 'Exact Sentence';
      case TranslationMatchKind.vocabExact:
        return 'Vocabulary Match';
      case TranslationMatchKind.phraseGloss:
        return 'Phrase Match';
      case TranslationMatchKind.wordByWord:
        return 'Word-by-Word Gloss';
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final pct = (match.confidence * 100).round();
    final isHighConfidence = match.confidence >= 0.85;
    final badgeBg = isHighConfidence
        ? palette.successTint
        : palette.warningTint;
    final badgeFg = isHighConfidence
        ? palette.successDark
        : palette.warningDark;
    final ttsLocale = _TranslatorScreenState._ttsLocaleFor(match.targetLang);

    return ExerciseCard(
      borderColor: index == 0
          ? palette.primary.withValues(alpha: 0.55)
          : palette.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: AppRadii.pillAll,
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 4,
                  ),
                  child: Text(
                    '$pct% • ${_matchKindLabel(match.matchKind)}',
                    style: textTheme.labelSmall?.copyWith(
                      color: badgeFg,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              if (match.pos != null && match.pos!.isNotEmpty) ...<Widget>[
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
                      vertical: 3,
                    ),
                    child: Text(
                      match.pos!,
                      style: textTheme.labelSmall?.copyWith(
                        color: palette.muted,
                      ),
                    ),
                  ),
                ),
              ],
              const Spacer(),
              _AccessibleIconButton(
                key: Key('copy_translation_$index'),
                icon: Icons.copy_rounded,
                tooltip: 'Copy translation',
                semanticsLabel: 'Copy translation ${match.translatedText}',
                onPressed: onCopy,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          BidiText(
            match.translatedText,
            languageCode: match.targetLang,
            style: AppTypography.forLanguage(
              match.targetLang,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: palette.textStrong,
            ),
          ),
          if (match.phonetic.isNotEmpty) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              match.phonetic,
              style: textTheme.bodyMedium?.copyWith(color: palette.muted),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          BidiText(
            match.sourceText,
            languageCode: match.sourceLang,
            style: AppTypography.forLanguage(
              match.sourceLang,
              fontSize: 14,
              color: palette.muted,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              _TtsActionButton(
                key: Key('tts_normal_$index'),
                icon: Icons.volume_up_rounded,
                label: 'Listen',
                semanticsLabel:
                    'Hear translation ${match.translatedText} at normal speed',
                isPrimary: true,
                onTap: () => unawaited(
                  ttsService.speak(
                    match.translatedText,
                    languageCode: ttsLocale,
                  ),
                ),
              ),
              _TtsActionButton(
                key: Key('tts_slow_$index'),
                icon: Icons.slow_motion_video_rounded,
                label: '0.65x',
                semanticsLabel:
                    'Hear translation ${match.translatedText} slowly at 0.65x speed',
                onTap: () => unawaited(
                  ttsService.speakSlow(
                    match.translatedText,
                    languageCode: ttsLocale,
                  ),
                ),
              ),
              if (match.sourceLang == 'en' && match.targetLang != 'en')
                _TtsActionButton(
                  key: Key('tts_source_en_$index'),
                  icon: Icons.record_voice_over_rounded,
                  label: 'English',
                  semanticsLabel: 'Hear English source ${match.sourceText}',
                  onTap: () => unawaited(ttsService.speak(match.sourceText)),
                ),
            ],
          ),
          if (match.examples.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Divider(height: 1, color: palette.border),
            const SizedBox(height: AppSpacing.xs),
            for (final example in match.examples.take(2)) ...<Widget>[
              Text(
                example.english,
                style: textTheme.bodySmall?.copyWith(
                  color: palette.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
              BidiText(
                example.translated,
                languageCode: example.targetLang,
                style: AppTypography.forLanguage(
                  example.targetLang,
                  fontSize: 13,
                  color: palette.muted,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
            ],
          ],
        ],
      ),
    );
  }
}

class _LocalDictionaryCard extends StatelessWidget {
  const _LocalDictionaryCard({
    required this.index,
    required this.entry,
    required this.ttsService,
  });

  final int index;
  final LocalDictionaryEntry entry;
  final TtsService ttsService;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return ExerciseCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (entry.emoji != null && entry.emoji!.isNotEmpty) ...<Widget>[
                Text(entry.emoji!, style: const TextStyle(fontSize: 28)),
                const SizedBox(width: AppSpacing.sm),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          entry.word,
                          style: textTheme.headlineSmall?.copyWith(
                            color: palette.textStrong,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        _MetaPill(label: entry.pos),
                        _MetaPill(label: entry.cefr),
                      ],
                    ),
                    if (entry.phonetic.isNotEmpty)
                      Text(
                        entry.phonetic,
                        style: textTheme.bodyMedium?.copyWith(
                          color: palette.muted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              _TtsActionButton(
                key: Key('dict_tts_normal_$index'),
                icon: Icons.volume_up_rounded,
                label: 'Listen',
                semanticsLabel: 'Listen to ${entry.word} at normal speed',
                isPrimary: true,
                onTap: () => unawaited(ttsService.speak(entry.word)),
              ),
              _TtsActionButton(
                key: Key('dict_tts_slow_$index'),
                icon: Icons.slow_motion_video_rounded,
                label: '0.65x',
                semanticsLabel: 'Listen to ${entry.word} slowly at 0.65x speed',
                onTap: () => unawaited(ttsService.speakSlow(entry.word)),
              ),
            ],
          ),
          if (entry.translations.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Divider(height: 1, color: palette.border),
            const SizedBox(height: AppSpacing.xs),
            for (final trans in entry.translations.entries) ...<Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(vertical: 3),
                child: Row(
                  children: <Widget>[
                    Builder(
                      builder: (context) {
                        final lang = SupportedLanguage.fromCode(trans.key);
                        return SizedBox(
                          width: 96,
                          child: Text(
                            '${lang.flagEmoji} ${lang.englishName}',
                            style: textTheme.labelSmall?.copyWith(
                              color: palette.muted,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: BidiText(
                        trans.value,
                        languageCode: trans.key,
                        style: AppTypography.forLanguage(
                          trans.key,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: palette.primaryDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
          if (entry.examples.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Divider(height: 1, color: palette.border),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Examples',
              style: textTheme.labelMedium?.copyWith(color: palette.muted),
            ),
            const SizedBox(height: AppSpacing.xxs),
            for (final ex in entry.examples) ...<Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          ex.english,
                          style: textTheme.bodyMedium?.copyWith(
                            color: palette.textStrong,
                          ),
                        ),
                        BidiText(
                          ex.translated,
                          languageCode: ex.targetLang,
                          style: AppTypography.forLanguage(
                            ex.targetLang,
                            fontSize: 14,
                            color: palette.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _AccessibleIconButton(
                    icon: Icons.volume_up_outlined,
                    tooltip: 'Hear example sentence',
                    semanticsLabel: 'Hear example sentence: ${ex.english}',
                    onPressed: () => unawaited(ttsService.speak(ex.english)),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _OnlineLookupCard extends StatelessWidget {
  const _OnlineLookupCard({
    required this.onlineEnabled,
    required this.isLoading,
    required this.hasSearchWord,
    required this.onlineEntry,
    required this.statusMessage,
    required this.statusIsError,
    required this.onToggleOnline,
    required this.onFetchOnline,
  });

  final bool onlineEnabled;
  final bool isLoading;
  final bool hasSearchWord;
  final OnlineDictionaryEntry? onlineEntry;
  final String? statusMessage;
  final bool statusIsError;
  final ValueChanged<bool> onToggleOnline;
  final VoidCallback onFetchOnline;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return ExerciseCard(
      backgroundColor: palette.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SwitchListTile.adaptive(
            key: const Key('online_dictionary_toggle'),
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Online extra definitions (opt-in)',
              style: textTheme.titleSmall?.copyWith(color: palette.textStrong),
            ),
            subtitle: Text(
              'Off by default. Fetched English definitions are cached in SQLite '
              'so they work offline afterwards.',
              style: textTheme.bodySmall?.copyWith(color: palette.muted),
            ),
            value: onlineEnabled,
            onChanged: onToggleOnline,
          ),
          const SizedBox(height: AppSpacing.xs),
          ChunkyButton(
            key: const Key('fetch_online_definition_button'),
            label: 'Fetch extra definitions online (cached offline)',
            variant: ChunkyButtonVariant.secondary,
            icon: Icons.cloud_download_outlined,
            isLoading: isLoading,
            onPressed: hasSearchWord && !isLoading ? onFetchOnline : null,
          ),
          if (statusMessage != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              statusMessage!,
              style: textTheme.bodySmall?.copyWith(
                color: statusIsError ? palette.errorDark : palette.successDark,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (onlineEntry != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Divider(height: 1, color: palette.border),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${onlineEntry!.word}'
                    '${onlineEntry!.phonetic.isNotEmpty ? ' • ${onlineEntry!.phonetic}' : ''}',
                    style: textTheme.titleMedium?.copyWith(
                      color: palette.textStrong,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: onlineEntry!.fromCache
                        ? palette.successTint
                        : palette.primary.withValues(alpha: 0.14),
                    borderRadius: AppRadii.pillAll,
                  ),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 4,
                    ),
                    child: Text(
                      onlineEntry!.fromCache ? 'Cached offline' : 'Cached now',
                      style: textTheme.labelSmall?.copyWith(
                        color: onlineEntry!.fromCache
                            ? palette.successDark
                            : palette.primaryDark,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (onlineEntry!.partOfSpeech.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: _MetaPill(label: onlineEntry!.partOfSpeech),
              ),
            ],
            const SizedBox(height: AppSpacing.xs),
            for (var i = 0; i < onlineEntry!.definitions.length; i++)
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: 4),
                child: Text(
                  '${i + 1}. ${onlineEntry!.definitions[i]}',
                  style: textTheme.bodyMedium?.copyWith(color: palette.text),
                ),
              ),
            if (onlineEntry!.examples.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              Text(
                '“${onlineEntry!.examples.first}”',
                style: textTheme.bodySmall?.copyWith(
                  color: palette.muted,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _TtsActionButton extends StatelessWidget {
  const _TtsActionButton({
    required this.icon,
    required this.label,
    required this.semanticsLabel,
    required this.onTap,
    this.isPrimary = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final String semanticsLabel;
  final VoidCallback onTap;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final bg = isPrimary ? palette.primary : palette.surface;
    final fg = isPrimary ? palette.onAccent : palette.primaryDark;

    return Semantics(
      button: true,
      label: semanticsLabel,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.mdAll,
          side: isPrimary
              ? BorderSide.none
              : BorderSide(color: palette.primary, width: 1.5),
        ),
        child: InkWell(
          borderRadius: AppRadii.mdAll,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTapTarget,
              minWidth: AppSpacing.minTapTarget,
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(icon, size: 20, color: fg),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w800,
                    ),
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

class _AccessibleIconButton extends StatelessWidget {
  const _AccessibleIconButton({
    required this.icon,
    required this.tooltip,
    required this.semanticsLabel,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final String semanticsLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        label: semanticsLabel,
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTapTarget,
            minHeight: AppSpacing.minTapTarget,
          ),
          icon: Icon(icon),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadii.pillAll,
        border: Border.all(color: palette.border),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.xs,
          vertical: 2,
        ),
        child: Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: palette.muted),
        ),
      ),
    );
  }
}

/// Applies RTL directionality dynamically when the user types Urdu/Arabic/Pashto
/// characters into the shared dictionary search field.
class BidiTextFieldWrapper extends StatelessWidget {
  const BidiTextFieldWrapper({
    required this.text,
    required this.child,
    super.key,
  });

  final String text;
  final Widget child;

  static final RegExp _rtlPattern = RegExp(
    r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]',
  );

  @override
  Widget build(BuildContext context) {
    final hasRtl = _rtlPattern.hasMatch(text);
    return Directionality(
      textDirection: hasRtl ? TextDirection.rtl : Directionality.of(context),
      child: child,
    );
  }
}
