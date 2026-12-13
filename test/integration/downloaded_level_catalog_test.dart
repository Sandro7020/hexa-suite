import 'dart:convert';

import 'package:hexa/adapters/levels/catalog_level_repository.dart';
import 'package:hexa/adapters/levels/hexa_fit_downloaded_level_mapper.dart';
import 'package:hexa/adapters/levels/hexa_fit_level_mapper.dart';
import 'package:hexa/adapters/levels/level_id_codec.dart';
import 'package:hexa/adapters/levels/merged_level_catalog_repository.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:hexa/infrastructure/network/http_level_catalog_api_client.dart';
import 'package:hexa/infrastructure/persistence/in_memory_downloaded_level_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

import '../_support/fakes/fake_level_catalog_api_client.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/in_memory_level_document_source.dart';
import '../_support/fixtures/downloaded_fit_levels.dart';
import '../_support/fixtures/fit_level_document.dart';

const _fit = 'hexa_fit';
const _etag = 'W/"levels-hexa_fit-4-1"';

String _id(int levelNumber) => LevelIdCodec.formatLevelId(_fit, levelNumber);

/// In-memory end-to-end Level Catalog sync (ADR-0013): a fake API client and
/// store, the real merged repository and the real level list/locate use
/// cases.
final class _CatalogHarness {
  final FakeLevelCatalogApiClient api;
  final FakeProgressRepository progress;
  final InMemoryDownloadedLevelStore store = InMemoryDownloadedLevelStore();
  late final MergedLevelCatalogRepository catalog;
  late final SyncLevelCatalogUseCase sync;
  late final LoadLevelListUseCase loadLevelList;
  late final LocateLevelUseCase locateLevel;

