import '../capabilities/continuable.dart';
import '../capabilities/random_seeded.dart';
import '../capabilities/timed.dart';
import '../capabilities/undoable.dart';
import '../core/game_engine_port.dart';
import '../core/game_state.dart';
import '../core/move.dart';

/// Immutable capability bundle returned by [GameEngineAssembler], exposing
/// the assembled [engine] alongside typed nullable optional capability facets
/// so stacked decorators never hide inner capabilities (ADR-0006).
final class AssembledGame<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
> {
  final IGameEngine<TCell, TMove, TState> engine;
  final IUndoable? undoable;
  final ITimed? timed;
  final IRandomSeeded? seeded;
  final IContinuable? continuable;

  const AssembledGame({
    required this.engine,
    this.undoable,
    this.timed,
    this.seeded,
    this.continuable,
  });
}
