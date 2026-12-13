import 'dart:async';

import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/persistence/in_memory_downloaded_level_store.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_connectivity_monitor.dart';
import '../../_support/fakes/fake_level_catalog_api_client.dart';
import '../../_support/fixtures/downloaded_fit_levels.dart';

/// Test-only mapper accepting any config, standing in for a variant's
/// downloaded-level mapper so the coordinator stays variant-agnostic.
final class _AcceptingMapper implements IDownloadedLevelMapper {
  @override
  final String gameId;

  const _AcceptingMapper(this.gameId);

  @override
  LevelConfig<Object?> map(DownloadedLevel level) => LevelConfig<Object?>(
    levelId: '${gameId}_${level.levelNumber}',
    shape: CustomShape(const [Coord(0, 0)]),
    pieces: const [],
  );
}

/// Sync whose every call throws, breaking the [ISyncLevelCatalog] contract,
/// to prove the coordinator still never throws nor wedges.
final class _ThrowingSync implements ISyncLevelCatalog {
  final bool failListingGames;

  _ThrowingSync({this.failListingGames = false});

  @override
  Iterable<String> get gameIds {
    if (failListingGames) throw StateError('registry unavailable');
    return const ['game_a'];
  }

  @override
  Future<LevelCatalogSyncResult> call(String gameId) async =>
      throw StateError('store corrupted');
}

/// Holds every request until [releaseOne] and records the peak number of
/// requests in flight at once.
final class _Gate {
  final List<Completer<void>> _pending = [];
  int requests = 0;
  int _inFlight = 0;
  int maxConcurrent = 0;

  Future<void> enter() async {
    requests++;
    _inFlight++;
    if (_inFlight > maxConcurrent) maxConcurrent = _inFlight;
    final completer = Completer<void>();
    _pending.add(completer);
    await completer.future;
    _inFlight--;
  }

  void releaseOne() => _pending.removeAt(0).complete();

  Future<void> waitForRequests(int count) async {
    while (requests < count) {
      await Future<void>.delayed(Duration.zero);
    }
  }
}

/// Level catalog API whose responses wait on a [_Gate].
final class _GatedApi implements ILevelCatalogApiClient {
  final _Gate gate;
  final List<String> requestedGameIds = [];

  _GatedApi(this.gate);

  @override
  Future<LevelCatalogFetch> fetchCatalog(String gameId, {String? etag}) async {
    requestedGameIds.add(gameId);
    await gate.enter();
    return LevelCatalogResponse(levels: [downloadedFitLevel(1)], etag: null);
  }
}

LevelCatalogSyncCoordinator _coordinator(
  ILevelCatalogApiClient api, {
  IConnectivityMonitor? connectivityMonitor,
}) => LevelCatalogSyncCoordinator(
  syncLevelCatalog: SyncLevelCatalogUseCase(
    apiClient: api,
    store: InMemoryDownloadedLevelStore(),
    mappers: const [_AcceptingMapper('game_a')],
  ),
  connectivityMonitor: connectivityMonitor,
);

