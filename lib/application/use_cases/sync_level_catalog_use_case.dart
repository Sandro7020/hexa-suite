import '../auth/auth_exceptions.dart';
import '../ports/downloaded_level_mapper.dart';
import '../ports/downloaded_level_store.dart';
import '../ports/level_catalog_api_client.dart';
import 'use_case.dart';

/// How one Level Catalog sync of a `gameId` ended.
enum LevelCatalogSyncStatus {
  /// The **Downloaded Level**s were stored; the catalog changes on next read.
  updated,

  /// The backend is unreachable or unconfigured; the cache is untouched.
  offline,

  /// The download or the cache write failed; the cache is untouched.
  failed,

  /// The `gameId` has no registered downloaded-level mapper; nothing ran.
  unsupported,
}

/// Output of [SyncLevelCatalogUseCase].
final class LevelCatalogSyncResult {
  final String gameId;
  final LevelCatalogSyncStatus status;

  const LevelCatalogSyncResult({required this.gameId, required this.status});

  @override
  String toString() => 'LevelCatalogSyncResult($gameId, $status)';
}

/// Generic use case downloading the **Level Catalog** of one `gameId` into
/// the local cache (RF-013, ADR-0013). Runs for guests and signed-in players
/// alike (the endpoint is public).
///
/// Only `gameId`s with a registered [IDownloadedLevelMapper] are synced, and
/// only levels that map are stored. Never throws: failures are reported in
/// the result and leave the cache untouched. [onCatalogChanged] fires after
/// the cache changed so readers pick it up on their next read; a running
/// game is never altered.
final class SyncLevelCatalogUseCase
    implements IUseCase<String, LevelCatalogSyncResult> {
  final ILevelCatalogApiClient _apiClient;
  final IDownloadedLevelStore _store;
  final Map<String, IDownloadedLevelMapper> _mappers;
  final void Function(String gameId)? _onCatalogChanged;

  SyncLevelCatalogUseCase({
    required this._apiClient,
    required this._store,
    required Iterable<IDownloadedLevelMapper> mappers,
    this._onCatalogChanged,
  }) : _mappers = {for (final mapper in mappers) mapper.gameId: mapper};

  /// The `gameId`s this use case can sync.
  Iterable<String> get gameIds => _mappers.keys;

  @override
  Future<LevelCatalogSyncResult> call(String gameId) async {
    final mapper = _mappers[gameId];
    if (mapper == null) {
      return _result(gameId, LevelCatalogSyncStatus.unsupported);
    }
    try {
      final response = await _apiClient.fetchCatalog(gameId);
      await _store.replace(gameId, [
        for (final level in response.levels)
          if (_maps(mapper, level)) level,
      ], etag: response.etag);
    } on NetworkUnavailableException {
      return _result(gameId, LevelCatalogSyncStatus.offline);
    } on Object {
      return _result(gameId, LevelCatalogSyncStatus.failed);
    }
    _onCatalogChanged?.call(gameId);
    return _result(gameId, LevelCatalogSyncStatus.updated);
  }

  static bool _maps(IDownloadedLevelMapper mapper, DownloadedLevel level) {
    try {
      mapper.map(level);
      return true;
    } on Object {
      return false;
    }
  }

  static LevelCatalogSyncResult _result(
    String gameId,
    LevelCatalogSyncStatus status,
  ) => LevelCatalogSyncResult(gameId: gameId, status: status);
}
