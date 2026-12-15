import 'dart:math' as math;

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/domain/domain.dart';
import 'package:material_ui/material_ui.dart';

import 'hexa_merge_board_surface.dart';

/// Returns the unit screen-space direction vector (`+x` East, `+y` Down) for
/// [direction], matching `ADR-0005` pointy-top axial directions.
Offset hexaMergeDirectionUnitVector(HexDirection direction) {
  final angleRad = direction.index * (math.pi / 3.0);
  return Offset(math.cos(angleRad), math.sin(angleRad));
}

/// Computes a damped directional nudge/shake offset along [direction] for
/// normalized [progress] in `[0.0, 1.0]`.
///
/// Nudges in [direction] first, rebounds gently, and returns strictly to
/// [Offset.zero] at `progress <= 0.0` and `progress >= 1.0`.
Offset hexaMergeShakeOffset(
  HexDirection direction,
  double progress, {
  double amplitude = 10.0,
}) {
  if (progress <= 0.0 || progress >= 1.0) {
    return Offset.zero;
  }
  final decay = 1.0 - progress;
  final wave = math.sin(progress * math.pi * 2.0) * decay;
  return hexaMergeDirectionUnitVector(direction) * (amplitude * wave);
}

/// Immutable sliding tile descriptor interpolated between [from] and [to] at
/// eased factor [t] in `[0.0, 1.0]`.
@immutable
final class HexaMergeSlidingTile {
  final Coord from;
  final Coord to;
  final int value;
  final double t;

  const HexaMergeSlidingTile({
    required this.from,
    required this.to,
    required this.value,
    required this.t,
  });

  /// Compact hex-cell label matching [HexaMergeBoardSurface].
  String get label => formatHexaMergeTileLabel(value);
}

/// Immutable stationary, popping, or spawning tile descriptor anchored at
/// [coord] with visual [scale] and [opacity].
@immutable
final class HexaMergeStyledTile {
  final Coord coord;
  final int value;
  final double scale;
  final double opacity;

  const HexaMergeStyledTile({
    required this.coord,
    required this.value,
    this.scale = 1.0,
    this.opacity = 1.0,
  });

  /// Compact hex-cell label matching [HexaMergeBoardSurface].
  String get label => formatHexaMergeTileLabel(value);
}

/// Immutable animation frame derived from [HexaMergeBoardView] and normalized
/// progress in `[0.0, 1.0]`, separating static hidden coordinates from active
/// slide, merge-pop, and spawn overlay elements.
@immutable
final class HexaMergeMotionFrame {
  /// Fraction of the resolution timeline dedicated to sliding tiles from
  /// `from -> to` before merge-pop and spawn-in begin.
  static const double slidePhaseEnd = 0.62;

  static const HexaMergeMotionFrame idle = HexaMergeMotionFrame._(
    isIdle: true,
    hiddenStaticCoords: <Coord>{},
    anchorTiles: <HexaMergeStyledTile>[],
    slidingTiles: <HexaMergeSlidingTile>[],
    poppingTiles: <HexaMergeStyledTile>[],
    spawningTile: null,
  );

  final bool isIdle;
  final Set<Coord> hiddenStaticCoords;
  final List<HexaMergeStyledTile> anchorTiles;
  final List<HexaMergeSlidingTile> slidingTiles;
  final List<HexaMergeStyledTile> poppingTiles;
  final HexaMergeStyledTile? spawningTile;

  const HexaMergeMotionFrame._({
    required this.isIdle,
    required this.hiddenStaticCoords,
    required this.anchorTiles,
    required this.slidingTiles,
    required this.poppingTiles,
    required this.spawningTile,
  });

