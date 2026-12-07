import 'package:fluento/core/errors/result.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppFailure', () {
    test('supports all sealed subtypes and value equality', () {
      const failures = <AppFailure>[
        DatabaseFailure(message: 'db error', code: 'DB_01'),
        ContentFailure(message: 'missing pack', code: 'CNT_01'),
        NetworkFailure(message: 'offline'),
        PermissionFailure(message: 'mic denied'),
        ValidationFailure(message: 'invalid input'),
        StorageFailure(message: 'disk full'),
        UnknownFailure(message: 'unexpected', cause: 'boom'),
      ];

      expect(failures, hasLength(7));
      expect(
        const DatabaseFailure(message: 'db error', code: 'DB_01'),
        equals(failures.first),
      );
      expect(failures.last.cause, equals('boom'));
    });
  });

  group('Result', () {
    test('Success exposes value, when, map, and flatMap', () {
      const Result<int> result = Success<int>(21);

      expect(result.isSuccess, isTrue);
      expect(result.isErr, isFalse);
      expect(result.valueOrNull, equals(21));
      expect(result.failureOrNull, isNull);

      final doubled = result.map((v) => v * 2);
      expect(doubled, equals(const Success<int>(42)));

      final chained = result.flatMap((v) => Success<String>('xp:$v'));
      expect(chained, equals(const Success<String>('xp:21')));

      final folded = result.when(
        success: (v) => 'ok:$v',
        err: (f) => 'err:${f.message}',
      );
      expect(folded, equals('ok:21'));
    });

    test('Err propagates failure through map, flatMap, and when', () {
      const failure = ValidationFailure(message: 'bad value', code: 'VAL_1');
      const Result<int> result = Err<int>(failure);

      expect(result.isSuccess, isFalse);
      expect(result.isErr, isTrue);
      expect(result.valueOrNull, isNull);
      expect(result.failureOrNull, equals(failure));

      final mapped = result.map((v) => v * 2);
      expect(mapped, equals(const Err<int>(failure)));

      final chained = result.flatMap((v) => Success<String>('$v'));
      expect(chained, equals(const Err<String>(failure)));

      final folded = result.when(
        success: (v) => 'ok:$v',
        err: (f) => 'err:${f.code}:${f.message}',
      );
      expect(folded, equals('err:VAL_1:bad value'));
    });
  });
}
