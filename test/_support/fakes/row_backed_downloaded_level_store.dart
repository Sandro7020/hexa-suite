import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';

/// In-memory stand-in for the `downloaded_levels` and `level_catalog_sync`
/// SQLite tables. Outlives the stores built on it, like a database file
/// outlives an app restart.
final class DownloadedLevelTables {
  /// `downloaded_levels` rows keyed by `(game_id, level_number)`.
  final Map<(String, int), Map<String, Object?>> levelRows = {};

  /// `level_catalog_sync` rows keyed by `game_id`.
  final Map<String, Map<String, Object?>> syncRows = {};
}

/// Row-backed [IDownloadedLevelStore] exercising the real
/// [DownloadedLevelRowMapper] without booting SQLite (`ADR-0004`,
/// `ADR-0009`).
final class RowBackedDownloadedLevelStore implements IDownloadedLevelStore {
  static const DownloadedLevelRowMapper _mapper = DownloadedLevelRowMapper();
  final DownloadedLevelTables tables;

  RowBackedDownloadedLevelStore(this.tables);

  @override
  Future<List<DownloadedLevel>> load(String gameId) async {
    return _mapper.levelsFromRows([
      for (final MapEntry(:key, :value) in tables.levelRows.entries)
        if (key.$1 == gameId) value,
    ]);
  }

  @override
  Future<String?> loadEtag(String gameId) async =>
      _mapper.etagFromSyncRow(tables.syncRows[gameId]);

  @override
  Future<void> replace(
    String gameId,
    List<DownloadedLevel> levels, {
    required String? etag,
  }) async {
    // Same steps as the SQLite store: delete absent numbers, then upsert.
    final numbers = {for (final level in levels) level.levelNumber};
    tables.levelRows.removeWhere(
      (key, _) => key.$1 == gameId && !numbers.contains(key.$2),
    );
    for (final level in levels) {
      tables.levelRows[(gameId, level.levelNumber)] = _mapper.toRow(
        gameId,
        level,
      );
    }
    if (etag == null) {
      tables.syncRows.remove(gameId);
    } else {
      tables.syncRows[gameId] = _mapper.toSyncRow(gameId, etag);
    }
  }
}
