import 'package:hexa/domain/engine/capabilities/clock.dart';
import 'package:hexa/domain/engine/capabilities/continuable.dart';
import 'package:hexa/domain/engine/capabilities/random_seeded.dart';
import 'package:hexa/domain/engine/capabilities/timed.dart';
import 'package:hexa/domain/engine/capabilities/undo_history.dart';
import 'package:hexa/domain/engine/capabilities/undoable.dart';
import 'package:hexa/domain/engine/core/domain_event.dart';
import 'package:hexa/domain/engine/core/game_engine_port.dart';
import 'package:hexa/domain/engine/core/game_session.dart';
import 'package:hexa/domain/engine/core/game_state.dart';
import 'package:hexa/domain/engine/core/game_status.dart';
import 'package:hexa/domain/engine/core/move.dart';
import 'package:hexa/domain/engine/core/score.dart';
import 'package:hexa/domain/engine/core/turn_result.dart';
import 'package:hexa/domain/engine/factory/assembled_game.dart';
import 'package:hexa/domain/engine/factory/game_config.dart';
import 'package:hexa/domain/engine/factory/game_engine_assembler.dart';
import 'package:hexa/domain/engine/factory/game_variant.dart';
import 'package:hexa/domain/engine/progress/high_score_progress.dart';
import 'package:hexa/domain/engine/progress/progress.dart';
import 'package:hexa/domain/engine/progress/progress_model.dart';
import 'package:hexa/domain/engine/random/piece_source.dart';
import 'package:hexa/domain/engine/random/random_source.dart';
import 'package:hexa/domain/engine/rules/game_rules.dart';
import 'package:hexa/domain/engine/rules/scoring_policy.dart';
import 'package:hexa/domain/topology/piece.dart';

import '../fakes/recording_observer.dart';

/// Generic multi-turn test harness driving [GameEngineAssembler] -> [AssembledGame]
/// without coupling to any concrete game variant (ADR-0004).
class EngineScenario<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
> {
  final AssembledGame<TCell, TMove, TState> assembled;
  final RecordingObserver observer = RecordingObserver();

  EngineScenario._(this.assembled) {
    assembled.engine.subscribe(observer);
  }

  factory EngineScenario.assemble({
    required IGameVariantFactory<TCell, TMove, TState> factory,
    required IGameConfig config,
    IRandomSource? rng,
    IClock? clock,
    Progress? progress,
  }) {
    final assembled = const GameEngineAssembler().assemble(
      factory,
      config,
      rng: rng,
      clock: clock,
      progress: progress,
    );
    return EngineScenario._(assembled);
  }

  /// Assembles [factory] with a deterministic config and stages a mid-game
  /// [state] so domain variant tests do not call raw `engine.restore(...)`.
  factory EngineScenario.staged({
    required IGameVariantFactory<TCell, TMove, TState> factory,
    required TState state,
    IGameConfig? config,
    Score score = Score.zero,
    int moveCount = 0,
    GameStatus status = GameStatus.playing,
    int seed = 1,
    IRandomSource? rng,
    IClock? clock,
  }) {
    final scenario = EngineScenario.assemble(
      factory: factory,
      config: config ?? EndlessConfig(seed: seed),
      rng: rng,
      clock: clock,
    );
    scenario.stage(
      state: state,
      score: score,
      moveCount: moveCount,
      status: status,
    );
    return scenario;
  }

  /// Stages an active mid-game [state] on this scenario's engine.
  void stage({
    required TState state,
    Score score = Score.zero,
    int moveCount = 0,
    GameStatus status = GameStatus.playing,
  }) {
    engine.restore(
      GameSession<TState>(
        state: state,
        score: score,
        status: status,
        moveCount: moveCount,
      ),
    );
  }

  IGameEngine<TCell, TMove, TState> get engine => assembled.engine;
  IUndoable? get undoable => assembled.undoable;
  ITimed? get timed => assembled.timed;
  IRandomSeeded? get seeded => assembled.seeded;
  IContinuable? get continuable => assembled.continuable;
  GameSession<TState> get session => engine.session;
  List<IDomainEvent> get events => observer.events;

  TurnResult<TState> play(TMove move) => engine.submit(move);

  List<TurnResult<TState>> playAll(Iterable<TMove> moves) => [
    for (final move in moves) engine.submit(move),
  ];

  bool undo() => undoable!.undo();

  bool redo() => undoable!.redo();

  bool continuePlay() => continuable!.continuePlay();

  void pause() => engine.pause();

  void resume() => engine.resume();
}

