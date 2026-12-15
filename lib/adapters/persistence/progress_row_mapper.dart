import 'package:hexa/domain/domain.dart';

import 'persistence_schema.dart';

/// Maps between domain [Progress] / [LevelRecord] entities and normalized
/// SQLite row maps for the `progress` and `level_records` tables (`ADR-0009`).
final class ProgressRowMapper {
  const ProgressRowMapper();

  /// Encodes the header fields of [progress] into a `progress` table row map.
  Map<String, Object?> toProgressRow(
    Progress progress, {
    String profileId = PersistenceSchema.defaultProfileId,
    required int updatedAtMs,
    bool pendingSync = false,
  }) {
    return <String, Object?>{
      ProgressTable.colProfileId: profileId,
      ProgressTable.colGameId: progress.gameId,
      ProgressTable.colBestScore: progress.bestScore,
      ProgressTable.colUpdatedAt: updatedAtMs,
      ProgressTable.colPendingSync: pendingSync ? 1 : 0,
    };
  }

  /// Returns `true` when [progressRow] is flagged as pending cloud sync.
  bool isPendingSync(Map<String, Object?> progressRow) {
    return (progressRow[ProgressTable.colPendingSync] as num?)?.toInt() == 1;
  }

  /// Encodes all [LevelRecord] entries of [progress] into `level_records` row
  /// maps sorted deterministically by `level_id`.
  List<Map<String, Object?>> toLevelRecordRows(
    Progress progress, {
    String profileId = PersistenceSchema.defaultProfileId,
  }) {
    final sortedKeys = progress.levelRecords.keys.toList()..sort();
    return <Map<String, Object?>>[
      for (final levelId in sortedKeys)
        _toLevelRecordRow(
          profileId: profileId,
          gameId: progress.gameId,
          levelId: levelId,
          record: progress.levelRecords[levelId]!,
        ),
    ];
  }

  /// Encodes all [Progress.metrics] entries of [progress] into
  /// `progress_metrics` row maps sorted deterministically by `metric_key`.
  List<Map<String, Object?>> toMetricRows(
    Progress progress, {
    String profileId = PersistenceSchema.defaultProfileId,
  }) {
    final sortedKeys = progress.metrics.keys.toList()..sort();
    return <Map<String, Object?>>[
      for (final key in sortedKeys)
        <String, Object?>{
          ProgressMetricsTable.colProfileId: profileId,
          ProgressMetricsTable.colGameId: progress.gameId,
          ProgressMetricsTable.colMetricKey: key,
          ProgressMetricsTable.colMetricValue: progress.metrics[key]!,
        },
    ];
  }

  /// Reconstructs a single [Progress] from its `progress` row, its associated
  /// `level_records` rows, and optional `progress_metrics` rows.
  Progress fromRows(
    Map<String, Object?> progressRow,
    List<Map<String, Object?>> levelRows, {
    List<Map<String, Object?>> metricRows = const <Map<String, Object?>>[],
  }) {
    final gameId = progressRow[ProgressTable.colGameId] as String;
    final bestScore = (progressRow[ProgressTable.colBestScore] as num).toInt();
    final levelRecords = <String, LevelRecord>{
      for (final row in levelRows)
        row[LevelRecordsTable.colLevelId] as String: _levelRecordFromRow(row),
    };
    final metrics = <String, int>{
      for (final row in metricRows)
        row[ProgressMetricsTable.colMetricKey] as String:
            (row[ProgressMetricsTable.colMetricValue] as num).toInt(),
    };
    return Progress(
      gameId: gameId,
      bestScore: bestScore,
      levelRecords: levelRecords,
      metrics: metrics,
    );
  }

  /// Groups `progress`, `level_records`, and optional `progress_metrics` rows
  /// by `game_id` (optionally filtered to [profileId]) and returns an
  /// unmodifiable map of [Progress].
  Map<String, Progress> fromAllRows(
    List<Map<String, Object?>> progressRows,
    List<Map<String, Object?>> levelRows, {
    List<Map<String, Object?>> metricRows = const <Map<String, Object?>>[],
    String? profileId,
  }) {
    final levelsByKey = _groupByProfileAndGame(
      levelRows,
      profileColumn: LevelRecordsTable.colProfileId,
      gameIdColumn: LevelRecordsTable.colGameId,
      profileId: profileId,
    );
    final metricsByKey = _groupByProfileAndGame(
      metricRows,
      profileColumn: ProgressMetricsTable.colProfileId,
      gameIdColumn: ProgressMetricsTable.colGameId,
      profileId: profileId,
    );

    final result = <String, Progress>{};
    for (final row in progressRows) {
      final rowProfile =
          (row[ProgressTable.colProfileId] as String?) ??
          PersistenceSchema.defaultProfileId;
      if (profileId != null && rowProfile != profileId) {
        continue;
      }
      final gameId = row[ProgressTable.colGameId] as String;
      final associatedLevels =
          levelsByKey[(rowProfile, gameId)] ?? const <Map<String, Object?>>[];
      final associatedMetrics =
          metricsByKey[(rowProfile, gameId)] ?? const <Map<String, Object?>>[];
      result[gameId] = fromRows(
        row,
        associatedLevels,
        metricRows: associatedMetrics,
      );
    }
    return Map<String, Progress>.unmodifiable(result);
  }

  Map<(String, String), List<Map<String, Object?>>> _groupByProfileAndGame(
    List<Map<String, Object?>> rows, {
    required String profileColumn,
    required String gameIdColumn,
    String? profileId,
  }) {
    final grouped = <(String, String), List<Map<String, Object?>>>{};
    for (final row in rows) {
      final rowProfile =
          (row[profileColumn] as String?) ?? PersistenceSchema.defaultProfileId;
      if (profileId != null && rowProfile != profileId) {
        continue;
      }
      final gameId = row[gameIdColumn] as String;
      grouped
          .putIfAbsent((rowProfile, gameId), () => <Map<String, Object?>>[])
          .add(row);
    }
    return grouped;
  }

  Map<String, Object?> _toLevelRecordRow({
    required String profileId,
    required String gameId,
    required String levelId,
    required LevelRecord record,
  }) {
    return <String, Object?>{
      LevelRecordsTable.colProfileId: profileId,
      LevelRecordsTable.colGameId: gameId,
      LevelRecordsTable.colLevelId: levelId,
      LevelRecordsTable.colStars: record.stars,
      LevelRecordsTable.colBestScore: record.bestScore,
      LevelRecordsTable.colBestMoves: record.bestMoves,
      LevelRecordsTable.colBestElapsedMs: record.bestElapsed.inMilliseconds,
    };
  }

  LevelRecord _levelRecordFromRow(Map<String, Object?> row) {
    return LevelRecord(
      stars: (row[LevelRecordsTable.colStars] as num).toInt(),
      bestScore: (row[LevelRecordsTable.colBestScore] as num).toInt(),
      bestMoves: (row[LevelRecordsTable.colBestMoves] as num).toInt(),
      bestElapsed: Duration(
        milliseconds: (row[LevelRecordsTable.colBestElapsedMs] as num).toInt(),
      ),
    );
  }
}
