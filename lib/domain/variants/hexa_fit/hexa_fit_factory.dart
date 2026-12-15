import '../../engine/capabilities/undo_history.dart';
import '../../engine/factory/game_config.dart';
import '../../engine/factory/game_variant.dart';
import '../../engine/progress/level_stars_progress.dart';
import '../../engine/progress/progress.dart';
import '../../engine/progress/progress_model.dart';
import '../../engine/random/piece_source.dart';
import '../../engine/random/random_source.dart';
import '../../engine/rules/game_rules.dart';
import '../../engine/rules/scoring_policy.dart';
import '../../topology/hex_board.dart';
import '../../topology/piece.dart';
import 'fit_level_catalog.dart';
import 'fit_move.dart';
import 'fit_par_star_rule.dart';
import 'fit_state.dart';
import 'hexa_fit_rules.dart';
import 'hexa_fit_scoring.dart';
import 'piece_id.dart';

/// Abstract Factory assembling the Hexa Fit (`hexa_fit`) level-based variant.
final class HexaFitFactory
    extends IGameVariantFactory<PieceId, FitMove, FitState> {
  static const String defaultGameId = 'hexa_fit';

  final IFitLevelCatalog catalog;

  HexaFitFactory({required this.catalog});

  @override
  String get gameId => defaultGameId;

  @override
  GameMode get mode => GameMode.levels;

  @override
  bool get isTimed => true;

  @override
  IGameRules<PieceId, FitMove, FitState> createRules(
    IRandomSource rng, {
    IPieceSource<Piece<PieceId>>? pieceSource,
  }) => const HexaFitRules();

  @override
  IScoringPolicy<FitState> createScoring() => const HexaFitScoringPolicy();

  @override
  IPieceSource<Piece<PieceId>>? createPieceSource(
    IGameConfig cfg,
    IRandomSource rng,
  ) => null;

  @override
  FitState createInitialState(
    IGameConfig cfg, {
    IRandomSource? rng,
    IPieceSource<Piece<PieceId>>? pieceSource,
    Progress? progress,
  }) {
    if (cfg is! LevelConfig) {
      throw ArgumentError.value(
        cfg,
        'cfg',
        'HexaFitFactory requires a LevelConfig.',
      );
    }
    final level = cfg;
    if (level.pieces.isEmpty) {
      throw ArgumentError.value(
        level.levelId,
        'cfg',
        'Level must define at least one piece.',
      );
    }
    final pieceArea = level.pieces.fold<int>(
      0,
      (sum, piece) => sum + piece.cellCount,
    );
    final shapeArea = level.shape.cells().length;
    if (pieceArea != shapeArea) {
      throw ArgumentError.value(
        level.levelId,
        'cfg',
        'Piece area ($pieceArea) must equal shape area ($shapeArea).',
      );
    }
    final pool = <PieceId, Piece<PieceId>>{
      for (var i = 0; i < level.pieces.length; i++)
        PieceId(i): _stamp(level.pieces[i], PieceId(i)),
    };
    return FitState(
      board: HexBoard<PieceId>(shape: level.shape),
      pool: pool,
    );
  }

  @override
  IProgressModel createProgressModel() =>
      LevelStarsProgress(starRule: FitParStarRule(catalog: catalog));

  @override
  IUndoHistory<FitState> createHistory() => BoundedUndoHistory<FitState>();

  static Piece<PieceId> _stamp(Piece<Object?> piece, PieceId id) =>
      Piece<PieceId>({for (final offset in piece.cells.keys) offset: id});
}
