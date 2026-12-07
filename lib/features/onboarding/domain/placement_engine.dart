import 'package:equatable/equatable.dart';

/// CEFR proficiency bands supported by the Fluento placement test.
enum CefrLevel {
  a1(code: 'A1', label: 'Beginner', labelUr: 'ابتدائی', startingUnitIndex: 0),
  a2(code: 'A2', label: 'Elementary', labelUr: 'بنیادی', startingUnitIndex: 3),
  b1(
    code: 'B1',
    label: 'Intermediate',
    labelUr: 'درمیانی',
    startingUnitIndex: 6,
  ),
  b2(
    code: 'B2',
    label: 'Upper Intermediate',
    labelUr: 'اعلیٰ درمیانی',
    startingUnitIndex: 9,
  );

  const CefrLevel({
    required this.code,
    required this.label,
    required this.labelUr,
    required this.startingUnitIndex,
  });

  final String code;
  final String label;
  final String labelUr;
  final int startingUnitIndex;
}

/// A graded multiple-choice placement question.
final class PlacementQuestion extends Equatable {
  const PlacementQuestion({
    required this.id,
    required this.difficulty,
    required this.prompt,
    required this.promptUr,
    required this.options,
    required this.correctIndex,
    required this.explanationUr,
  }) : assert(
         difficulty >= 1 && difficulty <= 4,
         'Difficulty must be between 1 and 4.',
       );

  final String id;

  /// Difficulty band `1` (A1) through `4` (B2).
  final int difficulty;

  final String prompt;
  final String promptUr;
  final List<String> options;
  final int correctIndex;
  final String explanationUr;

  @override
  List<Object?> get props => [
    id,
    difficulty,
    prompt,
    promptUr,
    options,
    correctIndex,
    explanationUr,
  ];

  @override
  bool get stringify => true;
}

/// Recorded learner response to a placement question.
final class PlacementAnswer extends Equatable {
  const PlacementAnswer({
    required this.questionId,
    required this.selectedIndex,
    required this.isCorrect,
    required this.difficulty,
  });

  final String questionId;
  final int selectedIndex;
  final bool isCorrect;
  final int difficulty;

  @override
  List<Object?> get props => [questionId, selectedIndex, isCorrect, difficulty];

  @override
  bool get stringify => true;
}

/// Final CEFR placement recommendation and summary metrics.
final class PlacementResult extends Equatable {
  const PlacementResult({
    required this.cefr,
    required this.startingUnitIndex,
    required this.score,
    required this.totalQuestions,
    required this.accuracy,
  });

  final CefrLevel cefr;
  final int startingUnitIndex;
  final int score;
  final int totalQuestions;
  final double accuracy;

  @override
  List<Object?> get props => [
    cefr,
    startingUnitIndex,
    score,
    totalQuestions,
    accuracy,
  ];

  @override
  bool get stringify => true;
}

/// Pure Dart adaptive placement test engine with 24 graded A1-B2 questions.
final class PlacementEngine {
  const PlacementEngine();

  static const int testLength = 15;
  static const int initialDifficulty = 2;

