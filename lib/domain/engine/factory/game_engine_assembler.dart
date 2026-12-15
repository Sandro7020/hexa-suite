import '../capabilities/clock.dart';
import '../capabilities/continuable.dart';
import '../capabilities/random_seeded.dart';
import '../capabilities/timed.dart';
import '../capabilities/timed_engine.dart';
import '../capabilities/undoable.dart';
import '../capabilities/undoable_engine.dart';
import '../core/game_engine.dart';
import '../core/game_engine_port.dart';
import '../core/game_state.dart';
import '../core/move.dart';
import '../events/event_publisher.dart';
import '../progress/progress.dart';
import '../random/random_source.dart';
import '../random/seeded_random.dart';
import '../rules/continuable_rules.dart';
import 'assembled_game.dart';
import 'game_config.dart';
import 'game_variant.dart';

/// Builder composing [GameEngine] with optional capability decorators
/// ([UndoableEngine], [TimedEngine]) declared by an [IGameVariantFactory],
/// auto-starting the session, and returning an [AssembledGame] (ADR-0006).
final class GameEngineAssembler {
  const GameEngineAssembler();

  AssembledGame<TCell, TMove, TState> assemble<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(
    IGameVariantFactory<TCell, TMove, TState> factory,
    IGameConfig config, {
    IRandomSource? rng,
    IClock? clock,
    Progress? progress,
  }) {
    final effectiveRng =
        rng ?? SeededRandom(config is EndlessConfig ? config.seed : 0);
    final pieceSource = factory.createPieceSource(config, effectiveRng);
    final publisher = EventPublisher();

    final rules = factory.createRules(effectiveRng, pieceSource: pieceSource);
    final supportsContinuation = rules is IContinuableRules<TState>;

    IGameEngine<TCell, TMove, TState> engine =
        GameEngine<TCell, TMove, TState>(
          rules: rules,
          scoring: factory.createScoring(),
          publisher: publisher,
        );

    IUndoable? undoable;
    final history = factory.createHistory();
    if (history != null) {
      final wrapped = UndoableEngine<TCell, TMove, TState>(
        inner: engine,
        history: history,
        rng: effectiveRng,
        publisher: publisher,
      );
      engine = wrapped;
      undoable = wrapped;
    }

    ITimed? timed;
    if (factory.isTimed) {
      if (clock == null) {
        throw ArgumentError(
          'An IClock must be supplied when assembling timed variant "${factory.gameId}".',
        );
      }
      final wrapped = TimedEngine<TCell, TMove, TState>(
        inner: engine,
        clock: clock,
      );
      engine = wrapped;
      timed = wrapped;
    }

    engine.start(
      factory.createInitialState(
        config,
        rng: effectiveRng,
        pieceSource: pieceSource,
        progress: progress,
      ),
    );

    return AssembledGame<TCell, TMove, TState>(
      engine: engine,
      undoable: undoable,
      timed: timed,
      seeded: effectiveRng is IRandomSeeded
          ? effectiveRng as IRandomSeeded
          : null,
      continuable: supportsContinuation ? engine as IContinuable : null,
    );
  }
}
