import 'failures.dart';

/// A functional wrapper for operations that can either succeed with a value
/// or fail with a [Failure].
sealed class Result<T> {
  const Result();

  /// Returns true if the result is a [Success].
  bool get isSuccess => this is Success<T>;

  /// Returns true if the result is a [FailureResult].
  bool get isFailure => this is FailureResult<T>;

  /// Executes the provided action if the result is a [Success].
  void fold(
    void Function(T value) onSuccess,
    void Function(Failure failure) onFailure,
  ) {
    switch (this) {
      case Success<T>(value: var v):
        onSuccess(v);
      case FailureResult<T>(failure: var f):
        onFailure(f);
    }
  }
}

/// Represents a successful operation containing the resulting value.
class Success<T> extends Result<T> {
  final T value;

  const Success(this.value);
}

/// Represents a failed operation containing the associated [Failure].
class FailureResult<T> extends Result<T> {
  final Failure failure;

  const FailureResult(this.failure);
}
