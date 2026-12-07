import 'dart:async';

import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/home/presentation/guidebook_screen.dart';
import 'package:fluento/features/home/presentation/home_path_screen.dart';
import 'package:fluento/features/home/presentation/jump_ahead_screen.dart';
import 'package:fluento/features/home/presentation/profile_switcher_screen.dart';
import 'package:fluento/features/onboarding/presentation/onboarding_screen.dart';
import 'package:fluento/features/onboarding/presentation/placement_test_screen.dart';
import 'package:fluento/features/onboarding/presentation/splash_screen.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Typed route path constants and path builders for Fluento navigation.
abstract final class AppRoutes {
  static const String splash = '/splash';
  static const String onboarding = '/onboarding';
  static const String placement = '/placement';

  static const String home = '/home';
  static const String practice = '/practice';
  static const String quests = '/quests';
  static const String league = '/league';
  static const String profile = '/profile';

  static const String profiles = '/profiles';
  static const String gallery = '/gallery';

  static const String lessonPattern = '/lesson/:lessonId';
  static const String guidebookPattern = '/guidebook/:unitId';
  static const String jumpAheadPattern = '/jump-ahead/:unitId';

  /// Builds the route path for a specific lesson by [lessonId].
  static String lesson(String lessonId) =>
      '/lesson/${Uri.encodeComponent(lessonId)}';

  /// Builds the route path for a unit guidebook by [unitId].
  static String guidebook(String unitId) =>
      '/guidebook/${Uri.encodeComponent(unitId)}';

  /// Builds the route path for a unit Jump-Ahead test by [unitId].
  static String jumpAhead(String unitId) =>
      '/jump-ahead/${Uri.encodeComponent(unitId)}';
}

