import 'package:flutter/foundation.dart';

/// Base class for all failures in the application.
sealed class Failure {
  final String message;
  final dynamic originalError;

  const Failure(this.message, {this.originalError});

  @override
  String toString() => 'Failure(message: , error: )';
}

/// Represents an error originating from a remote server (e.g., Supabase, Gemini).
class ServerFailure extends Failure {
  const ServerFailure(super.message, {super.originalError});
}

/// Represents an error occurring during local data access (e.g., SQLite).
class CacheFailure extends Failure {
  const CacheFailure(super.message, {super.originalError});
}

/// Represents an error caused by invalid user input or business rule violation.
class ValidationFailure extends Failure {
  const ValidationFailure(super.message, {super.originalError});
}

/// Represents an error related to authentication, permissions, or session expiry.
class AuthFailure extends Failure {
  const AuthFailure(super.message, {super.originalError});
}

/// Represents an unhandled or unexpected runtime exception.
class UnexpectedFailure extends Failure {
  const UnexpectedFailure(super.message, {super.originalError});
}
