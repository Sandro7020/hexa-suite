import 'dart:convert';
import 'dart:io';

import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/network/http_progress_sync_api_client.dart';
import 'package:hexa/infrastructure/network/unconfigured_progress_sync_api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

String _loadFixture(String fileName) =>
    File('test/_support/fixtures/progress/$fileName').readAsStringSync();

void main() {
  group('GET /api/v1/progress and PUT /api/v1/progress/{gameId} HTTP contract', () {
    test(
      'should_send_bearer_header_and_parse_progress_items_when_get_progress_returns_200',
      () async {
        // Given
        late http.Request capturedRequest;
        final mockClient = MockClient((request) async {
          capturedRequest = request;
          return http.Response(
            _loadFixture('get_progress_success_200.json'),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        });
        final apiClient = HttpProgressSyncApiClient(
          baseUrl: Uri.parse('http://localhost:3000'),
          client: mockClient,
        );

        // When
        final remote = await apiClient.fetchProgress(
          accessToken: 'jwt-player-token',
        );

        // Then — Request conforms to contract
        expect(capturedRequest.method, equals('GET'));
        expect(
          capturedRequest.url,
          equals(Uri.parse('http://localhost:3000/api/v1/progress')),
        );
        expect(
          capturedRequest.headers['authorization'],
          equals('Bearer jwt-player-token'),
        );
        expect(capturedRequest.headers['accept'], contains('application/json'));

        // Then — Response maps into domain Progress per gameId
        expect(
          remote['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 3250)),
        );
        expect(
          remote['hexa_fit'],
          equals(
            Progress(
              gameId: 'hexa_fit',
              bestScore: 450,
              levelRecords: const <String, LevelRecord>{
                'hexa_fit_01': LevelRecord(
                  stars: 3,
                  bestScore: 450,
                  bestMoves: 5,
                  bestElapsed: Duration(milliseconds: 19500),
                ),
              },
            ),
          ),
        );
      },
    );

    test(
      'should_send_bearer_header_and_sync_progress_body_to_game_id_path_when_put_progress_returns_200',
      () async {
        // Given
        late http.Request capturedRequest;
        final mockClient = MockClient((request) async {
          capturedRequest = request;
          return http.Response(
            _loadFixture('put_progress_success_200.json'),
            200,
            headers: const <String, String>{'content-type': 'application/json'},
          );
        });
        final apiClient = HttpProgressSyncApiClient(
          baseUrl: Uri.parse('http://localhost:3000'),
          client: mockClient,
        );
        final payload = Progress(
          gameId: 'hexa_fit',
          bestScore: 500,
          levelRecords: const <String, LevelRecord>{
            'hexa_fit_01': LevelRecord(
              stars: 3,
              bestScore: 500,
              bestMoves: 5,
              bestElapsed: Duration(milliseconds: 18000),
            ),
          },
        );

        // When
        final merged = await apiClient.upsertProgress(
          accessToken: 'jwt-player-token',
          progress: payload,
        );

        // Then — Request conforms to contract (`gameId` in URL path, array `levelRecords`)
        expect(capturedRequest.method, equals('PUT'));
        expect(
          capturedRequest.url,
          equals(Uri.parse('http://localhost:3000/api/v1/progress/hexa_fit')),
        );
        expect(
          capturedRequest.headers['authorization'],
          equals('Bearer jwt-player-token'),
        );
        expect(
          capturedRequest.headers['content-type'],
          contains('application/json'),
        );
        expect(
          jsonDecode(capturedRequest.body),
          equals(const <String, Object?>{
            'bestScore': 500,
            'levelRecords': <Object?>[
              <String, Object?>{
                'levelNumber': 1,
                'stars': 3,
                'bestScore': 500,
                'fewestMoves': 5,
                'shortestTimeMs': 18000,
              },
            ],
          }),
        );

        // Then — Canonical server-merged Progress returned
        expect(
          merged,
          equals(
            Progress(
              gameId: 'hexa_fit',
              bestScore: 520,
              levelRecords: const <String, LevelRecord>{
                'hexa_fit_01': LevelRecord(
                  stars: 3,
                  bestScore: 520,
                  bestMoves: 4,
                  bestElapsed: Duration(milliseconds: 17200),
                ),
              },
            ),
          ),
        );
      },
    );

    test(
      'should_omit_level_records_when_putting_endless_variant_progress',
      () async {
        // Given
        late http.Request capturedRequest;
        final mockClient = MockClient((request) async {
          capturedRequest = request;
          return http.Response(
            jsonEncode(const <String, Object?>{
              'userId': 'u-1',
              'gameId': 'hexa_lines',
              'bestScore': 2400,
              'achievedAt': '2026-12-08T11:00:00.000Z',
              'updatedAt': '2026-12-08T11:00:00.000Z',
              'levelRecords': <Object?>[],
            }),
            200,
            headers: const <String, String>{'content-type': 'application/json'},
          );
        });
        final apiClient = HttpProgressSyncApiClient(
          baseUrl: Uri.parse('http://localhost:3000'),
          client: mockClient,
        );

        // When
        final merged = await apiClient.upsertProgress(
          accessToken: 'jwt-player-token',
          progress: Progress.highScore('hexa_lines', 2400),
        );

        // Then
        expect(
          capturedRequest.url,
          equals(Uri.parse('http://localhost:3000/api/v1/progress/hexa_lines')),
        );
        expect(
          jsonDecode(capturedRequest.body),
          equals(const <String, Object?>{'bestScore': 2400}),
        );
        expect(merged, equals(Progress.highScore('hexa_lines', 2400)));
      },
    );

    test(
      'should_omit_local_metrics_from_http_put_body_when_upserting_hexa_merge_progress_with_metrics',
      () async {
        // Given
        late http.Request capturedRequest;
        final mockClient = MockClient((request) async {
          capturedRequest = request;
          return http.Response(
            jsonEncode(const <String, Object?>{
              'userId': 'u-1',
              'gameId': 'hexa_merge',
              'bestScore': 32000,
              'achievedAt': '2026-12-15T11:00:00.000Z',
              'updatedAt': '2026-12-15T11:00:00.000Z',
              'levelRecords': <Object?>[],
            }),
            200,
            headers: const <String, String>{'content-type': 'application/json'},
          );
        });
        final apiClient = HttpProgressSyncApiClient(
          baseUrl: Uri.parse('http://localhost:3000'),
          client: mockClient,
        );
        final localWithMetrics = Progress(
          gameId: 'hexa_merge',
          bestScore: 32000,
          metrics: const <String, int>{'highest_tile': 8192},
        );

        // When
        final serverReturned = await apiClient.upsertProgress(
          accessToken: 'jwt-player-token',
          progress: localWithMetrics,
        );

        // Then — HTTP PUT body conforms to current REST contract without metrics
        expect(
          capturedRequest.url,
          equals(Uri.parse('http://localhost:3000/api/v1/progress/hexa_merge')),
        );
        expect(
          jsonDecode(capturedRequest.body),
          equals(const <String, Object?>{'bestScore': 32000}),
        );
        expect(serverReturned, equals(Progress.highScore('hexa_merge', 32000)));
        // Merging server response back into local Progress preserves local metrics
        expect(
          localWithMetrics.merge(serverReturned).metrics,
          equals(const <String, int>{'highest_tile': 8192}),
        );
      },
    );

    test(
      'should_throw_api_validation_exception_when_put_progress_returns_400_for_invalid_game_id',
      () async {
        // Given — Server rejects unknown gameId per AC-016-2
        final mockClient = MockClient(
          (_) async => http.Response(
            _loadFixture('progress_error_400_game_id.json'),
            400,
          ),
        );
        final apiClient = HttpProgressSyncApiClient(
          baseUrl: Uri.parse('http://localhost:3000'),
          client: mockClient,
        );

        // When & Then
        await expectLater(
          () => apiClient.upsertProgress(
            accessToken: 'jwt-player-token',
            progress: Progress.highScore('invalid_game', 100),
          ),
          throwsA(
            isA<ApiValidationException>().having(
              (e) => e.message,
              'validation message',
              contains('Unsupported gameId'),
            ),
          ),
        );
      },
    );

    test(
      'should_throw_session_expired_exception_when_get_or_put_progress_returns_401',
      () async {
        // Given
        final mockClient = MockClient(
          (_) async =>
              http.Response(_loadFixture('progress_error_401.json'), 401),
        );
        final apiClient = HttpProgressSyncApiClient(
          baseUrl: Uri.parse('https://api.hexasuite.test'),
          client: mockClient,
        );

        // When & Then
        await expectLater(
          () => apiClient.fetchProgress(accessToken: 'jwt-expired'),
          throwsA(isA<SessionExpiredException>()),
        );
        await expectLater(
          () => apiClient.upsertProgress(
            accessToken: 'jwt-expired',
            progress: Progress.highScore('hexa_lines', 900),
          ),
          throwsA(isA<SessionExpiredException>()),
        );
      },
    );

    test(
      'should_throw_network_unavailable_when_server_returns_5xx_malformed_body_or_transport_error',
      () async {
        // Given
        final serverErrorClient = HttpProgressSyncApiClient(
          baseUrl: Uri.parse('https://api.hexasuite.test'),
          client: MockClient((_) async => http.Response('Service down', 503)),
        );
        final malformedClient = HttpProgressSyncApiClient(
          baseUrl: Uri.parse('https://api.hexasuite.test'),
          client: MockClient((_) async => http.Response('{"broken":true}', 200)),
        );
        final transportErrorClient = HttpProgressSyncApiClient(
          baseUrl: Uri.parse('https://api.hexasuite.test'),
          client: MockClient(
            (_) async => throw http.ClientException('Connection reset'),
          ),
        );

        // When & Then
        await expectLater(
          () => serverErrorClient.fetchProgress(accessToken: 'jwt'),
          throwsA(isA<NetworkUnavailableException>()),
        );
        await expectLater(
          () => malformedClient.fetchProgress(accessToken: 'jwt'),
          throwsA(isA<NetworkUnavailableException>()),
        );
        await expectLater(
          () => malformedClient.upsertProgress(
            accessToken: 'jwt',
            progress: Progress.highScore('hexa_lines', 100),
          ),
          throwsA(isA<NetworkUnavailableException>()),
        );
        await expectLater(
          () => transportErrorClient.upsertProgress(
            accessToken: 'jwt',
            progress: Progress.highScore('hexa_lines', 100),
          ),
          throwsA(isA<NetworkUnavailableException>()),
        );
      },
    );

    test(
      'should_throw_network_unavailable_when_using_unconfigured_progress_sync_api_client',
      () async {
        // Given
        const apiClient = UnconfiguredProgressSyncApiClient();

        // When & Then
        await expectLater(
          () => apiClient.fetchProgress(accessToken: 'jwt'),
          throwsA(isA<NetworkUnavailableException>()),
        );
        await expectLater(
          () => apiClient.upsertProgress(
            accessToken: 'jwt',
            progress: Progress.highScore('hexa_lines', 100),
          ),
          throwsA(isA<NetworkUnavailableException>()),
        );
      },
    );
  });
}
