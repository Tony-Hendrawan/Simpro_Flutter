import 'package:flutter/foundation.dart';

/// Central extension point for non-sensitive error reporting.
abstract interface class ErrorReporter {
  void report(
    Object error,
    StackTrace stackTrace, {
    required String context,
    String? path,
    int? statusCode,
  });
}

class AppLogger {
  const AppLogger._();

  static void error(
    Object error,
    StackTrace stackTrace, {
    required String context,
    String? path,
    int? statusCode,
  }) {
    if (!kDebugMode) return;
    debugPrint(
      '[SIMPRO][$context] ${path ?? ''} ${statusCode ?? ''} $error\n$stackTrace',
    );
  }
}

/// Safe default reporter. A production provider can be injected later without
/// changing feature repositories or leaking tokens/payloads into logs.
class SyncFailureReporter implements ErrorReporter {
  const SyncFailureReporter();

  @override
  void report(
    Object error,
    StackTrace stackTrace, {
    required String context,
    String? path,
    int? statusCode,
  }) {
    AppLogger.error(
      error,
      stackTrace,
      context: context,
      path: path,
      statusCode: statusCode,
    );
  }
}
