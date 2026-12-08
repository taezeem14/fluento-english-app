import 'dart:async';
import 'dart:math' as math;

import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/database_providers.dart';
import 'package:fluento/core/router/app_router.dart';
import 'package:fluento/core/utils/l10n_map.dart';
import 'package:fluento/design_system/design_system.dart';
import 'package:fluento/features/gamification/domain/hearts_engine.dart';
import 'package:fluento/features/gamification/domain/streak_engine.dart';
import 'package:fluento/features/lesson/data/hybrid_lesson_generator.dart';
import 'package:fluento/features/lesson/presentation/online_lesson_creator_sheet.dart';
import 'package:fluento/features/profile/presentation/profile_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Streams all curriculum units in display order.
final StreamProvider<List<Unit>> unitsStreamProvider =
    StreamProvider<List<Unit>>((ref) {
      return ref.watch(contentDaoProvider).watchUnits();
    });

/// Streams all curriculum skills across all units.
final StreamProvider<List<Skill>> skillsStreamProvider =
    StreamProvider<List<Skill>>((ref) {
      return ref.watch(contentDaoProvider).watchAllSkills();
    });

/// Loads all lessons, automatically refreshing when units change.
final FutureProvider<List<Lesson>> allLessonsProvider =
    FutureProvider<List<Lesson>>((ref) {
      ref.watch(unitsStreamProvider);
      return ref.watch(contentDaoProvider).getAllLessons();
    });

/// Streams lesson progress entries for the currently active learner profile.
final StreamProvider<List<LessonProgressEntry>> activeLessonProgressProvider =
    StreamProvider<List<LessonProgressEntry>>((ref) {
      final profile = ref.watch(activeProfileProvider).valueOrNull;
      if (profile == null) {
        return Stream<List<LessonProgressEntry>>.value(
          const <LessonProgressEntry>[],
        );
      }
      return ref
          .watch(progressDaoProvider)
          .watchLessonProgressForProfile(profile.id);
    });

/// Streams the active learner's hearts state.
final StreamProvider<HeartsStateData?> activeHeartsProvider =
    StreamProvider<HeartsStateData?>((ref) {
      final profile = ref.watch(activeProfileProvider).valueOrNull;
      if (profile == null) {
        return Stream<HeartsStateData?>.value(null);
      }
      return ref.watch(gamificationDaoProvider).watchHeartsState(profile.id);
    });

/// Streams the active learner's gems wallet.
final StreamProvider<GemsWalletData?> activeGemsProvider =
    StreamProvider<GemsWalletData?>((ref) {
      final profile = ref.watch(activeProfileProvider).valueOrNull;
      if (profile == null) {
        return Stream<GemsWalletData?>.value(null);
      }
      return ref.watch(gamificationDaoProvider).watchGemsWallet(profile.id);
    });

/// Streams the active learner's streak day history.
final StreamProvider<List<StreakDay>> activeStreakDaysProvider =
    StreamProvider<List<StreakDay>>((ref) {
      final profile = ref.watch(activeProfileProvider).valueOrNull;
      if (profile == null) {
        return Stream<List<StreakDay>>.value(const <StreakDay>[]);
      }
      return ref.watch(gamificationDaoProvider).watchStreakDays(profile.id);
    });

/// Streams today's earned XP for the active learner.
final StreamProvider<int> activeTodayXpProvider = StreamProvider<int>((ref) {
  final profile = ref.watch(activeProfileProvider).valueOrNull;
  if (profile == null) {
    return Stream<int>.value(0);
  }
  final todayKey = StreakEngine.formatLocalDate(DateTime.now());
  return ref
      .watch(gamificationDaoProvider)
      .watchXpForDate(profile.id, todayKey);
});

/// Winding Duolingo-style home learning path displaying all 6 CEFR units,
/// 30 skills, live gamification status bar, Bolt tip card, Guidebook links,
/// and Jump-Ahead test-out actions on locked units.
class HomePathScreen extends ConsumerWidget {
  const HomePathScreen({super.key});

