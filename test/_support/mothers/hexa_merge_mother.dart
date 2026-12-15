import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';

import '../builders/board_builder.dart';

/// Pure-domain Object Mother for canonical `hexa_merge` boards and
/// [MergeState] fixtures (`ADR-0004`).
final class HexaMergeMother {
  const HexaMergeMother._();

  static HexBoard<Tile> emptyBoard({int radius = 2}) =>
      BoardBuilder.hex<Tile>(radius: radius).buildHex();

  static HexBoard<Tile> boardWithCells(
    Map<Coord, Tile> cells, {
    int radius = 2,
  }) => BoardBuilder.hex<Tile>(radius: radius).withCells(cells).buildHex();

  /// Board containing two adjacent equal tiles on `r = 0` at `(-1, 0)` and
  /// `(0, 0)`, ready to merge on an East slide.
  static HexBoard<Tile> mergeablePairBoard({
    int radius = 2,
    int value = 2,
  }) => boardWithCells(<Coord, Tile>{
    const Coord(-1, 0): Tile(value),
    const Coord(0, 0): Tile(value),
  }, radius: radius);

  /// Full radius-1 board (7/7 cells) with distinct tiles containing [highTile]
  /// at `(0, 0)` and zero legal slides.
  static HexBoard<Tile> fullDeadlockedRadius1Board({int highTile = 16}) =>
      boardWithCells(<Coord, Tile>{
        const Coord(0, 0): Tile(highTile),
        const Coord(1, 0): Tile(2),
        const Coord(0, 1): Tile(4),
        const Coord(-1, 1): Tile(8),
        const Coord(-1, 0): Tile(32),
        const Coord(0, -1): Tile(64),
        const Coord(1, -1): Tile(128),
      }, radius: 1);

  /// Full radius-1 board (7/7 cells) where only `(0, 0)=2` and `(1, 0)=2` are
  /// adjacent and equal.
  static HexBoard<Tile> fullMergeableRadius1Board() =>
      boardWithCells(<Coord, Tile>{
        const Coord(0, 0): Tile(2),
        const Coord(1, 0): Tile(2),
        const Coord(0, 1): Tile(4),
        const Coord(-1, 1): Tile(8),
        const Coord(-1, 0): Tile(16),
        const Coord(0, -1): Tile(32),
        const Coord(1, -1): Tile(64),
      }, radius: 1);

  /// Radius-1 board with 6 distinct tiles (`>= 4`) and `(0, 0)` empty.
  /// Sliding East shifts `(-1, 0)=4` to `(0, 0)`, leaving `(-1, 0)` as the sole
  /// empty cell; with `fourSpawnPercent: 0`, spawning `Tile(2)` deadlocks the board.
  static HexBoard<Tile> almostDeadlockedRadius1Board() =>
      boardWithCells(<Coord, Tile>{
        const Coord(1, 0): Tile(8),
        const Coord(0, 1): Tile(16),
        const Coord(-1, 1): Tile(32),
        const Coord(-1, 0): Tile(4),
        const Coord(0, -1): Tile(64),
        const Coord(1, -1): Tile(128),
      }, radius: 1);

  /// Full radius-1 board where one East slide merges `(-1,0)=4` + `(0,0)=4`
  /// into `8` and leaves `(-1, 0)` open; with `fourSpawnPercent: 0`, spawning
  /// `Tile(2)` yields 7 distinct tiles and immediate Game Over.
  static HexBoard<Tile> oneSlideFromGameOverRadius1Board() =>
      boardWithCells(<Coord, Tile>{
        const Coord(0, -1): Tile(16),
        const Coord(1, -1): Tile(32),
        const Coord(-1, 0): Tile(4),
        const Coord(0, 0): Tile(4),
        const Coord(1, 0): Tile(64),
        const Coord(-1, 1): Tile(128),
        const Coord(0, 1): Tile(256),
      }, radius: 1);

  static MergeState<Tile> state({
    HexBoard<Tile>? board,
    int boardRadius = 2,
    Map<Coord, Tile>? cells,
    Tile? target,
    bool isContinued = false,
  }) {
    final effectiveBoard =
        board ??
        (cells == null
            ? emptyBoard(radius: boardRadius)
            : boardWithCells(cells, radius: boardRadius));
    return MergeState<Tile>(
      board: effectiveBoard,
      target: target ?? Tile(2048),
      isContinued: isContinued,
    );
  }
}
