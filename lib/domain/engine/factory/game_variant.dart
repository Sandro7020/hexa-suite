import '../../topology/piece.dart';
import '../capabilities/undo_history.dart';
import '../core/game_state.dart';
import '../core/move.dart';
import '../progress/progress.dart';
import '../progress/progress_model.dart';
import '../random/piece_source.dart';
import '../random/random_source.dart';
import '../rules/game_rules.dart';
import '../rules/scoring_policy.dart';
import 'game_config.dart';

/// Play mode supported by a registered [IGameVariant].
enum GameMode { endless, levels }

/// Non-generic variant metadata contract consumed by [GameVariantRegistry]
/// and outer selection layers.
abstract interface class IGameVariant {
  String get gameId;

  GameMode get mode;
}

/// Abstract Factory producing all variant-specific strategies and initial state
/// for the generic engine without touching engine code.
abstract class IGameVariantFactory<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
>
    implements IGameVariant {
  bool get isTimed => false;

  IGameRules<TCell, TMove, TState> createRules(
    IRandomSource rng, {
    IPieceSource<Piece<TCell>>? pieceSource,
  });

  IScoringPolicy<TState> createScoring();

  IPieceSource<Piece<TCell>>? createPieceSource(
    IGameConfig cfg,
    IRandomSource rng,
  );

  TState createInitialState(
    IGameConfig cfg, {
    IRandomSource? rng,
    IPieceSource<Piece<TCell>>? pieceSource,
    Progress? progress,
  });

  IProgressModel createProgressModel();

  IUndoHistory<TState>? createHistory();

  /// Optional hook extracting variant-specific monotonic metrics from [state]
  /// for recording into [Progress.metrics] (`ADR-0014`).
  Map<String, int> extractMetrics(TState state) => const <String, int>{};
}
