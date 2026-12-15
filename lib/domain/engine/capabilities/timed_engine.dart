import '../core/game_engine_port.dart';
import '../core/game_session.dart';
import '../core/game_state.dart';
import '../core/move.dart';
import '../core/turn_result.dart';
import '../events/game_observer.dart';
import '../phases/game_phase.dart';
import 'clock.dart';
import 'continuable.dart';
import 'timed.dart';

/// Decorator tracking pause-aware elapsed play time via an injected [IClock]
/// (ADR-0006).
///
/// Starts on [start], freezes on [pause] or terminal outcome ([VictoryPhase] /
/// [GameOverPhase]), and resumes ticking on [resume].
class TimedEngine<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
>
    implements IGameEngine<TCell, TMove, TState>, ITimed, IContinuable {
  final IGameEngine<TCell, TMove, TState> inner;
  final IClock clock;

  Duration _accumulated = Duration.zero;
  Duration? _runningSince;

  TimedEngine({required this.inner, required this.clock});

  @override
  GameSession<TState> start(TState initial) {
    final session = inner.start(initial);
    _accumulated = Duration.zero;
    _runningSince = clock.now();
    return session;
  }

  @override
  TurnResult<TState> submit(TMove move) {
    final result = inner.submit(move);
    if (!inner.phase.isActivePlay) {
      _freeze();
    }
    return result;
  }

  @override
  GameSession<TState> get session => inner.session;

  @override
  IGamePhase get phase => inner.phase;

  @override
  void pause() {
    inner.pause();
    if (inner.phase.isPaused) {
      _freeze();
    }
  }

  @override
  void resume() {
    inner.resume();
    if (inner.phase.isActivePlay) {
      _resumeTick();
    }
  }

  @override
  void restore(GameSession<TState> session) {
    inner.restore(session);
    if (inner.phase.isActivePlay) {
      _resumeTick();
    } else {
      _freeze();
    }
  }

  @override
  void subscribe(IGameObserver observer) => inner.subscribe(observer);

  @override
  void unsubscribe(IGameObserver observer) => inner.unsubscribe(observer);

  @override
  bool get canContinue {
    final target = inner;
    return target is IContinuable && (target as IContinuable).canContinue;
  }

  @override
  bool continuePlay() {
    final target = inner;
    if (target is! IContinuable || !(target as IContinuable).continuePlay()) {
      return false;
    }
    if (inner.phase.isActivePlay) {
      _resumeTick();
    }
    return true;
  }

  @override
  Duration elapsed() {
    final since = _runningSince;
    if (since == null) {
      return _accumulated;
    }
    final delta = clock.now() - since;
    return _accumulated + (delta < Duration.zero ? Duration.zero : delta);
  }

  void _freeze() {
    if (_runningSince != null) {
      _accumulated = elapsed();
      _runningSince = null;
    }
  }

  void _resumeTick() {
    _runningSince ??= clock.now();
  }
}