void main() {
  group('LevelCatalogSyncCoordinator', () {
    test(
      'should_sync_every_game_with_a_downloaded_level_mapper_when_app_starts',
      () async {
        // Given — two level-based games have mappers
        final api = FakeLevelCatalogApiClient(
          levelsByGameId: {
            'game_a': [downloadedFitLevel(1)],
            'game_b': [downloadedFitLevel(1), downloadedFitLevel(2)],
          },
        );
        final store = InMemoryDownloadedLevelStore();
        final coordinator = LevelCatalogSyncCoordinator(
          syncLevelCatalog: SyncLevelCatalogUseCase(
            apiClient: api,
            store: store,
            mappers: const [
              _AcceptingMapper('game_a'),
              _AcceptingMapper('game_b'),
            ],
          ),
        );

        // When
        final results = await coordinator.onAppStarted();

        // Then
        expect(
          {for (final r in results) r.gameId: r.status},
          {
            'game_a': LevelCatalogSyncStatus.updated,
            'game_b': LevelCatalogSyncStatus.updated,
          },
        );
        expect(await store.load('game_a'), hasLength(1));
        expect(await store.load('game_b'), hasLength(2));
      },
    );

    test('should_run_one_follow_up_pass_when_several_triggers_arrive_during_a_pass', () async {
      // Given — responses are held so the start pass stays in flight
      final api = FakeLevelCatalogApiClient(
        levelsByGameId: {
          'game_a': [downloadedFitLevel(1)],
        },
        holdResponses: true,
      );
      final coordinator = _coordinator(api);

      // When — resume and reconnect arrive while the start pass runs
      final started = coordinator.onAppStarted();
      final resumed = coordinator.onAppResumed();
      final regained = coordinator.onConnectivityRegained();
      api.release();
      await Future.wait([started, resumed, regained]);

      // Then — one pass for start, one shared follow-up for the rest
      expect(api.requestedGameIds, ['game_a', 'game_a']);
      expect(await resumed, same(await regained));
      expect(await started, isNot(same(await resumed)));
    });

    test(
      'should_sync_again_when_triggered_after_the_previous_pass_finished',
      () async {
        // Given
        final api = FakeLevelCatalogApiClient(
          levelsByGameId: {
            'game_a': [downloadedFitLevel(1)],
          },
        );
        final coordinator = _coordinator(api);
        await coordinator.onAppStarted();

        // When
        final results = await coordinator.onAppResumed();

        // Then
        expect(api.requestedGameIds, ['game_a', 'game_a']);
        expect(results.single.gameId, 'game_a');
      },
    );

    test(
      'should_sync_when_the_connectivity_monitor_reports_connectivity_regained',
      () async {
        // Given
        final api = FakeLevelCatalogApiClient(
          levelsByGameId: {
            'game_a': [downloadedFitLevel(1)],
          },
        );
        final monitor = FakeConnectivityMonitor();
        addTearDown(monitor.dispose);
        _coordinator(api, connectivityMonitor: monitor);

        // When
        monitor.emitOnline();
        await pumpEventQueue();

        // Then
        expect(api.requestedGameIds, ['game_a']);
      },
    );

    test(
      'should_not_sync_when_the_connectivity_monitor_reports_connectivity_lost',
      () async {
        // Given
        final api = FakeLevelCatalogApiClient();
        final monitor = FakeConnectivityMonitor();
        addTearDown(monitor.dispose);
        _coordinator(api, connectivityMonitor: monitor);

        // When
        monitor.emitOffline();
        await pumpEventQueue();

        // Then
        expect(api.requestedGameIds, isEmpty);
      },
    );

    test(
      'should_stop_syncing_on_reconnect_when_the_coordinator_is_disposed',
      () async {
        // Given
        final api = FakeLevelCatalogApiClient();
        final monitor = FakeConnectivityMonitor();
        addTearDown(monitor.dispose);
        final coordinator = _coordinator(api, connectivityMonitor: monitor);

        // When
        coordinator.dispose();
        monitor.emitOnline();
        await pumpEventQueue();

        // Then
        expect(api.requestedGameIds, isEmpty);
      },
    );

    test(
      'should_skip_the_queued_follow_up_when_disposed_during_a_pass',
      () async {
        // Given — a start pass in flight with a queued resume trigger
        final api = FakeLevelCatalogApiClient(
          levelsByGameId: {
            'game_a': [downloadedFitLevel(1)],
          },
          holdResponses: true,
        );
        final coordinator = _coordinator(api);
        final started = coordinator.onAppStarted();
        final resumed = coordinator.onAppResumed();

        // When
        coordinator.dispose();
        api.release();
        await Future.wait([started, resumed]);

        // Then
        expect(api.requestedGameIds, ['game_a']);
        expect(await resumed, isEmpty);
      },
    );

    test(
      'should_report_failure_without_throwing_when_download_fails',
      () async {
        // Given
        final api = FakeLevelCatalogApiClient(
          error: StateError('unexpected server payload'),
        );
        final coordinator = _coordinator(api);

        // When
        final results = await coordinator.onAppStarted();

        // Then
        expect(results.single.status, LevelCatalogSyncStatus.failed);
      },
    );

    test(
      'should_report_failure_and_keep_syncing_when_the_sync_itself_throws',
      () async {
        // Given
        final sync = _ThrowingSync();
        final coordinator = LevelCatalogSyncCoordinator(syncLevelCatalog: sync);

        // When
        final started = await coordinator.onAppStarted();
        final resumed = await coordinator.onAppResumed();

        // Then
        expect(started.single.status, LevelCatalogSyncStatus.failed);
        expect(resumed.single.status, LevelCatalogSyncStatus.failed);
      },
    );

    test('should_run_no_sync_and_keep_accepting_triggers_when_listing_games_throws', () async {
      // Given
      final coordinator = LevelCatalogSyncCoordinator(
        syncLevelCatalog: _ThrowingSync(failListingGames: true),
      );

      // When
      final started = await coordinator.onAppStarted();
      final resumed = await coordinator.onAppResumed();

      // Then
      expect(started, isEmpty);
      expect(resumed, isEmpty);
    });

    test('should_queue_a_new_follow_up_pass_when_a_trigger_arrives_during_the_follow_up', () async {
      // Given — the start pass is held; a resume trigger is queued
      final gate = _Gate();
      final api = _GatedApi(gate);
      final coordinator = _coordinator(api);
      final started = coordinator.onAppStarted();
      final resumed = coordinator.onAppResumed();
      await gate.waitForRequests(1);
      gate.releaseOne();
      await gate.waitForRequests(2);

      // When — a reconnect arrives while the follow-up pass is in flight
      final regained = coordinator.onConnectivityRegained();
      gate.releaseOne();
      await gate.waitForRequests(3);
      gate.releaseOne();
      await Future.wait([started, resumed, regained]);

      // Then — three passes, one after another, never two at once
      expect(api.requestedGameIds, ['game_a', 'game_a', 'game_a']);
      expect(gate.maxConcurrent, 1);
    });

    test('should_coalesce_a_connectivity_regain_into_the_follow_up_when_it_arrives_during_a_pass', () async {
      // Given — the start pass is held and a resume trigger is queued
      final api = FakeLevelCatalogApiClient(
        levelsByGameId: {
          'game_a': [downloadedFitLevel(1)],
        },
        holdResponses: true,
      );
      final monitor = FakeConnectivityMonitor();
      addTearDown(monitor.dispose);
      final coordinator = _coordinator(api, connectivityMonitor: monitor);
      final started = coordinator.onAppStarted();
      final resumed = coordinator.onAppResumed();

      // When — connectivity is regained during the start pass
      monitor.emitOnline();
      await pumpEventQueue();
      api.release();
      await Future.wait([started, resumed]);
      await pumpEventQueue();

      // Then — the regain joined the queued follow-up
      expect(api.requestedGameIds, ['game_a', 'game_a']);
    });
  });
}
