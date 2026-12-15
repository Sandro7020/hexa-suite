import '../core/domain_event.dart';
import '../core/game_engine_port.dart';
import '../core/game_session.dart';
import '../core/game_snapshot.dart';
import '../core/game_state.dart';
import '../core/move.dart';
import '../core/turn_result.dart';
import '../events/engine_events.dart';
import '../events/event_publisher.dart';
import '../events/game_observer.dart';
import '../phases/game_phase.dart';
import '../random/random_source.dart';
import 'continuable.dart';
import 'move_command.dart';
import 'undo_history.dart';
import 'undoable.dart';

/// Decorator adding Command + Memento undo/redo capability to any [IGameEngine]
/// while optionally snapshotting and restoring [IRandomSource] state (ADR-0006).
///
/// Strictly refuses undo and redo when paused, resolving, or in terminal phases
/// ([VictoryPhase] and [GameOverPhase], aligned with UC-005).
class UndoableEngine<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
>
    implements IGameEngine<TCell, TMove, TState>, IUndoable, IContinuable {
  final IGameEngine<TCell, TMove, TState> inner;
  final IUndoHistory<TState> history;
  final IRandomSource? rng;
  final IEventPublisher? _sharedPublisher;
  final EventPublisher? _localPublisher;

  UndoableEngine({
    required this.inner,
    required this.history,
    this.rng,
    IEventPublisher? publisher,
  }) : _sharedPublisher = publisher,
       _localPublisher = publisher == null ? EventPublisher() : null;

  bool get _allowsNavigation => inner.phase.isActivePlay;

  @override
  GameSession<TState> start(TState initial) {
    history.clear();
    return inner.start(initial);
  }

  @override
  TurnResult<TState> submit(TMove move) {
    final before = GameSnapshot<TState>(
      session: inner.session,
      rng: rng?.snapshot(),
    );
    final result = inner.submit(move);
    if (result.accepted) {
      final after = GameSnapshot<TState>(
        session: result.session,
        rng: rng?.snapshot(),
      );
      history.push(MoveCommand<TState>(move: move, before: before, after: after));
    }
    return result;
  }

  @override
  GameSession<TState> get session => inner.session;

  @override
  IGamePhase get phase => inner.phase;

  @override
  void pause() => inner.pause();

  @override
  void resume() => inner.resume();

  @override
  void restore(GameSession<TState> session) => inner.restore(session);

  @override
  void subscribe(IGameObserver observer) {
    inner.subscribe(observer);
    _localPublisher?.subscribe(observer);
  }

  @override
  void unsubscribe(IGameObserver observer) {
    inner.unsubscribe(observer);
    _localPublisher?.unsubscribe(observer);
  }

  @override
  bool get canUndo => _allowsNavigation && history.canUndo;

  @override
  bool get canRedo => _allowsNavigation && history.canRedo;

  @override
  bool undo() {
    if (!canUndo) {
      return false;
    }
    final command = history.popUndo();
    if (command == null) {
      return false;
    }
    _applySnapshot(command.before);
    _publish(const MoveUndone());
    return true;
  }

  @override
  bool redo() {
    if (!canRedo) {
      return false;
    }
    final command = history.popRedo();
    if (command == null) {
      return false;
    }
    _applySnapshot(command.after);
    _publish(const MoveRedone());
    return true;
  }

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
    history.clear();
    return true;
  }

  void _applySnapshot(GameSnapshot<TState> snapshot) {
    inner.restore(snapshot.session);
    if (rng != null && snapshot.rng != null) {
      rng!.restore(snapshot.rng!);
    }
  }

  void _publish(IDomainEvent event) {
    final target = _sharedPublisher ?? _localPublisher!;
    target.publish([event]);
  }
}
