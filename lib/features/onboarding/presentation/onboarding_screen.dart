import 'dart:async';

import 'package:fluento/core/router/app_router.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Guided 4-step onboarding flow:
/// 1. Native language selection & live RTL/LTR UI language toggle
/// 2. Feature carousel with Bolt mascot moods
/// 3. Learner name & daily XP goal
/// 4. Starting point (Unit 1 Basics or Adaptive Placement Test)
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const int _totalSteps = 4;

  int _step = 0;
  SupportedLanguage _nativeLanguage = SupportedLanguage.ur;
  bool _useNativeUiLanguage = false;
  int _carouselIndex = 0;
  int _dailyGoalXp = 20;
  bool _isSaving = false;

  late final PageController _carouselController;
  late final TextEditingController _nameController;

  static const List<_CarouselSlide> _slides = <_CarouselSlide>[
    _CarouselSlide(
      mood: MascotMood.happy,
      outfit: MascotOutfit.classic,
      titleEn: '100% Offline Forever',
      titleUr: 'ہمیشہ 100% آف لائن',
      descriptionEn:
          'Every lesson, audio hint, dictionary word, and grammar guide works '
          'smoothly without internet or sign-in.',
      descriptionUr:
          'ہر سبق، لغت اور گرامر گائیڈ انٹرنیٹ اور اکاؤنٹ کے بغیر کام کرتا ہے۔',
      accent: AppColors.primary,
    ),
    _CarouselSlide(
      mood: MascotMood.thinking,
      outfit: MascotOutfit.scholar,
      titleEn: '12 Interactive Exercise Types',
      titleUr: '12 دلچسپ مشقی انداز',
      descriptionEn:
          'Master English with flashcards, word banks, listening drills, '
          'dialogues, sentence corrections, and speaking practice.',
      descriptionUr:
          'فلیش کارڈز، سننے، بولنے، مکالموں اور جملوں کی اصلاح کے ساتھ انگریزی سیکھیں۔',
      accent: AppColors.success,
    ),
    _CarouselSlide(
      mood: MascotMood.celebrating,
      outfit: MascotOutfit.royal,
      titleEn: 'Private AI Tutor & Leagues',
      titleUr: 'ذاتی ٹیوٹر اور ہفتہ وار لیگ',
      descriptionEn:
          'Build daily streaks, unlock Bolt outfits, climb offline weekly '
          'leagues, and practice with your private tutor.',
      descriptionUr:
          'روزانہ اسٹریک بنائیں، انعامات جیتیں اور اپنے ذاتی ٹیوٹر کے ساتھ مشق کریں۔',
      accent: AppColors.purple,
    ),
  ];

  static const List<_GoalOption> _goalOptions = <_GoalOption>[
    _GoalOption(
      title: 'Casual',
      subtitleUr: 'ہلکا پھلکا',
      xp: 10,
      minutes: '3 min / day',
      icon: Icons.coffee_rounded,
    ),
    _GoalOption(
      title: 'Regular',
      subtitleUr: 'باقاعدہ',
      xp: 20,
      minutes: '7 min / day',
      icon: Icons.bolt_rounded,
      recommended: true,
    ),
    _GoalOption(
      title: 'Serious',
      subtitleUr: 'سنجیدہ',
      xp: 30,
      minutes: '12 min / day',
      icon: Icons.local_fire_department_rounded,
    ),
    _GoalOption(
      title: 'Intense',
      subtitleUr: 'تیز رفتار',
      xp: 50,
      minutes: '20 min / day',
      icon: Icons.rocket_launch_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _carouselController = PageController();
    _nameController = TextEditingController();
  }

  @override
  void dispose() {
    _carouselController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  String get _selectedUiLangCode =>
      _useNativeUiLanguage ? _nativeLanguage.code : 'en';

  void _syncUiLanguagePreview() {
    ref.read(onboardingPreviewUiLanguageProvider.notifier).state =
        _selectedUiLangCode;
  }

  void _selectNativeLanguage(SupportedLanguage lang) {
    setState(() {
      _nativeLanguage = lang;
    });
    _syncUiLanguagePreview();
  }

  void _toggleUiLanguage(bool useNative) {
    setState(() {
      _useNativeUiLanguage = useNative;
    });
    _syncUiLanguagePreview();
  }

  void _goBack() {
    if (_step > 0) {
      setState(() => _step -= 1);
    }
  }

  void _goNext() {
    if (_step < _totalSteps - 1) {
      setState(() => _step += 1);
    }
  }

  Future<void> _finishWithStartUnit1() async {
    if (_isSaving) {
      return;
    }
    setState(() => _isSaving = true);
    try {
      final actions = ref.read(profileActionsProvider);
      await actions.createProfile(
        name: _nameController.text.trim().isEmpty
            ? 'Learner'
            : _nameController.text.trim(),
        nativeLanguage: _nativeLanguage.code,
        uiLanguage: _selectedUiLangCode,
        dailyGoalXp: _dailyGoalXp,
        onboardingComplete: true,
      );
      if (!mounted) {
        return;
      }
      context.go(AppRoutes.home);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _finishWithPlacementTest() async {
    if (_isSaving) {
      return;
    }
    setState(() => _isSaving = true);
    try {
      final actions = ref.read(profileActionsProvider);
      await actions.createProfile(
        name: _nameController.text.trim().isEmpty
            ? 'Learner'
            : _nameController.text.trim(),
        nativeLanguage: _nativeLanguage.code,
        uiLanguage: _selectedUiLangCode,
        dailyGoalXp: _dailyGoalXp,
      );
      if (!mounted) {
        return;
      }
      context.go(AppRoutes.placement);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final progress = (_step + 1) / _totalSteps;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.sm,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: Row(
                children: <Widget>[
                  if (_step > 0)
                    IconButton(
                      tooltip: 'Back',
                      onPressed: _isSaving ? null : _goBack,
                      icon: Icon(
                        Icons.arrow_back_rounded,
                        color: palette.textStrong,
                      ),
                    )
                  else
                    const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: FluentoProgressBar(
                      value: progress,
                      semanticsLabel:
                          'Onboarding step ${_step + 1} of $_totalSteps',
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    '${_step + 1}/$_totalSteps',
                    style: textTheme.labelMedium?.copyWith(
                      color: palette.muted,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: AnimatedSwitcher(
                    duration: AppMotion.duration(context, AppMotion.normal),
                    child: KeyedSubtree(
                      key: ValueKey<int>(_step),
                      child: _buildCurrentStep(context),
                    ),
                  ),
                ),
              ),
            ),
            if (_step < _totalSteps - 1)
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.md,
                      AppSpacing.xs,
                      AppSpacing.md,
                      AppSpacing.md,
                    ),
                    child: ChunkyButton(
                      key: const Key('onboarding_continue_button'),
                      label: _continueLabelFor(_selectedUiLangCode),
                      onPressed: _goNext,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _continueLabelFor(String langCode) {
    switch (SupportedLanguage.normalizeCode(langCode)) {
      case 'ur':
        return 'آگے بڑھیں';
      case 'hi':
        return 'आगे बढ़ें';
      case 'ar':
        return 'متابعة';
      case 'ps':
        return 'مخکې لاړ شئ';
      case 'bn':
        return 'এগিয়ে যান';
      default:
        return 'CONTINUE';
    }
  }

  static String _nativePromptFor(String langCode) {
    switch (SupportedLanguage.normalizeCode(langCode)) {
      case 'hi':
        return 'अपनी मातृभाषा चुनें';
      case 'ar':
        return 'اختر لغتك الأم';
      case 'ps':
        return 'خپله مورنۍ ژبه غوره کړئ';
      case 'bn':
        return 'আপনার মাতৃভাষা নির্বাচন করুন';
      case 'ur':
      default:
        return 'اپنی مادری زبان منتخب کریں';
    }
  }

  Widget _buildCurrentStep(BuildContext context) {
    switch (_step) {
      case 0:
        return _buildLanguageStep(context);
      case 1:
        return _buildCarouselStep(context);
      case 2:
        return _buildGoalStep(context);
      case 3:
      default:
        return _buildStartingPointStep(context);
    }
  }

  Widget _buildLanguageStep(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final isRtlActive = SupportedLanguage.fromCode(_selectedUiLangCode).isRtl;

    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const MascotView(mood: MascotMood.happy, size: 74),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Choose your native language',
                      style: textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 2),
                    BidiText(
                      _nativePromptFor(_nativeLanguage.code),
                      languageCode: _nativeLanguage.code,
                      style: AppTypography.forLanguage(
                        _nativeLanguage.code,
                        fontSize: 15,
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          // Live UI Language & RTL Mirroring toggle
          ExerciseCard(
            backgroundColor: palette.surface,
            padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.translate_rounded,
                      size: 18,
                      color: palette.primary,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        'App Interface Language',
                        style: textTheme.labelLarge,
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: isRtlActive
                            ? palette.primary.withValues(alpha: 0.16)
                            : palette.border.withValues(alpha: 0.5),
                        borderRadius: AppRadii.pillAll,
                      ),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: 2,
                        ),
                        child: Text(
                          isRtlActive ? 'RTL Live' : 'LTR Live',
                          key: const Key('onboarding_direction_badge'),
                          style: textTheme.labelSmall?.copyWith(
                            color: isRtlActive
                                ? palette.primaryDark
                                : palette.text,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _UiToggleChip(
                        key: const Key('ui_lang_english_toggle'),
                        label: 'English UI',
                        languageCode: 'en',
                        selected: !_useNativeUiLanguage,
                        onTap: () => _toggleUiLanguage(false),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: _UiToggleChip(
                        key: const Key('ui_lang_native_toggle'),
                        label: _nativeLanguage.nativeName,
                        languageCode: _nativeLanguage.code,
                        selected: _useNativeUiLanguage,
                        onTap: () => _toggleUiLanguage(true),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final lang in SupportedLanguage.nativeLanguages) ...<Widget>[
            _LanguageSelectionCard(
              key: Key('native_lang_${lang.code}'),
              language: lang,
              selected: _nativeLanguage == lang,
              featuredSubtitle: lang == SupportedLanguage.ur
                  ? 'سب سے مقبول • Urdu (Nastaliq RTL)'
                  : '${lang.englishName} (${lang.isRtl ? 'RTL' : 'LTR'})',
              onTap: () => _selectNativeLanguage(lang),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
        ],
      ),
    );
  }

  Widget _buildCarouselStep(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpacing.md),
      child: Column(
        children: <Widget>[
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Built for unstoppable English fluency',
            textAlign: TextAlign.center,
            style: textTheme.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: PageView.builder(
              controller: _carouselController,
              itemCount: _slides.length,
              onPageChanged: (index) => setState(() => _carouselIndex = index),
              itemBuilder: (context, index) {
                final slide = _slides[index];
                return Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSpacing.xxs,
                    vertical: AppSpacing.xs,
                  ),
                  child: ExerciseCard(
                    borderColor: slide.accent.withValues(alpha: 0.45),
                    padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          MascotView(
                            mood: slide.mood,
                            outfit: slide.outfit,
                            size: 132,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            slide.titleEn,
                            textAlign: TextAlign.center,
                            style: textTheme.headlineMedium?.copyWith(
                              color: palette.textStrong,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xxs),
                          BidiText(
                            slide.titleUr,
                            languageCode: 'ur',
                            textAlign: TextAlign.center,
                            style: AppTypography.forLanguage(
                              'ur',
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: slide.accent,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            slide.descriptionEn,
                            textAlign: TextAlign.center,
                            style: textTheme.bodyMedium?.copyWith(
                              color: palette.text,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          BidiText(
                            slide.descriptionUr,
                            languageCode: 'ur',
                            textAlign: TextAlign.center,
                            style: AppTypography.forLanguage(
                              'ur',
                              fontSize: 14,
                              color: palette.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              for (var i = 0; i < _slides.length; i++)
                GestureDetector(
                  onTap: () {
                    unawaited(
                      _carouselController.animateToPage(
                        i,
                        duration: AppMotion.duration(context, AppMotion.normal),
                        curve: AppMotion.smooth,
                      ),
                    );
                  },
                  child: AnimatedContainer(
                    duration: AppMotion.duration(context, AppMotion.fast),
                    margin: const EdgeInsetsDirectional.symmetric(
                      horizontal: 4,
                    ),
                    width: _carouselIndex == i ? 28 : 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: _carouselIndex == i
                          ? palette.primary
                          : palette.border,
                      borderRadius: AppRadii.pillAll,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    );
  }

  Widget _buildGoalStep(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('What should we call you?', style: textTheme.headlineMedium),
          const SizedBox(height: AppSpacing.xs),
          TextField(
            key: const Key('onboarding_name_field'),
            controller: _nameController,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              hintText: 'Your name (e.g., Ali, Ayesha)',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Pick your daily XP goal', style: textTheme.headlineMedium),
          const SizedBox(height: 2),
          BidiText(
            'اپنا روزانہ ہدف منتخب کریں',
            languageCode: 'ur',
            style: AppTypography.forLanguage(
              'ur',
              fontSize: 15,
              color: palette.muted,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final option in _goalOptions) ...<Widget>[
            _GoalSelectionCard(
              key: Key('goal_option_${option.xp}'),
              option: option,
              selected: _dailyGoalXp == option.xp,
              onTap: () => setState(() => _dailyGoalXp = option.xp),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
        ],
      ),
    );
  }

  Widget _buildStartingPointStep(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final learnerName = _nameController.text.trim().isEmpty
        ? 'Friend'
        : _nameController.text.trim();

    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Center(
            child: MascotView(
              mood: MascotMood.celebrating,
              outfit: MascotOutfit.scholar,
              size: 124,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Ready to start, $learnerName?',
            textAlign: TextAlign.center,
            style: textTheme.headlineLarge,
          ),
          const SizedBox(height: AppSpacing.xxs),
          BidiText(
            'اپنے سیکھنے کا آغاز کیسے کرنا چاہیں گے؟',
            languageCode: 'ur',
            textAlign: TextAlign.center,
            style: AppTypography.forLanguage('ur', color: palette.muted),
          ),
          const SizedBox(height: AppSpacing.lg),
          ExerciseCard(
            borderColor: palette.primary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.flag_circle_rounded,
                      color: palette.primary,
                      size: 32,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Start at Unit 1 — Basics',
                            style: textTheme.titleLarge,
                          ),
                          Text(
                            'New to English or want a fresh A1 foundation.',
                            style: textTheme.bodyMedium?.copyWith(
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
                  key: const Key('start_unit_1_button'),
                  label: 'START AT UNIT 1',
                  isLoading: _isSaving,
                  onPressed: _isSaving ? null : _finishWithStartUnit1,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ExerciseCard(
            borderColor: palette.purple,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.auto_awesome_rounded,
                      color: palette.purpleDark,
                      size: 32,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Take Adaptive Placement Test',
                            style: textTheme.titleLarge,
                          ),
                          Text(
                            '15 smart questions to find your CEFR level (A1–B2) '
                            'and unlock units right away.',
                            style: textTheme.bodyMedium?.copyWith(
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
                  key: const Key('take_placement_test_button'),
                  label: 'TAKE PLACEMENT TEST',
                  variant: ChunkyButtonVariant.secondary,
                  icon: Icons.quiz_rounded,
                  isLoading: _isSaving,
                  onPressed: _isSaving ? null : _finishWithPlacementTest,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CarouselSlide {
  const _CarouselSlide({
    required this.mood,
    required this.outfit,
    required this.titleEn,
    required this.titleUr,
    required this.descriptionEn,
    required this.descriptionUr,
    required this.accent,
  });

  final MascotMood mood;
  final MascotOutfit outfit;
  final String titleEn;
  final String titleUr;
  final String descriptionEn;
  final String descriptionUr;
  final Color accent;
}

class _GoalOption {
  const _GoalOption({
    required this.title,
    required this.subtitleUr,
    required this.xp,
    required this.minutes,
    required this.icon,
    this.recommended = false,
  });

  final String title;
  final String subtitleUr;
  final int xp;
  final String minutes;
  final IconData icon;
  final bool recommended;
}

class _UiToggleChip extends StatelessWidget {
  const _UiToggleChip({
    required this.label,
    required this.languageCode,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final String languageCode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.mdAll,
        child: AnimatedContainer(
          duration: AppMotion.duration(context, AppMotion.fast),
          constraints: const BoxConstraints(minHeight: AppSpacing.minTapTarget),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: selected
                ? palette.primary.withValues(alpha: 0.14)
                : palette.surfaceElevated,
            borderRadius: AppRadii.mdAll,
            border: Border.all(
              color: selected ? palette.primary : palette.border,
              width: 2,
            ),
          ),
          alignment: Alignment.center,
          child: Directionality(
            textDirection: AppTypography.textDirectionFor(languageCode),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.forLanguage(
                languageCode,
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: selected ? palette.primaryDark : palette.textStrong,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LanguageSelectionCard extends StatelessWidget {
  const _LanguageSelectionCard({
    required this.language,
    required this.selected,
    required this.featuredSubtitle,
    required this.onTap,
    super.key,
  });

  final SupportedLanguage language;
  final bool selected;
  final String featuredSubtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      selected: selected,
      label: '${language.englishName} (${language.nativeName})',
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.lgAll,
        child: AnimatedContainer(
          duration: AppMotion.duration(context, AppMotion.fast),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: selected
                ? palette.primary.withValues(alpha: 0.12)
                : palette.surfaceElevated,
            borderRadius: AppRadii.lgAll,
            border: Border.all(
              color: selected ? palette.primary : palette.border,
              width: 2,
            ),
          ),
          child: Row(
            children: <Widget>[
              Text(language.flagEmoji, style: const TextStyle(fontSize: 28)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Directionality(
                      textDirection: language.textDirection,
                      child: Text(
                        language.nativeName,
                        style: AppTypography.forLanguage(
                          language.code,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: selected
                              ? palette.primaryDark
                              : palette.textStrong,
                        ),
                      ),
                    ),
                    BidiText(
                      featuredSubtitle,
                      languageCode: language == SupportedLanguage.ur
                          ? 'ur'
                          : 'en',
                      style: textTheme.bodySmall?.copyWith(
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? palette.primary : palette.border,
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GoalSelectionCard extends StatelessWidget {
  const _GoalSelectionCard({
    required this.option,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final _GoalOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      selected: selected,
      label: '${option.title}, ${option.xp} XP per day',
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.lgAll,
        child: AnimatedContainer(
          duration: AppMotion.duration(context, AppMotion.fast),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: selected
                ? palette.primary.withValues(alpha: 0.12)
                : palette.surfaceElevated,
            borderRadius: AppRadii.lgAll,
            border: Border.all(
              color: selected ? palette.primary : palette.border,
              width: 2,
            ),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                option.icon,
                color: selected ? palette.primary : palette.muted,
                size: 26,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(
                          option.title,
                          style: textTheme.titleMedium?.copyWith(
                            color: selected
                                ? palette.primaryDark
                                : palette.textStrong,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        BidiText(
                          option.subtitleUr,
                          languageCode: 'ur',
                          style: AppTypography.forLanguage(
                            'ur',
                            fontSize: 13,
                            color: palette.muted,
                          ),
                        ),
                        if (option.recommended) ...<Widget>[
                          const SizedBox(width: AppSpacing.xs),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: palette.successTint,
                              borderRadius: AppRadii.pillAll,
                            ),
                            child: Padding(
                              padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: AppSpacing.xs,
                                vertical: 2,
                              ),
                              child: Text(
                                'Popular',
                                style: textTheme.labelSmall?.copyWith(
                                  color: palette.successDark,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      option.minutes,
                      style: textTheme.bodySmall?.copyWith(
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              XpChip(xp: option.xp),
            ],
          ),
        ),
      ),
    );
  }
}