  _CatalogHarness({
    required int bundledCount,
    List<DownloadedLevel> served = const [],
    String? etag,
    Progress? fitProgress,
  }) : api = FakeLevelCatalogApiClient(
         levelsByGameId: {_fit: served},
         servedEtag: etag,
       ),
       progress = FakeProgressRepository(initial: {_fit: ?fitProgress}) {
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

  /// Serves [levels] with [etag] on the next sync.
  void serve(List<DownloadedLevel> levels, {String? etag}) {
    api
      ..levelsByGameId[_fit] = levels
      ..servedEtag = etag
      ..notModified = false
      ..error = null;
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

DownloadedLevel _invalidLevel(int levelNumber) => DownloadedLevel(
  levelNumber: levelNumber,
  version: 2,
  config: downloadedFitConfig(pieces: const []),
);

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

    test('should_send_stored_etag_and_keep_catalog_when_server_answers_not_modified', () async {
      // Given — a first sync stored levels 1–4 and their ETag
      final harness = _CatalogHarness(
        bundledCount: 3,
        served: [for (var n = 1; n <= 4; n++) downloadedFitLevel(n)],
        etag: _etag,
      );
      await harness.sync(_fit);
      harness.api.notModified = true;

      // When
      final result = await harness.sync(_fit);

      // Then
      expect(harness.api.sentEtags, [null, _etag]);
      expect(result.status, LevelCatalogSyncStatus.unchanged);
      expect(result.catalogChanged, isFalse);
      expect(await harness.levelIds(), [_id(1), _id(2), _id(3), _id(4)]);
      await harness.sync(_fit);
      expect(harness.api.sentEtags.last, _etag);
    });

    test('should_clear_cache_and_etag_and_serve_bundled_levels_when_server_serves_empty_catalog', () async {
      // Given — a first sync stored levels 1–4 and their ETag
      final harness = _CatalogHarness(
        bundledCount: 3,
        served: [for (var n = 1; n <= 4; n++) downloadedFitLevel(n)],
        etag: _etag,
      );
      await harness.sync(_fit);
      harness.serve(const [], etag: 'W/"levels-hexa_fit-0-0"');

      // When
      final result = await harness.sync(_fit);
      await harness.sync(_fit);

      // Then — only Bundled Levels remain and no ETag is sent next time
      expect(result.status, LevelCatalogSyncStatus.updated);
      expect(await harness.store.load(_fit), isEmpty);
      expect(await harness.levelIds(), [_id(1), _id(2), _id(3)]);
      expect(harness.api.sentEtags.last, isNull);
    });

    test('should_keep_last_valid_cached_level_and_report_skip_when_server_serves_it_invalid', () async {
      // Given — a first sync cached a valid level 4 with its own Par
      final harness = _CatalogHarness(
        bundledCount: 3,
        served: [downloadedFitLevel(4, parMoves: 7, parSeconds: 90)],
        etag: _etag,
      );
      await harness.sync(_fit);
      harness.serve([
        downloadedFitLevel(1),
        _invalidLevel(4),
      ], etag: 'W/"levels-hexa_fit-4-2"');

      // When
      final result = await harness.sync(_fit);

      // Then — level 4 keeps its last valid content; the skip is reported
      expect(result.status, LevelCatalogSyncStatus.updated);
      expect(result.skipped.map((skip) => skip.levelNumber), [4]);
      expect(result.skipped.single.reason, isNotEmpty);
      expect(await harness.levelIds(), [_id(1), _id(2), _id(3), _id(4)]);
      await harness.catalog.findLevel(_fit, _id(4));
      expect(
        harness.catalog.cachedGoals(_fit, _id(4)),
        FitLevelGoals(parMoves: 7, parTime: const Duration(seconds: 90)),
      );
    });

    test(
      'should_not_send_etag_on_next_sync_when_a_level_was_skipped',
      () async {
        // Given — level 2 is served invalid along with an ETag
        final harness = _CatalogHarness(
          bundledCount: 3,
          served: [downloadedFitLevel(1), _invalidLevel(2)],
          etag: _etag,
        );
        await harness.sync(_fit);

        // When
        await harness.sync(_fit);

        // Then — the next request is a full GET
        expect(harness.api.sentEtags, [null, null]);
      },
    );

    final failures = <String, (Object, LevelCatalogSyncStatus)>{
      'network_unavailable_timeout_429_5xx_or_malformed_json': (
        const NetworkUnavailableException(),
        LevelCatalogSyncStatus.offline,
      ),
      'request_rejected_with_400': (
        const ApiValidationException(),
        LevelCatalogSyncStatus.failed,
      ),
    };
    for (final MapEntry(key: reason, value: (error, status))
        in failures.entries) {
      group(reason, () {
        test(
          'should_keep_cached_levels_and_etag_when_download_fails',
          () async {
            // Given — a first sync stored levels 1–4 and their ETag
            final harness = _CatalogHarness(
              bundledCount: 3,
              served: [for (var n = 1; n <= 4; n++) downloadedFitLevel(n)],
              etag: _etag,
            );
            await harness.sync(_fit);
            harness.api.error = error;

            // When
            final result = await harness.sync(_fit);

            // Then
            expect(result.status, status);
            expect(result.catalogChanged, isFalse);
            expect(await harness.levelIds(), [_id(1), _id(2), _id(3), _id(4)]);
            await harness.sync(_fit);
            expect(harness.api.sentEtags.last, _etag);
          },
        );
      });
    }

    test(
      'should_remove_level_and_keep_its_progress_when_server_stops_serving_it',
      () async {
        // Given — level 4 was downloaded and completed
        final harness = _CatalogHarness(
          bundledCount: 3,
          served: [for (var n = 1; n <= 4; n++) downloadedFitLevel(n)],
          fitProgress: _completed([1, 2, 3, 4]),
        );
        await harness.sync(_fit);
        harness.serve([for (var n = 1; n <= 3; n++) downloadedFitLevel(n)]);

        // When
        await harness.sync(_fit);

        // Then
        expect(await harness.levelIds(), [_id(1), _id(2), _id(3)]);
        expect((await harness.store.load(_fit)).map((l) => l.levelNumber), [
          1,
          2,
          3,
        ]);
        final progress = await harness.progress.get(_fit);
        expect(progress!.levelRecords.keys, contains(_id(4)));
      },
    );

    test('should_keep_bundled_level_when_server_serves_it_invalid_and_none_is_cached', () async {
      // Given
      final harness = _CatalogHarness(
        bundledCount: 3,
        served: [_invalidLevel(2)],
      );

      // When
      final result = await harness.sync(_fit);

      // Then — Bundled level 2 and its Par stay
      expect(result.skipped.map((skip) => skip.levelNumber), [2]);
      expect(await harness.levelIds(), [_id(1), _id(2), _id(3)]);
      expect(
        harness.catalog.cachedGoals(_fit, _id(2)),
        FitLevelGoals(parMoves: 3, parTime: const Duration(seconds: 30)),
      );
    });

    test(
      'should_hide_levels_after_gap_and_show_them_again_when_gap_is_filled',
      () async {
        // Given — level 4 is served invalid with nothing to fall back on
        final harness = _CatalogHarness(
          bundledCount: 3,
          served: [_invalidLevel(4), downloadedFitLevel(5)],
        );
        await harness.sync(_fit);
        final withGap = await harness.levelIds();

        // When — the server fixes level 4
        harness.serve([downloadedFitLevel(4), downloadedFitLevel(5)]);
        await harness.sync(_fit);

        // Then — 5 was hidden, not renumbered, and reappears
        expect(withGap, [_id(1), _id(2), _id(3)]);
        expect(await harness.levelIds(), [
          _id(1),
          _id(2),
          _id(3),
          _id(4),
          _id(5),
        ]);
      },
    );

    test('should_report_unchanged_and_keep_memoized_catalog_when_full_download_serves_same_levels', () async {
      // Given — a skip cleared the ETag, so the next sync is a full GET
      var invalidations = 0;
      final harness = _CatalogHarness(
        bundledCount: 3,
        served: [downloadedFitLevel(4), _invalidLevel(5)],
        etag: _etag,
      );
      final sync = SyncLevelCatalogUseCase(
        apiClient: harness.api,
        store: harness.store,
        mappers: const [HexaFitDownloadedLevelMapper()],
        onCatalogChanged: (_) => invalidations++,
      );
      await sync(_fit);

      // When — the server serves the same levels again
      final result = await sync(_fit);

      // Then
      expect(result.status, LevelCatalogSyncStatus.unchanged);
      expect(result.catalogChanged, isFalse);
      expect(result.skipped.map((skip) => skip.levelNumber), [5]);
      expect(invalidations, 1);
    });
  });

