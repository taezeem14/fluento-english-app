import 'package:equatable/equatable.dart';

/// Base sealed hierarchy for all domain and infrastructure failures.
sealed class AppFailure extends Equatable {
  const AppFailure({required this.message, this.code, this.cause});

  final String message;
  final String? code;
  final Object? cause;

  @override
  List<Object?> get props => [message, code, cause];

  @override
  bool get stringify => true;
}

final class DatabaseFailure extends AppFailure {
  const DatabaseFailure({required super.message, super.code, super.cause});
}

final class ContentFailure extends AppFailure {
  const ContentFailure({required super.message, super.code, super.cause});
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure({required super.message, super.code, super.cause});
}

final class PermissionFailure extends AppFailure {
  const PermissionFailure({required super.message, super.code, super.cause});
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure({required super.message, super.code, super.cause});
}

final class StorageFailure extends AppFailure {
  const StorageFailure({required super.message, super.code, super.cause});
}

final class UnknownFailure extends AppFailure {
  const UnknownFailure({required super.message, super.code, super.cause});
}

/// Functional result type representing either [Success] or [Err].
sealed class Result<T> extends Equatable {
  const Result();

  bool get isSuccess => this is Success<T>;

  bool get isErr => this is Err<T>;

  T? get valueOrNull => switch (this) {
    Success<T>(value: final value) => value,
    Err<T>() => null,
  };

  AppFailure? get failureOrNull => switch (this) {
    Success<T>() => null,
    Err<T>(failure: final failure) => failure,
  };

  R when<R>({
    required R Function(T value) success,
    required R Function(AppFailure failure) err,
  }) => switch (this) {
    Success<T>(value: final value) => success(value),
    Err<T>(failure: final failure) => err(failure),
  };

  Result<R> map<R>(R Function(T value) transform) => switch (this) {
    Success<T>(value: final value) => Success<R>(transform(value)),
    Err<T>(failure: final failure) => Err<R>(failure),
  };

  Result<R> flatMap<R>(Result<R> Function(T value) transform) => switch (this) {
    Success<T>(value: final value) => transform(value),
    Err<T>(failure: final failure) => Err<R>(failure),
  };

  @override
  bool get stringify => true;
}

final class Success<T> extends Result<T> {
  const Success(this.value);

  final T value;

  @override
  List<Object?> get props => [value];
}

final class Err<T> extends Result<T> {
  const Err(this.failure);

  final AppFailure failure;

  @override
  List<Object?> get props => [failure];
}
