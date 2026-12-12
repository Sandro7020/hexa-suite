import 'package:hexa/adapters/levels/catalog_level_repository.dart';
import 'package:hexa/adapters/levels/hexa_fit_downloaded_level_mapper.dart';
import 'package:hexa/adapters/levels/hexa_fit_level_mapper.dart';
import 'package:hexa/adapters/levels/level_id_codec.dart';
import 'package:hexa/adapters/levels/merged_level_catalog_repository.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:hexa/infrastructure/persistence/in_memory_downloaded_level_store.dart';
import 'package:test/test.dart';

import '../_support/fakes/fake_level_catalog_api_client.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/in_memory_level_document_source.dart';
import '../_support/fixtures/downloaded_fit_levels.dart';
import '../_support/fixtures/fit_level_document.dart';

const _fit = 'hexa_fit';

String _id(int levelNumber) => LevelIdCodec.formatLevelId(_fit, levelNumber);

/// In-memory end-to-end Level Catalog sync (ADR-0013): a fake API client and
/// store, the real merged repository and the real level list/locate use
/// cases.
final class _CatalogHarness {
  final FakeLevelCatalogApiClient api;
  final FakeProgressRepository progress;
  late final MergedLevelCatalogRepository catalog;
  late final SyncLevelCatalogUseCase sync;
  late final LoadLevelListUseCase loadLevelList;
  late final LocateLevelUseCase locateLevel;

  _CatalogHarness({
    required int bundledCount,
    List<DownloadedLevel> served = const [],
    Progress? fitProgress,
  }) : api = FakeLevelCatalogApiClient(levelsByGameId: {_fit: served}),
       progress = FakeProgressRepository(initial: {_fit: ?fitProgress}) {
    final store = InMemoryDownloadedLevelStore();
    const mappers = [HexaFitDownloadedLevelMapper()];
    catalog = MergedLevelCatalogRepository(
      bundled: CatalogLevelRepository(
        source: InMemoryLevelDocumentSource(_bundledDocument(bundledCount)),
        mappers: const [HexaFitLevelMapper()],
      ),
      store: store,
      mappers: mappers,
    );
    sync = SyncLevelCatalogUseCase(
      apiClient: api,
      store: store,
      mappers: mappers,
      onCatalogChanged: catalog.invalidate,
    );
    loadLevelList = LoadLevelListUseCase(
      catalogRepository: catalog,
      progressRepository: progress,
    );
    locateLevel = LocateLevelUseCase(catalogRepository: catalog);
  }

  Future<List<String>> levelIds() async => [
    for (final level in (await loadLevelList(_fit)).levels) level.levelId,
  ];
}

String _bundledDocument(int count) => fitLevelDocument([
  for (var n = 1; n <= count; n++) fitLevelEntry(_id(n), n),
]);

MergedLevelCatalogRepository _mergedOver({
  required int bundledCount,
  required IDownloadedLevelStore store,
}) => MergedLevelCatalogRepository(
  bundled: CatalogLevelRepository(
    source: InMemoryLevelDocumentSource(_bundledDocument(bundledCount)),
    mappers: const [HexaFitLevelMapper()],
  ),
  store: store,
  mappers: const [HexaFitDownloadedLevelMapper()],
);

/// Cache whose reads always fail, as an unreadable local store would.
final class _UnreadableStore implements IDownloadedLevelStore {
  @override
  Future<List<DownloadedLevel>> load(String gameId) =>
      Future.error(StateError('cache unreadable'));

  @override
  Future<String?> loadEtag(String gameId) =>
      Future.error(StateError('cache unreadable'));

  @override
  Future<void> replace(
    String gameId,
    List<DownloadedLevel> levels, {
    required String? etag,
  }) async {}
}

Progress _completed(List<int> levelNumbers) => Progress(
  gameId: _fit,
  bestScore: 10,
  levelRecords: {
    for (final n in levelNumbers)
      _id(n): const LevelRecord(
        stars: 3,
        bestScore: 10,
        bestMoves: 3,
        bestElapsed: Duration(seconds: 10),
      ),
  },
);

