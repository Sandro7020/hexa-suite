import '../../engine/core/domain_event.dart';
import '../../engine/core/game_status.dart';
import '../../engine/core/mergeable.dart';
import '../../engine/core/rejection.dart';
import '../../engine/core/transition.dart';
import '../../engine/core/validation_result.dart';
import '../../engine/random/random_source.dart';
import '../../engine/rules/continuable_rules.dart';
import '../../engine/rules/game_rules.dart';
import '../../topology/coord.dart';
import '../../topology/hex_board.dart';
import '../../topology/hex_direction.dart';
import '../../topology/line.dart';
import 'hexa_merge_events.dart';
import 'merge_state.dart';
import 'slide.dart';

/// Bounded-generic rule strategy implementing six-direction hexagonal sliding,
/// leading-edge-first single-merge-per-turn rules, deterministic post-slide
/// spawning, and victory/defeat evaluation over any [IMergeable] cell type.
final class HexaMergeRules<TCell extends IMergeable<TCell>>
    implements
        IGameRules<TCell, Slide, MergeState<TCell>>,
        IContinuableRules<MergeState<TCell>> {
  final IRandomSource rng;
  final TCell Function(IRandomSource rng) spawnCell;
  final bool Function(TCell cell, TCell target) _isTargetReached;

  HexaMergeRules({
    required this.rng,
    required this.spawnCell,
    bool Function(TCell cell, TCell target)? isTargetReached,
  }) : _isTargetReached = isTargetReached ?? _defaultIsTargetReached;

  static bool _defaultIsTargetReached<T>(T cell, T target) => cell == target;

  @override
  ValidationResult validate(MergeState<TCell> state, Slide move) {
    if (!_canSlide(state.board, move.direction)) {
      return const ValidationResult.rejected(Rejection.invalidMove);
    }
    return const ValidationResult.valid();
  }

  @override
  Transition<MergeState<TCell>> apply(MergeState<TCell> state, Slide move) {
    final slid = _simulateSlide(state.board, move.direction);
    final events = <IDomainEvent>[
      TilesSlid<TCell>(direction: move.direction, movements: slid.movements),
      ...slid.merges,
    ];

    var nextBoard = slid.board;
    final triggeredVictory =
        !state.isContinued && _hasReachedTarget(nextBoard, state.target);
    if (!triggeredVictory) {
      final emptyCoords = <Coord>[
        for (final coord in nextBoard.shape.cells())
          if (nextBoard.isEmpty(coord)) coord,
      ];
      if (emptyCoords.isNotEmpty) {
        final spawnCoord = emptyCoords[rng.nextInt(emptyCoords.length)];
        final spawned = spawnCell(rng);
        nextBoard = nextBoard.withCell(spawnCoord, spawned);
        events.add(TileSpawned<TCell>(at: spawnCoord, tile: spawned));
      }
    }

    return Transition<MergeState<TCell>>(
      state: MergeState<TCell>(
        board: nextBoard,
        target: state.target,
        isContinued: state.isContinued,
      ),
      events: events,
    );
  }

  @override
  Transition<MergeState<TCell>>? resolveStep(MergeState<TCell> state) => null;

  @override
  GameStatus evaluate(MergeState<TCell> state) {
    if (!state.isContinued && _hasReachedTarget(state.board, state.target)) {
      return GameStatus.won;
    }
    for (final direction in HexDirection.values) {
      if (_canSlide(state.board, direction)) {
        return GameStatus.playing;
      }
    }
    return GameStatus.lost;
  }

  @override
  bool canContinue(MergeState<TCell> state) {
    if (state.isContinued) {
      return false;
    }
    for (final direction in HexDirection.values) {
      if (_canSlide(state.board, direction)) {
        return true;
      }
    }
    return false;
  }

  @override
  MergeState<TCell> continueAfterVictory(MergeState<TCell> state) =>
      state.copyWith(isContinued: true);

  bool _hasReachedTarget(HexBoard<TCell> board, TCell target) =>
      board.cells.values.any((cell) => _isTargetReached(cell, target));

  bool _canSlide(HexBoard<TCell> board, HexDirection direction) {
    for (final coords in _orderedLines(board, direction)) {
      var seenEmpty = false;
      TCell? previous;
      for (final coord in coords) {
        final cell = board.get(coord);
        if (cell == null) {
          seenEmpty = true;
        } else {
          if (seenEmpty) return true;
          if (previous != null && previous.canMerge(cell)) return true;
          previous = cell;
        }
      }
    }
    return false;
  }

  _SlideSimulation<TCell> _simulateSlide(
    HexBoard<TCell> board,
    HexDirection direction,
  ) {
    final nextCells = <Coord, TCell>{};
    final movements = <TileMovement<TCell>>[];
    final merges = <TileMerged<TCell>>[];

    for (final lineCoords in _orderedLines(board, direction)) {
      final orderedCoords = lineCoords is List<Coord>
          ? lineCoords
          : lineCoords.toList(growable: false);
      final occupied = <(Coord, TCell)>[];
      for (final coord in orderedCoords) {
        final cell = board.get(coord);
        if (cell != null) {
          occupied.add((coord, cell));
        }
      }

      var readIndex = 0;
      var writeIndex = 0;
      while (readIndex < occupied.length) {
        final (firstCoord, firstCell) = occupied[readIndex];
        final destination = orderedCoords[writeIndex];

        if (firstCoord != destination) {
          movements.add(
            TileMovement<TCell>(
              from: firstCoord,
              to: destination,
              tile: firstCell,
            ),
          );
        }

        if (readIndex + 1 < occupied.length &&
            firstCell.canMerge(occupied[readIndex + 1].$2)) {
          final (secondCoord, secondCell) = occupied[readIndex + 1];
          final merged = firstCell.merge(secondCell);
          nextCells[destination] = merged;

          movements.add(
            TileMovement<TCell>(
              from: secondCoord,
              to: destination,
              tile: secondCell,
            ),
          );
          merges.add(
            TileMerged<TCell>(
              at: destination,
              result: merged,
              firstSource: firstCoord,
              secondSource: secondCoord,
            ),
          );

          readIndex += 2;
        } else {
          nextCells[destination] = firstCell;
          readIndex += 1;
        }
        writeIndex += 1;
      }
    }

    return _SlideSimulation<TCell>(
      board: HexBoard<TCell>(shape: board.shape, cells: nextCells),
      movements: movements,
      merges: merges,
    );
  }

  Iterable<Iterable<Coord>> _orderedLines(
    HexBoard<TCell> board,
    HexDirection direction,
  ) sync* {
    final (axis, reversed) = _axisFor(direction);
    for (final line in board.lines()) {
      if (line.axis != axis) continue;
      yield reversed ? line.coords.reversed : line.coords;
    }
  }

  /// Maps each [HexDirection] to its constant-coordinate [LineAxis] and whether
  /// [HexTopology.lines] ordering must be reversed so index `0` is the leading
  /// (destination) edge of the slide (ADR-0005).
  static (LineAxis, bool) _axisFor(HexDirection direction) =>
      switch (direction) {
        HexDirection.e => (LineAxis.r, true),
        HexDirection.w => (LineAxis.r, false),
        HexDirection.se => (LineAxis.q, true),
        HexDirection.nw => (LineAxis.q, false),
        HexDirection.ne => (LineAxis.s, true),
        HexDirection.sw => (LineAxis.s, false),
      };
}

final class _SlideSimulation<TCell> {
  final HexBoard<TCell> board;
  final List<TileMovement<TCell>> movements;
  final List<TileMerged<TCell>> merges;

  const _SlideSimulation({
    required this.board,
    required this.movements,
    required this.merges,
  });
}
