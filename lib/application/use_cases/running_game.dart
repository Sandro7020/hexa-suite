import 'package:hexa/domain/domain.dart';

/// Active runtime handle for a started [GameSession], pairing the assembled
/// engine, optional capabilities, and variant [IProgressModel] with its
/// `gameId`, initial `seed`, and [SeededRandom] source (for future
/// `RandomSnapshot` capture/restore).
final class RunningGame<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
> {
  final String gameId;
  final int seed;
  final AssembledGame<TCell, TMove, TState> assembled;
  final SeededRandom rng;
  final IProgressModel progressModel;
  final String? levelId;
  final Map<String, int> Function(TState state)? _metricsExtractor;
  final List<void Function()> _disposers;
  bool _disposed = false;

  RunningGame({
    required this.gameId,
    required this.seed,
    required this.assembled,
    required this.rng,
    this.progressModel = const HighScoreProgress(),
    this.levelId,
    this._metricsExtractor,
    List<void Function()> onDispose = const <void Function()>[],
  }) : _disposers = List<void Function()>.of(onDispose);

  IGameEngine<TCell, TMove, TState> get engine => assembled.engine;

  IUndoable? get undoable => assembled.undoable;

  ITimed? get timed => assembled.timed;

  IRandomSeeded? get seeded => assembled.seeded;

  IContinuable? get continuable => assembled.continuable;

  GameSession<TState> get session => assembled.engine.session;

  /// Whether the running session is paused at a `Victory` phase that can still
  /// transition into **Continued Play** (`ADR-0014`).
  bool get isContinuableVictory =>
      session.status == GameStatus.won && (continuable?.canContinue ?? false);

  /// Extracts variant-specific monotonic metrics from the current session state
  /// without requiring callers to know the concrete variant (`ADR-0014`).
  Map<String, int> extractProgressMetrics() =>
      _metricsExtractor?.call(session.state) ?? const <String, int>{};

  bool get isDisposed => _disposed;

  /// Registers a cleanup callback to invoke once when [dispose] runs.
  void addDisposer(void Function() disposer) {
    if (_disposed) {
      disposer();
      return;
    }
    _disposers.add(disposer);
  }

  /// Releases session-scoped resources (such as subscribed engine observers).
  /// Safe to call multiple times.
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    final snapshot = List<void Function()>.of(_disposers);
    _disposers.clear();
    for (final disposer in snapshot) {
      try {
        disposer();
      } catch (_) {
        // Ensure every disposer runs without propagating errors.
      }
    }
  }
}
