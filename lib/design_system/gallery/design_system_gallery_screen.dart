import 'package:flutter/material.dart';

import '../components/chunky_button.dart';
import '../components/confetti_overlay.dart';
import '../components/counters.dart';
import '../components/exercise_card.dart';
import '../components/feedback_sheet.dart';
import '../components/feedback_widgets.dart';
import '../components/lesson_node.dart';
import '../components/mascot_view.dart';
import '../components/progress_bar.dart';
import '../components/unit_header.dart';
import '../theme/app_theme.dart';
import '../tokens/app_colors.dart';
import '../tokens/app_spacing.dart';

/// Interactive design system showcase screen displaying every BLUE Fluento
/// component, all 6 [MascotMood] states, Light/Dark switching, and LTR/RTL
/// directionality switching.
class DesignSystemGalleryScreen extends StatefulWidget {
  const DesignSystemGalleryScreen({
    this.initialDarkMode = false,
    this.initialRtl = false,
    this.animate = true,
    super.key,
  });

  /// Starts the gallery in dark mode when true.
  final bool initialDarkMode;

  /// Starts the gallery in RTL Urdu mode when true.
  final bool initialRtl;

  /// Controls looping animations (disable for deterministic golden tests).
  final bool animate;

  @override
  State<DesignSystemGalleryScreen> createState() =>
      _DesignSystemGalleryScreenState();
}

class _DesignSystemGalleryScreenState extends State<DesignSystemGalleryScreen> {
  late bool _isDarkMode;
  late bool _isRtl;
  MascotOutfit _selectedOutfit = MascotOutfit.classic;
  double _progress = 0.65;
  int _selectedOption = 1;
  bool _showConfetti = false;
  bool _showCorrectFeedback = true;

  @override
  void initState() {
    super.initState();
    _isDarkMode = widget.initialDarkMode;
    _isRtl = widget.initialRtl;
  }

