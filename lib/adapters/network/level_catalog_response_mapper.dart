import 'dart:convert';

import 'package:hexa/application/ports/level_catalog_api_client.dart';

/// Pure-Dart decoder for the `GET /api/v1/levels?gameId=…` body: a bare array
/// of `{ gameId, levelNumber, difficulty, version, config }` (RF-013,
/// ADR-0013).
///
/// A body that is not a JSON array throws [FormatException]. Each item is
/// read on its own: an item that is not an object, or lacks a string
/// `gameId`, a positive integer `levelNumber`, an integer `version` or an
/// object `config`, becomes a [RejectedLevelEntry] (keeping its Level Number
/// when readable) and the other items are still returned. Items of another
/// `gameId` are dropped. The `config` is kept raw; variant validation happens
/// in the level mapper.
abstract final class LevelCatalogResponseMapper {
  static ({List<DownloadedLevel> levels, List<RejectedLevelEntry> rejected})
  decode(String body, {required String gameId}) {
    final decoded = jsonDecode(body);
    if (decoded is! List) {
      throw const FormatException('Expected a JSON array of levels');
    }
    final levels = <DownloadedLevel>[];
    final rejected = <RejectedLevelEntry>[];
    for (final item in decoded) {
      final itemGameId = item is Map ? item['gameId'] : null;
      if (itemGameId is String && itemGameId != gameId) continue;
      try {
        levels.add(_level(item));
      } on FormatException catch (error) {
        rejected.add(
          RejectedLevelEntry(
            levelNumber: _readableLevelNumber(item),
            reason: error.message,
          ),
        );
      }
    }
    return (levels: levels, rejected: rejected);
  }

  static int? _readableLevelNumber(Object? item) {
    final levelNumber = item is Map ? item['levelNumber'] : null;
    return levelNumber is int && levelNumber >= 1 ? levelNumber : null;
  }

  static DownloadedLevel _level(Object? item) {
    if (item is! Map) {
      throw const FormatException('Expected JSON object inside levels array');
    }
    if (item['gameId'] is! String) {
      throw const FormatException('Missing or invalid "gameId"');
    }
    final levelNumber = item['levelNumber'];
    if (levelNumber is! int || levelNumber < 1) {
      throw const FormatException('Missing or invalid "levelNumber"');
    }
    final version = item['version'];
    if (version is! int) {
      throw const FormatException('Missing or invalid "version"');
    }
    final config = item['config'];
    if (config is! Map) {
      throw const FormatException('Missing or invalid "config"');
    }
    return DownloadedLevel(
      levelNumber: levelNumber,
      version: version,
      config: {
        for (final entry in config.entries)
          if (entry.key is String) entry.key as String: entry.value,
      },
    );
  }
}