  /// 24 graded placement questions: 6 per CEFR band (difficulty 1..4).
  static const List<PlacementQuestion> questionBank = [
    // ==================== A1 (Difficulty 1) ====================
    PlacementQuestion(
      id: 'pl_a1_1',
      difficulty: 1,
      prompt: 'Choose the correct English translation: "میرا نام علی ہے۔"',
      promptUr: 'درست انگریزی ترجمہ منتخب کریں: "میرا نام علی ہے۔"',
      options: [
        'My name is Ali.',
        'I name Ali.',
        'My name are Ali.',
        'Name my Ali is.',
      ],
      correctIndex: 0,
      explanationUr: 'واحد اسم "My name" کے ساتھ "is" استعمال ہوتا ہے۔',
    ),
    PlacementQuestion(
      id: 'pl_a1_2',
      difficulty: 1,
      prompt: 'Complete the sentence: "She ___ a teacher."',
      promptUr: 'جملہ مکمل کریں: "She ___ a teacher."',
      options: ['am', 'is', 'are', 'be'],
      correctIndex: 1,
      explanationUr: '"She" واحد ہے، اس لیے اس کے ساتھ "is" آتا ہے۔',
    ),
    PlacementQuestion(
      id: 'pl_a1_3',
      difficulty: 1,
      prompt: 'What is the opposite of "hot"?',
      promptUr: '"hot" (گرم) کا متضاد لفظ کیا ہے؟',
      options: ['Big', 'Cold', 'Fast', 'Tall'],
      correctIndex: 1,
      explanationUr: '"hot" کا مطلب گرم اور "cold" کا مطلب ٹھنڈا ہے۔',
    ),
    PlacementQuestion(
      id: 'pl_a1_4',
      difficulty: 1,
      prompt: 'Complete the sentence: "I have ___ apple."',
      promptUr: 'جملہ مکمل کریں: "I have ___ apple."',
      options: ['a', 'an', 'two', 'many'],
      correctIndex: 1,
      explanationUr:
          'واول آواز (a) سے شروع ہونے والے واحد لفظ سے پہلے "an" آتا ہے۔',
    ),
    PlacementQuestion(
      id: 'pl_a1_5',
      difficulty: 1,
      prompt: 'Choose the plural form of "book".',
      promptUr: '"book" (کتاب) کی جمع منتخب کریں۔',
      options: ['bookes', 'books', 'bookies', 'book'],
      correctIndex: 1,
      explanationUr: 'عام اسماء کی جمع بنانے کے لیے آخر میں "s" لگایا جاتا ہے۔',
    ),
    PlacementQuestion(
      id: 'pl_a1_6',
      difficulty: 1,
      prompt: 'Which question asks about time?',
      promptUr: 'وقت پوچھنے کے لیے درست سوال کون سا ہے؟',
      options: [
        'Where is time?',
        'What time is it?',
        'Who time is it?',
        'How many time?',
      ],
      correctIndex: 1,
      explanationUr:
          'انگریزی میں وقت پوچھنے کا درست جملہ "What time is it?" ہے۔',
    ),

    // ==================== A2 (Difficulty 2) ====================
    PlacementQuestion(
      id: 'pl_a2_1',
      difficulty: 2,
      prompt: 'Complete the sentence: "Yesterday, we ___ to the market."',
      promptUr: 'جملہ مکمل کریں: "Yesterday, we ___ to the market."',
      options: ['go', 'goes', 'went', 'going'],
      correctIndex: 2,
      explanationUr:
          '"Yesterday" ماضی کو ظاہر کرتا ہے، اس لیے "go" کی ماضی شکل "went" آئے گی۔',
    ),
    PlacementQuestion(
      id: 'pl_a2_2',
      difficulty: 2,
      prompt: 'Choose the correct sentence.',
      promptUr: 'درست جملہ منتخب کریں۔',
      options: [
        'He do not like tea.',
        'He does not likes tea.',
        'He does not like tea.',
        'He not likes tea.',
      ],
      correctIndex: 2,
      explanationUr:
          '"He/She/It" کے ساتھ منفی حال میں "does not" اور فعل کی پہلی شکل آتی ہے۔',
    ),
    PlacementQuestion(
      id: 'pl_a2_3',
      difficulty: 2,
      prompt: 'Complete the sentence: "Karachi is ___ than Quetta."',
      promptUr: 'جملہ مکمل کریں: "Karachi is ___ than Quetta."',
      options: ['big', 'bigger', 'biggest', 'more big'],
      correctIndex: 1,
      explanationUr:
          'دو چیزوں کے موازنے کے لیے مختصر صفت کے ساتھ "-er" لگایا جاتا ہے (bigger)۔',
    ),
    PlacementQuestion(
      id: 'pl_a2_4',
      difficulty: 2,
      prompt:
          'Complete the sentence: "There isn\'t ___ milk left in the fridge."',
      promptUr: 'جملہ مکمل کریں: "There isn\'t ___ milk left in the fridge."',
      options: ['some', 'many', 'any', 'a few'],
      correctIndex: 2,
      explanationUr:
          'منفی جملوں میں غیر شمار اسماء (milk) کے ساتھ "any" استعمال ہوتا ہے۔',
    ),
    PlacementQuestion(
      id: 'pl_a2_5',
      difficulty: 2,
      prompt: 'Complete the sentence: "Look! The children ___ in the park."',
      promptUr: 'جملہ مکمل کریں: "Look! The children ___ in the park."',
      options: ['play', 'played', 'are playing', 'is playing'],
      correctIndex: 2,
      explanationUr:
          'اس وقت جاری کام کے لیے جمع فاعل کے ساتھ "are + verb-ing" آتا ہے۔',
    ),
    PlacementQuestion(
      id: 'pl_a2_6',
      difficulty: 2,
      prompt: 'Choose the polite request.',
      promptUr: 'شائستہ درخواست کے لیے درست جملہ منتخب کریں۔',
      options: [
        'Give me water now.',
        'Could you please pass the water?',
        'You must give water.',
        'Pass water to me!',
      ],
      correctIndex: 1,
      explanationUr:
          '"Could you please...?" انگریزی میں شائستہ درخواست کرنے کا بہترین طریقہ ہے۔',
    ),

    // ==================== B1 (Difficulty 3) ====================
    PlacementQuestion(
      id: 'pl_b1_1',
      difficulty: 3,
      prompt: 'Complete the sentence: "I have lived in Lahore ___ 2019."',
      promptUr: 'جملہ مکمل کریں: "I have lived in Lahore ___ 2019."',
      options: ['for', 'since', 'from', 'during'],
      correctIndex: 1,
      explanationUr:
          'مخصوص نقطۂ آغاز (2019) کے ساتھ "since" اور مدت کے ساتھ "for" آتا ہے۔',
    ),
    PlacementQuestion(
      id: 'pl_b1_2',
      difficulty: 3,
      prompt:
          'Complete the sentence: "If it rains tomorrow, we ___ the picnic."',
      promptUr: 'جملہ مکمل کریں: "If it rains tomorrow, we ___ the picnic."',
      options: ['cancel', 'cancelled', 'will cancel', 'would cancel'],
      correctIndex: 2,
      explanationUr:
          'پہلی شرطیہ (First Conditional) میں "If + present" کے ساتھ "will + verb" آتا ہے۔',
    ),
    PlacementQuestion(
      id: 'pl_b1_3',
      difficulty: 3,
      prompt:
          'Choose the correct passive voice: "They built this bridge in 1995."',
      promptUr: 'درست مجہول (Passive) جملہ منتخب کریں۔',
      options: [
        'This bridge is built in 1995.',
        'This bridge was built in 1995.',
        'This bridge were built in 1995.',
        'This bridge has built in 1995.',
      ],
      correctIndex: 1,
      explanationUr:
          'ماضی سادہ کے مجہول میں واحد مفعول کے ساتھ "was + third form" آتا ہے۔',
    ),
    PlacementQuestion(
      id: 'pl_b1_4',
      difficulty: 3,
      prompt: 'Complete the sentence: "She asked me where I ___."',
      promptUr: 'جملہ مکمل کریں: "She asked me where I ___."',
      options: ['live', 'lived', 'am living', 'do live'],
      correctIndex: 1,
      explanationUr:
          'بالواسطہ بیان (Reported Speech) میں ماضی کے فعل کے بعد زمانہ پیچھے چلا جاتا ہے۔',
    ),
    PlacementQuestion(
      id: 'pl_b1_5',
      difficulty: 3,
      prompt:
          'Complete the sentence: "You ___ wear a helmet when riding a motorbike."',
      promptUr:
          'جملہ مکمل کریں: "You ___ wear a helmet when riding a motorbike."',
      options: ['should', 'might', 'could have', "needn't"],
      correctIndex: 0,
      explanationUr: 'مضبوط مشورے یا ذمہ داری کے لیے "should" استعمال ہوتا ہے۔',
    ),
    PlacementQuestion(
      id: 'pl_b1_6',
      difficulty: 3,
      prompt: 'Choose the sentence with the correct relative pronoun.',
      promptUr: 'درست ربط ضمیر (relative pronoun) والا جملہ منتخب کریں۔',
      options: [
        'The doctor which treated me was very kind.',
        'The doctor who treated me was very kind.',
        'The doctor what treated me was very kind.',
        'The doctor whom treated me was very kind.',
      ],
      correctIndex: 1,
      explanationUr: 'انسان (فاعل) کے لیے "who" استعمال ہوتا ہے۔',
    ),

    // ==================== B2 (Difficulty 4) ====================
    PlacementQuestion(
      id: 'pl_b2_1',
      difficulty: 4,
      prompt: 'Complete: "Had I known about the traffic, I ___ earlier."',
      promptUr:
          'جملہ مکمل کریں: "Had I known about the traffic, I ___ earlier."',
      options: ['would leave', 'will have left', 'would have left', 'had left'],
      correctIndex: 2,
      explanationUr:
          'تیسری شرطیہ (Third Conditional) میں "Had + past participle" کے ساتھ "would have + V3" آتا ہے۔',
    ),
    PlacementQuestion(
      id: 'pl_b2_2',
      difficulty: 4,
      prompt:
          'Complete: "Despite ___ exhausted, she finished the presentation."',
      promptUr:
          'جملہ مکمل کریں: "Despite ___ exhausted, she finished the presentation."',
      options: ['she was', 'being', 'of being', 'to be'],
      correctIndex: 1,
      explanationUr:
          '"Despite" کے بعد اسم یا gerund (verb-ing) آتا ہے، "of" نہیں لگایا جاتا۔',
    ),
    PlacementQuestion(
      id: 'pl_b2_3',
      difficulty: 4,
      prompt:
          'Complete: "Not only ___ the deadline, but he also exceeded expectations."',
      promptUr:
          'جملہ مکمل کریں: "Not only ___ the deadline, but he also exceeded expectations."',
      options: ['he met', 'did he meet', 'he did meet', 'met he'],
      correctIndex: 1,
      explanationUr:
          'جملہ "Not only" سے شروع ہو تو inversion (did he meet) استعمال ہوتا ہے۔',
    ),
    PlacementQuestion(
      id: 'pl_b2_4',
      difficulty: 4,
      prompt: 'What does the idiom "to cut corners" mean?',
      promptUr: 'محاورہ "to cut corners" کا کیا مطلب ہے؟',
      options: [
        'To take a shorter road home',
        'To do something cheaply or carelessly to save time or money',
        'To trim the edges of a document neatly',
        'To solve a complex geometry problem',
      ],
      correctIndex: 1,
      explanationUr:
          '"Cut corners" کا مطلب وقت یا پیسہ بچانے کے لیے معیار پر سمجھوتہ کرنا ہے۔',
    ),
    PlacementQuestion(
      id: 'pl_b2_5',
      difficulty: 4,
      prompt:
          'Complete: "By the time the train arrives, we ___ for two hours."',
      promptUr:
          'جملہ مکمل کریں: "By the time the train arrives, we ___ for two hours."',
      options: [
        'will wait',
        'have waited',
        'will have been waiting',
        'were waiting',
      ],
      correctIndex: 2,
      explanationUr:
          'مستقبل کے کسی وقت تک جاری رہنے والی مدت کے لیے Future Perfect Continuous استعمال ہوتا ہے۔',
    ),
    PlacementQuestion(
      id: 'pl_b2_6',
      difficulty: 4,
      prompt: 'Choose the most natural formal phrasing for a cover letter.',
      promptUr:
          'رسمی درخواست (cover letter) کے لیے سب سے موزوں جملہ منتخب کریں۔',
      options: [
        'I wanna get this job really bad.',
        'I am writing to express my keen interest in the position.',
        'Please give me this job asap.',
        'Hey there, I think I am cool for this role.',
      ],
      correctIndex: 1,
      explanationUr:
          'پیشہ ورانہ خط و کتابت میں شائستہ اور رسمی اسلوب اختیار کیا جاتا ہے۔',
    ),
  ];

