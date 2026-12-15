import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';

import 'variant_presenter.dart';

/// Immutable presentation snapshot of the Hexa Merge board, tile values,
/// victory [targetValue], and latest turn transition metadata (`ADR-0008`).
final class HexaMergeBoardView {
  final int boardRadius;
  final List<Coord> boardCoords;
  final Map<Coord, int> tiles;
  final int targetValue;
  final bool isContinued;
  final int highestTile;
  final List<TileMovement<Tile>> lastMovements;
  final Set<Coord> lastMergedCoords;
  final Coord? lastSpawnedCoord;

  HexaMergeBoardView({
    required this.boardRadius,
    required Iterable<Coord> boardCoords,
    required Map<Coord, int> tiles,
    required this.targetValue,
    this.isContinued = false,
    int? highestTile,
    Iterable<TileMovement<Tile>> lastMovements = const <TileMovement<Tile>>[],
    Iterable<Coord> lastMergedCoords = const <Coord>{},
    this.lastSpawnedCoord,
  }) : boardCoords = List<Coord>.unmodifiable(boardCoords),
       tiles = Map<Coord, int>.unmodifiable(tiles),
       highestTile =
           highestTile ??
           tiles.values.fold<int>(
             0,
             (maxValue, value) => value > maxValue ? value : maxValue,
           ),
       lastMovements = List<TileMovement<Tile>>.unmodifiable(lastMovements),
       lastMergedCoords = Set<Coord>.unmodifiable(lastMergedCoords);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! HexaMergeBoardView) return false;
    if (other.boardRadius != boardRadius ||
        other.targetValue != targetValue ||
        other.isContinued != isContinued ||
        other.highestTile != highestTile ||
        other.lastSpawnedCoord != lastSpawnedCoord) {
      return false;
    }
    if (other.boardCoords.length != boardCoords.length) {
      return false;
    }
    for (var i = 0; i < boardCoords.length; i++) {
      if (other.boardCoords[i] != boardCoords[i]) {
        return false;
      }
    }
    if (other.tiles.length != tiles.length) {
      return false;
    }
    for (final entry in tiles.entries) {
      if (other.tiles[entry.key] != entry.value) {
        return false;
      }
    }
    if (other.lastMovements.length != lastMovements.length) {
      return false;
    }
    for (var i = 0; i < lastMovements.length; i++) {
      if (other.lastMovements[i] != lastMovements[i]) {
        return false;
      }
    }
    if (other.lastMergedCoords.length != lastMergedCoords.length) {
      return false;
    }
    if (!lastMergedCoords.every(other.lastMergedCoords.contains)) {
      return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    boardRadius,
    Object.hashAll(boardCoords),
    Object.hashAllUnordered(
      tiles.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
    targetValue,
    isContinued,
    highestTile,
    Object.hashAll(lastMovements),
    Object.hashAllUnordered(lastMergedCoords),
    lastSpawnedCoord,
  );

  @override
  String toString() =>
      'HexaMergeBoardView(boardRadius: $boardRadius, tiles: ${tiles.length}, '
      'targetValue: $targetValue, isContinued: $isContinued, '
      'highestTile: $highestTile, lastMovements: ${lastMovements.length}, '
      'lastMerged: ${lastMergedCoords.length}, '
      'lastSpawned: $lastSpawnedCoord)';
}

/// Pure-Dart [IVariantPresenter] projecting [MergeState] into an immutable
/// [HexaMergeBoardView] (`ADR-0008`).
final class HexaMergePresenter
    extends IVariantPresenter<MergeState<Tile>, HexaMergeBoardView> {
  const HexaMergePresenter();

  @override
  HexaMergeBoardView present(
    MergeState<Tile> state, {
    List<IDomainEvent> lastEvents = const <IDomainEvent>[],
  }) {
    final shape = state.board.shape;
    final radius = shape is HexagonShape
        ? shape.radius
        : HexaMergeFactory.defaultBoardRadius;
    final tiles = <Coord, int>{
      for (final entry in state.board.cells.entries)
        entry.key: entry.value.value,
    };
    final highestTile = state.board.cells.values.fold<int>(
      0,
      (maxValue, tile) => tile.value > maxValue ? tile.value : maxValue,
    );

    final movements = <TileMovement<Tile>>[];
    final mergedCoords = <Coord>{};
    Coord? spawnedCoord;

    for (final event in lastEvents) {
      if (event is TilesSlid<Tile>) {
        movements.addAll(event.movements);
      } else if (event is TileMerged<Tile>) {
        mergedCoords.add(event.at);
      } else if (event is TileSpawned<Tile>) {
        spawnedCoord = event.at;
      }
    }

    return HexaMergeBoardView(
      boardRadius: radius,
      boardCoords: shape.cells(),
      tiles: tiles,
      targetValue: state.target.value,
      isContinued: state.isContinued,
      highestTile: highestTile,
      lastMovements: movements,
      lastMergedCoords: mergedCoords,
      lastSpawnedCoord: spawnedCoord,
    );
  }

  @override
  bool hasResolutionFeedback(List<IDomainEvent> events) => events.any(
    (event) =>
        event is TilesSlid || event is TileMerged || event is TileSpawned,
  );
}