  static const HeartsEngine _heartsEngine = HeartsEngine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.fluentoPalette;
    final profile = ref.watch(activeProfileProvider).valueOrNull;
    final uiLang = ref.watch(effectiveUiLanguageProvider);
    final nativeLang = ref.watch(effectiveNativeLanguageProvider);
    final unitsAsync = ref.watch(unitsStreamProvider);
    final skillsAsync = ref.watch(skillsStreamProvider);
    final lessonsAsync = ref.watch(allLessonsProvider);
    final progressList =
        ref.watch(activeLessonProgressProvider).valueOrNull ??
        const <LessonProgressEntry>[];
    final heartsData = ref.watch(activeHeartsProvider).valueOrNull;
    final gemsData = ref.watch(activeGemsProvider).valueOrNull;
    final streakDays =
        ref.watch(activeStreakDaysProvider).valueOrNull ?? const <StreakDay>[];
    final todayXp = ref.watch(activeTodayXpProvider).valueOrNull ?? 0;

    final nowUtc = DateTime.now().toUtc();
    final rawSnapshot = heartsData == null
        ? HeartsSnapshot(
            hearts: HeartsEngine.defaultMaxHearts,
            lastRegenAtUtc: nowUtc,
          )
        : HeartsSnapshot(
            hearts: heartsData.hearts,
            maxHearts: heartsData.maxHearts,
            lastRegenAtUtc: heartsData.lastRegenAt.toUtc(),
            isUnlimited: heartsData.isUnlimited,
          );
    final liveHearts = _heartsEngine.computeCurrent(rawSnapshot, nowUtc);
    final nextRegen = _heartsEngine.timeUntilNextHeart(rawSnapshot, nowUtc);
    final streakInfo = _computeStreakSummary(streakDays);

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _HomeStatusBar(
              profile: profile,
              streakDays: streakInfo.days,
              isStreakActiveToday: streakInfo.activeToday,
              gems: gemsData?.balance ?? 0,
              hearts: liveHearts,
              regenCountdown: _formatCountdown(nextRegen),
              onProfileTap: () => context.push(AppRoutes.profiles),
              onStreakTap: () => context.push(AppRoutes.streakHearts),
              onGemsTap: () => context.push(AppRoutes.shop),
              onHeartsTap: () => context.push(AppRoutes.streakHearts),
              onTutorTap: () => context.push(AppRoutes.tutor),
              onTranslatorTap: () => context.push(AppRoutes.translator),
              onAddTopicTap: () =>
                  unawaited(showOnlineLessonCreatorSheet(context)),
            ),
            Divider(height: 1, thickness: 1.5, color: palette.border),
            Expanded(
              child: _buildPathBody(
                context: context,
                unitsAsync: unitsAsync,
                skillsAsync: skillsAsync,
                lessonsAsync: lessonsAsync,
                progressList: progressList,
                profile: profile,
                uiLang: uiLang,
                nativeLang: nativeLang,
                todayXp: todayXp,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPathBody({
    required BuildContext context,
    required AsyncValue<List<Unit>> unitsAsync,
    required AsyncValue<List<Skill>> skillsAsync,
    required AsyncValue<List<Lesson>> lessonsAsync,
    required List<LessonProgressEntry> progressList,
    required Profile? profile,
    required String uiLang,
    required String nativeLang,
    required int todayXp,
  }) {
    if (unitsAsync.isLoading ||
        skillsAsync.isLoading ||
        lessonsAsync.isLoading) {
      return const _PathLoadingSkeleton();
    }

    if (unitsAsync.hasError) {
      return EmptyStateView(
        mood: MascotMood.sad,
        title: 'Could not load course units',
        subtitle: '${unitsAsync.error}',
      );
    }

    final units = unitsAsync.valueOrNull ?? const <Unit>[];
    final skills = skillsAsync.valueOrNull ?? const <Skill>[];
    final lessons = lessonsAsync.valueOrNull ?? const <Lesson>[];

    if (units.isEmpty) {
      return const EmptyStateView(
        title: 'Curriculum is getting ready',
        subtitle: 'Offline course units will appear here momentarily.',
      );
    }

    final progressByLesson = <String, LessonProgressEntry>{
      for (final entry in progressList) entry.lessonId: entry,
    };

    final skillsByUnit = <String, List<Skill>>{};
    for (final skill in skills) {
      skillsByUnit.putIfAbsent(skill.unitId, () => <Skill>[]).add(skill);
    }
    for (final list in skillsByUnit.values) {
      list.sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    }

    final lessonsBySkill = <String, List<Lesson>>{};
    for (final lesson in lessons) {
      lessonsBySkill.putIfAbsent(lesson.skillId, () => <Lesson>[]).add(lesson);
    }
    for (final list in lessonsBySkill.values) {
      list.sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    }

    // Build ordered path models so exactly one active frontier node pulses.
    final unitBlocks = <_UnitPathModel>[];
    var activeFrontierAssigned = false;

    for (final unit in units) {
      final unitSkills = skillsByUnit[unit.id] ?? const <Skill>[];
      final nodes = <_SkillNodeModel>[];
      var unitHasUnlockedNode = false;

      for (final skill in unitSkills) {
        final skillLessons = lessonsBySkill[skill.id] ?? const <Lesson>[];
        var completedCount = 0;
        var crownsSum = 0;
        var hasExplicitAvailable = false;
        Lesson? nextLesson;

        for (final lesson in skillLessons) {
          final prog = progressByLesson[lesson.id];
          if (prog?.status == 'completed') {
            completedCount++;
            crownsSum += prog?.crowns ?? 1;
          } else {
            nextLesson ??= lesson;
            if (prog?.status == 'available' || prog?.status == 'in_progress') {
              hasExplicitAvailable = true;
            }
          }
        }

        final totalLessons = skillLessons.length;
        final allCompleted = totalLessons > 0 && completedCount == totalLessons;
        final isLegendary = allCompleted && (crownsSum / totalLessons) >= 3.0;

        final LessonNodeState nodeState;
        if (isLegendary) {
          nodeState = LessonNodeState.legendary;
          unitHasUnlockedNode = true;
        } else if (allCompleted) {
          nodeState = LessonNodeState.completed;
          unitHasUnlockedNode = true;
        } else if (!activeFrontierAssigned ||
            hasExplicitAvailable ||
            unit.id == HybridLessonGeneratorRepository.customUnitId) {
          nodeState = LessonNodeState.active;
          if (unit.id != HybridLessonGeneratorRepository.customUnitId) {
            activeFrontierAssigned = true;
          }
          unitHasUnlockedNode = true;
        } else {
          nodeState = LessonNodeState.locked;
        }

        final targetLesson =
            nextLesson ?? (skillLessons.isNotEmpty ? skillLessons.first : null);
        final progressRatio = totalLessons > 0
            ? completedCount / totalLessons
            : 0.0;

        nodes.add(
          _SkillNodeModel(
            skill: skill,
            state: nodeState,
            progress: progressRatio,
            completedLessons: completedCount,
            totalLessons: totalLessons,
            targetLessonId: targetLesson?.id,
          ),
        );
      }

      unitBlocks.add(
        _UnitPathModel(
          unit: unit,
          nodes: nodes,
          isFullyLocked:
              !unitHasUnlockedNode &&
              unit.orderIndex > 0 &&
              unit.id != HybridLessonGeneratorRepository.customUnitId,
          hasActiveNode: nodes.any((n) => n.state == LessonNodeState.active),
        ),
      );
    }

    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final dailyGoal = profile?.dailyGoalXp ?? 20;

    return CustomScrollView(
      key: const Key('home_path_scroll_view'),
      slivers: <Widget>[
        for (
          var unitPos = 0;
          unitPos < unitBlocks.length;
          unitPos++
        ) ...<Widget>[
          if (unitPos == 1)
            SliverPadding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: _OnlineLessonLauncherBanner(
                      nativeLang: nativeLang,
                      onTap: () =>
                          unawaited(showOnlineLessonCreatorSheet(context)),
                    ),
                  ),
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            sliver: SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: _buildUnitHeaderSection(
                    context: context,
                    block: unitBlocks[unitPos],
                    uiLang: uiLang,
                    nativeLang: nativeLang,
                    todayXp: todayXp,
                    dailyGoal: dailyGoal,
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.md,
            ),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final block = unitBlocks[unitPos];
                final node = block.nodes[index];
                final accent = L10nMap.parseHexColor(block.unit.accentColorHex);
                final accentDark = L10nMap.darkenColor(accent);
                final waveX = math.sin(index * 1.15) * 64.0;
                final signedX = isRtl ? -waveX : waveX;

                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.symmetric(
                        vertical: AppSpacing.sm,
                      ),
                      child: Center(
                        child: Transform.translate(
                          offset: Offset(signedX, 0),
                          child: _WindingSkillNodeTile(
                            node: node,
                            title: L10nMap.resolve(
                              node.skill.titleJson,
                              uiLang,
                              fallback: node.skill.id,
                            ),
                            icon: _iconForSkill(node.skill.iconName),
                            accentColor: accent,
                            accentDarkColor: accentDark,
                            onOpenLesson: (lessonId) =>
                                context.push(AppRoutes.lesson(lessonId)),
                            onLockedTap: () {
                              FluentoToast.show(
                                context,
                                message:
                                    'Complete earlier lessons or tap Jump Ahead '
                                    'to unlock!',
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }, childCount: unitBlocks[unitPos].nodes.length),
            ),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xxl)),
      ],
    );
  }

  Widget _buildUnitHeaderSection({
    required BuildContext context,
    required _UnitPathModel block,
    required String uiLang,
    required String nativeLang,
    required int todayXp,
    required int dailyGoal,
  }) {
    final unit = block.unit;
    final accent = L10nMap.parseHexColor(unit.accentColorHex);
    final accentDark = L10nMap.darkenColor(accent);
    final isCustomOnline =
        unit.id == HybridLessonGeneratorRepository.customUnitId;
    final badgeText = isCustomOnline
        ? 'ONLINE + SAVED • ${unit.cefr}'
        : 'UNIT ${unit.orderIndex + 1} • ${unit.cefr}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        UnitHeader(
          key: Key('unit_header_${unit.id}'),
          unitBadge: badgeText,
          title: L10nMap.resolve(
            unit.titleJson,
            uiLang,
            fallback: 'Unit ${unit.orderIndex + 1}',
          ),
          subtitle: L10nMap.resolve(unit.subtitleJson, uiLang),
          accentColor: accent,
          accentDarkColor: accentDark,
          onGuidebookTap: () => context.push(AppRoutes.guidebook(unit.id)),
        ),
        if (block.hasActiveNode && !isCustomOnline) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          _BoltContextualTipCard(
            unitIndex: unit.orderIndex,
            nativeLang: nativeLang,
            todayXp: todayXp,
            dailyGoal: dailyGoal,
          ),
        ],
        if (block.isFullyLocked) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          ChunkyButton(
            key: Key('jump_ahead_${unit.id}'),
            label: 'JUMP AHEAD TO UNIT ${unit.orderIndex + 1}',
            variant: ChunkyButtonVariant.secondary,
            icon: Icons.fast_forward_rounded,
            onPressed: () => context.push(AppRoutes.jumpAhead(unit.id)),
          ),
        ],
      ],
    );
  }

  static _StreakSummary _computeStreakSummary(List<StreakDay> days) {
    if (days.isEmpty) {
      return const _StreakSummary(days: 0, activeToday: false);
    }

    final activeDates = <String>{
      for (final d in days)
        if (d.xpEarned > 0 || d.lessonsCount > 0 || d.usedFreeze) d.localDate,
    };
    if (activeDates.isEmpty) {
      return const _StreakSummary(days: 0, activeToday: false);
    }

    final now = DateTime.now();
    final todayKey = StreakEngine.formatLocalDate(now);
    final activeToday = activeDates.contains(todayKey);

    var cursor = DateTime.utc(now.year, now.month, now.day);
    if (!activeToday) {
      cursor = cursor.subtract(const Duration(days: 1));
    }

    var count = 0;
    while (true) {
      final key = StreakEngine.formatLocalDate(cursor);
      if (!activeDates.contains(key)) {
        break;
      }
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    return _StreakSummary(days: count, activeToday: activeToday);
  }

  static String? _formatCountdown(Duration? duration) {
    if (duration == null || duration <= Duration.zero) {
      return null;
    }
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    if (hours > 0) {
      return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
    }
    final seconds = duration.inSeconds.remainder(60);
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  static IconData _iconForSkill(String iconName) {
    switch (iconName) {
      case 'handshake':
        return Icons.waving_hand_rounded;
      case 'badge':
        return Icons.badge_rounded;
      case 'schedule':
        return Icons.schedule_rounded;
      case 'palette':
        return Icons.palette_rounded;
      case 'help':
        return Icons.help_outline_rounded;
      case 'family':
        return Icons.family_restroom_rounded;
      case 'restaurant':
        return Icons.restaurant_rounded;
      case 'alarm':
        return Icons.alarm_rounded;
      case 'chair':
        return Icons.chair_rounded;
      case 'wb_sunny':
        return Icons.wb_sunny_rounded;
      case 'directions':
        return Icons.directions_rounded;
      case 'train':
        return Icons.train_rounded;
      case 'shopping_bag':
        return Icons.shopping_bag_rounded;
      case 'hotel':
        return Icons.hotel_rounded;
      case 'map':
        return Icons.map_rounded;
      case 'briefcase':
        return Icons.work_rounded;
      case 'school':
        return Icons.school_rounded;
      case 'event':
        return Icons.event_rounded;
      case 'email':
        return Icons.email_rounded;
      case 'account_balance':
        return Icons.account_balance_rounded;
      case 'medical_services':
        return Icons.medical_services_rounded;
      case 'fitness':
        return Icons.fitness_center_rounded;
      case 'devices':
        return Icons.devices_rounded;
      case 'newspaper':
        return Icons.newspaper_rounded;
      case 'support_agent':
        return Icons.support_agent_rounded;
      case 'forum':
        return Icons.forum_rounded;
      case 'record_voice_over':
        return Icons.record_voice_over_rounded;
      case 'slideshow':
        return Icons.slideshow_rounded;
      case 'auto_awesome':
        return Icons.auto_awesome_rounded;
      case 'public':
        return Icons.public_rounded;
      default:
        return Icons.star_rounded;
    }
  }
}

class _HomeStatusBar extends StatelessWidget {
  const _HomeStatusBar({
    required this.profile,
    required this.streakDays,
    required this.isStreakActiveToday,
    required this.gems,
    required this.hearts,
    required this.regenCountdown,
    required this.onProfileTap,
    required this.onStreakTap,
    required this.onGemsTap,
    required this.onHeartsTap,
    required this.onTutorTap,
    required this.onTranslatorTap,
    required this.onAddTopicTap,
  });

  final Profile? profile;
  final int streakDays;
  final bool isStreakActiveToday;
  final int gems;
  final HeartsSnapshot hearts;
  final String? regenCountdown;
  final VoidCallback onProfileTap;
  final VoidCallback onStreakTap;
  final VoidCallback onGemsTap;
  final VoidCallback onHeartsTap;
  final VoidCallback onTutorTap;
  final VoidCallback onTranslatorTap;
  final VoidCallback onAddTopicTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final profileName = profile?.name ?? 'Learner';
    final cefr = profile?.levelCefr ?? 'A1';

    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Row(
            children: <Widget>[
              Semantics(
                button: true,
                label: 'Switch learner profile: $profileName ($cefr)',
                child: InkWell(
                  key: const Key('home_profile_switcher_pill'),
                  onTap: onProfileTap,
                  borderRadius: AppRadii.pillAll,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: AppRadii.pillAll,
                      border: Border.all(color: palette.border, width: 1.5),
                    ),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        AppSpacing.xs,
                        AppSpacing.xxs + 1,
                        AppSpacing.xs,
                        AppSpacing.xxs + 1,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          CircleAvatar(
                            radius: 13,
                            backgroundColor: palette.primary,
                            child: Text(
                              profileName.isNotEmpty
                                  ? profileName[0].toUpperCase()
                                  : 'L',
                              style: textTheme.labelSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xxs + 2),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 72),
                            child: Text(
                              profileName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelMedium?.copyWith(
                                color: palette.textStrong,
                              ),
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: palette.muted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        StreakFlame(
                          days: streakDays,
                          isActiveToday: isStreakActiveToday,
                          onTap: onStreakTap,
                        ),
                        const SizedBox(width: 2),
                        GemCounter(gems: gems, onTap: onGemsTap),
                        const SizedBox(width: 2),
                        HeartCounter(
                          hearts: hearts.hearts,
                          maxHearts: hearts.maxHearts,
                          isUnlimited: hearts.isUnlimited,
                          regenCountdown: regenCountdown,
                          onTap: onHeartsTap,
                        ),
                        IconButton(
                          key: const Key('home_ai_tutor_button'),
                          tooltip: 'AI Tutor',
                          visualDensity: VisualDensity.compact,
                          onPressed: onTutorTap,
                          icon: Icon(
                            Icons.smart_toy_rounded,
                            color: palette.primary,
                          ),
                        ),
                        IconButton(
                          key: const Key('home_translator_button'),
                          tooltip: 'Translator',
                          visualDensity: VisualDensity.compact,
                          onPressed: onTranslatorTap,
                          icon: Icon(
                            Icons.translate_rounded,
                            color: palette.purpleDark,
                          ),
                        ),
                        IconButton(
                          key: const Key('home_add_online_topic_button'),
                          tooltip: 'Create Online Topic Lesson',
                          visualDensity: VisualDensity.compact,
                          onPressed: onAddTopicTap,
                          icon: Icon(
                            Icons.add_circle_outline_rounded,
                            color: palette.purple,
                          ),
                        ),
                      ],
                    ),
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

class _OnlineLessonLauncherBanner extends StatelessWidget {
  const _OnlineLessonLauncherBanner({
    required this.nativeLang,
    required this.onTap,
  });

  final String nativeLang;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final lang = SupportedLanguage.fromCode(
      nativeLang == 'en' ? 'ur' : nativeLang,
    );

    return ExerciseCard(
      key: const Key('home_online_lesson_banner'),
      backgroundColor: palette.purple.withValues(alpha: 0.08),
      borderColor: palette.purple.withValues(alpha: 0.5),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 2,
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: palette.purple.withValues(alpha: 0.16),
              borderRadius: AppRadii.mdAll,
            ),
            child: Icon(Icons.auto_awesome_rounded, color: palette.purpleDark),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Need more ${lang.englishName} -> English lessons?',
                  style: textTheme.titleSmall?.copyWith(
                    color: palette.textStrong,
                  ),
                ),
                Text(
                  'Fetch custom topic lessons online & keep them saved offline.',
                  style: textTheme.bodySmall?.copyWith(color: palette.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          ChunkyButton(
            key: const Key('home_create_online_lesson_button'),
            label: 'ADD TOPIC',
            variant: ChunkyButtonVariant.secondary,
            isFullWidth: false,
            minHeight: 48,
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            onPressed: onTap,
          ),
        ],
      ),
    );
  }
}

class _BoltContextualTipCard extends StatelessWidget {
  const _BoltContextualTipCard({
    required this.unitIndex,
    required this.nativeLang,
    required this.todayXp,
    required this.dailyGoal,
  });

  final int unitIndex;
  final String nativeLang;
  final int todayXp;
  final int dailyGoal;

  static const Map<String, List<String>> _localizedTips =
      <String, List<String>>{
        'ur': <String>[
          'اپنی روزانہ مشق شروع کرنے کے لیے نیچے چمکتے ہوئے سبق پر ٹیپ کریں!',
          'اردو گرامر نوٹس اور الفاظ کے لیے کسی بھی وقت گائیڈ بک کھولیں۔',
          'روزانہ تھوڑی سی مشق آپ کو روانی سے انگریزی بولنا سکھا دے گی!',
        ],
        'hi': <String>[
          'अपनी दैनिक स्ट्रीक शुरू करने के लिए नीचे चमकते पाठ पर टैप करें!',
          'व्याकरण और शब्दों के लिए कभी भी यूनिट गाइडबुक खोलें।',
          'रोज़ थोड़ा अभ्यास आपको धाराप्रवाह अंग्रेज़ी सिखा देगा!',
        ],
        'ar': <String>[
          'اضغط على الدرس المتوهج أدناه لبدء سلسلتك اليومية!',
          'افتح دليل الوحدة في أي وقت لمراجعة القواعد والمفردات.',
          'الممارسة اليومية القصيرة تصنع طلاقة حقيقية!',
        ],
        'ps': <String>[
          'د خپل ورځني تمرین پیلولو لپاره لاندې ځلیدونکي درس باندې کلیک وکړئ!',
          'د ګرامر او لغتونو لپاره هر وخت لارښود کتاب خلاص کړئ.',
          'لنډ ورځنی تمرین دوامداره رواني رامنځته کوي!',
        ],
        'bn': <String>[
          'আপনার দৈনিক স্ট্রিক শুরু করতে নিচের উজ্জ্বল পাঠে ট্যাপ করুন!',
          'ব্যাকরণ ও শব্দের জন্য যেকোনো সময় ইউনিট গাইডবুক দেখুন।',
          'প্রতিদিনের ছোট অনুশীলনই সাবলীল ইংরেজি গড়ে তোলে!',
        ],
      };

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final goalProgress = dailyGoal > 0
        ? (todayXp / dailyGoal).clamp(0.0, 1.0)
        : 0.0;
    const tipsEn = <String>[
      'Tap the glowing node below to start your daily English streak!',
      'Check the Unit Guidebook anytime for grammar notes and vocab.',
      'Short daily sessions build lasting fluency — keep going!',
    ];
    final idx = unitIndex % tipsEn.length;
    final normNative = SupportedLanguage.normalizeCode(nativeLang);
    final nativeTipList = _localizedTips[normNative];
    final nativeTip = nativeTipList != null ? nativeTipList[idx] : '';

    return ExerciseCard(
      backgroundColor: palette.surface,
      padding: const EdgeInsetsDirectional.all(AppSpacing.sm),
      child: Row(
        children: <Widget>[
          const MascotView(mood: MascotMood.happy, size: 60),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(tipsEn[idx], style: textTheme.bodyMedium),
                if (nativeLang != 'en' && nativeTip.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  BidiText(
                    nativeTip,
                    languageCode: normNative,
                    style: AppTypography.forLanguage(
                      normNative,
                      fontSize: 13,
                      color: palette.muted,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: FluentoProgressBar(
                        value: goalProgress,
                        height: 10,
                        fillColor: palette.success,
                        semanticsLabel: 'Daily goal $todayXp of $dailyGoal XP',
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      '$todayXp/$dailyGoal XP',
                      style: textTheme.labelSmall?.copyWith(
                        color: palette.successDark,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WindingSkillNodeTile extends StatelessWidget {
  const _WindingSkillNodeTile({
    required this.node,
    required this.title,
    required this.icon,
    required this.accentColor,
    required this.accentDarkColor,
    required this.onOpenLesson,
    required this.onLockedTap,
  });

  final _SkillNodeModel node;
  final String title;
  final IconData icon;
  final Color accentColor;
  final Color accentDarkColor;
  final ValueChanged<String> onOpenLesson;
  final VoidCallback onLockedTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.fluentoPalette;
    final textTheme = Theme.of(context).textTheme;
    final isLocked = node.state == LessonNodeState.locked;

    final lessonNode = LessonNode(
      key: Key('skill_node_${node.skill.id}'),
      state: node.state,
      icon: icon,
      progress: node.progress,
      accentColor: node.state == LessonNodeState.completed
          ? palette.warning
          : accentColor,
      accentDarkColor: node.state == LessonNodeState.completed
          ? palette.warningDark
          : accentDarkColor,
      title: title,
      semanticsLabel:
          '$title (${node.completedLessons}/${node.totalLessons} lessons), '
          '${node.state.name}',
      onTap: isLocked || node.targetLessonId == null
          ? null
          : () => onOpenLesson(node.targetLessonId!),
    );

    return SizedBox(
      width: 176,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (node.state == LessonNodeState.active) ...<Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                borderRadius: AppRadii.pillAll,
                border: Border.all(color: accentColor, width: 2),
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 3,
                ),
                child: Text(
                  'START',
                  style: textTheme.labelSmall?.copyWith(
                    color: accentDarkColor,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
          ],
          if (isLocked)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onLockedTap,
              child: lessonNode,
            )
          else
            lessonNode,
          if (node.totalLessons > 0) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              '${node.completedLessons}/${node.totalLessons}',
              style: textTheme.labelSmall?.copyWith(color: palette.muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _PathLoadingSkeleton extends StatelessWidget {
  const _PathLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsetsDirectional.all(AppSpacing.md),
      children: const <Widget>[
        SkeletonBox(height: 92),
        SizedBox(height: AppSpacing.lg),
        Center(child: SkeletonBox(width: 84, height: 84)),
        SizedBox(height: AppSpacing.md),
        Center(child: SkeletonBox(width: 84, height: 84)),
        SizedBox(height: AppSpacing.md),
        Center(child: SkeletonBox(width: 84, height: 84)),
      ],
    );
  }
}

class _UnitPathModel {
  const _UnitPathModel({
    required this.unit,
    required this.nodes,
    required this.isFullyLocked,
    required this.hasActiveNode,
  });

  final Unit unit;
  final List<_SkillNodeModel> nodes;
  final bool isFullyLocked;
  final bool hasActiveNode;
}

class _SkillNodeModel {
  const _SkillNodeModel({
    required this.skill,
    required this.state,
    required this.progress,
    required this.completedLessons,
    required this.totalLessons,
    required this.targetLessonId,
  });

  final Skill skill;
  final LessonNodeState state;
  final double progress;
  final int completedLessons;
  final int totalLessons;
  final String? targetLessonId;
}

class _StreakSummary {
  const _StreakSummary({required this.days, required this.activeToday});

  final int days;
  final bool activeToday;
}
