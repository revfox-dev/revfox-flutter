/// How much the SDK logs. Messages below the current level are dropped before
/// they are built.
enum RevFoxLogLevel {
  /// Everything, including high-volume tracing.
  verbose,

  /// Network requests and responses, state transitions. Use while integrating.
  debug,

  /// Notable events that are part of normal operation.
  info,

  /// Recoverable problems worth looking at.
  warn,

  /// Failures.
  error,
}

/// Receives every native SDK message at or above the current log level.
typedef RevFoxLogHandler = void Function(RevFoxLogLevel level, String message);
