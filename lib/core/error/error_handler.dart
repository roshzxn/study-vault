import 'failures.dart';
import 'result.dart';

/// A utility class to wrap asynchronous operations in a [Result] block,
/// converting exceptions into typed [Failure]s.
class ErrorHandler {
  static Future<Result<T>> run<T>(
    Future<T> Function() action, {
    Failure Function(Object error)? errorMapper,
  }) async {
    try {
      final result = await action();
      return Success(result);
    } catch (e) {
      if (errorMapper != null) {
        return FailureResult(errorMapper(e));
      }
      return FailureResult(_defaultMapper(e));
    }
  }

  static Failure _defaultMapper(Object error) {
    if (error is ArgumentError) {
      return ValidationFailure(error.message);
    }
    // Add more specific mapping if needed (e.g., DatabaseException)
    return UnexpectedFailure(error.toString());
  }
}