  @override
  Widget build(BuildContext context) {
    final langCode = _isRtl ? 'ur' : 'en';
    final theme = _isDarkMode
        ? AppTheme.dark(languageCode: langCode)
        : AppTheme.light(languageCode: langCode);

    return Theme(
      data: theme,
      child: Directionality(
        textDirection: _isRtl ? TextDirection.rtl : TextDirection.ltr,
        child: Builder(
          builder: (context) {
            final palette = context.fluentoPalette;
            return Scaffold(
              backgroundColor: palette.background,
              appBar: AppBar(
                title: const Text('Fluento Design System'),
                actions: <Widget>[
                  IconButton(
                    tooltip: _isRtl ? 'Switch to LTR' : 'Switch to RTL',
                    onPressed: () => setState(() => _isRtl = !_isRtl),
                    icon: Icon(
                      _isRtl
                          ? Icons.format_textdirection_r_to_l_rounded
                          : Icons.format_textdirection_l_to_r_rounded,
                    ),
                  ),
                  IconButton(
                    tooltip: _isDarkMode
                        ? 'Switch to Light Mode'
                        : 'Switch to Dark Mode',
                    onPressed: () => setState(() => _isDarkMode = !_isDarkMode),
                    icon: Icon(
                      _isDarkMode
                          ? Icons.light_mode_rounded
                          : Icons.dark_mode_rounded,
                    ),
                  ),
                ],
              ),
              body: Stack(
                children: <Widget>[
                  ListView(
                    padding: const EdgeInsetsDirectional.all(AppSpacing.md),
                    children: <Widget>[
                      _GallerySection(
                        title: 'Controls & Counters',
                        child: Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            StreakFlame(
                              days: 14,
                              onTap: () => FluentoToast.show(
                                context,
                                message: '14-day streak burning bright!',
                              ),
                            ),
                            const StreakFlame(days: 0, isActiveToday: false),
                            const GemCounter(gems: 480),
                            const HeartCounter(
                              hearts: 4,
                              regenCountdown: '12:04',
                            ),
                            const XpChip(xp: 25, showPlus: true),
                          ],
                        ),
                      ),
                      _GallerySection(
                        title: 'Progress Bar & Confetti',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            FluentoProgressBar(value: _progress),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: ChunkyButton(
                                    label: 'Advance +15%',
                                    variant: ChunkyButtonVariant.secondary,
                                    onPressed: () => setState(() {
                                      _progress = _progress >= 1
                                          ? 0.15
                                          : (_progress + 0.15).clamp(0, 1);
                                    }),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: ChunkyButton(
                                    label: 'Confetti!',
                                    icon: Icons.celebration_rounded,
                                    onPressed: () =>
                                        setState(() => _showConfetti = true),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      _GallerySection(
                        title: 'Bolt Mascot — All 6 Moods & Outfits',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              children: <Widget>[
                                for (final outfit in MascotOutfit.values)
                                  ChoiceChip(
                                    label: Text(outfit.name),
                                    selected: _selectedOutfit == outfit,
                                    onSelected: (_) => setState(
                                      () => _selectedOutfit = outfit,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Wrap(
                              spacing: AppSpacing.md,
                              runSpacing: AppSpacing.md,
                              alignment: WrapAlignment.spaceEvenly,
                              children: <Widget>[
                                for (final mood in MascotMood.values)
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      MascotView(
                                        mood: mood,
                                        outfit: _selectedOutfit,
                                        size: 92,
                                        animate: widget.animate,
                                      ),
                                      const SizedBox(height: AppSpacing.xxs),
                                      Text(
                                        mood.name,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.labelMedium,
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      _GallerySection(
                        title: 'Chunky Buttons',
                        child: Column(
                          children: <Widget>[
                            ChunkyButton(
                              label: 'PRIMARY CONTINUE',
                              icon: Icons.play_arrow_rounded,
                              onPressed: () => FluentoToast.show(
                                context,
                                message: 'Primary button pressed',
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            ChunkyButton(
                              label: 'SUCCESS CHECK',
                              variant: ChunkyButtonVariant.success,
                              onPressed: () {},
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            ChunkyButton(
                              label: 'DANGER ACTION',
                              variant: ChunkyButtonVariant.danger,
                              onPressed: () => FluentoToast.show(
                                context,
                                message: 'Something went wrong',
                                isError: true,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            ChunkyButton(
                              label: 'WARNING BOOST',
                              variant: ChunkyButtonVariant.warning,
                              onPressed: () {},
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            ChunkyButton(
                              label: 'SECONDARY OUTLINE',
                              variant: ChunkyButtonVariant.secondary,
                              onPressed: () {},
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            ChunkyButton(
                              label: 'GHOST SKIP',
                              variant: ChunkyButtonVariant.ghost,
                              onPressed: () {},
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            const Row(
                              children: <Widget>[
                                Expanded(
                                  child: ChunkyButton(
                                    label: 'DISABLED',
                                    onPressed: null,
                                  ),
                                ),
                                SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: ChunkyButton(
                                    label: 'LOADING',
                                    isLoading: true,
                                    onPressed: null,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      _GallerySection(
                        title: 'Unit Header & Lesson Nodes',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            UnitHeader(
                              unitBadge: 'UNIT 1',
                              title: _isRtl
                                  ? 'بنیادی سلام و دعا'
                                  : 'Everyday Greetings',
                              subtitle: _isRtl
                                  ? 'روزمرہ انگریزی جملے اور تعارف سیکھیں'
                                  : 'Introduce yourself and greet friends politely',
                              onGuidebookTap: () => FluentoToast.show(
                                context,
                                message: 'Opened Unit 1 Guidebook',
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Wrap(
                              spacing: AppSpacing.md,
                              runSpacing: AppSpacing.md,
                              alignment: WrapAlignment.spaceEvenly,
                              children: <Widget>[
                                LessonNode(
                                  state: LessonNodeState.completed,
                                  title: 'Completed',
                                  animate: widget.animate,
                                  onTap: () {},
                                ),
                                LessonNode(
                                  state: LessonNodeState.active,
                                  progress: 0.6,
                                  title: 'Active',
                                  animate: widget.animate,
                                  onTap: () {},
                                ),
                                LessonNode(
                                  state: LessonNodeState.legendary,
                                  icon: Icons.auto_awesome_rounded,
                                  title: 'Legendary',
                                  animate: widget.animate,
                                  onTap: () {},
                                ),
                                LessonNode(
                                  state: LessonNodeState.locked,
                                  title: 'Locked',
                                  animate: widget.animate,
                                  onTap: () {},
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      _GallerySection(
                        title: 'Exercise Card, Word Tiles & Answer Options',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            const ExerciseCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  BidiText(
                                    'Translate: میں پانی پیتا ہوں',
                                    languageCode: 'ur',
                                  ),
                                  SizedBox(height: AppSpacing.xs),
                                  BidiText(
                                    'I drink water every morning.',
                                    languageCode: 'en',
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              children: <Widget>[
                                WordTile(word: 'I', onTap: () {}),
                                WordTile(
                                  word: 'drink',
                                  state: WordTileState.selected,
                                  onTap: () {},
                                ),
                                WordTile(
                                  word: 'water',
                                  state: WordTileState.placeholder,
                                  onTap: () {},
                                ),
                                WordTile(
                                  word: 'پانی',
                                  languageCode: 'ur',
                                  onTap: () {},
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),
                            AnswerOption(
                              keyBadge: '1',
                              text: 'Good morning!',
                              subtitle: 'صبح بخیر!',
                              state: _selectedOption == 1
                                  ? AnswerOptionState.selected
                                  : AnswerOptionState.idle,
                              onTap: () => setState(() => _selectedOption = 1),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            AnswerOption(
                              keyBadge: '2',
                              text: 'How are you?',
                              subtitle: 'آپ کیسے ہیں؟',
                              state: AnswerOptionState.correct,
                              onTap: () {},
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            AnswerOption(
                              keyBadge: '3',
                              text: 'Good night',
                              subtitle: 'شب بخیر',
                              state: AnswerOptionState.incorrect,
                              onTap: () {},
                            ),
                          ],
                        ),
                      ),
                      _GallerySection(
                        title: 'Feedback Sheet',
                        child: Column(
                          children: <Widget>[
                            ChunkyButton(
                              label: _showCorrectFeedback
                                  ? 'Preview Incorrect Sheet'
                                  : 'Preview Correct Sheet',
                              variant: ChunkyButtonVariant.secondary,
                              onPressed: () => setState(
                                () => _showCorrectFeedback =
                                    !_showCorrectFeedback,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            ClipRRect(
                              borderRadius: AppRadii.lgAll,
                              child: FeedbackSheet(
                                isCorrect: _showCorrectFeedback,
                                correctAnswer: 'She drinks tea every day.',
                                nativeExplanation:
                                    'مفرد فاعل (She) کے ساتھ فعل میں s کا اضافہ ہوتا ہے۔',
                                whyDetails:
                                    'Present Simple tense میں he, she, it کے ساتھ verb کے آخر میں s یا es لگاتے ہیں (drink → drinks)۔',
                                onReportIssue: () => FluentoToast.show(
                                  context,
                                  message: 'Issue report dialog opened',
                                ),
                                onContinue: () => FluentoToast.show(
                                  context,
                                  message: 'Continued to next exercise',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _GallerySection(
                        title: 'Skeleton & Empty State',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            SkeletonBox(
                              height: 20,
                              width: 180,
                              animate: widget.animate,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            SkeletonBox(height: 54, animate: widget.animate),
                            const SizedBox(height: AppSpacing.md),
                            EmptyStateView(
                              title: 'No mistakes to review!',
                              subtitle:
                                  'Bolt says your accuracy is spotless. Complete a new lesson to earn more XP.',
                              mood: MascotMood.happy,
                              outfit: _selectedOutfit,
                              actionLabel: 'START LESSON',
                              animateMascot: widget.animate,
                              onAction: () => FluentoToast.show(
                                context,
                                message: 'Starting next lesson!',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Positioned.fill(
                    child: FluentoConfetti(
                      isPlaying: _showConfetti,
                      onComplete: () {
                        if (mounted) {
                          setState(() => _showConfetti = false);
                        }
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _GallerySection extends StatelessWidget {
  const _GallerySection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;

    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: palette.primaryDark,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          child,
        ],
      ),
    );
  }
}
