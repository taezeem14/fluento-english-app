import 'package:equatable/equatable.dart';

/// Categories of daily quests.
enum QuestType {
  earnXp,
  completeLessons,
  perfectAnswers,
  practiceSpeaking,
  reviewFlashcards,
  listeningDrills,
  maintainCombo,
}

/// Immutable definition of a daily quest.
final class DailyQuestDef extends Equatable {
  const DailyQuestDef({
    required this.id,
    required this.type,
    required this.title,
    required this.titleUr,
    required this.target,
    required this.gemReward,
  });

  final String id;
  final QuestType type;
  final String title;
  final String titleUr;
  final int target;
  final int gemReward;

  @override
  List<Object?> get props => [id, type, title, titleUr, target, gemReward];

  @override
  bool get stringify => true;
}

/// Deterministic daily quest generator and monthly challenge calculator.
final class QuestsEngine {
  const QuestsEngine();

  static const int dailyQuestCount = 3;

  static const List<DailyQuestDef> pool = [
    DailyQuestDef(
      id: 'quest_xp_30',
      type: QuestType.earnXp,
      title: 'Earn 30 XP today',
      titleUr: 'آج 30 ایکس پی حاصل کریں',
      target: 30,
      gemReward: 15,
    ),
    DailyQuestDef(
      id: 'quest_xp_60',
      type: QuestType.earnXp,
      title: 'Earn 60 XP today',
      titleUr: 'آج 60 ایکس پی حاصل کریں',
      target: 60,
      gemReward: 25,
    ),
    DailyQuestDef(
      id: 'quest_lessons_1',
      type: QuestType.completeLessons,
      title: 'Complete 1 lesson',
      titleUr: '1 سبق مکمل کریں',
      target: 1,
      gemReward: 15,
    ),
    DailyQuestDef(
      id: 'quest_lessons_3',
      type: QuestType.completeLessons,
      title: 'Complete 3 lessons',
      titleUr: '3 اسباق مکمل کریں',
      target: 3,
      gemReward: 30,
    ),
    DailyQuestDef(
      id: 'quest_perfect_5',
      type: QuestType.perfectAnswers,
      title: 'Get 5 answers right on the first try',
      titleUr: 'پہلی کوشش میں 5 درست جواب دیں',
      target: 5,
      gemReward: 20,
    ),
    DailyQuestDef(
      id: 'quest_perfect_10',
      type: QuestType.perfectAnswers,
      title: 'Get 10 answers right on the first try',
      titleUr: 'پہلی کوشش میں 10 درست جواب دیں',
      target: 10,
      gemReward: 30,
    ),
    DailyQuestDef(
      id: 'quest_speaking_3',
      type: QuestType.practiceSpeaking,
      title: 'Pass 3 speaking prompts',
      titleUr: 'بولنے کی 3 مشقیں مکمل کریں',
      target: 3,
      gemReward: 20,
    ),
    DailyQuestDef(
      id: 'quest_speaking_5',
      type: QuestType.practiceSpeaking,
      title: 'Pass 5 speaking prompts',
      titleUr: 'بولنے کی 5 مشقیں مکمل کریں',
      target: 5,
      gemReward: 30,
    ),
    DailyQuestDef(
      id: 'quest_flashcards_10',
      type: QuestType.reviewFlashcards,
      title: 'Review 10 vocabulary flashcards',
      titleUr: 'ذخیرہ الفاظ کے 10 کارڈز دہرائیں',
      target: 10,
      gemReward: 20,
    ),
    DailyQuestDef(
      id: 'quest_listening_4',
      type: QuestType.listeningDrills,
      title: 'Complete 4 listening drills',
      titleUr: 'سننے کی 4 مشقیں مکمل کریں',
      target: 4,
      gemReward: 20,
    ),
    DailyQuestDef(
      id: 'quest_combo_5',
      type: QuestType.maintainCombo,
      title: 'Reach a 5-answer combo streak',
      titleUr: 'مسلسل 5 درست جوابات کا تسلسل بنائیں',
      target: 5,
      gemReward: 20,
    ),
    DailyQuestDef(
      id: 'quest_combo_8',
      type: QuestType.maintainCombo,
      title: 'Reach an 8-answer combo streak',
      titleUr: 'مسلسل 8 درست جوابات کا تسلسل بنائیں',
      target: 8,
      gemReward: 30,
    ),
  ];

  /// Deterministically generates 3 unique daily quests (with distinct
  /// [QuestType]s) for [localDateKey] (e.g. `2026-05-14`).
  List<DailyQuestDef> generateDailyQuests(String localDateKey) {
    final seed = _fnv1a32('fluento-daily-quests|$localDateKey');
    var state = seed == 0 ? 0x9E3779B9 : seed;

    int nextInt(int maxExclusive) {
      state ^= (state << 13) & 0xFFFFFFFF;
      state ^= state >> 17;
      state ^= (state << 5) & 0xFFFFFFFF;
      state &= 0xFFFFFFFF;
      return state % maxExclusive;
    }

    final shuffled = List<DailyQuestDef>.of(pool);
    for (var i = shuffled.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final tmp = shuffled[i];
      shuffled[i] = shuffled[j];
      shuffled[j] = tmp;
    }

    final selected = <DailyQuestDef>[];
    final usedTypes = <QuestType>{};
    for (final quest in shuffled) {
      if (usedTypes.add(quest.type)) {
        selected.add(quest);
        if (selected.length == dailyQuestCount) {
          break;
        }
      }
    }

    return selected;
  }

  /// Target number of daily quests to finish for the monthly badge.
  int monthlyChallengeTarget(int year, int month) {
    final safeMonth = month.clamp(1, 12);
    final daysInMonth = DateTime.utc(year, safeMonth + 1, 0).day;
    if (daysInMonth >= 31) {
      return 30;
    }
    if (daysInMonth == 30) {
      return 25;
    }
    return 20;
  }

  static int _fnv1a32(String input) {
    var hash = 0x811C9DC5;
    for (final unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash;
  }
}
