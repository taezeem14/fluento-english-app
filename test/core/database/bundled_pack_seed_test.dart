import 'dart:io';

import 'package:drift/native.dart';
import 'package:fluento/core/database/app_database.dart';
import 'package:fluento/core/database/content_seed_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _DiskAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final bytes = await File(key).readAsBytes();
    return ByteData.sublistView(bytes);
  }
}

void main() {
  test('seeds the full bundled core_en_ur_v1 pack idempotently', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    final seeder = ContentSeedService(db);
    final bundle = _DiskAssetBundle();

    final first = await seeder.seedFromBundle(bundle: bundle);
    expect(first.skipped, isFalse);
    expect(first.packId, 'core_en_ur_v1');
    expect(first.unitsCount, 10);
    expect(first.skillsCount, 50);
    expect(first.lessonsCount, 300);
    expect(first.exercisesCount, 2100);
    expect(first.vocabCount, 1400);
    expect(first.sentencesCount, 2800);

    final second = await seeder.seedFromBundle(bundle: bundle);
    expect(second.skipped, isTrue);

    final units = await db.contentDao.watchUnits().first;
    expect(units, hasLength(10));
    final u1Lesson1Exercises = await db.contentDao
        .watchExercisesForLesson('u1_s1_l1')
        .first;
    expect(u1Lesson1Exercises, hasLength(7));
  });
}