  /// Selects the next adaptive question based on [history], or returns `null`
  /// once [testLength] questions have been answered (or the bank is exhausted).
  PlacementQuestion? nextQuestion(List<PlacementAnswer> history) {
    if (history.length >= testLength) {
      return null;
    }

    final answeredIds = {for (final answer in history) answer.questionId};

    final int targetDifficulty;
    if (history.isEmpty) {
      targetDifficulty = initialDifficulty;
    } else {
      final last = history.last;
      final delta = last.isCorrect ? 1 : -1;
      targetDifficulty = (last.difficulty + delta).clamp(1, 4);
    }

    // Search exact target difficulty first, then fan out to nearest bands.
    final searchOrder = _difficultySearchOrder(targetDifficulty);
    for (final band in searchOrder) {
      for (final question in questionBank) {
        if (question.difficulty == band && !answeredIds.contains(question.id)) {
          return question;
        }
      }
    }

    return null;
  }

  /// Evaluates [answers] into a CEFR level and recommended starting unit.
  PlacementResult evaluate(List<PlacementAnswer> answers) {
    final total = answers.length;
    if (total == 0) {
      return const PlacementResult(
        cefr: CefrLevel.a1,
        startingUnitIndex: 0,
        score: 0,
        totalQuestions: 0,
        accuracy: 0,
      );
    }

    var score = 0;
    var weightedEarned = 0;
    for (final answer in answers) {
      if (answer.isCorrect) {
        score++;
        weightedEarned += answer.difficulty.clamp(1, 4);
      }
    }

    final accuracy = score / total;
    final averageWeightedScore = weightedEarned / total;

    final CefrLevel cefr;
    if (averageWeightedScore >= 2.15) {
      cefr = CefrLevel.b2;
    } else if (averageWeightedScore >= 1.35) {
      cefr = CefrLevel.b1;
    } else if (averageWeightedScore >= 0.75) {
      cefr = CefrLevel.a2;
    } else {
      cefr = CefrLevel.a1;
    }

    return PlacementResult(
      cefr: cefr,
      startingUnitIndex: cefr.startingUnitIndex,
      score: score,
      totalQuestions: total,
      accuracy: accuracy,
    );
  }

  List<int> _difficultySearchOrder(int target) {
    final order = <int>[target];
    for (var distance = 1; distance <= 3; distance++) {
      final lower = target - distance;
      if (lower >= 1) {
        order.add(lower);
      }
      final higher = target + distance;
      if (higher <= 4) {
        order.add(higher);
      }
    }
    return order;
  }
}
