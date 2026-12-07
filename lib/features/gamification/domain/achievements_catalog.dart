import 'dart:math' as math;

import 'package:equatable/equatable.dart';

/// Categories grouping learner achievements.
enum AchievementCategory {
  streak,
  lessons,
  vocab,
  accuracy,
  speaking,
  listening,
  league,
  xp,
  explorer,
}

/// Immutable definition of an achievement milestone.
final class AchievementDef extends Equatable {
  const AchievementDef({
    required this.id,
    required this.title,
    required this.titleUr,
    required this.description,
    required this.descriptionUr,
    required this.category,
    required this.target,
    required this.gemReward,
    required this.iconName,
  });

  final String id;
  final String title;
  final String titleUr;
  final String description;
  final String descriptionUr;
  final AchievementCategory category;
  final int target;
  final int gemReward;
  final String iconName;

  @override
  List<Object?> get props => [
    id,
    title,
    titleUr,
    description,
    descriptionUr,
    category,
    target,
    gemReward,
    iconName,
  ];

  @override
  bool get stringify => true;
}

/// Snapshot of learner counters used to evaluate achievement unlocks.
final class AchievementStats extends Equatable {
  const AchievementStats({
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.lessonsCompleted = 0,
    this.perfectLessons = 0,
    this.vocabLearned = 0,
    this.totalXp = 0,
    this.speakingPassed = 0,
    this.listeningPassed = 0,
    this.srsReviews = 0,
    this.leagueTierIndex = 0,
    this.roleplaysCompleted = 0,
    this.earlyBirdSessions = 0,
    this.nightOwlSessions = 0,
    this.crownsTotal = 0,
    this.translatorsUsed = 0,
  });

  final int currentStreak;
  final int longestStreak;
  final int lessonsCompleted;
  final int perfectLessons;
  final int vocabLearned;
  final int totalXp;
  final int speakingPassed;
  final int listeningPassed;
  final int srsReviews;
  final int leagueTierIndex;
  final int roleplaysCompleted;
  final int earlyBirdSessions;
  final int nightOwlSessions;
  final int crownsTotal;
  final int translatorsUsed;

  @override
  List<Object?> get props => [
    currentStreak,
    longestStreak,
    lessonsCompleted,
    perfectLessons,
    vocabLearned,
    totalXp,
    speakingPassed,
    listeningPassed,
    srsReviews,
    leagueTierIndex,
    roleplaysCompleted,
    earlyBirdSessions,
    nightOwlSessions,
    crownsTotal,
    translatorsUsed,
  ];

  @override
  bool get stringify => true;
}

/// Catalog of 45 distinct achievements and pure evaluation logic.
final class AchievementsCatalog {
  const AchievementsCatalog();