  group('Malformed level entries over HTTP (ADR-0013, #67)', () {
    Map<String, Object?> wireLevel(int levelNumber, {int version = 1}) => {
      'gameId': _fit,
      'levelNumber': levelNumber,
      'difficulty': 1,
      'version': version,
      'config': downloadedFitConfig(),
    };

    /// Real HTTP client, use case and merged catalog over an in-memory store,
    /// answering each request with the next body of [bodies].
    ({
      SyncLevelCatalogUseCase sync,
      MergedLevelCatalogRepository catalog,
      List<String?> sentEtags,
    })
    httpSync({required int bundledCount, required List<List<Object?>> bodies}) {
      final sentEtags = <String?>[];
      var call = 0;
      final api = HttpLevelCatalogApiClient(
        baseUrl: Uri.parse('http://localhost:3000'),
        client: MockClient((request) async {
          sentEtags.add(request.headers['If-None-Match']);
          return http.Response(
            jsonEncode(bodies[call++]),
            200,
            headers: {'content-type': 'application/json', 'etag': _etag},
          );
        }),
      );
      final store = InMemoryDownloadedLevelStore();
      final catalog = _mergedOver(bundledCount: bundledCount, store: store);
      return (
        sync: SyncLevelCatalogUseCase(
          apiClient: api,
          store: store,
          mappers: const [HexaFitDownloadedLevelMapper()],
          onCatalogChanged: catalog.invalidate,
        ),
        catalog: catalog,
        sentEtags: sentEtags,
      );
    }

    test(
      'should_skip_only_that_entry_and_store_the_rest_when_an_entry_has_no_level_number',
      () async {
        // Given — 3 Bundled Levels; the server sends 1, 3 and 4 plus an
        // entry with no levelNumber
        final harness = httpSync(
          bundledCount: 3,
          bodies: [
            [
              wireLevel(1),
              {'gameId': _fit, 'version': 1, 'config': downloadedFitConfig()},
              wireLevel(3),
              wireLevel(4),
            ],
            [wireLevel(1)],
          ],
        );

        // When
        final result = await harness.sync(_fit);

        // Then — the download is applied; only the entry is skipped
        expect(result.status, LevelCatalogSyncStatus.updated);
        expect(result.skipped, hasLength(1));
        expect(result.skipped.single.levelNumber, isNull);
        expect(result.skipped.single.reason, isNotEmpty);
        final levels = await harness.catalog.listLevels(_fit);
        expect(levels.map((level) => level.levelId), [
          _id(1),
          _id(2),
          _id(3),
          _id(4),
        ]);

        // When — the next sync runs
        await harness.sync(_fit);

        // Then — no ETag was kept, so it does a full download
        expect(harness.sentEtags, [null, null]);
      },
    );

    test(
      'should_keep_the_last_valid_copy_when_an_entry_with_a_readable_level_number_is_malformed',
      () async {
        // Given — level 4 (Par 7) was downloaded; its next envelope has a
        // non-integer version
        final harness = httpSync(
          bundledCount: 3,
          bodies: [
            [
              {...wireLevel(4), 'config': downloadedFitConfig(parMoves: 7)},
            ],
            [
              wireLevel(1),
              {...wireLevel(4), 'version': '2'},
            ],
          ],
        );
        await harness.sync(_fit);

        // When
        final result = await harness.sync(_fit);

        // Then — level 4 keeps its last valid content
        expect(result.skipped.map((skip) => skip.levelNumber), [4]);
        expect(
          (await harness.catalog.listLevels(_fit)).map((level) => level.levelId),
          [_id(1), _id(2), _id(3), _id(4)],
        );
        await harness.catalog.findLevel(_fit, _id(4));
        expect(
          (harness.catalog.cachedGoals(_fit, _id(4))! as FitLevelGoals).parMoves,
          7,
        );
      },
    );

    test(
      'should_preserve_cached_levels_and_clear_etag_when_non_empty_response_has_only_unreadable_envelopes',
      () async {
        // Given — level 4 (Par 7) was cached with an ETag; the next 200
        // response is a non-empty array whose entries all lack a readable
        // envelope and levelNumber
        final harness = httpSync(
          bundledCount: 3,
          bodies: [
            [
              {...wireLevel(4), 'config': downloadedFitConfig(parMoves: 7)},
            ],
            [
              {'unexpected': true},
            ],
            [
              {...wireLevel(4), 'config': downloadedFitConfig(parMoves: 7)},
            ],
          ],
        );
        await harness.sync(_fit);

        // When — syncing against the all-unreadable non-empty response
        final result = await harness.sync(_fit);

        // Then — cached level 4 stays intact, the entry is reported skipped,
        // and the ETag is cleared so the following sync runs a full GET
        expect(result.status, LevelCatalogSyncStatus.unchanged);
        expect(result.catalogChanged, isFalse);
        expect(result.skipped, hasLength(1));
        expect(result.skipped.single.levelNumber, isNull);
        expect(result.skipped.single.reason, isNotEmpty);
        expect(
          (await harness.catalog.listLevels(_fit)).map((level) => level.levelId),
          [_id(1), _id(2), _id(3), _id(4)],
        );
        await harness.catalog.findLevel(_fit, _id(4));
        expect(
          (harness.catalog.cachedGoals(_fit, _id(4))! as FitLevelGoals).parMoves,
          7,
        );

        // When — the next sync runs
        await harness.sync(_fit);

        // Then — no ETag was kept after the unreadable response
        expect(harness.sentEtags, [null, _etag, null]);
      },
    );
  });
}
