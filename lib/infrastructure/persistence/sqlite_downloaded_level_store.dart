import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';

import 'app_database.dart';

/// Thin SQLite implementation of [IDownloadedLevelStore] backed by
/// [AppDatabase] and [DownloadedLevelRowMapper] (`RNF-15`, `ADR-0009`,
/// `ADR-0013`). Device-global: **Downloaded Level**s are shared by every
/// **Profile**.
final class SqliteDownloadedLevelStore implements IDownloadedLevelStore {
  final AppDatabase _database;
  final DownloadedLevelRowMapper _mapper;

  SqliteDownloadedLevelStore({
    required this._database,
    this._mapper = const DownloadedLevelRowMapper(),
  });

  @override
  Future<List<DownloadedLevel>> load(String gameId) async {
    final db = await _database.open();
    final rows = await db.query(
      DownloadedLevelsTable.tableName,
      where: '${DownloadedLevelsTable.colGameId} = ?',
      whereArgs: <Object?>[gameId],
      orderBy: DownloadedLevelsTable.colLevelNumber,
    );
    return _mapper.levelsFromRows(rows);
  }

  @override
  Future<String?> loadEtag(String gameId) async {
    final db = await _database.open();
    final rows = await db.query(
      LevelCatalogSyncTable.tableName,
      where: '${LevelCatalogSyncTable.colGameId} = ?',
      whereArgs: <Object?>[gameId],
      limit: 1,
    );
    return _mapper.etagFromSyncRow(rows.isEmpty ? null : rows.first);
  }

  @override
  Future<void> replace(
    String gameId,
    List<DownloadedLevel> levels, {
    required String? etag,
  }) async {
    final db = await _database.open();
    await db.transaction((txn) async {
      final numbers = [for (final level in levels) level.levelNumber];
      await txn.delete(
        DownloadedLevelsTable.tableName,
        where: numbers.isEmpty
            ? '${DownloadedLevelsTable.colGameId} = ?'
            : '${DownloadedLevelsTable.colGameId} = ? AND '
                  '${DownloadedLevelsTable.colLevelNumber} NOT IN '
                  '(${List.filled(numbers.length, '?').join(', ')})',
        whereArgs: <Object?>[gameId, ...numbers],
      );
      // Transactional update-then-insert avoids ON CONFLICT DO UPDATE for
      // broad Android SQLite compatibility (ADR-0009).
      for (final level in levels) {
        final row = _mapper.toRow(gameId, level);
        final updated = await txn.update(
          DownloadedLevelsTable.tableName,
          row,
          where:
              '${DownloadedLevelsTable.colGameId} = ? AND '
              '${DownloadedLevelsTable.colLevelNumber} = ?',
          whereArgs: <Object?>[gameId, level.levelNumber],
        );
        if (updated == 0) {
          await txn.insert(DownloadedLevelsTable.tableName, row);
        }
      }
      await txn.delete(
        LevelCatalogSyncTable.tableName,
        where: '${LevelCatalogSyncTable.colGameId} = ?',
        whereArgs: <Object?>[gameId],
      );
      if (etag != null) {
        await txn.insert(
          LevelCatalogSyncTable.tableName,
          _mapper.toSyncRow(gameId, etag),
        );
      }
    });
  }
}