  /// Complete ordered catalog of achievements across all 9 categories.
  static const List<AchievementDef> all = [
    // --- Streak (6) ---
    AchievementDef(
      id: 'streak_3',
      title: 'Spark Ignited',
      titleUr: 'شروعاتی چنگاری',
      description: 'Reach a 3-day learning streak.',
      descriptionUr: 'مسلسل 3 دن تک سیکھیں۔',
      category: AchievementCategory.streak,
      target: 3,
      gemReward: 15,
      iconName: 'flame_1',
    ),
    AchievementDef(
      id: 'streak_7',
      title: 'Wildfire Week',
      titleUr: 'ہفتہ وار تسلسل',
      description: 'Reach a 7-day learning streak.',
      descriptionUr: 'مسلسل 7 دن تک سیکھیں۔',
      category: AchievementCategory.streak,
      target: 7,
      gemReward: 30,
      iconName: 'flame_2',
    ),
    AchievementDef(
      id: 'streak_14',
      title: 'Fortnight Focus',
      titleUr: 'دو ہفتے کی لگن',
      description: 'Reach a 14-day learning streak.',
      descriptionUr: 'مسلسل 14 دن تک سیکھیں۔',
      category: AchievementCategory.streak,
      target: 14,
      gemReward: 50,
      iconName: 'flame_3',
    ),
    AchievementDef(
      id: 'streak_30',
      title: 'Monthly Maestro',
      titleUr: 'ماہانہ ماہر',
      description: 'Reach a 30-day learning streak.',
      descriptionUr: 'مسلسل 30 دن تک سیکھیں۔',
      category: AchievementCategory.streak,
      target: 30,
      gemReward: 100,
      iconName: 'flame_4',
    ),
    AchievementDef(
      id: 'streak_100',
      title: 'Century Flame',
      titleUr: 'سو دن کا شعلہ',
      description: 'Reach a 100-day learning streak.',
      descriptionUr: 'مسلسل 100 دن تک سیکھیں۔',
      category: AchievementCategory.streak,
      target: 100,
      gemReward: 250,
      iconName: 'flame_5',
    ),
    AchievementDef(
      id: 'streak_365',
      title: 'Year of Fluency',
      titleUr: 'روانی کا پورا سال',
      description: 'Reach a 365-day learning streak.',
      descriptionUr: 'مسلسل 365 دن تک سیکھیں۔',
      category: AchievementCategory.streak,
      target: 365,
      gemReward: 500,
      iconName: 'flame_6',
    ),

    // --- Lessons (6) ---
    AchievementDef(
      id: 'lessons_1',
      title: 'First Step',
      titleUr: 'پہلا قدم',
      description: 'Complete your very first lesson.',
      descriptionUr: 'اپنا پہلا سبق مکمل کریں۔',
      category: AchievementCategory.lessons,
      target: 1,
      gemReward: 10,
      iconName: 'book_1',
    ),
    AchievementDef(
      id: 'lessons_5',
      title: 'Getting Rolling',
      titleUr: 'رفتار پکڑ لی',
      description: 'Complete 5 lessons.',
      descriptionUr: '5 اسباق مکمل کریں۔',
      category: AchievementCategory.lessons,
      target: 5,
      gemReward: 20,
      iconName: 'book_2',
    ),
    AchievementDef(
      id: 'lessons_25',
      title: 'Dedicated Student',
      titleUr: 'محنتی طالب علم',
      description: 'Complete 25 lessons.',
      descriptionUr: '25 اسباق مکمل کریں۔',
      category: AchievementCategory.lessons,
      target: 25,
      gemReward: 40,
      iconName: 'book_3',
    ),
    AchievementDef(
      id: 'lessons_50',
      title: 'Half-Century Scholar',
      titleUr: 'پچاس اسباق کا عالم',
      description: 'Complete 50 lessons.',
      descriptionUr: '50 اسباق مکمل کریں۔',
      category: AchievementCategory.lessons,
      target: 50,
      gemReward: 75,
      iconName: 'book_4',
    ),
    AchievementDef(
      id: 'lessons_100',
      title: 'Centurion Learner',
      titleUr: 'سو اسباق کا ماہر',
      description: 'Complete 100 lessons.',
      descriptionUr: '100 اسباق مکمل کریں۔',
      category: AchievementCategory.lessons,
      target: 100,
      gemReward: 150,
      iconName: 'book_5',
    ),
    AchievementDef(
      id: 'lessons_250',
      title: 'Grand Academy',
      titleUr: 'عظیم اکیڈمی',
      description: 'Complete 250 lessons.',
      descriptionUr: '250 اسباق مکمل کریں۔',
      category: AchievementCategory.lessons,
      target: 250,
      gemReward: 300,
      iconName: 'book_6',
    ),

    // --- Vocab (6) ---
    AchievementDef(
      id: 'vocab_10',
      title: 'Word Collector',
      titleUr: 'الفاظ جمع کرنے والا',
      description: 'Learn 10 English words.',
      descriptionUr: '10 انگریزی الفاظ سیکھیں۔',
      category: AchievementCategory.vocab,
      target: 10,
      gemReward: 15,
      iconName: 'cards_1',
    ),
    AchievementDef(
      id: 'vocab_50',
      title: 'Pocket Lexicon',
      titleUr: 'جیبی لغت',
      description: 'Learn 50 English words.',
      descriptionUr: '50 انگریزی الفاظ سیکھیں۔',
      category: AchievementCategory.vocab,
      target: 50,
      gemReward: 30,
      iconName: 'cards_2',
    ),
    AchievementDef(
      id: 'vocab_100',
      title: 'Wordsmith',
      titleUr: 'الفاظ کا جادوگر',
      description: 'Learn 100 English words.',
      descriptionUr: '100 انگریزی الفاظ سیکھیں۔',
      category: AchievementCategory.vocab,
      target: 100,
      gemReward: 50,
      iconName: 'cards_3',
    ),
    AchievementDef(
      id: 'vocab_250',
      title: 'Vocabulary Vault',
      titleUr: 'ذخیرہ الفاظ کا خزانہ',
      description: 'Learn 250 English words.',
      descriptionUr: '250 انگریزی الفاظ سیکھیں۔',
      category: AchievementCategory.vocab,
      target: 250,
      gemReward: 90,
      iconName: 'cards_4',
    ),
    AchievementDef(
      id: 'vocab_500',
      title: 'Polyglot Pantry',
      titleUr: 'پانچ سو الفاظ',
      description: 'Learn 500 English words.',
      descriptionUr: '500 انگریزی الفاظ سیکھیں۔',
      category: AchievementCategory.vocab,
      target: 500,
      gemReward: 150,
      iconName: 'cards_5',
    ),
    AchievementDef(
      id: 'vocab_1000',
      title: 'Living Dictionary',
      titleUr: 'چلتی پھرتی لغت',
      description: 'Learn 1,000 English words.',
      descriptionUr: '1,000 انگریزی الفاظ سیکھیں۔',
      category: AchievementCategory.vocab,
      target: 1000,
      gemReward: 300,
      iconName: 'cards_6',
    ),

    // --- Accuracy (5) ---
    AchievementDef(
      id: 'perfect_1',
      title: 'Flawless Start',
      titleUr: 'بے عیب آغاز',
      description: 'Finish 1 lesson with zero mistakes.',
      descriptionUr: 'بغیر کسی غلطی کے 1 سبق مکمل کریں۔',
      category: AchievementCategory.accuracy,
      target: 1,
      gemReward: 15,
      iconName: 'target_1',
    ),
    AchievementDef(
      id: 'perfect_5',
      title: 'Sharpshooter',
      titleUr: 'نشانہ باز',
      description: 'Finish 5 lessons with zero mistakes.',
      descriptionUr: 'بغیر کسی غلطی کے 5 اسباق مکمل کریں۔',
      category: AchievementCategory.accuracy,
      target: 5,
      gemReward: 30,
      iconName: 'target_2',
    ),
    AchievementDef(
      id: 'perfect_15',
      title: 'Precision Pro',
      titleUr: 'درستگی کا ماہر',
      description: 'Finish 15 lessons with zero mistakes.',
      descriptionUr: 'بغیر کسی غلطی کے 15 اسباق مکمل کریں۔',
      category: AchievementCategory.accuracy,
      target: 15,
      gemReward: 60,
      iconName: 'target_3',
    ),
    AchievementDef(
      id: 'perfect_50',
      title: 'Unstoppable Accuracy',
      titleUr: 'بے مثال درستگی',
      description: 'Finish 50 lessons with zero mistakes.',
      descriptionUr: 'بغیر کسی غلطی کے 50 اسباق مکمل کریں۔',
      category: AchievementCategory.accuracy,
      target: 50,
      gemReward: 120,
      iconName: 'target_4',
    ),
    AchievementDef(
      id: 'perfect_100',
      title: 'Perfection Legend',
      titleUr: 'کمال کا شاہکار',
      description: 'Finish 100 lessons with zero mistakes.',
      descriptionUr: 'بغیر کسی غلطی کے 100 اسباق مکمل کریں۔',
      category: AchievementCategory.accuracy,
      target: 100,
      gemReward: 250,
      iconName: 'target_5',
    ),

    // --- Speaking (4) ---
    AchievementDef(
      id: 'speaking_1',
      title: 'Voice Unlocked',
      titleUr: 'آواز کھل گئی',
      description: 'Pass your first speaking exercise.',
      descriptionUr: 'اپنی پہلی بولنے کی مشق کامیابی سے مکمل کریں۔',
      category: AchievementCategory.speaking,
      target: 1,
      gemReward: 15,
      iconName: 'mic_1',
    ),
    AchievementDef(
      id: 'speaking_10',
      title: 'Confident Speaker',
      titleUr: 'پراعتماد مقرر',
      description: 'Pass 10 speaking exercises.',
      descriptionUr: '10 بولنے کی مشقیں مکمل کریں۔',
      category: AchievementCategory.speaking,
      target: 10,
      gemReward: 35,
      iconName: 'mic_2',
    ),
    AchievementDef(
      id: 'speaking_50',
      title: 'Clear Pronunciation',
      titleUr: 'صاف تلفظ',
      description: 'Pass 50 speaking exercises.',
      descriptionUr: '50 بولنے کی مشقیں مکمل کریں۔',
      category: AchievementCategory.speaking,
      target: 50,
      gemReward: 80,
      iconName: 'mic_3',
    ),
    AchievementDef(
      id: 'speaking_150',
      title: 'Orator Supreme',
      titleUr: 'شاندار خطیب',
      description: 'Pass 150 speaking exercises.',
      descriptionUr: '150 بولنے کی مشقیں مکمل کریں۔',
      category: AchievementCategory.speaking,
      target: 150,
      gemReward: 160,
      iconName: 'mic_4',
    ),

    // --- Listening (4) ---
    AchievementDef(
      id: 'listening_1',
      title: 'Keen Ear',
      titleUr: 'تیز سماعت',
      description: 'Pass your first listening exercise.',
      descriptionUr: 'اپنی پہلی سننے کی مشق مکمل کریں۔',
      category: AchievementCategory.listening,
      target: 1,
      gemReward: 15,
      iconName: 'ear_1',
    ),
    AchievementDef(
      id: 'listening_10',
      title: 'Active Listener',
      titleUr: 'متوجہ سامع',
      description: 'Pass 10 listening exercises.',
      descriptionUr: '10 سننے کی مشقیں مکمل کریں۔',
      category: AchievementCategory.listening,
      target: 10,
      gemReward: 35,
      iconName: 'ear_2',
    ),
    AchievementDef(
      id: 'listening_50',
      title: 'Sound Decoder',
      titleUr: 'آوازوں کا ماہر',
      description: 'Pass 50 listening exercises.',
      descriptionUr: '50 سننے کی مشقیں مکمل کریں۔',
      category: AchievementCategory.listening,
      target: 50,
      gemReward: 80,
      iconName: 'ear_3',
    ),
    AchievementDef(
      id: 'listening_150',
      title: 'Audio Virtuoso',
      titleUr: 'سماعت کا استاد',
      description: 'Pass 150 listening exercises.',
      descriptionUr: '150 سننے کی مشقیں مکمل کریں۔',
      category: AchievementCategory.listening,
      target: 150,
      gemReward: 160,
      iconName: 'ear_4',
    ),

    // --- League (4) ---
    AchievementDef(
      id: 'league_silver',
      title: 'Silver Contender',
      titleUr: 'چاندی لیگ کا کھلاڑی',
      description: 'Promote to the Silver League.',
      descriptionUr: 'چاندی لیگ میں ترقی پائیں۔',
      category: AchievementCategory.league,
      target: 1,
      gemReward: 25,
      iconName: 'trophy_silver',
    ),
    AchievementDef(
      id: 'league_gold',
      title: 'Golden Climber',
      titleUr: 'سونے کی بلندی',
      description: 'Promote to the Gold League.',
      descriptionUr: 'سونا لیگ میں ترقی پائیں۔',
      category: AchievementCategory.league,
      target: 2,
      gemReward: 50,
      iconName: 'trophy_gold',
    ),
    AchievementDef(
      id: 'league_ruby',
      title: 'Ruby Challenger',
      titleUr: 'یاقوت چیلنجر',
      description: 'Reach the Ruby League.',
      descriptionUr: 'یاقوت لیگ تک پہنچیں۔',
      category: AchievementCategory.league,
      target: 4,
      gemReward: 100,
      iconName: 'trophy_ruby',
    ),
    AchievementDef(
      id: 'league_diamond',
      title: 'Diamond Elite',
      titleUr: 'ہیرا لیگ کا فاتح',
      description: 'Reach the prestigious Diamond League.',
      descriptionUr: 'اعلیٰ ترین ہیرا لیگ تک پہنچیں۔',
      category: AchievementCategory.league,
      target: 9,
      gemReward: 250,
      iconName: 'trophy_diamond',
    ),

    // --- XP (5) ---
    AchievementDef(
      id: 'xp_100',
      title: 'XP Novice',
      titleUr: 'ابتدائی تجربہ',
      description: 'Earn 100 total XP.',
      descriptionUr: 'کل 100 ایکس پی حاصل کریں۔',
      category: AchievementCategory.xp,
      target: 100,
      gemReward: 10,
      iconName: 'bolt_1',
    ),
    AchievementDef(
      id: 'xp_500',
      title: 'XP Rising Star',
      titleUr: 'ابھرتا ستارہ',
      description: 'Earn 500 total XP.',
      descriptionUr: 'کل 500 ایکس پی حاصل کریں۔',
      category: AchievementCategory.xp,
      target: 500,
      gemReward: 25,
      iconName: 'bolt_2',
    ),
    AchievementDef(
      id: 'xp_2000',
      title: 'XP Powerhouse',
      titleUr: 'طاقتور سیکھنے والا',
      description: 'Earn 2,000 total XP.',
      descriptionUr: 'کل 2,000 ایکس پی حاصل کریں۔',
      category: AchievementCategory.xp,
      target: 2000,
      gemReward: 60,
      iconName: 'bolt_3',
    ),
    AchievementDef(
      id: 'xp_10000',
      title: 'XP Champion',
      titleUr: 'ایکس پی چیمپئن',
      description: 'Earn 10,000 total XP.',
      descriptionUr: 'کل 10,000 ایکس پی حاصل کریں۔',
      category: AchievementCategory.xp,
      target: 10000,
      gemReward: 150,
      iconName: 'bolt_4',
    ),
    AchievementDef(
      id: 'xp_50000',
      title: 'XP Legend',
      titleUr: 'ایکس پی لیجنڈ',
      description: 'Earn 50,000 total XP.',
      descriptionUr: 'کل 50,000 ایکس پی حاصل کریں۔',
      category: AchievementCategory.xp,
      target: 50000,
      gemReward: 350,
      iconName: 'bolt_5',
    ),

    // --- Explorer (7) ---
    AchievementDef(
      id: 'explorer_srs_25',
      title: 'Memory Keeper',
      titleUr: 'یادداشت کا محافظ',
      description: 'Complete 25 spaced-repetition reviews.',
      descriptionUr: '25 دہرائی کارڈز مکمل کریں۔',
      category: AchievementCategory.explorer,
      target: 25,
      gemReward: 25,
      iconName: 'brain_1',
    ),
    AchievementDef(
      id: 'explorer_srs_200',
      title: 'Iron Recall',
      titleUr: 'فولادی یادداشت',
      description: 'Complete 200 spaced-repetition reviews.',
      descriptionUr: '200 دہرائی کارڈز مکمل کریں۔',
      category: AchievementCategory.explorer,
      target: 200,
      gemReward: 100,
      iconName: 'brain_2',
    ),
    AchievementDef(
      id: 'explorer_roleplay_1',
      title: 'Conversation Starter',
      titleUr: 'گفتگو کا آغاز',
      description: 'Complete your first roleplay dialogue.',
      descriptionUr: 'اپنا پہلا مکالمہ مکمل کریں۔',
      category: AchievementCategory.explorer,
      target: 1,
      gemReward: 20,
      iconName: 'chat_1',
    ),
    AchievementDef(
      id: 'explorer_early_bird_5',
      title: 'Early Bird',
      titleUr: 'صبح سویرے سیکھنے والا',
      description: 'Study 5 times before 9:00 AM.',
      descriptionUr: 'صبح 9 بجے سے پہلے 5 مرتبہ مشق کریں۔',
      category: AchievementCategory.explorer,
      target: 5,
      gemReward: 30,
      iconName: 'sunrise',
    ),
    AchievementDef(
      id: 'explorer_night_owl_5',
      title: 'Night Owl',
      titleUr: 'رات کا مطالعہ',
      description: 'Study 5 times after 9:00 PM.',
      descriptionUr: 'رات 9 بجے کے بعد 5 مرتبہ مشق کریں۔',
      category: AchievementCategory.explorer,
      target: 5,
      gemReward: 30,
      iconName: 'moon',
    ),
    AchievementDef(
      id: 'explorer_crowns_25',
      title: 'Crown Collector',
      titleUr: 'تاجوں کا شوقین',
      description: 'Earn 25 skill crowns across units.',
      descriptionUr: 'تمام یونٹس میں 25 تاج حاصل کریں۔',
      category: AchievementCategory.explorer,
      target: 25,
      gemReward: 75,
      iconName: 'crown',
    ),
    AchievementDef(
      id: 'explorer_translator_10',
      title: 'Bridge Builder',
      titleUr: 'زبانوں کا پل',
      description: 'Use the offline phrase translator 10 times.',
      descriptionUr: 'آف لائن مترجم 10 مرتبہ استعمال کریں۔',
      category: AchievementCategory.explorer,
      target: 10,
      gemReward: 20,
      iconName: 'translate',
    ),
  ];

