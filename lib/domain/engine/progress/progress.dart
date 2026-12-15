import 'dart:math' as math;

import '../../internal/value_equality.dart';
import 'level_record.dart';

/// Unified, immutable, monotonic player progress record keyed by [gameId]
/// (BR-G3).
final class Progress {
  final String gameId;
  final int bestScore;
  final Map<String, LevelRecord> levelRecords;
  final Map<String, int> metrics;

  Progress({
    required this.gameId,
    required this.bestScore,
    Map<String, LevelRecord> levelRecords = const {},
    Map<String, int> metrics = const {},
  }) : levelRecords = Map<String, LevelRecord>.unmodifiable(levelRecords),
       metrics = Map<String, int>.unmodifiable(metrics);

  factory Progress.empty(String gameId) =>
      Progress(gameId: gameId, bestScore: 0);

  factory Progress.highScore(String gameId, int score) =>
      Progress(gameId: gameId, bestScore: score);

  /// Monotonically merges two [Progress] records for the same [gameId].
  Progress merge(Progress other) {
    if (other.gameId != gameId) {
      throw ArgumentError(
        'Cannot merge Progress for different gameIds ($gameId vs ${other.gameId}).',
      );
    }
    final mergedLevels = Map<String, LevelRecord>.of(levelRecords);
    for (final entry in other.levelRecords.entries) {
      final existing = mergedLevels[entry.key];
      mergedLevels[entry.key] =
          existing == null ? entry.value : existing.merge(entry.value);
    }
    final mergedMetrics = Map<String, int>.of(metrics);
    for (final entry in other.metrics.entries) {
      final existing = mergedMetrics[entry.key];
      mergedMetrics[entry.key] =
          existing == null ? entry.value : math.max(existing, entry.value);
    }
    return Progress(
      gameId: gameId,
      bestScore: math.max(bestScore, other.bestScore),
      levelRecords: mergedLevels,
      metrics: mergedMetrics,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Progress &&
          other.gameId == gameId &&
          other.bestScore == bestScore &&
          mapContentEquals(levelRecords, other.levelRecords) &&
          mapContentEquals(metrics, other.metrics);

  @override
  int get hashCode => Object.hash(
    gameId,
    bestScore,
    mapContentHash(levelRecords),
    mapContentHash(metrics),
  );

  @override
  String toString() =>
      'Progress(gameId: $gameId, bestScore: $bestScore, levels: ${levelRecords.length}, metrics: ${metrics.length})';
}
