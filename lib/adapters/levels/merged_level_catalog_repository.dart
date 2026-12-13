import 'package:hexa/application/ports/downloaded_level_mapper.dart';
import 'package:hexa/application/ports/downloaded_level_store.dart';
import 'package:hexa/application/ports/level_catalog_api_client.dart';
import 'package:hexa/application/ports/level_catalog_repository.dart';
import 'package:hexa/domain/domain.dart';

import 'catalog_level_repository.dart';
import 'level_goals_lookup.dart';

/// The **Level Catalog** of each `gameId`: the **Bundled Level**s overlaid by
/// the cached **Downloaded Level**s with the same **Level Number**
/// (ADR-0013).
///
/// - A Downloaded Level replaces the Bundled Level of its number; new numbers
///   are appended; nothing is removed or renumbered (BR-002-3).
/// - Only the contiguous run from Level Number 1 is offered; levels after a
///   gap are hidden until it is filled.
/// - Downloaded Levels that no longer map are ignored, and an unreadable
///   cache falls back to the Bundled Levels (offline play).
///
/// The merged catalog is memoized per `gameId`; [invalidate] makes the next
/// read rebuild it. [cachedGoals] answers with the **Par** of the config
/// [findLevel] last returned for that level, so a running game is scored
/// with the Par it started with even if a sync changes the level mid-game.
/// Levels not started yet answer from the last built catalog.
final class MergedLevelCatalogRepository
    implements ILevelCatalogRepository, ILevelGoalsLookup {
  final CatalogLevelRepository _bundled;
  final IDownloadedLevelStore _store;
  final Map<String, IDownloadedLevelMapper> _mappers;
  final Map<String, Future<List<_MergedLevel>>> _memo = {};
  final Map<String, List<_MergedLevel>> _lastBuilt = {};
  final Map<(String, String), ILevelGoals?> _startedGoals = {};

  MergedLevelCatalogRepository({
    required this._bundled,
    required this._store,
    required Iterable<IDownloadedLevelMapper> mappers,
  }) : _mappers = {for (final mapper in mappers) mapper.gameId: mapper};

  /// Drops the memoized catalog of [gameId] so the next read rebuilds it.
  void invalidate(String gameId) => _memo.remove(gameId);

  @override
  Future<List<LevelSummary>> listLevels(String gameId) async =>
      List<LevelSummary>.unmodifiable([
        for (final level in await _catalog(gameId))
          LevelSummary(levelId: level.config.levelId, order: level.number),
      ]);

  @override
  Future<IGameConfig?> findLevel(String gameId, String levelId) async {
    final config = _find(await _catalog(gameId), levelId)?.config;
    if (config != null) _startedGoals[(gameId, levelId)] = config.goals;
    return config;
  }

  @override
  ILevelGoals? cachedGoals(String gameId, String levelId) {
    final key = (gameId, levelId);
    if (_startedGoals.containsKey(key)) return _startedGoals[key];
    final built = _lastBuilt[gameId];
    if (built == null) return _bundled.cachedGoals(gameId, levelId);
    return _find(built, levelId)?.config.goals;
  }

  static _MergedLevel? _find(List<_MergedLevel> levels, String levelId) {
    for (final level in levels) {
      if (level.config.levelId == levelId) return level;
    }
    return null;
  }

  Future<List<_MergedLevel>> _catalog(String gameId) =>
      _memo[gameId] ??= _build(gameId).then(
        (levels) => _lastBuilt[gameId] = levels,
        onError: (Object error, StackTrace stackTrace) {
          _memo.remove(gameId);
          Error.throwWithStackTrace(error, stackTrace);
        },
      );

  Future<List<_MergedLevel>> _build(String gameId) async {
    final byNumber = <int, LevelConfig<Object?>>{};
    for (final summary in await _bundled.listLevels(gameId)) {
      final config = await _bundled.findLevel(gameId, summary.levelId);
      if (config is LevelConfig<Object?>) byNumber[summary.order] = config;
    }
    final mapper = _mappers[gameId];
    if (mapper != null) {
      for (final level in await _downloaded(gameId)) {
        final config = _tryMap(mapper, level);
        if (config != null) byNumber[level.levelNumber] = config;
      }
    }
    final levels = <_MergedLevel>[];
    for (var number = 1; byNumber.containsKey(number); number++) {
      levels.add(_MergedLevel(number, byNumber[number]!));
    }
    return List<_MergedLevel>.unmodifiable(levels);
  }

  Future<List<DownloadedLevel>> _downloaded(String gameId) async {
    try {
      return await _store.load(gameId);
    } on Object {
      return const <DownloadedLevel>[];
    }
  }

  static LevelConfig<Object?>? _tryMap(
    IDownloadedLevelMapper mapper,
    DownloadedLevel level,
  ) {
    try {
      return mapper.map(level);
    } on Object {
      return null;
    }
  }
}

final class _MergedLevel {
  final int number;
  final LevelConfig<Object?> config;

  const _MergedLevel(this.number, this.config);
}
