import 'dart:convert';

import 'package:hexa/application/ports/level_catalog_api_client.dart';

/// Pure-Dart decoder for the `GET /api/v1/levels?gameId=…` body: a bare array
/// of `{ gameId, levelNumber, difficulty, version, config }` (RF-013,
/// ADR-0013).
///
/// The envelope is strict: a body that is not an array, or an item without a
/// positive integer `levelNumber`, integer `version` or object `config`,
/// throws [FormatException]. Items of another `gameId` are dropped. The
/// `config` is kept raw; variant validation happens in the level mapper.
abstract final class LevelCatalogResponseMapper {
  static List<DownloadedLevel> decode(String body, {required String gameId}) {
    final decoded = jsonDecode(body);
    if (decoded is! List) {
      throw const FormatException('Expected a JSON array of levels');
    }
    return [
      for (final item in decoded)
        if (_gameIdOf(item) == gameId) _level(item as Map),
    ];
  }

  static Object? _gameIdOf(Object? item) {
    if (item is! Map) {
      throw const FormatException('Expected JSON object inside levels array');
    }
    return item['gameId'];
  }

  static DownloadedLevel _level(Map<Object?, Object?> item) {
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