  /// Returns the current numeric progress for [def] given [stats].
  int progressFor(AchievementDef def, AchievementStats stats) =>
      switch (def.id) {
        'explorer_srs_25' || 'explorer_srs_200' => stats.srsReviews,
        'explorer_roleplay_1' => stats.roleplaysCompleted,
        'explorer_early_bird_5' => stats.earlyBirdSessions,
        'explorer_night_owl_5' => stats.nightOwlSessions,
        'explorer_crowns_25' => stats.crownsTotal,
        'explorer_translator_10' => stats.translatorsUsed,
        _ => switch (def.category) {
          AchievementCategory.streak => math.max(
            stats.currentStreak,
            stats.longestStreak,
          ),
          AchievementCategory.lessons => stats.lessonsCompleted,
          AchievementCategory.vocab => stats.vocabLearned,
          AchievementCategory.accuracy => stats.perfectLessons,
          AchievementCategory.speaking => stats.speakingPassed,
          AchievementCategory.listening => stats.listeningPassed,
          AchievementCategory.league => stats.leagueTierIndex,
          AchievementCategory.xp => stats.totalXp,
          AchievementCategory.explorer => 0,
        },
      };

  /// Returns all achievements satisfied by [stats] that are not yet present in
  /// [alreadyUnlockedIds].
  List<AchievementDef> evaluateNewlyUnlocked(
    AchievementStats stats,
    Set<String> alreadyUnlockedIds,
  ) => [
    for (final def in all)
      if (!alreadyUnlockedIds.contains(def.id) &&
          progressFor(def, stats) >= def.target)
        def,
  ];
}
