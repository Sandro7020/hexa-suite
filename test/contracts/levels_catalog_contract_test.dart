import 'dart:async';
import 'dart:convert';

import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/network/http_level_catalog_api_client.dart';
import 'package:hexa/infrastructure/network/unconfigured_level_catalog_api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

import '../_support/fixtures/downloaded_fit_levels.dart';

const _seedEtag = 'W/"levels-hexa_fit-15-1"';

HttpLevelCatalogApiClient _client(MockClient mock) => HttpLevelCatalogApiClient(
  baseUrl: Uri.parse('http://localhost:3000'),
  client: mock,
);

http.Response _json(String body, {int status = 200, String? etag}) =>
    http.Response(
      body,
      status,
      headers: <String, String>{
        'content-type': 'application/json; charset=utf-8',
        'etag': ?etag,
      },
    );

void main() {
  group('GET /api/v1/levels?gameId= HTTP contract', () {
    test('should_send_public_get_with_game_id_query_and_accept_json_when_fetching_catalog', () async {
      // Given
      late http.Request captured;
      final apiClient = _client(
        MockClient((request) async {
          captured = request;
          return _json('[]');
        }),
      );

      // When
      await apiClient.fetchCatalog('hexa_fit');

      // Then
      expect(captured.method, 'GET');
      expect(
        captured.url,
        Uri.parse('http://localhost:3000/api/v1/levels?gameId=hexa_fit'),
      );
      expect(captured.headers['accept'], contains('application/json'));
      expect(captured.headers.containsKey('authorization'), isFalse);
    });

    test(
      'should_send_stored_etag_as_if_none_match_when_one_is_given',
      () async {
        // Given
        late http.Request captured;
        final apiClient = _client(
          MockClient((request) async {
            captured = request;
            return _json('[]');
          }),
        );

        // When
        await apiClient.fetchCatalog('hexa_fit', etag: _seedEtag);

        // Then
        expect(captured.headers['if-none-match'], _seedEtag);
      },
    );

    test('should_not_send_if_none_match_when_no_etag_is_stored', () async {
      // Given
      late http.Request captured;
      final apiClient = _client(
        MockClient((request) async {
          captured = request;
          return _json('[]');
        }),
      );

      // When
      await apiClient.fetchCatalog('hexa_fit');

      // Then
      expect(captured.headers.containsKey('if-none-match'), isFalse);
    });

    test('should_report_not_modified_when_backend_returns_304', () async {
      // Given
      final apiClient = _client(
        MockClient((_) async => http.Response('', 304)),
      );

      // When
      final result = await apiClient.fetchCatalog('hexa_fit', etag: _seedEtag);

      // Then
      expect(result, isA<LevelCatalogNotModified>());
    });

    test(
      'should_parse_seed_levels_and_etag_when_backend_returns_200',
      () async {
        // Given
        final apiClient = _client(
          MockClient(
            (_) async => _json(seedLevelsResponseBody(), etag: _seedEtag),
          ),
        );

        // When
        final response =
            await apiClient.fetchCatalog('hexa_fit') as LevelCatalogResponse;

        // Then
        expect(response.etag, _seedEtag);
        expect(
          response.levels.map((level) => level.levelNumber),
          List<int>.generate(15, (i) => i + 1),
        );
        final first = response.levels.first;
        expect(first.version, 1);
        expect(first.config['parMoves'], 4);
        expect((first.config['figure']! as Map)['cells'], hasLength(8));
      },
    );

    test(
      'should_keep_only_levels_of_requested_game_when_response_mixes_game_ids',
      () async {
        // Given
        final body = jsonEncode([
          {
            'gameId': 'hexa_fit',
            'levelNumber': 1,
            'difficulty': 'EASY',
            'version': 2,
            'config': downloadedFitConfig(),
          },
          {
            'gameId': 'hexa_other',
            'levelNumber': 2,
            'difficulty': 'EASY',
            'version': 1,
            'config': downloadedFitConfig(),
          },
        ]);
        final apiClient = _client(MockClient((_) async => _json(body)));

        // When
        final response =
            await apiClient.fetchCatalog('hexa_fit') as LevelCatalogResponse;

        // Then
        expect(response.levels.map((level) => level.levelNumber), [1]);
        expect(response.levels.single.version, 2);
      },
    );

    test(
      'should_throw_network_unavailable_when_backend_returns_malformed_body',
      () async {
        // Given
        final apiClient = _client(
          MockClient((_) async => _json('{"not":"an array"}')),
        );

        // When / Then
        await expectLater(
          apiClient.fetchCatalog('hexa_fit'),
          throwsA(isA<NetworkUnavailableException>()),
        );
      },
    );

    // Each malformed entry, with the Level Number the client can still read
    // from it (null when the number itself is unreadable).
    final malformedItems = <String, (Object?, int?)>{
      'item_is_not_an_object': ('hexa_fit', null),
      'game_id_is_missing': (
        {'levelNumber': 2, 'version': 1, 'config': <String, Object?>{}},
        2,
      ),
      'level_number_is_missing': (
        {'gameId': 'hexa_fit', 'version': 1, 'config': <String, Object?>{}},
        null,
      ),
      'level_number_is_below_one': (
        {
          'gameId': 'hexa_fit',
          'levelNumber': 0,
          'version': 1,
          'config': <String, Object?>{},
        },
        null,
      ),
      'version_is_not_an_integer': (
        {
          'gameId': 'hexa_fit',
          'levelNumber': 2,
          'version': '1',
          'config': <String, Object?>{},
        },
        2,
      ),
      'config_is_not_an_object': (
        {
          'gameId': 'hexa_fit',
          'levelNumber': 2,
          'version': 1,
          'config': <Object?>[],
        },
        2,
      ),
    };
    for (final MapEntry(key: reason, value: (item, levelNumber))
        in malformedItems.entries) {
      group(reason, () {
        test(
          'should_reject_only_that_entry_and_keep_the_others_when_one_level_envelope_is_malformed',
          () async {
            // Given — a valid level 1 next to one malformed entry
            final apiClient = _client(
              MockClient(
                (_) async => _json(
                  jsonEncode([
                    {
                      'gameId': 'hexa_fit',
                      'levelNumber': 1,
                      'difficulty': 1,
                      'version': 1,
                      'config': <String, Object?>{'figure': <String, Object?>{}},
                    },
                    item,
                  ]),
                  etag: _seedEtag,
                ),
              ),
            );

            // When
            final response =
                await apiClient.fetchCatalog('hexa_fit') as LevelCatalogResponse;

            // Then
            expect(response.levels.map((level) => level.levelNumber), [1]);
            expect(response.rejected, hasLength(1));
            expect(response.rejected.single.levelNumber, levelNumber);
            expect(response.rejected.single.reason, isNotEmpty);
            expect(response.etag, _seedEtag);
          },
        );
      });
    }

    for (final status in [429, 500, 503]) {
      group('HTTP $status', () {
        test('should_throw_network_unavailable_when_backend_is_rate_limited_or_failing', () async {
          // Given
          final apiClient = _client(
            MockClient((_) async => _json('{}', status: status)),
          );

          // When / Then
          await expectLater(
            apiClient.fetchCatalog('hexa_fit'),
            throwsA(isA<NetworkUnavailableException>()),
          );
        });
      });
    }

    for (final status in [400, 422]) {
      group('HTTP $status', () {
        test(
          'should_throw_api_validation_when_backend_rejects_request',
          () async {
            // Given — standard error envelope for an unknown gameId
            final apiClient = _client(
              MockClient(
                (_) async => _json(
                  '{"statusCode":$status,"message":"Unknown gameId"}',
                  status: status,
                ),
              ),
            );

            // When / Then
            await expectLater(
              apiClient.fetchCatalog('hexa_unknown'),
              throwsA(isA<ApiValidationException>()),
            );
          },
        );
      });
    }

    test(
      'should_throw_network_unavailable_when_backend_does_not_answer_in_time',
      () async {
        // Given — a response that never arrives
        final apiClient = HttpLevelCatalogApiClient(
          baseUrl: Uri.parse('http://localhost:3000'),
          client: MockClient((_) => Completer<http.Response>().future),
          timeout: const Duration(milliseconds: 10),
        );

        // When / Then
        await expectLater(
          apiClient.fetchCatalog('hexa_fit'),
          throwsA(isA<NetworkUnavailableException>()),
        );
      },
    );

    test(
      'should_return_empty_level_list_with_etag_when_backend_serves_no_levels',
      () async {
        // Given
        const emptyEtag = 'W/"levels-hexa_fit-0-0"';
        final apiClient = _client(
          MockClient((_) async => _json('[]', etag: emptyEtag)),
        );

        // When
        final response =
            await apiClient.fetchCatalog('hexa_fit') as LevelCatalogResponse;

        // Then
        expect(response.levels, isEmpty);
        expect(response.etag, emptyEtag);
      },
    );

    test(
      'should_throw_network_unavailable_when_api_base_url_is_not_configured',
      () async {
        // Given
        const apiClient = UnconfiguredLevelCatalogApiClient();

        // When / Then
        await expectLater(
          apiClient.fetchCatalog('hexa_fit'),
          throwsA(isA<NetworkUnavailableException>()),
        );
      },
    );
  });
}
