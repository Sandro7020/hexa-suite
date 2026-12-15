import '../../engine/capabilities/undo_history.dart';
import '../../engine/factory/game_config.dart';
import '../../engine/factory/game_variant.dart';
import '../../engine/progress/high_score_progress.dart';
import '../../engine/progress/progress.dart';
import '../../engine/progress/progress_model.dart';
import '../../engine/random/piece_source.dart';
import '../../engine/random/random_source.dart';
import '../../engine/random/seeded_random.dart';
import '../../engine/rules/game_rules.dart';
import '../../engine/rules/scoring_policy.dart';
import '../../topology/hex_board.dart';
import '../../topology/hexagon_shape.dart';
import '../../topology/piece.dart';
import 'hexa_merge_rules.dart';
import 'hexa_merge_scoring.dart';
import 'merge_state.dart';
import 'slide.dart';
import 'tile.dart';

/// Abstract Factory assembling the Hexa Merge (`hexa_merge`) endless variant
/// on top of the generic hexagonal engine with single-step undo and redo.
final class HexaMergeFactory
    extends IGameVariantFactory<Tile, Slide, MergeState<Tile>> {
  static const String defaultGameId = 'hexa_merge';
  static const String highestTileMetricKey = 'highest_tile';
  static const int defaultBoardRadius = 2;
  static const int defaultTargetValue = 2048;
  static const int defaultInitialTileCount = 2;
  static const int defaultFourSpawnPercent = 20;
  static const int defaultUndoLimit = 1;

  final int boardRadius;
  final Tile? _targetTileOverride;
  final int initialTileCount;
  final int fourSpawnPercent;
  final int undoLimit;
  final IScoringPolicy<MergeState<Tile>> scoringPolicy;

  HexaMergeFactory({
    this.boardRadius = defaultBoardRadius,
    Tile? targetTile,
    this.initialTileCount = defaultInitialTileCount,
    this.fourSpawnPercent = defaultFourSpawnPercent,
    this.undoLimit = defaultUndoLimit,
    IScoringPolicy<MergeState<Tile>>? scoringPolicy,
  }) : _targetTileOverride = targetTile,
       scoringPolicy = scoringPolicy ?? const HexaMergeScoringPolicy() {
    if (boardRadius < 1) {
      throw ArgumentError.value(
        boardRadius,
        'boardRadius',
        'Board radius must be at least 1.',
      );
    }
    final maxCells = HexagonShape(boardRadius).cells().length;
    if (initialTileCount < 0 || initialTileCount > maxCells) {
      throw ArgumentError.value(
        initialTileCount,
        'initialTileCount',
        'Initial tile count must be between 0 and $maxCells for radius $boardRadius.',
      );
    }
    if (fourSpawnPercent < 0 || fourSpawnPercent > 100) {
      throw ArgumentError.value(
        fourSpawnPercent,
        'fourSpawnPercent',
        'Four-spawn percentage must be between 0 and 100.',
      );
    }
    if (undoLimit < 1) {
      throw ArgumentError.value(
        undoLimit,
        'undoLimit',
        'Undo limit must be at least 1.',
      );
    }
  }

  Tile get targetTile => _targetTileOverride ?? Tile(defaultTargetValue);

  /// Derives a fresh session's **Target Tile** from the stored monotonic
  /// `highest_tile` metric as `clamp(max(2048, highestTile * 2), 2048, Tile.maxValue)`.
  static Tile deriveTargetTile(Progress? progress) {
    final highest = progress?.metrics[highestTileMetricKey] ?? 0;
    var target = defaultTargetValue;
    while (target < Tile.maxValue && target <= highest) {
      target *= 2;
    }
    return Tile(target);
  }

  @override
  String get gameId => defaultGameId;

  @override
  GameMode get mode => GameMode.endless;

  @override
  bool get isTimed => false;

  @override
  IGameRules<Tile, Slide, MergeState<Tile>> createRules(
    IRandomSource rng, {
    IPieceSource<Piece<Tile>>? pieceSource,
  }) => HexaMergeRules<Tile>(
    rng: rng,
    spawnCell: _spawnTile,
    isTargetReached: _isTargetTileReached,
  );

  @override
  IScoringPolicy<MergeState<Tile>> createScoring() => scoringPolicy;

  @override
  IPieceSource<Piece<Tile>>? createPieceSource(
    IGameConfig cfg,
    IRandomSource rng,
  ) => null;

  @override
  MergeState<Tile> createInitialState(
    IGameConfig cfg, {
    IRandomSource? rng,
    IPieceSource<Piece<Tile>>? pieceSource,
    Progress? progress,
  }) {
    if (cfg is! EndlessConfig) {
      throw ArgumentError.value(
        cfg,
        'cfg',
        'HexaMergeFactory requires an EndlessConfig.',
      );
    }
    final effectiveRng = rng ?? SeededRandom(cfg.seed);
    var board = HexBoard<Tile>.hexagon(radius: boardRadius);
    final availableCoords = board.shape.cells().toList();

    for (var i = 0; i < initialTileCount; i++) {
      final pickedIndex = effectiveRng.nextInt(availableCoords.length);
      final coord = availableCoords.removeAt(pickedIndex);
      board = board.withCell(coord, _spawnTile(effectiveRng));
    }

    final effectiveTarget = _targetTileOverride ?? deriveTargetTile(progress);
    return MergeState<Tile>(board: board, target: effectiveTarget);
  }

  @override
  Map<String, int> extractMetrics(MergeState<Tile> state) {
    var highest = 0;
    for (final tile in state.board.cells.values) {
      if (tile.value > highest) {
        highest = tile.value;
      }
    }
    if (highest == 0) {
      return const <String, int>{};
    }
    return <String, int>{highestTileMetricKey: highest};
  }

  @override
  IProgressModel createProgressModel() => const HighScoreProgress();

  @override
  IUndoHistory<MergeState<Tile>> createHistory() =>
      BoundedUndoHistory<MergeState<Tile>>(limit: undoLimit);

  Tile _spawnTile(IRandomSource rng) =>
      rng.nextInt(100) < fourSpawnPercent ? Tile(4) : Tile(2);

  static bool _isTargetTileReached(Tile cell, Tile target) =>
      cell.compareTo(target) >= 0;
}
