import 'dart:convert';

import 'package:hexa/application/ports/level_catalog_repository.dart';
import 'package:hexa/domain/domain.dart';

import 'level_document_source.dart';
import 'level_goals_lookup.dart';
import 'level_mapper.dart';

/// [ILevelCatalogRepository] over the single level catalog document
/// `{ "schemaVersion": 1, "games": { "<gameId>": [ level, … ] } }`
/// (ADR-0011).
///
/// The document is read from [ILevelDocumentSource] once and memoized. Each
/// `gameId` section is mapped by its registered [ILevelMapper]; sections
/// without a mapper are ignored. Invalid entries (malformed fields, area
/// mismatch, duplicate `levelId` or `order`) are skipped while the valid ones
/// are kept (`UC-002 E1`). A document that is not valid JSON, or declares an
/// unsupported `schemaVersion`, yields an empty catalog; a failing source read
/// propagates and is retried on the next call.
final class CatalogLevelRepository
    implements ILevelCatalogRepository, ILevelGoalsLookup {
  static const int supportedSchemaVersion = 1;

  final ILevelDocumentSource _source;
  final Map<String, ILevelMapper> _mappers;
  Future<Map<String, List<_CatalogLevel>>>? _loading;
  Map<String, List<_CatalogLevel>>? _loaded;

  CatalogLevelRepository({
    required this._source,
    required Iterable<ILevelMapper> mappers,
  }) : _mappers = {for (final mapper in mappers) mapper.gameId: mapper};

  /// Reads and parses the document if it has not been loaded yet.
  Future<void> load() => _catalog();

  @override
  Future<List<LevelSummary>> listLevels(String gameId) async {
    final levels = (await _catalog())[gameId] ?? const <_CatalogLevel>[];
    return List<LevelSummary>.unmodifiable([
      for (final level in levels)
        LevelSummary(levelId: level.config.levelId, order: level.order),
    ]);
  }

  @override
  Future<IGameConfig?> findLevel(String gameId, String levelId) async =>
      _find(await _catalog(), gameId, levelId)?.config;

  /// Synchronous lookup of a level's goals once the document is loaded;
  /// `null` before [load] completes or when the level is unknown.
  ///
  /// Level-based sessions start from a config returned by [findLevel], which
  /// awaits (and retries) the load, so goals are cached before a level ends.
  @override
  ILevelGoals? cachedGoals(String gameId, String levelId) {
    final loaded = _loaded;
    return loaded == null ? null : _find(loaded, gameId, levelId)?.config.goals;
  }

  static _CatalogLevel? _find(
    Map<String, List<_CatalogLevel>> catalog,
    String gameId,
    String levelId,
  ) {
    for (final level in catalog[gameId] ?? const <_CatalogLevel>[]) {
      if (level.config.levelId == levelId) return level;
    }
    return null;
  }

  Future<Map<String, List<_CatalogLevel>>> _catalog() {
    final loaded = _loaded;
    if (loaded != null) return Future.value(loaded);
    return _loading ??= _readAndParse().then(
      (catalog) => _loaded = catalog,
      onError: (Object error, StackTrace stackTrace) {
        _loading = null;
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
  }

  Future<Map<String, List<_CatalogLevel>>> _readAndParse() async =>
      _parse(await _source.read());

  Map<String, List<_CatalogLevel>> _parse(String document) {
    final Object? decoded;
    try {
      decoded = jsonDecode(document);
    } on FormatException {
      return const {};
    }
    if (decoded is! Map ||
        decoded['schemaVersion'] != supportedSchemaVersion ||
        decoded['games'] is! Map) {
      return const {};
    }
    final games = decoded['games'] as Map;
    return {
      for (final MapEntry(:key, :value) in games.entries)
        if (key is String && _mappers.containsKey(key) && value is List)
          key: _parseSection(_mappers[key]!, value),
    };
  }

  static List<_CatalogLevel> _parseSection(
    ILevelMapper mapper,
    List<Object?> entries,
  ) {
    final levels = <_CatalogLevel>[];
    final ids = <String>{};
    final orders = <int>{};
    for (final entry in entries) {
      final level = _tryMap(mapper, entry);
      if (level == null ||
          ids.contains(level.config.levelId) ||
          orders.contains(level.order)) {
        continue;
      }
      ids.add(level.config.levelId);
      orders.add(level.order);
      levels.add(level);
    }
    levels.sort((a, b) => a.order.compareTo(b.order));
    return List<_CatalogLevel>.unmodifiable(levels);
  }

  static _CatalogLevel? _tryMap(ILevelMapper mapper, Object? entry) {
    if (entry is! Map<String, Object?>) return null;
    final order = entry['order'];
    if (order is! int || order < 1) return null;
    try {
      return _CatalogLevel(order: order, config: mapper.map(entry));
    } on FormatException {
      return null;
    }
  }
}

final class _CatalogLevel {
  final int order;
  final LevelConfig<Object?> config;

  const _CatalogLevel({required this.order, required this.config});
}
