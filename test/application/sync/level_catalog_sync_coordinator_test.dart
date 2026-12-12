import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/persistence/in_memory_downloaded_level_store.dart';
import 'package:test/test.dart';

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

    test(
      'should_share_one_download_when_triggered_again_while_a_sync_is_running',
      () async {
        // Given — responses are held so the first sync stays in flight
        final api = FakeLevelCatalogApiClient(
          levelsByGameId: {
            'game_a': [downloadedFitLevel(1)],
          },
          holdResponses: true,
        );
        final coordinator = LevelCatalogSyncCoordinator(
          syncLevelCatalog: SyncLevelCatalogUseCase(
            apiClient: api,
            store: InMemoryDownloadedLevelStore(),
            mappers: const [_AcceptingMapper('game_a')],
          ),
        );

        // When
        final first = coordinator.onAppStarted();
        final second = coordinator.onAppStarted();
        api.release();
        await Future.wait([first, second]);

        // Then
        expect(api.requestedGameIds, ['game_a']);
        expect(await second, await first);
      },
    );

    test(
      'should_report_failure_without_throwing_when_download_fails',
      () async {
        // Given
        final api = FakeLevelCatalogApiClient(
          error: StateError('unexpected server payload'),
        );
        final coordinator = LevelCatalogSyncCoordinator(
          syncLevelCatalog: SyncLevelCatalogUseCase(
            apiClient: api,
            store: InMemoryDownloadedLevelStore(),
            mappers: const [_AcceptingMapper('game_a')],
          ),
        );

        // When
        final results = await coordinator.onAppStarted();

        // Then
        expect(results.single.status, LevelCatalogSyncStatus.failed);
      },
    );
  });
}
