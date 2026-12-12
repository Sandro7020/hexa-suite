import 'dart:async';

import '../use_cases/sync_level_catalog_use_case.dart';

/// Pure-Dart coordinator running the background **Level Catalog** sync of
/// every syncable `gameId` (RF-013, ADR-0013).
///
/// Separate from the auth-bound `SyncCoordinator`: the levels endpoint is
/// public, so it runs for guests too. Single-flight: a trigger arriving while
/// a pass is in flight shares that pass instead of starting another
/// download. Callers trigger it `unawaited`, so the UI never waits for it,
/// and it never throws: each `gameId` reports its own result.
final class LevelCatalogSyncCoordinator {
  final SyncLevelCatalogUseCase _syncLevelCatalog;
  Future<List<LevelCatalogSyncResult>>? _inFlight;

  LevelCatalogSyncCoordinator({required this._syncLevelCatalog});

  /// Syncs every `gameId` with a registered downloaded-level mapper on app
  /// start.
  Future<List<LevelCatalogSyncResult>> onAppStarted() => _syncAll();

  Future<List<LevelCatalogSyncResult>> _syncAll() =>
      _inFlight ??= _runPass().whenComplete(() => _inFlight = null);

  Future<List<LevelCatalogSyncResult>> _runPass() async => [
    for (final gameId in _syncLevelCatalog.gameIds.toList())
      await _syncLevelCatalog(gameId),
  ];
}