/// Configurable stub [IGameVariantFactory] for assembling fake variants in tests.
class StubVariantFactory<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
>
    extends IGameVariantFactory<TCell, TMove, TState> {
  @override
  final String gameId;

  @override
  final GameMode mode;

  @override
  final bool isTimed;

  final IGameRules<TCell, TMove, TState> Function(
    IRandomSource rng,
    IPieceSource<Piece<TCell>>? pieceSource,
  )
  _rulesBuilder;
  final IScoringPolicy<TState> scoring;
  final IPieceSource<Piece<TCell>>? Function(
    IGameConfig cfg,
    IRandomSource rng,
  )?
  pieceSourceBuilder;
  final TState Function(
    IGameConfig cfg,
    IRandomSource? rng,
    IPieceSource<Piece<TCell>>? pieceSource,
    Progress? progress,
  )
  _initialStateBuilder;
  final IUndoHistory<TState>? Function() historyBuilder;
  final Map<String, int> Function(TState state)? _metricsExtractor;

  StubVariantFactory({
    this.gameId = 'fake_variant',
    this.mode = GameMode.endless,
    this.isTimed = false,
    IGameRules<TCell, TMove, TState> Function(IRandomSource rng)? rulesBuilder,
    IGameRules<TCell, TMove, TState> Function(
      IRandomSource rng,
      IPieceSource<Piece<TCell>>? pieceSource,
    )?
    rulesWithSourceBuilder,
    required this.scoring,
    this.pieceSourceBuilder,
    TState Function(IGameConfig cfg)? initialStateBuilder,
    TState Function(
      IGameConfig cfg,
      IRandomSource? rng,
      IPieceSource<Piece<TCell>>? pieceSource,
    )?
    initialStateWithContextBuilder,
    TState Function(
      IGameConfig cfg,
      IRandomSource? rng,
      IPieceSource<Piece<TCell>>? pieceSource,
      Progress? progress,
    )?
    initialStateWithProgressBuilder,
    IUndoHistory<TState>? Function()? historyBuilder,
    Map<String, int> Function(TState state)? metricsExtractor,
  }) : assert(
         rulesBuilder != null || rulesWithSourceBuilder != null,
         'Either rulesBuilder or rulesWithSourceBuilder must be provided.',
       ),
       assert(
         initialStateBuilder != null ||
             initialStateWithContextBuilder != null ||
             initialStateWithProgressBuilder != null,
         'An initial state builder must be provided.',
       ),
       _rulesBuilder =
           rulesWithSourceBuilder ?? ((rng, _) => rulesBuilder!(rng)),
       _initialStateBuilder =
           initialStateWithProgressBuilder ??
           (initialStateWithContextBuilder != null
               ? ((cfg, rng, source, _) =>
                     initialStateWithContextBuilder(cfg, rng, source))
               : ((cfg, _, _, _) => initialStateBuilder!(cfg))),
       historyBuilder = historyBuilder ?? (() => null),
       _metricsExtractor = metricsExtractor;

  @override
  IGameRules<TCell, TMove, TState> createRules(
    IRandomSource rng, {
    IPieceSource<Piece<TCell>>? pieceSource,
  }) => _rulesBuilder(rng, pieceSource);

  @override
  IScoringPolicy<TState> createScoring() => scoring;

  @override
  IPieceSource<Piece<TCell>>? createPieceSource(
    IGameConfig cfg,
    IRandomSource rng,
  ) => pieceSourceBuilder?.call(cfg, rng);

  @override
  TState createInitialState(
    IGameConfig cfg, {
    IRandomSource? rng,
    IPieceSource<Piece<TCell>>? pieceSource,
    Progress? progress,
  }) => _initialStateBuilder(cfg, rng, pieceSource, progress);

  @override
  IProgressModel createProgressModel() => const HighScoreProgress();

  @override
  IUndoHistory<TState>? createHistory() => historyBuilder();

  @override
  Map<String, int> extractMetrics(TState state) =>
      _metricsExtractor?.call(state) ?? super.extractMetrics(state);
}
