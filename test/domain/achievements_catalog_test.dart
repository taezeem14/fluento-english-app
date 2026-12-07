import 'package:fluento/features/gamification/domain/achievements_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const catalog = AchievementsCatalog();

  group('AchievementsCatalog integrity', () {
    test(
      'contains at least 42 distinct achievements covering every category',
      () {
        expect(AchievementsCatalog.all.length, greaterThanOrEqualTo(42));

        final ids = AchievementsCatalog.all.map((a) => a.id).toSet();
        expect(ids.length, equals(AchievementsCatalog.all.length));

        final categories = AchievementsCatalog.all
            .map((a) => a.category)
            .toSet();
        expect(categories, equals(AchievementCategory.values.toSet()));

        for (final def in AchievementsCatalog.all) {
          expect(def.title.trim(), isNotEmpty);
          expect(def.titleUr.trim(), isNotEmpty);
          expect(def.description.trim(), isNotEmpty);
          expect(def.descriptionUr.trim(), isNotEmpty);
          expect(def.target, greaterThan(0));
          expect(def.gemReward, greaterThan(0));
        }
      },
    );
  });

  group('AchievementsCatalog evaluation', () {
    test('returns empty list for zero stats', () {
      final unlocked = catalog.evaluateNewlyUnlocked(
        const AchievementStats(),
        const {},
      );
      expect(unlocked, isEmpty);
    });

    test(
      'unlocks only newly satisfied achievements and excludes already unlocked IDs',
      () {
        const stats = AchievementStats(
          currentStreak: 3,
          longestStreak: 14,
          lessonsCompleted: 5,
          perfectLessons: 1,
          vocabLearned: 50,
          totalXp: 500,
          speakingPassed: 10,
          listeningPassed: 1,
          srsReviews: 25,
          leagueTierIndex: 2,
          roleplaysCompleted: 1,
          earlyBirdSessions: 5,
          nightOwlSessions: 5,
          crownsTotal: 25,
          translatorsUsed: 10,
        );

        final firstPass = catalog.evaluateNewlyUnlocked(stats, const {});
        final ids = firstPass.map((a) => a.id).toSet();

        expect(
          ids,
          containsAll([
            'streak_3',
            'streak_7',
            'streak_14',
            'lessons_1',
            'lessons_5',
            'vocab_10',
            'vocab_50',
            'perfect_1',
            'speaking_1',
            'speaking_10',
            'listening_1',
            'league_silver',
            'league_gold',
            'xp_100',
            'xp_500',
            'explorer_srs_25',
            'explorer_roleplay_1',
            'explorer_early_bird_5',
            'explorer_night_owl_5',
            'explorer_crowns_25',
            'explorer_translator_10',
          ]),
        );
        expect(ids, isNot(contains('streak_30')));
        expect(ids, isNot(contains('league_diamond')));

        final secondPass = catalog.evaluateNewlyUnlocked(stats, ids);
        expect(secondPass, isEmpty);
      },
    );

    test('maxed stats unlock every achievement in the catalog', () {
      const maxed = AchievementStats(
        currentStreak: 400,
        longestStreak: 400,
        lessonsCompleted: 300,
        perfectLessons: 150,
        vocabLearned: 1500,
        totalXp: 60000,
        speakingPassed: 200,
        listeningPassed: 200,
        srsReviews: 250,
        leagueTierIndex: 9,
        roleplaysCompleted: 10,
        earlyBirdSessions: 20,
        nightOwlSessions: 20,
        crownsTotal: 50,
        translatorsUsed: 50,
      );

      final unlocked = catalog.evaluateNewlyUnlocked(maxed, const {});
      expect(unlocked.length, equals(AchievementsCatalog.all.length));
    });
  });
}
