import 'dart:convert';

import 'package:hexa/application/ports/level_catalog_api_client.dart';

import 'persistence_schema.dart';

/// Maps **Downloaded Level**s and the **Level Catalog** `ETag` to and from
/// rows of the `downloaded_levels` and `level_catalog_sync` SQLite tables
/// (`ADR-0009`, `ADR-0013`).
///
/// The server `config` is stored as received (JSON text) and mapped by the
/// variant's downloaded-level mapper on read, so no third level document
/// shape is introduced.
final class DownloadedLevelRowMapper {
  const DownloadedLevelRowMapper();

  Map<String, Object?> toRow(String gameId, DownloadedLevel level) =>
      <String, Object?>{
        DownloadedLevelsTable.colGameId: gameId,
        DownloadedLevelsTable.colLevelNumber: level.levelNumber,
        DownloadedLevelsTable.colVersion: level.version,
        DownloadedLevelsTable.colConfigJson: jsonEncode(level.config),
      };

  /// Restores a cached level; throws [FormatException] when the row is
  /// corrupt so the store can skip it.
  DownloadedLevel fromRow(Map<String, Object?> row) {
    final levelNumber = row[DownloadedLevelsTable.colLevelNumber];
    final version = row[DownloadedLevelsTable.colVersion];
    final configJson = row[DownloadedLevelsTable.colConfigJson];
    if (levelNumber is! int || version is! int || configJson is! String) {
      throw const FormatException('Corrupt downloaded_levels row');
    }
    final config = jsonDecode(configJson);
    if (config is! Map<String, Object?>) {
      throw const FormatException('downloaded_levels config is not an object');
    }
    return DownloadedLevel(
      levelNumber: levelNumber,
      version: version,
      config: config,
    );
  }

  /// Restores every readable level from [rows] ordered by **Level Number**,
  /// skipping corrupt rows so the **Bundled Level** of that number remains.
  List<DownloadedLevel> levelsFromRows(Iterable<Map<String, Object?>> rows) {
    final levels = <DownloadedLevel>[];
    for (final row in rows) {
      try {
        levels.add(fromRow(row));
      } on FormatException {
        continue;
      }
    }
    return levels..sort((a, b) => a.levelNumber.compareTo(b.levelNumber));
  }

  Map<String, Object?> toSyncRow(String gameId, String etag) =>
      <String, Object?>{
        LevelCatalogSyncTable.colGameId: gameId,
        LevelCatalogSyncTable.colEtag: etag,
      };

  /// The stored `ETag`, or `null` when there is no row or it is corrupt.
  String? etagFromSyncRow(Map<String, Object?>? row) {
    final etag = row?[LevelCatalogSyncTable.colEtag];
    return etag is String ? etag : null;
  }
}
