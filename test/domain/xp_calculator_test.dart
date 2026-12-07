import 'package:fluento/features/gamification/domain/xp_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const calculator = XpCalculator();

  group('XpCalculator.calculateLessonXp', () {
    test('computes all bonuses for a fast perfect daily-first lesson', () {
      final breakdown = calculator.calculateLessonXp(
        correctCount: 10,
        totalCount: 10,
        maxCombo: 10,
        isDailyFirst: true,
        elapsedSeconds: 120,
      );

      expect(breakdown.baseXp, equals(10));
      expect(breakdown.exerciseXp, equals(20));
      expect(breakdown.comboBonus, equals(16)); // (10 - 2) * 2
      expect(breakdown.perfectBonus, equals(10));
      expect(breakdown.dailyFirstBonus, equals(15));
      expect(breakdown.speedBonus, equals(10)); // min(10, 10)
      expect(breakdown.totalXp, equals(81));
    });

    test('caps combo bonus at 20 and speed bonus at 10', () {
      final breakdown = calculator.calculateLessonXp(
        correctCount: 15,
        totalCount: 15,
        maxCombo: 25,
        isDailyFirst: false,
        elapsedSeconds: 200,
      );

      expect(breakdown.comboBonus, equals(20));
      expect(breakdown.speedBonus, equals(10));
      expect(breakdown.dailyFirstBonus, equals(0));
    });

    test(
      'gives zero combo bonus below 3, zero perfect bonus when imperfect, and respects speed toggle',
      () {
        final breakdown = calculator.calculateLessonXp(
          correctCount: 4,
          totalCount: 5,
          maxCombo: 2,
          isDailyFirst: false,
          elapsedSeconds: 40,
          speedBonusEnabled: false,
        );

        expect(breakdown.baseXp, equals(10));
        expect(breakdown.exerciseXp, equals(8));
        expect(breakdown.comboBonus, equals(0));
        expect(breakdown.perfectBonus, equals(0));
        expect(breakdown.dailyFirstBonus, equals(0));
        expect(breakdown.speedBonus, equals(0));
        expect(breakdown.totalXp, equals(18));
      },
    );

    test(
      'does not grant speed bonus when slower than 15s/exercise or elapsed <= 0',
      () {
        final slow = calculator.calculateLessonXp(
          correctCount: 6,
          totalCount: 6,
          maxCombo: 6,
          isDailyFirst: false,
          elapsedSeconds: 91,
        );
        final zeroTime = calculator.calculateLessonXp(
          correctCount: 6,
          totalCount: 6,
          maxCombo: 6,
          isDailyFirst: false,
          elapsedSeconds: 0,
        );

        expect(slow.speedBonus, equals(0));
        expect(zeroTime.speedBonus, equals(0));
      },
    );

    test('handles zero-exercise or negative inputs gracefully', () {
      final breakdown = calculator.calculateLessonXp(
        correctCount: -2,
        totalCount: 0,
        maxCombo: -1,
        isDailyFirst: false,
        elapsedSeconds: 5,
      );

      expect(breakdown.baseXp, equals(10));
      expect(breakdown.exerciseXp, equals(0));
      expect(breakdown.perfectBonus, equals(0));
      expect(breakdown.speedBonus, equals(0));
      expect(breakdown.totalXp, equals(10));
    });
  });

  group('XpCalculator level curve', () {
    test('xpRequiredForLevel follows 50 * (L - 1) * L', () {
      expect(calculator.xpRequiredForLevel(0), equals(0));
      expect(calculator.xpRequiredForLevel(1), equals(0));
      expect(calculator.xpRequiredForLevel(2), equals(100));
      expect(calculator.xpRequiredForLevel(3), equals(300));
      expect(calculator.xpRequiredForLevel(4), equals(600));
      expect(calculator.xpRequiredForLevel(5), equals(1000));
    });

    test('levelForXp matches exact boundaries without off-by-one errors', () {
      expect(calculator.levelForXp(-50), equals(1));
      expect(calculator.levelForXp(0), equals(1));
      expect(calculator.levelForXp(99), equals(1));
      expect(calculator.levelForXp(100), equals(2));
      expect(calculator.levelForXp(299), equals(2));
      expect(calculator.levelForXp(300), equals(3));

      for (var level = 1; level <= 50; level++) {
        final floor = calculator.xpRequiredForLevel(level);
        expect(calculator.levelForXp(floor), equals(level));
        if (level > 1) {
          expect(calculator.levelForXp(floor - 1), equals(level - 1));
        }
      }
    });

    test('progressToNextLevel scales smoothly from 0.0 to < 1.0', () {
      expect(calculator.progressToNextLevel(0), equals(0));
      expect(calculator.progressToNextLevel(50), closeTo(0.5, 1e-9));
      expect(calculator.progressToNextLevel(100), equals(0));
      expect(calculator.progressToNextLevel(200), closeTo(0.5, 1e-9));
    });
  });
}
