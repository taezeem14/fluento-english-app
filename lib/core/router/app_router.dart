import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/gamification/presentation/achievements_screen.dart';
import 'package:fluento/features/gamification/presentation/league_screen.dart';
import 'package:fluento/features/gamification/presentation/quests_screen.dart';
import 'package:fluento/features/gamification/presentation/shop_screen.dart';
import 'package:fluento/features/gamification/presentation/streak_hearts_hub_screen.dart';
import 'package:fluento/features/home/presentation/guidebook_screen.dart';
import 'package:fluento/features/home/presentation/home_path_screen.dart';
import 'package:fluento/features/home/presentation/jump_ahead_screen.dart';
import 'package:fluento/features/home/presentation/profile_switcher_screen.dart';
import 'package:fluento/features/lesson/presentation/lesson_player_screen.dart';
import 'package:fluento/features/onboarding/presentation/onboarding_screen.dart';
import 'package:fluento/features/onboarding/presentation/placement_test_screen.dart';
import 'package:fluento/features/onboarding/presentation/splash_screen.dart';
import 'package:fluento/features/practice/presentation/practice_hub_screen.dart';
import 'package:fluento/features/practice/presentation/srs_review_screen.dart';
import 'package:fluento/features/practice/presentation/word_detail_screen.dart';
import 'package:fluento/features/practice/presentation/words_collection_screen.dart';
import 'package:fluento/features/profile/presentation/profile_screen.dart';
import 'package:fluento/features/profile/presentation/settings_screen.dart';
import 'package:fluento/features/profile/presentation/share_and_backup_screens.dart';
import 'package:fluento/features/stats/presentation/stats_screen.dart';
import 'package:fluento/features/translator/presentation/translator_screen.dart';
import 'package:fluento/features/tutor/presentation/ai_tutor_screen.dart';
import 'package:fluento/l10n/generated/app_localizations.dart';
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
  static const String shop = '/shop';
  static const String achievements = '/achievements';
  static const String streakHearts = '/streak-hearts';
  static const String words = '/words';
  static const String translator = '/translator';
  static const String tutor = '/tutor';
  static const String stats = '/stats';
  static const String settings = '/settings';
  static const String shareProgress = '/share-progress';
  static const String qrTransfer = '/qr-transfer';

  static const String lessonPattern = '/lesson/:lessonId';
  static const String guidebookPattern = '/guidebook/:unitId';
  static const String jumpAheadPattern = '/jump-ahead/:unitId';
  static const String wordPattern = '/word/:vocabId';
  static const String practiceSessionPattern = '/practice-session/:mode';

  /// Builds the route path for a specific lesson by [lessonId].
  static String lesson(String lessonId) =>
      '/lesson/${Uri.encodeComponent(lessonId)}';

  /// Builds the route path for a unit guidebook by [unitId].
  static String guidebook(String unitId) =>
      '/guidebook/${Uri.encodeComponent(unitId)}';

  /// Builds the route path for a unit Jump-Ahead test by [unitId].
  static String jumpAhead(String unitId) =>
      '/jump-ahead/${Uri.encodeComponent(unitId)}';

  /// Builds the route path for a vocabulary word detail page by [vocabId].
  static String wordDetail(String vocabId) =>
      '/word/${Uri.encodeComponent(vocabId)}';

  /// Builds the route path for a practice drill session (`smart`, `mistakes`,
  /// `listening`, or `speaking`).
  static String practiceSession(String mode) =>
      '/practice-session/${Uri.encodeComponent(mode)}';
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
                builder: (context, state) => const PracticeHubScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.quests,
                name: 'quests',
                builder: (context, state) => const QuestsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.league,
                name: 'league',
                builder: (context, state) => const LeagueScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.profile,
                name: 'profile',
                builder: (context, state) => const ProfileScreen(),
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
          return LessonPlayerScreen(lessonId: lessonId);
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
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.shop,
        name: 'shop',
        builder: (context, state) => const ShopScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.achievements,
        name: 'achievements',
        builder: (context, state) => const AchievementsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.streakHearts,
        name: 'streakHearts',
        builder: (context, state) => const StreakHeartsHubScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.words,
        name: 'words',
        builder: (context, state) => const WordsCollectionScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.wordPattern,
        name: 'wordDetail',
        builder: (context, state) {
          final vocabId = state.pathParameters['vocabId'] ?? '';
          return WordDetailScreen(vocabId: vocabId);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.practiceSessionPattern,
        name: 'practiceSession',
        builder: (context, state) {
          final mode = state.pathParameters['mode'] ?? PracticeDrillModes.smart;
          return SrsReviewScreen(mode: mode);
        },
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.translator,
        name: 'translator',
        builder: (context, state) => const TranslatorScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.tutor,
        name: 'tutor',
        builder: (context, state) => const AiTutorScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.stats,
        name: 'stats',
        builder: (context, state) => const StatsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.settings,
        name: 'settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.shareProgress,
        name: 'shareProgress',
        builder: (context, state) => const ShareProgressScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.qrTransfer,
        name: 'qrTransfer',
        builder: (context, state) => const QrProgressScreen(),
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
    final l10n = AppLocalizations.of(context);

    final destinations = <NavigationDestination>[
      NavigationDestination(
        icon: const Icon(Icons.map_outlined),
        selectedIcon: Icon(Icons.map_rounded, color: palette.primary),
        label: l10n.navLearn,
      ),
      NavigationDestination(
        icon: const Icon(Icons.fitness_center_outlined),
        selectedIcon: Icon(
          Icons.fitness_center_rounded,
          color: palette.primary,
        ),
        label: l10n.navPractice,
      ),
      NavigationDestination(
        icon: const Icon(Icons.emoji_events_outlined),
        selectedIcon: Icon(Icons.emoji_events_rounded, color: palette.primary),
        label: l10n.navQuests,
      ),
      NavigationDestination(
        icon: const Icon(Icons.leaderboard_outlined),
        selectedIcon: Icon(Icons.leaderboard_rounded, color: palette.primary),
        label: l10n.navLeague,
      ),
      NavigationDestination(
        icon: const Icon(Icons.person_outline_rounded),
        selectedIcon: Icon(Icons.person_rounded, color: palette.primary),
        label: l10n.navProfile,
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
            height: 68,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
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
