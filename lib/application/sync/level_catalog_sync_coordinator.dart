import 'dart:async';

import '../ports/connectivity_monitor.dart';
import '../use_cases/sync_level_catalog_use_case.dart';

/// Pure-Dart coordinator running the background **Level Catalog** sync of
/// every syncable `gameId` (RF-013, ADR-0013).
///
/// Separate from the auth-bound `SyncCoordinator`: the levels endpoint is
/// public, so it runs for guests too. It is triggered on app start, on
/// foreground resume and when connectivity is regained.
///
/// Single-flight: at most one pass runs at a time. Triggers arriving while a
/// pass is in flight coalesce into at most one queued follow-up pass, which
/// they all share, so overlapping triggers never cause overlapping downloads
/// and the backend rate limit is protected. Callers trigger it `unawaited`,
/// so the UI never waits for it, and it never throws: each `gameId` reports
/// its own result.
final class LevelCatalogSyncCoordinator {
  final ISyncLevelCatalog _syncLevelCatalog;
  StreamSubscription<bool>? _connectivitySubscription;
  bool _running = false;
  Completer<List<LevelCatalogSyncResult>>? _queued;
  bool _disposed = false;

  LevelCatalogSyncCoordinator({
    required this._syncLevelCatalog,
    IConnectivityMonitor? connectivityMonitor,
  }) {
    _connectivitySubscription = connectivityMonitor?.onConnectivityChanged
        .listen((isOnline) {
          if (isOnline) unawaited(onConnectivityRegained());
        });
  }

  /// Syncs every `gameId` with a registered downloaded-level mapper on app
  /// start.
  Future<List<LevelCatalogSyncResult>> onAppStarted() => _schedule();

  /// Syncs again when the app returns to the foreground.
  Future<List<LevelCatalogSyncResult>> onAppResumed() => _schedule();

  /// Syncs again when connectivity is regained. The [IConnectivityMonitor]
  /// given to the constructor fires it on every regain.
  Future<List<LevelCatalogSyncResult>> onConnectivityRegained() => _schedule();

  /// Stops listening for connectivity and drops a queued follow-up pass,
  /// whose callers get no results. A pass already in flight still completes.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(_connectivitySubscription?.cancel());
    _connectivitySubscription = null;
    final queued = _queued;
    _queued = null;
    queued?.complete(const <LevelCatalogSyncResult>[]);
  }

  Future<List<LevelCatalogSyncResult>> _schedule() {
    if (_disposed) {
      return Future.value(const <LevelCatalogSyncResult>[]);
    }
    if (_running) {
      return (_queued ??= Completer<List<LevelCatalogSyncResult>>()).future;
    }
    _running = true;
    final first = Completer<List<LevelCatalogSyncResult>>();
    unawaited(_drain(first));
    return first.future;
  }

  /// Runs the pass for [first], then the queued follow-up, if any, until
  /// none is left.
  Future<void> _drain(Completer<List<LevelCatalogSyncResult>> first) async {
    Completer<List<LevelCatalogSyncResult>>? current = first;
    while (current != null) {
      current.complete(await _runPass());
      current = _queued;
      _queued = null;
    }
    _running = false;
  }

  Future<List<LevelCatalogSyncResult>> _runPass() async {
    final List<String> gameIds;
    try {
      gameIds = _syncLevelCatalog.gameIds.toList();
    } on Object {
      return const <LevelCatalogSyncResult>[];
    }
    return [for (final gameId in gameIds) await _syncOne(gameId)];
  }

  Future<LevelCatalogSyncResult> _syncOne(String gameId) async {
    try {
      return await _syncLevelCatalog(gameId);
    } on Object {
      return LevelCatalogSyncResult(
        gameId: gameId,
        status: LevelCatalogSyncStatus.failed,
      );
    }
  }
}
