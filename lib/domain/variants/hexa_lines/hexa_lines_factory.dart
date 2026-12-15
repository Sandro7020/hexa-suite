import '../../engine/capabilities/undo_history.dart';
import '../../engine/factory/game_config.dart';
import '../../engine/factory/game_variant.dart';
import '../../engine/progress/high_score_progress.dart';
import '../../engine/progress/progress.dart';
import '../../engine/progress/progress_model.dart';
import '../../engine/random/piece_source.dart';
import '../../engine/random/random_piece_source.dart';
import '../../engine/random/random_source.dart';
import '../../engine/random/seeded_random.dart';
import '../../engine/rules/game_rules.dart';
import '../../engine/rules/scoring_policy.dart';
import '../../topology/hex_board.dart';
import '../../topology/piece.dart';
import 'hex_color.dart';
import 'hexa_lines_catalog.dart';
import 'hexa_lines_rules.dart';
import 'hexa_lines_scoring.dart';
import 'lines_state.dart';
import 'lines_move.dart';

/// Abstract Factory assembling the Hexa Lines (`hexa_lines`) endless variant
/// on top of the generic hexagonal engine.
final class HexaLinesFactory
    extends IGameVariantFactory<HexColor, LinesMove, LinesState> {
  static const String defaultGameId = 'hexa_lines';
  static const int defaultBoardRadius = 4;
  static const int defaultTraySize = 3;

  final int boardRadius;
  final int traySize;
  final List<Piece<HexColor>> catalog;
  final IScoringPolicy<LinesState> scoringPolicy;

  HexaLinesFactory({
    this.boardRadius = defaultBoardRadius,
    this.traySize = defaultTraySize,
    List<Piece<HexColor>>? catalog,
    IScoringPolicy<LinesState>? scoringPolicy,
  }) : catalog = List<Piece<HexColor>>.unmodifiable(
         catalog ?? defaultHexaLinesCatalog,
       ),
       scoringPolicy = scoringPolicy ?? const HexaLinesScoringPolicy() {
    if (boardRadius < 1) {
      throw ArgumentError.value(
        boardRadius,
        'boardRadius',
        'Board radius must be at least 1.',
      );
    }
    if (traySize < 1) {
      throw ArgumentError.value(
        traySize,
        'traySize',
        'Tray size must be at least 1.',
      );
    }
    if (this.catalog.isEmpty) {
      throw ArgumentError.value(
        catalog,
        'catalog',
        'Piece catalog must not be empty.',
      );
    }
  }

  @override
  String get gameId => defaultGameId;

  @override
  GameMode get mode => GameMode.endless;

  @override
  bool get isTimed => false;

  @override
  IGameRules<HexColor, LinesMove, LinesState> createRules(
    IRandomSource rng, {
    IPieceSource<Piece<HexColor>>? pieceSource,
  }) {
    final source =
        pieceSource ??
        RandomPieceSource<Piece<HexColor>>(catalog: catalog, rng: rng);
    return HexaLinesRules(pieceSource: source, traySize: traySize);
  }

  @override
  IScoringPolicy<LinesState> createScoring() => scoringPolicy;

  @override
  IPieceSource<Piece<HexColor>> createPieceSource(
    IGameConfig cfg,
    IRandomSource rng,
  ) => RandomPieceSource<Piece<HexColor>>(catalog: catalog, rng: rng);

  @override
  LinesState createInitialState(
    IGameConfig cfg, {
    IRandomSource? rng,
    IPieceSource<Piece<HexColor>>? pieceSource,
    Progress? progress,
  }) {
    if (cfg is! EndlessConfig) {
      throw ArgumentError.value(
        cfg,
        'cfg',
        'HexaLinesFactory requires an EndlessConfig.',
      );
    }
    final effectiveRng = rng ?? SeededRandom(cfg.seed);
    final source = pieceSource ?? createPieceSource(cfg, effectiveRng);
    final initialTray = List<Piece<HexColor>?>.generate(
      traySize,
      (_) => source.next(),
    );
    return LinesState(
      board: HexBoard<HexColor>.hexagon(radius: boardRadius),
      tray: initialTray,
      streak: 0,
    );
  }

  @override
  IProgressModel createProgressModel() => const HighScoreProgress();

  @override
  IUndoHistory<LinesState>? createHistory() => null;
}