  /// Computes the active motion overlay frame for [boardView] at normalized
  /// [progress] (`0.0` start -> `1.0` complete).
  factory HexaMergeMotionFrame.compute({
    required HexaMergeBoardView boardView,
    required double progress,
  }) {
    final clamped = progress.clamp(0.0, 1.0);
    final hasAnyMotion =
        boardView.lastMovements.isNotEmpty ||
        boardView.lastMergedCoords.isNotEmpty ||
        boardView.lastSpawnedCoord != null;
    if (!hasAnyMotion) {
      return idle;
    }

    if (clamped < slidePhaseEnd && boardView.lastMovements.isNotEmpty) {
      final rawSlideT = (clamped / slidePhaseEnd).clamp(0.0, 1.0);
      final easedT = Curves.easeOutCubic.transform(rawSlideT);

      final hidden = <Coord>{
        for (final movement in boardView.lastMovements) movement.to,
        ...boardView.lastMergedCoords,
        if (boardView.lastSpawnedCoord != null) boardView.lastSpawnedCoord!,
      };

      final incomingCounts = <Coord, int>{};
      final incomingValues = <Coord, int>{};
      for (final movement in boardView.lastMovements) {
        incomingCounts[movement.to] = (incomingCounts[movement.to] ?? 0) + 1;
        incomingValues[movement.to] = movement.tile.value;
      }

      // If a merge happened onto a leading tile that stayed stationary at the
      // destination coordinate, only one movement targets that coordinate.
      // Keep rendering the waiting pre-merge tile underneath the sliding tile.
      final anchors = <HexaMergeStyledTile>[];
      for (final mergedCoord in boardView.lastMergedCoords) {
        if ((incomingCounts[mergedCoord] ?? 0) == 1) {
          final mergedValue = boardView.tiles[mergedCoord];
          final anchorValue =
              incomingValues[mergedCoord] ??
              (mergedValue != null && mergedValue >= 4
                  ? mergedValue ~/ 2
                  : null);
          if (anchorValue != null) {
            anchors.add(
              HexaMergeStyledTile(coord: mergedCoord, value: anchorValue),
            );
          }
        }
      }

      final sliding = <HexaMergeSlidingTile>[
        for (final movement in boardView.lastMovements)
          HexaMergeSlidingTile(
            from: movement.from,
            to: movement.to,
            value: movement.tile.value,
            t: easedT,
          ),
      ];

      return HexaMergeMotionFrame._(
        isIdle: false,
        hiddenStaticCoords: Set<Coord>.unmodifiable(hidden),
        anchorTiles: List<HexaMergeStyledTile>.unmodifiable(anchors),
        slidingTiles: List<HexaMergeSlidingTile>.unmodifiable(sliding),
        poppingTiles: const <HexaMergeStyledTile>[],
        spawningTile: null,
      );
    }

    final phaseStart = boardView.lastMovements.isNotEmpty ? slidePhaseEnd : 0.0;
    final phaseSpan = math.max(1e-6, 1.0 - phaseStart);
    final u = ((clamped - phaseStart) / phaseSpan).clamp(0.0, 1.0);

    final hidden = <Coord>{
      ...boardView.lastMergedCoords,
      if (boardView.lastSpawnedCoord != null) boardView.lastSpawnedCoord!,
    };

    final popScale = 1.0 + 0.18 * math.sin(u * math.pi);
    final popping = <HexaMergeStyledTile>[
      for (final mergedCoord in boardView.lastMergedCoords)
        if (boardView.tiles[mergedCoord] != null)
          HexaMergeStyledTile(
            coord: mergedCoord,
            value: boardView.tiles[mergedCoord]!,
            scale: popScale,
          ),
    ];

    HexaMergeStyledTile? spawning;
    final spawnedCoord = boardView.lastSpawnedCoord;
    if (spawnedCoord != null && boardView.tiles[spawnedCoord] != null) {
      final easedSpawn = Curves.easeOutCubic.transform(u);
      spawning = HexaMergeStyledTile(
        coord: spawnedCoord,
        value: boardView.tiles[spawnedCoord]!,
        scale: 0.25 + 0.75 * easedSpawn,
        opacity: Curves.easeOut.transform(u),
      );
    }

    if (popping.isEmpty && spawning == null) {
      return idle;
    }

    return HexaMergeMotionFrame._(
      isIdle: false,
      hiddenStaticCoords: Set<Coord>.unmodifiable(hidden),
      anchorTiles: const <HexaMergeStyledTile>[],
      slidingTiles: const <HexaMergeSlidingTile>[],
      poppingTiles: List<HexaMergeStyledTile>.unmodifiable(popping),
      spawningTile: spawning,
    );
  }
}
