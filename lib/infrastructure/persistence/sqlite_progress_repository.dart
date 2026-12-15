import 'package:hexa/adapters/persistence/persistence_schema.dart';
import 'package:hexa/adapters/persistence/progress_row_mapper.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:sqflite/sqflite.dart';

import 'app_database.dart';

/// Thin SQLite implementation of [IProgressRepository] (dynamically scoped to
/// the active **Profile**) and [IProfileProgressStore] backed by [AppDatabase]
/// and [ProgressRowMapper] (`C-002`, `RF-007`, `RF-021`, `ADR-0009`,
/// `ADR-0012`).
final class SqliteProgressRepository
    implements IProgressRepository, IProfileProgressStore {
  final AppDatabase _database;
  final ProgressRowMapper _mapper;
  final String Function() _activeProfileId;
  final DateTime Function() _nowUtc;

  SqliteProgressRepository({
    required this._database,
    this._mapper = const ProgressRowMapper(),
    String Function()? activeProfileId,
    DateTime Function()? nowUtc,
  }) : _activeProfileId = activeProfileId ?? _defaultProfileId,
       _nowUtc = nowUtc ?? _defaultNowUtc;

  static String _defaultProfileId() => PersistenceSchema.defaultProfileId;

  static DateTime _defaultNowUtc() => DateTime.now().toUtc();

  @override
  Future<Progress?> get(String gameId) async {
    return _getForProfile(_activeProfileId(), gameId);
  }

  @override
  Future<Map<String, Progress>> getAll() async {
    return getAllForProfile(_activeProfileId());
  }

  @override
  Future<void> save(Progress progress) async {
    final profileId = _activeProfileId();
    await saveProgressWithPendingPolicy(
      store: this,
      profileId: profileId,
      progress: progress,
      loadExisting: () => _getForProfile(profileId, progress.gameId),
    );
  }

  @override
  Future<Map<String, Progress>> getAllForProfile(String profileId) async {
    final db = await _database.open();
    final progressRows = await db.query(
      ProgressTable.tableName,
      where: '${ProgressTable.colProfileId} = ?',
      whereArgs: <Object?>[profileId],
    );
    if (progressRows.isEmpty) {
      return const <String, Progress>{};
    }

    final levelRows = await db.query(
      LevelRecordsTable.tableName,
      where: '${LevelRecordsTable.colProfileId} = ?',
      whereArgs: <Object?>[profileId],
    );
    final metricRows = await db.query(
      ProgressMetricsTable.tableName,
      where: '${ProgressMetricsTable.colProfileId} = ?',
      whereArgs: <Object?>[profileId],
    );
    return _mapper.fromAllRows(
      progressRows,
      levelRows,
      metricRows: metricRows,
      profileId: profileId,
    );
  }

  @override
  Future<void> saveForProfile(
    String profileId,
    Progress progress, {
    required bool pendingSync,
  }) async {
    final db = await _database.open();
    final updatedAtMs = _nowUtc().millisecondsSinceEpoch;
    final progressRow = _mapper.toProgressRow(
      progress,
      profileId: profileId,
      updatedAtMs: updatedAtMs,
      pendingSync: pendingSync,
    );
    final levelRows = _mapper.toLevelRecordRows(progress, profileId: profileId);
    final metricRows = _mapper.toMetricRows(progress, profileId: profileId);

    await db.transaction((txn) async {
      // Update-then-insert works on every Android SQLite version (including
      // SQLite 3.22 on API 28-29) and avoids INSERT OR REPLACE triggering
      // ON DELETE CASCADE on child tables.
      final updated = await txn.update(
        ProgressTable.tableName,
        <String, Object?>{
          ProgressTable.colBestScore: progressRow[ProgressTable.colBestScore],
          ProgressTable.colUpdatedAt: progressRow[ProgressTable.colUpdatedAt],
          ProgressTable.colPendingSync:
              progressRow[ProgressTable.colPendingSync],
        },
        where:
            '${ProgressTable.colProfileId} = ? AND '
            '${ProgressTable.colGameId} = ?',
        whereArgs: <Object?>[profileId, progress.gameId],
      );
      if (updated == 0) {
        await txn.insert(ProgressTable.tableName, progressRow);
      }

      await txn.delete(
        LevelRecordsTable.tableName,
        where:
            '${LevelRecordsTable.colProfileId} = ? AND '
            '${LevelRecordsTable.colGameId} = ?',
        whereArgs: <Object?>[profileId, progress.gameId],
      );

      for (final levelRow in levelRows) {
        await txn.insert(
          LevelRecordsTable.tableName,
          levelRow,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      await txn.delete(
        ProgressMetricsTable.tableName,
        where:
            '${ProgressMetricsTable.colProfileId} = ? AND '
            '${ProgressMetricsTable.colGameId} = ?',
        whereArgs: <Object?>[profileId, progress.gameId],
      );

      for (final metricRow in metricRows) {
        await txn.insert(
          ProgressMetricsTable.tableName,
          metricRow,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  @override
  Future<void> clearProfile(String profileId) async {
    final db = await _database.open();
    await db.transaction((txn) async {
      await txn.delete(
        ProgressMetricsTable.tableName,
        where: '${ProgressMetricsTable.colProfileId} = ?',
        whereArgs: <Object?>[profileId],
      );
      await txn.delete(
        LevelRecordsTable.tableName,
        where: '${LevelRecordsTable.colProfileId} = ?',
        whereArgs: <Object?>[profileId],
      );
      await txn.delete(
        ProgressTable.tableName,
        where: '${ProgressTable.colProfileId} = ?',
        whereArgs: <Object?>[profileId],
      );
    });
  }

  @override
  Future<Map<String, Progress>> getPendingSync(String profileId) async {
    final db = await _database.open();
    final progressRows = await db.query(
      ProgressTable.tableName,
      where:
          '${ProgressTable.colProfileId} = ? AND '
          '${ProgressTable.colPendingSync} = 1',
      whereArgs: <Object?>[profileId],
    );
    if (progressRows.isEmpty) {
      return const <String, Progress>{};
    }

    final levelRows = await db.query(
      LevelRecordsTable.tableName,
      where: '${LevelRecordsTable.colProfileId} = ?',
      whereArgs: <Object?>[profileId],
    );
    final metricRows = await db.query(
      ProgressMetricsTable.tableName,
      where: '${ProgressMetricsTable.colProfileId} = ?',
      whereArgs: <Object?>[profileId],
    );
    return _mapper.fromAllRows(
      progressRows,
      levelRows,
      metricRows: metricRows,
      profileId: profileId,
    );
  }

  @override
  Future<void> markSynced(String profileId, String gameId) async {
    final db = await _database.open();
    await db.update(
      ProgressTable.tableName,
      const <String, Object?>{ProgressTable.colPendingSync: 0},
      where:
          '${ProgressTable.colProfileId} = ? AND '
          '${ProgressTable.colGameId} = ?',
      whereArgs: <Object?>[profileId, gameId],
    );
  }

  Future<Progress?> _getForProfile(String profileId, String gameId) async {
    final db = await _database.open();
    final progressRows = await db.query(
      ProgressTable.tableName,
      where:
          '${ProgressTable.colProfileId} = ? AND ${ProgressTable.colGameId} = ?',
      whereArgs: <Object?>[profileId, gameId],
      limit: 1,
    );
    if (progressRows.isEmpty) {
      return null;
    }

    final levelRows = await db.query(
      LevelRecordsTable.tableName,
      where:
          '${LevelRecordsTable.colProfileId} = ? AND '
          '${LevelRecordsTable.colGameId} = ?',
      whereArgs: <Object?>[profileId, gameId],
    );
    final metricRows = await db.query(
      ProgressMetricsTable.tableName,
      where:
          '${ProgressMetricsTable.colProfileId} = ? AND '
          '${ProgressMetricsTable.colGameId} = ?',
      whereArgs: <Object?>[profileId, gameId],
    );
    return _mapper.fromRows(
      progressRows.first,
      levelRows,
      metricRows: metricRows,
    );
  }
}
