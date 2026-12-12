/// Minimal developer-log port for cross-cutting AOP decorators (RNF-08,
/// ADR-0013). Business code never logs; players never see these messages.
abstract interface class ILogger {
  /// Something went wrong but the app recovered (e.g. a skipped level).
  void warning(String message);

  /// An operation failed.
  void error(String message);
}