/// Provides the application's [GoRouter] instance.
final Provider<GoRouter> goRouterProvider = Provider<GoRouter>((ref) {
  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutes.splash,
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.splash,
        name: 'splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        name: 'onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: AppRoutes.placement,
        name: 'placement',
        builder: (context, state) => const PlacementTestScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _AppShellScaffold(navigationShell: navigationShell);
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.home,
                name: 'home',
                builder: (context, state) => const HomePathScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.practice,
                name: 'practice',
                builder: (context, state) => const _TabPlaceholderHub(
                  title: 'Practice Hub',
                  subtitle:
                      'Spaced Repetition (SM-2) flashcards, mistake workouts, '
                      'and offline speaking studio are coming next.',
                  subtitleUr:
                      'فلیش کارڈز، غلطیوں کی دہرائی اور بولنے کی مشق یہاں دستیاب ہوگی۔',
                  mood: MascotMood.thinking,
                  outfit: MascotOutfit.scholar,
                  highlights: <String>[
                    'SM-2 Spaced Repetition Review Queue',
                    'Mistake Bank Targeted Drills',
                    'Offline Urdu ↔ English Phrasebook & Audio',
                  ],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.quests,
                name: 'quests',
                builder: (context, state) => const _TabPlaceholderHub(
                  title: 'Daily Quests & Shop',
                  subtitle:
                      'Complete 3 fresh offline quests each day to earn gems, '
                      'streak freezes, and Bolt outfits.',
                  subtitleUr:
                      'روزانہ اہداف مکمل کریں، جواہرات کمائیں اور نئے ملبوسات حاصل کریں۔',
                  mood: MascotMood.happy,
                  outfit: MascotOutfit.cricket,
                  highlights: <String>[
                    '3 Rotating Offline Daily Quests',
                    'Streak Freeze & Weekend Amulet Shop',
                    'Collectible Bolt Outfits (Scholar, Astronaut, Royal)',
                  ],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.league,
                name: 'league',
                builder: (context, state) => const _TabPlaceholderHub(
                  title: 'Offline Weekly League',
                  subtitle:
                      'Compete across 10 tiers from Bronze to Diamond against '
                      'deterministic offline study rivals.',
                  subtitleUr:
                      'برونز سے ڈائمنڈ لیگ تک ہفتہ وار مقابلے میں حصہ لیں۔',
                  mood: MascotMood.celebrating,
                  outfit: MascotOutfit.royal,
                  highlights: <String>[
                    '10 Weekly Tiers (Bronze → Diamond)',
                    'Promotion & Demotion Zones',
                    '100% Offline Deterministic Rivals',
                  ],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.profile,
                name: 'profile',
                builder: (context, state) => const _ProfileHubTab(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.lessonPattern,
        name: 'lesson',
        builder: (context, state) {
          final lessonId = state.pathParameters['lessonId'] ?? '';
          return LessonLaunchBridgeScreen(lessonId: lessonId);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.guidebookPattern,
        name: 'guidebook',
        builder: (context, state) {
          final unitId = state.pathParameters['unitId'] ?? '';
          return GuidebookScreen(unitId: unitId);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.jumpAheadPattern,
        name: 'jumpAhead',
        builder: (context, state) {
          final unitId = state.pathParameters['unitId'] ?? '';
          return JumpAheadScreen(unitId: unitId);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.profiles,
        name: 'profiles',
        builder: (context, state) => const ProfileSwitcherScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.gallery,
        name: 'gallery',
        builder: (context, state) => const DesignSystemGalleryScreen(),
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});

class _AppShellScaffold extends ConsumerWidget {
  const _AppShellScaffold({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.fluentoPalette;
    final uiLang = ref.watch(effectiveUiLanguageProvider);
    final isUrduUi = uiLang == 'ur';

    final destinations = <NavigationDestination>[
      NavigationDestination(
        icon: const Icon(Icons.map_outlined),
        selectedIcon: Icon(Icons.map_rounded, color: palette.primary),
        label: isUrduUi ? 'سیکھیں' : 'Learn',
      ),
      NavigationDestination(
        icon: const Icon(Icons.fitness_center_outlined),
        selectedIcon: Icon(
          Icons.fitness_center_rounded,
          color: palette.primary,
        ),
        label: isUrduUi ? 'مشق' : 'Practice',
      ),
      NavigationDestination(
        icon: const Icon(Icons.emoji_events_outlined),
        selectedIcon: Icon(Icons.emoji_events_rounded, color: palette.primary),
        label: isUrduUi ? 'اہداف' : 'Quests',
      ),
      NavigationDestination(
        icon: const Icon(Icons.leaderboard_outlined),
        selectedIcon: Icon(Icons.leaderboard_rounded, color: palette.primary),
        label: isUrduUi ? 'لیگ' : 'League',
      ),
      NavigationDestination(
        icon: const Icon(Icons.person_outline_rounded),
        selectedIcon: Icon(Icons.person_rounded, color: palette.primary),
        label: isUrduUi ? 'پروفائل' : 'Profile',
      ),
    ];

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Semantics(
        container: true,
        label: 'Primary navigation',
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: palette.border, width: 1.5)),
          ),
          child: NavigationBar(
            backgroundColor: palette.surfaceElevated,
            indicatorColor: palette.primary.withValues(alpha: 0.14),
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: (index) {
              navigationShell.goBranch(
                index,
                initialLocation: index == navigationShell.currentIndex,
              );
            },
            destinations: destinations,
          ),
        ),
      ),
    );
  }
}

class _TabPlaceholderHub extends StatelessWidget {
  const _TabPlaceholderHub({
    required this.title,
    required this.subtitle,
    required this.subtitleUr,
    required this.mood,
    required this.outfit,
    required this.highlights,
  });

  final String title;
  final String subtitle;
  final String subtitleUr;
  final MascotMood mood;
  final MascotOutfit outfit;
  final List<String> highlights;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.lg),
        children: <Widget>[
          Center(
            child: MascotView(mood: mood, outfit: outfit, size: 124),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: textTheme.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(color: palette.muted),
          ),
          const SizedBox(height: AppSpacing.xs),
          BidiText(
            subtitleUr,
            languageCode: 'ur',
            textAlign: TextAlign.center,
            style: AppTypography.forLanguage(
              'ur',
              fontSize: 15,
              color: palette.primaryDark,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          ExerciseCard(
            backgroundColor: palette.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (var i = 0; i < highlights.length; i++) ...<Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.check_circle_rounded,
                        color: palette.primary,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(highlights[i], style: textTheme.bodyMedium),
                      ),
                    ],
                  ),
                  if (i < highlights.length - 1)
                    const SizedBox(height: AppSpacing.sm),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileHubTab extends ConsumerWidget {
  const _ProfileHubTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final profile = ref.watch(activeProfileProvider).valueOrNull;
    final themeMode = ref.watch(themeModeProvider);
    final reduceMotion = ref.watch(reduceMotionProvider);
    final actions = ref.read(profileActionsProvider);

    final nativeLang = SupportedLanguage.fromCode(
      profile?.nativeLanguage ?? 'ur',
    );

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('Profile & Settings'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Switch learner profile',
            onPressed: () => context.push(AppRoutes.profiles),
            icon: const Icon(Icons.switch_account_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.md),
        children: <Widget>[
          ExerciseCard(
            borderColor: palette.primary.withValues(alpha: 0.4),
            child: Row(
              children: <Widget>[
                const MascotView(
                  mood: MascotMood.happy,
                  outfit: MascotOutfit.scholar,
                  size: 72,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        profile?.name ?? 'Learner',
                        style: textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'CEFR ${profile?.levelCefr ?? 'A1'} • '
                        '${nativeLang.flagEmoji} ${nativeLang.englishName} • '
                        '${profile?.dailyGoalXp ?? 20} XP/day',
                        style: textTheme.bodySmall?.copyWith(
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ChunkyButton(
            label: 'SWITCH / ADD LEARNER PROFILE',
            variant: ChunkyButtonVariant.secondary,
            icon: Icons.people_alt_rounded,
            onPressed: () => context.push(AppRoutes.profiles),
          ),
          const SizedBox(height: AppSpacing.sm),
          ChunkyButton(
            label: 'RETAKE PLACEMENT TEST',
            variant: ChunkyButtonVariant.secondary,
            icon: Icons.quiz_rounded,
            onPressed: () => context.push(AppRoutes.placement),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Appearance & Accessibility', style: textTheme.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          ExerciseCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('Theme Mode', style: textTheme.labelLarge),
                const SizedBox(height: AppSpacing.xs),
                SegmentedButton<ThemeMode>(
                  segments: const <ButtonSegment<ThemeMode>>[
                    ButtonSegment<ThemeMode>(
                      value: ThemeMode.system,
                      label: Text('System'),
                    ),
                    ButtonSegment<ThemeMode>(
                      value: ThemeMode.light,
                      label: Text('Light'),
                    ),
                    ButtonSegment<ThemeMode>(
                      value: ThemeMode.dark,
                      label: Text('Dark'),
                    ),
                  ],
                  selected: <ThemeMode>{themeMode},
                  onSelectionChanged: (selection) {
                    if (selection.isNotEmpty) {
                      unawaited(actions.setThemeMode(selection.first));
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Reduce Motion'),
                  subtitle: const Text(
                    'Minimizes animations and confetti bursts.',
                  ),
                  value: reduceMotion,
                  onChanged: (value) =>
                      unawaited(actions.setReduceMotion(value)),
                ),
                if (profile != null)
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Interface in ${nativeLang.nativeName}'),
                    subtitle: Text(
                      nativeLang.isRtl
                          ? 'Switches app layout to RTL (${nativeLang.englishName})'
                          : 'Uses ${nativeLang.englishName} interface labels',
                    ),
                    value: profile.uiLanguage == nativeLang.code,
                    onChanged: (useNative) {
                      unawaited(
                        actions.updateLanguages(
                          profile.id,
                          uiLanguage: useNative ? nativeLang.code : 'en',
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ChunkyButton(
            label: 'DESIGN SYSTEM GALLERY',
            variant: ChunkyButtonVariant.ghost,
            icon: Icons.palette_outlined,
            onPressed: () => context.push(AppRoutes.gallery),
          ),
        ],
      ),
    );
  }
}

/// Phase 2 Lesson launch bridge screen that loads the selected [Lesson] and
/// its [Exercise] list from SQLite, ready for the Phase 3 interactive player.
class LessonLaunchBridgeScreen extends ConsumerStatefulWidget {
  const LessonLaunchBridgeScreen({required this.lessonId, super.key});

  final String lessonId;

  @override
  ConsumerState<LessonLaunchBridgeScreen> createState() =>
      _LessonLaunchBridgeScreenState();
}

class _LessonLaunchBridgeScreenState
    extends ConsumerState<LessonLaunchBridgeScreen> {
  late Future<_LessonPreviewData> _previewFuture;

  @override
  void initState() {
    super.initState();
    _previewFuture = _load();
  }

  Future<_LessonPreviewData> _load() async {
    final contentDao = ref.read(contentDaoProvider);
    final lesson = await contentDao.getLessonById(widget.lessonId);
    final exercises = await contentDao.getExercisesForLesson(widget.lessonId);
    return _LessonPreviewData(lesson: lesson, exercises: exercises);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final uiLang = ref.watch(effectiveUiLanguageProvider);
    final nativeLang = ref.watch(effectiveNativeLanguageProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('Lesson Preview')),
      body: FutureBuilder<_LessonPreviewData>(
        future: _previewFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final lesson = snapshot.data?.lesson;
          final exercises = snapshot.data?.exercises ?? const <Exercise>[];
          if (lesson == null) {
            return EmptyStateView(
              mood: MascotMood.sad,
              title: 'Lesson not found',
              subtitle: 'Could not locate lesson ${widget.lessonId}.',
              actionLabel: 'BACK TO PATH',
              onAction: () => context.go(AppRoutes.home),
            );
          }

          final title = L10nMap.resolve(
            lesson.titleJson,
            uiLang,
            fallback: lesson.id,
          );
          final objectives = L10nMap.decodeJsonList(
            lesson.objectivesJson,
          ).whereType<String>().toList();
          final grammarNote = L10nMap.resolve(
            lesson.grammarNoteJson,
            nativeLang,
          );

          return Padding(
            padding: const EdgeInsetsDirectional.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  child: ListView(
                    children: <Widget>[
                      const Center(
                        child: MascotView(mood: MascotMood.happy, size: 108),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      BidiText(
                        title,
                        languageCode: uiLang,
                        textAlign: TextAlign.center,
                        style: textTheme.headlineMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          XpChip(xp: lesson.xpReward, showPlus: true),
                          const SizedBox(width: AppSpacing.xs),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius: AppRadii.pillAll,
                              border: Border.all(color: palette.border),
                            ),
                            child: Padding(
                              padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xxs + 2,
                              ),
                              child: Text(
                                '${exercises.length} exercises ready',
                                style: textTheme.labelMedium,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (objectives.isNotEmpty) ...<Widget>[
                        const SizedBox(height: AppSpacing.lg),
                        Text('Objectives', style: textTheme.titleLarge),
                        const SizedBox(height: AppSpacing.xs),
                        ExerciseCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              for (final obj in objectives) ...<Widget>[
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Icon(
                                      Icons.check_rounded,
                                      size: 18,
                                      color: palette.success,
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Expanded(child: Text(obj)),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.xxs),
                              ],
                            ],
                          ),
                        ),
                      ],
                      if (grammarNote.isNotEmpty) ...<Widget>[
                        const SizedBox(height: AppSpacing.md),
                        Text('Grammar Tip', style: textTheme.titleLarge),
                        const SizedBox(height: AppSpacing.xs),
                        ExerciseCard(
                          backgroundColor: palette.surface,
                          child: BidiText(
                            grammarNote,
                            languageCode: nativeLang,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                ChunkyButton(
                  label: 'BACK TO LEARNING PATH',
                  onPressed: () => context.pop(),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _LessonPreviewData {
  const _LessonPreviewData({required this.lesson, required this.exercises});

  final Lesson? lesson;
  final List<Exercise> exercises;
}
