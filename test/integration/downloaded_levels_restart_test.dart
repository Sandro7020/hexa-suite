import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:test/test.dart';

import '../_support/fakes/fake_level_catalog_api_client.dart';
import '../_support/fakes/in_memory_level_document_source.dart';
import '../_support/fakes/row_backed_downloaded_level_store.dart';
import '../_support/fixtures/downloaded_fit_levels.dart';
import '../_support/fixtures/fit_level_document.dart';

const _fit = 'hexa_fit';
const _etag = 'W/"levels-hexa_fit-4-1"';

String _id(int n) => LevelIdCodec.formatLevelId(_fit, n);

/// One app run: the repositories, use case and store are rebuilt over the
/// same [DownloadedLevelTables], as after a restart.
final class _AppRun {
  final RowBackedDownloadedLevelStore store;
  late final MergedLevelCatalogRepository catalog;
  late final SyncLevelCatalogUseCase sync;

  _AppRun(DownloadedLevelTables tables, ILevelCatalogApiClient api)
    : store = RowBackedDownloadedLevelStore(tables) {
    const mappers = [HexaFitDownloadedLevelMapper()];
    catalog = MergedLevelCatalogRepository(
      bundled: CatalogLevelRepository(
        source: InMemoryLevelDocumentSource(
          fitLevelDocument([
            for (var n = 1; n <= 3; n++) fitLevelEntry(_id(n), n),
          ]),
        ),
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
  }

  Future<List<String>> levelIds() async => [
    for (final level in await catalog.listLevels(_fit)) level.levelId,
  ];
}

void main() {
  group('Downloaded Levels across restarts (RNF-15, ADR-0013)', () {
    test(
      'should_serve_downloaded_catalog_offline_when_app_restarts_after_a_sync',
      () async {
        // Given — a first run downloads levels 1–4 with level 2 changed
        final tables = DownloadedLevelTables();
        final online = FakeLevelCatalogApiClient(
          levelsByGameId: {
            _fit: [
              downloadedFitLevel(1),
              downloadedFitLevel(2, parMoves: 9, parSeconds: 99),
              downloadedFitLevel(3),
              downloadedFitLevel(4),
            ],
          },
          servedEtag: _etag,
        );
        await _AppRun(tables, online).sync(_fit);

        // When — the app restarts with no network
        final offline = FakeLevelCatalogApiClient(
          error: const NetworkUnavailableException(),
        );
        final restarted = _AppRun(tables, offline);
        final result = await restarted.sync(_fit);
        await restarted.catalog.findLevel(_fit, _id(2));

        // Then — the downloaded catalog and its ETag are still there
        expect(result.status, LevelCatalogSyncStatus.offline);
        expect(await restarted.levelIds(), [_id(1), _id(2), _id(3), _id(4)]);
        expect(
          restarted.catalog.cachedGoals(_fit, _id(2)),
          FitLevelGoals(parMoves: 9, parTime: const Duration(seconds: 99)),
        );
        expect(await restarted.store.loadEtag(_fit), _etag);
      },
    );

    test('should_delete_absent_numbers_and_clear_etag_when_next_sync_serves_fewer_levels', () async {
      // Given — a cached catalog 1–4 with an ETag
      final tables = DownloadedLevelTables();
      await RowBackedDownloadedLevelStore(tables).replace(_fit, [
        for (var n = 1; n <= 4; n++) downloadedFitLevel(n),
      ], etag: _etag);

      // When — the next sync serves only level 1 and no ETag
      final api = FakeLevelCatalogApiClient(
        levelsByGameId: {
          _fit: [downloadedFitLevel(1)],
        },
      );
      await _AppRun(tables, api).sync(_fit);
      final restarted = _AppRun(tables, api);

      // Then
      expect((await restarted.store.load(_fit)).map((l) => l.levelNumber), [1]);
      expect(await restarted.store.loadEtag(_fit), isNull);
      expect(await restarted.levelIds(), [_id(1), _id(2), _id(3)]);
    });

    test('should_skip_corrupt_cached_row_when_reading_after_restart', () async {
      // Given — level 4 was cached, then its row got corrupted
      final tables = DownloadedLevelTables();
      await RowBackedDownloadedLevelStore(tables)
          .replace(_fit, [downloadedFitLevel(4)], etag: null);
      tables.levelRows[(_fit, 4)]![DownloadedLevelsTable.colConfigJson] =
          '{broken';

      // When
      final restarted = _AppRun(
        tables,
        FakeLevelCatalogApiClient(error: const NetworkUnavailableException()),
      );

      // Then — Bundled Levels remain playable
      expect(await restarted.levelIds(), [_id(1), _id(2), _id(3)]);
    });
  });
}
