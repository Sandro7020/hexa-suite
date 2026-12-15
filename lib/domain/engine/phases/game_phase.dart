import '../core/game_engine.dart';
import '../core/game_state.dart';
import '../core/move.dart';
import '../core/rejection.dart';
import '../core/turn_result.dart';

/// State-pattern lifecycle contract governing which operations [GameEngine]
/// currently permits.
abstract interface class IGamePhase {
  /// Whether the engine is actively accepting play operations (turns, undo/redo, active timer).
  bool get isActivePlay;

  /// Whether the engine is currently paused.
  bool get isPaused;

  TurnResult<TState> submit<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine, TMove move);

  void pause<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  );

  void resume<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  );

  bool canContinue<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine);

  bool continuePlay<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine);
}

/// Active play phase accepting moves and pause requests.
final class PlayingPhase implements IGamePhase {
  const PlayingPhase();

  @override
  bool get isActivePlay => true;

  @override
  bool get isPaused => false;

  @override
  TurnResult<TState> submit<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine, TMove move) =>
      engine.runTurn(move);

  @override
  void pause<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) => engine.enterPaused();

  @override
  void resume<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) {}

  @override
  bool canContinue<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine) => false;

  @override
  bool continuePlay<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine) => false;
}

/// Transient phase while a turn is applying and resolving; rejects re-entrant
/// moves and defers pause requests until the turn finishes (UC-007 A1).
final class ResolvingPhase implements IGamePhase {
  const ResolvingPhase();

  @override
  bool get isActivePlay => false;

  @override
  bool get isPaused => false;

  @override
  TurnResult<TState> submit<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine, TMove move) =>
      TurnResult<TState>.rejected(engine.session, Rejection.engineResolving);

  @override
  void pause<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) => engine.deferPause();

  @override
  void resume<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) => engine.cancelDeferredPause();

  @override
  bool canContinue<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine) => false;

  @override
  bool continuePlay<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine) => false;
}

/// Paused play phase rejecting moves until [resume] is called.
final class PausedPhase implements IGamePhase {
  const PausedPhase();

  @override
  bool get isActivePlay => false;

  @override
  bool get isPaused => true;

  @override
  TurnResult<TState> submit<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine, TMove move) =>
      TurnResult<TState>.rejected(engine.session, Rejection.enginePaused);

  @override
  void pause<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) {}

  @override
  void resume<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) => engine.enterPlaying();

  @override
  bool canContinue<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine) => false;

  @override
  bool continuePlay<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine) => false;
}

/// Victory phase rejecting moves and ignoring pause/resume; variants
/// implementing [IContinuableRules] may transition back to [PlayingPhase].
final class VictoryPhase implements IGamePhase {
  const VictoryPhase();

  @override
  bool get isActivePlay => false;

  @override
  bool get isPaused => false;

  @override
  TurnResult<TState> submit<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine, TMove move) =>
      TurnResult<TState>.rejected(engine.session, Rejection.engineVictory);

  @override
  void pause<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) {}

  @override
  void resume<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) {}

  @override
  bool canContinue<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine) => engine.canContinueFromVictory();

  @override
  bool continuePlay<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine) => engine.enterContinuedPlay();
}

/// Terminal defeat phase rejecting all moves and ignoring pause/resume.
final class GameOverPhase implements IGamePhase {
  const GameOverPhase();

  @override
  bool get isActivePlay => false;

  @override
  bool get isPaused => false;

  @override
  TurnResult<TState> submit<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine, TMove move) =>
      TurnResult<TState>.rejected(engine.session, Rejection.engineGameOver);

  @override
  void pause<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) {}

  @override
  void resume<TCell, TMove extends IMove, TState extends IGameState<TCell>>(
    GameEngine<TCell, TMove, TState> engine,
  ) {}

  @override
  bool canContinue<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine) => false;

  @override
  bool continuePlay<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(GameEngine<TCell, TMove, TState> engine) => false;
}