void main() {
  group('Downloaded Level Catalog sync (ADR-0013)', () {
    test(
      'should_append_new_level_number_to_level_list_when_server_publishes_it',
      () async {
        // Given — 3 Bundled Levels; the server serves 1–4
        final harness = _CatalogHarness(
          bundledCount: 3,
          served: [for (var n = 1; n <= 4; n++) downloadedFitLevel(n)],
        );

        // When
        final result = await harness.sync(_fit);

        // Then
        expect(result.status, LevelCatalogSyncStatus.updated);
        expect(await harness.levelIds(), [_id(1), _id(2), _id(3), _id(4)]);
      },
    );

    test('should_replace_bundled_level_and_use_remote_par_when_server_changes_a_level', () async {
      // Given — the server changes level 2's Par
      final harness = _CatalogHarness(
        bundledCount: 3,
        served: [downloadedFitLevel(2, parMoves: 7, parSeconds: 90)],
      );
      final remotePar = FitLevelGoals(
        parMoves: 7,
        parTime: const Duration(seconds: 90),
      );

      // When
      await harness.sync(_fit);
      final config = await harness.catalog.findLevel(_fit, _id(2));

      // Then — same Level Number and position, new content and Par
      expect(await harness.levelIds(), [_id(1), _id(2), _id(3)]);
      expect((config! as LevelConfig<Object?>).goals, remotePar);
      expect(harness.catalog.cachedGoals(_fit, _id(2)), remotePar);
      expect(
        harness.catalog.cachedGoals(_fit, _id(1)),
        FitLevelGoals(parMoves: 3, parTime: const Duration(seconds: 30)),
      );
    });

    test('should_pick_up_downloaded_levels_on_next_read_when_list_was_read_before_sync', () async {
      // Given — the level list was already read (and memoized)
      final harness = _CatalogHarness(
        bundledCount: 2,
        served: [for (var n = 1; n <= 3; n++) downloadedFitLevel(n)],
      );
      expect(await harness.levelIds(), [_id(1), _id(2)]);

      // When
      await harness.sync(_fit);

      // Then
      expect(await harness.levelIds(), [_id(1), _id(2), _id(3)]);
    });

    test('should_offer_only_contiguous_run_from_one_when_server_skips_a_level_number', () async {
      // Given — Bundled 1–3; the server also serves 4 and 6 (5 missing)
      final harness = _CatalogHarness(
        bundledCount: 3,
        served: [downloadedFitLevel(4), downloadedFitLevel(6)],
      );

      // When
      await harness.sync(_fit);

      // Then — 6 is hidden, nothing renumbered; 4 is the last level
      expect(await harness.levelIds(), [_id(1), _id(2), _id(3), _id(4)]);
      expect(await harness.catalog.findLevel(_fit, _id(6)), isNull);
      expect(
        await harness.locateLevel((gameId: _fit, levelId: 'hexa_fit_04')),
        const LevelPosition(levelId: 'hexa_fit_04', order: 4),
      );
    });

    test('should_make_downloaded_level_available_and_next_when_previous_level_is_completed', () async {
      // Given — levels 1–3 completed; the server publishes level 4
      final harness = _CatalogHarness(
        bundledCount: 3,
        served: [downloadedFitLevel(4)],
        fitProgress: _completed([1, 2, 3]),
      );

      // When
      await harness.sync(_fit);
      final list = await harness.loadLevelList(_fit);
      final position = await harness.locateLevel((
        gameId: _fit,
        levelId: _id(3),
      ));

      // Then
      expect(list.levels.last.levelId, _id(4));
      expect(list.levels.last.status, LevelStatus.available);
      expect(list.summary.levelCount, 4);
      expect(position?.nextLevelId, _id(4));
    });

    test('should_keep_bundled_catalog_and_report_offline_when_network_is_unavailable', () async {
      // Given
      final harness = _CatalogHarness(bundledCount: 3)
        ..api.error = const NetworkUnavailableException();

      // When
      final result = await harness.sync(_fit);

      // Then — never throws; Bundled Levels remain
      expect(result.status, LevelCatalogSyncStatus.offline);
      expect(await harness.levelIds(), [_id(1), _id(2), _id(3)]);
    });

    test(
      'should_not_download_when_game_id_has_no_downloaded_level_mapper',
      () async {
        // Given
        final harness = _CatalogHarness(bundledCount: 3);

        // When
        final result = await harness.sync('hexa_lines');

        // Then
        expect(result.status, LevelCatalogSyncStatus.unsupported);
        expect(harness.api.requestedGameIds, isEmpty);
        expect(harness.sync.gameIds, [_fit]);
      },
    );

    test(
      'should_keep_started_par_for_running_level_when_sync_changes_it_mid_game',
      () async {
        // Given — level 2 was started with its Bundled Par
        final harness = _CatalogHarness(
          bundledCount: 3,
          served: [downloadedFitLevel(2, parMoves: 7, parSeconds: 90)],
        );
        await harness.catalog.findLevel(_fit, _id(2));
        final startedPar = FitLevelGoals(
          parMoves: 3,
          parTime: const Duration(seconds: 30),
        );

        // When — a sync changes level 2 and the list is read mid-game
        await harness.sync(_fit);
        await harness.levelIds();

        // Then — the running level is still scored with its started Par
        expect(harness.catalog.cachedGoals(_fit, _id(2)), startedPar);

        // When — the level is started again
        await harness.catalog.findLevel(_fit, _id(2));

        // Then — the new content and Par apply
        expect(
          harness.catalog.cachedGoals(_fit, _id(2)),
          FitLevelGoals(parMoves: 7, parTime: const Duration(seconds: 90)),
        );
      },
    );

    test(
      'should_keep_bundled_level_when_cached_config_no_longer_maps',
      () async {
        // Given — the cache holds an unmappable level 2 and a valid level 4
        final store = InMemoryDownloadedLevelStore();
        await store.replace(_fit, [
          DownloadedLevel(levelNumber: 2, version: 9, config: const {}),
          downloadedFitLevel(4),
        ], etag: null);
        final catalog = _mergedOver(bundledCount: 3, store: store);

        // When
        final levels = await catalog.listLevels(_fit);

        // Then — Bundled level 2 stays, 4 is appended
        expect(levels.map((l) => l.levelId), [_id(1), _id(2), _id(3), _id(4)]);
        expect(
          catalog.cachedGoals(_fit, _id(2)),
          FitLevelGoals(parMoves: 3, parTime: const Duration(seconds: 30)),
        );
      },
    );

    test('should_serve_bundled_levels_when_cache_cannot_be_read', () async {
      // Given
      final catalog = _mergedOver(bundledCount: 2, store: _UnreadableStore());

      // When
      final levels = await catalog.listLevels(_fit);

      // Then
      expect(levels.map((l) => l.levelId), [_id(1), _id(2)]);
    });

    test(
      'should_rebuild_catalog_on_next_read_when_bundled_document_read_failed',
      () async {
        // Given — the bundled document fails on the first read only
        final source = InMemoryLevelDocumentSource(
          _bundledDocument(2),
          readError: StateError('asset unavailable'),
        );
        final catalog = MergedLevelCatalogRepository(
          bundled: CatalogLevelRepository(
            source: source,
            mappers: const [HexaFitLevelMapper()],
          ),
          store: InMemoryDownloadedLevelStore(),
          mappers: const [HexaFitDownloadedLevelMapper()],
        );
        await expectLater(catalog.listLevels(_fit), throwsStateError);

        // When
        source.readError = null;
        final levels = await catalog.listLevels(_fit);

        // Then
        expect(levels, hasLength(2));
      },
    );

    test(
      'should_store_only_valid_levels_when_server_serves_an_invalid_one',
      () async {
        // Given — level 4 is valid, level 5 has no pieces
        final harness = _CatalogHarness(
          bundledCount: 3,
          served: [
            downloadedFitLevel(4),
            DownloadedLevel(
              levelNumber: 5,
              version: 1,
              config: downloadedFitConfig(pieces: const []),
            ),
          ],
        );

        // When
        await harness.sync(_fit);

        // Then
        expect(await harness.levelIds(), [_id(1), _id(2), _id(3), _id(4)]);
      },
    );
  });
}
