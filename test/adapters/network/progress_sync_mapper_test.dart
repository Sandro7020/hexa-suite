import 'dart:convert';

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

void main() {
  group('ProgressSyncMapper and ProgressListResponseDto', () {
    const mapper = ProgressSyncMapper();

    test(
      'should_encode_level_based_progress_upsert_as_sync_progress_request_dto_when_encoding_domain_progress',
      () {
        // Given — includes a completed level, an uncompleted 0-star record, and 0 moves
        final progress = Progress(
          gameId: 'hexa_fit',
          bestScore: 450,
          levelRecords: const <String, LevelRecord>{
            'hexa_fit_02': LevelRecord(
              stars: 2,
              bestScore: 300,
              bestMoves: 0,
              bestElapsed: Duration(seconds: 25),
            ),
            'hexa_fit_01': LevelRecord(
              stars: 3,
              bestScore: 450,
              bestMoves: 5,
              bestElapsed: Duration(seconds: 19),
            ),
            'hexa_fit_03': LevelRecord(
              stars: 0,
              bestScore: 0,
              bestMoves: 0,
              bestElapsed: Duration.zero,
            ),
          },
        );

        // When
        final json = mapper.encodeUpsertRequest(progress);

        // Then — no gameId in body, sorted by levelNumber, stars < 1 skipped, bestMoves < 1 -> null
        expect(
          json,
          equals(const <String, Object?>{
            'bestScore': 450,
            'levelRecords': <Object?>[
              <String, Object?>{
                'levelNumber': 1,
                'stars': 3,
                'bestScore': 450,
                'fewestMoves': 5,
                'shortestTimeMs': 19000,
              },
              <String, Object?>{
                'levelNumber': 2,
                'stars': 2,
                'bestScore': 300,
                'fewestMoves': null,
                'shortestTimeMs': 25000,
              },
            ],
          }),
        );
      },
    );

    test(
      'should_omit_level_records_when_encoding_endless_variant_progress',
      () {
        // Given
        final progress = Progress.highScore('hexa_lines', 1800);

        // When
        final json = mapper.encodeUpsertRequest(progress);

        // Then
        expect(json, equals(const <String, Object?>{'bestScore': 1800}));
        expect(json.containsKey('levelRecords'), isFalse);
        expect(json.containsKey('gameId'), isFalse);
      },
    );

    test(
      'should_omit_local_metrics_from_upsert_request_when_encoding_progress_with_metrics',
      () {
        // Given — Local hexa_merge Progress with monotonic highest_tile metric
        final progress = Progress(
          gameId: 'hexa_merge',
          bestScore: 16384,
          metrics: const <String, int>{'highest_tile': 8192},
        );

        // When
        final json = mapper.encodeUpsertRequest(progress);

        // Then — REST payload keeps current SyncProgressRequestDto shape without metrics
        expect(json, equals(const <String, Object?>{'bestScore': 16384}));
        expect(json.containsKey('metrics'), isFalse);
        expect(json.containsKey('highestTile'), isFalse);
        expect(json.containsKey('levelRecords'), isFalse);
      },
    );

    test(
      'should_decode_progress_list_items_and_merge_duplicates_monotonically_when_decoding_fetch_response',
      () {
        // Given — Server returns multiple variants plus duplicate gameId and nullable stats
        final body = jsonEncode(const <String, Object?>{
          'items': <Object?>[
            <String, Object?>{
              'userId': 'u-1',
              'gameId': 'hexa_lines',
              'bestScore': 1800,
              'achievedAt': '2026-12-08T10:00:00Z',
              'updatedAt': '2026-12-08T10:00:00Z',
              'levelRecords': <Object?>[],
            },
            <String, Object?>{
              'userId': 'u-1',
              'gameId': 'hexa_lines',
              'bestScore': 2500,
              'achievedAt': '2026-12-08T10:05:00Z',
              'updatedAt': '2026-12-08T10:05:00Z',
              'levelRecords': <Object?>[],
            },
            <String, Object?>{
              'userId': 'u-1',
              'gameId': 'hexa_fit',
              'bestScore': 300,
              'achievedAt': '2026-12-08T10:10:00Z',
              'updatedAt': '2026-12-08T10:10:00Z',
              'levelRecords': <Object?>[
                <String, Object?>{
                  'levelNumber': 1,
                  'stars': 2,
                  'bestScore': 300,
                  'fewestMoves': 7,
                  'shortestTimeMs': 31000,
                  'achievedAt': '2026-12-08T10:10:00Z',
                },
                <String, Object?>{
                  'levelNumber': 10,
                  'stars': 1,
                  'bestScore': 150,
                  'fewestMoves': null,
                  'shortestTimeMs': null,
                  'achievedAt': null,
                },
              ],
            },
          ],
        });

        // When
        final result = mapper.decodeFetchResponse(body);

        // Then
        expect(result.keys, unorderedEquals(<String>['hexa_lines', 'hexa_fit']));
        expect(
          result['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 2500)),
        );
        expect(
          result['hexa_fit'],
          equals(
            Progress(
              gameId: 'hexa_fit',
              bestScore: 300,
              levelRecords: const <String, LevelRecord>{
                'hexa_fit_01': LevelRecord(
                  stars: 2,
                  bestScore: 300,
                  bestMoves: 7,
                  bestElapsed: Duration(seconds: 31),
                ),
                'hexa_fit_10': LevelRecord(
                  stars: 1,
                  bestScore: 150,
                  bestMoves: 0,
                  bestElapsed: Duration.zero,
                ),
              },
            ),
          ),
        );
      },
    );

    test(
      'should_decode_single_player_progress_response_dto_when_decoding_upsert_response',
      () {
        // Given
        final body = jsonEncode(const <String, Object?>{
          'userId': 'u-1',
          'gameId': 'hexa_merge',
          'bestScore': 4096,
          'achievedAt': '2026-12-08T11:30:00Z',
          'updatedAt': '2026-12-08T11:30:00Z',
          'levelRecords': <Object?>[],
        });

        // When
        final progress = mapper.decodeUpsertResponse(body);

        // Then
        expect(progress, equals(Progress.highScore('hexa_merge', 4096)));
      },
    );

    test(
      'should_throw_format_exception_when_progress_sync_response_is_malformed',
      () {
        // Given / When / Then
        expect(
          () => mapper.decodeFetchResponse('{"wrong":true}'),
          throwsA(isA<FormatException>()),
        );
        expect(
          () => mapper.decodeFetchResponse('{"items":[{"gameId":123}]}'),
          throwsA(isA<FormatException>()),
        );
        expect(
          () => mapper.decodeUpsertResponse('{"gameId":"","bestScore":10}'),
          throwsA(isA<FormatException>()),
        );
        expect(
          () => mapper.decodeUpsertResponse(
            '{"gameId":"hexa_fit","bestScore":10,"levelRecords":{}}',
          ),
          throwsA(isA<FormatException>()),
        );
        expect(
          () => mapper.decodeUpsertResponse('not-json'),
          throwsA(isA<FormatException>()),
        );
      },
    );

    test(
      'should_map_progress_sync_http_errors_to_typed_exceptions_when_server_returns_error_status',
      () {
        // Given / When / Then — 401 -> SessionExpiredException
        final expired = ProgressSyncErrorMapper.mapError(
          statusCode: 401,
          body:
              '{"statusCode":401,"code":"UNAUTHORIZED","message":"Token expired"}',
        );
        expect(expired, isA<SessionExpiredException>());

        // 400 -> ApiValidationException combining ErrorEnvelopeDto details
        final validation = ProgressSyncErrorMapper.mapError(
          statusCode: 400,
          body:
              '{"statusCode":400,"code":"VALIDATION_ERROR","message":"Unsupported gameId","details":["gameId must be valid"]}',
        );
        expect(
          validation,
          isA<ApiValidationException>().having(
            (e) => e.message,
            'message',
            contains('gameId must be valid'),
          ),
        );

        // 429 & 503 -> NetworkUnavailableException
        final rateLimited = ProgressSyncErrorMapper.mapError(
          statusCode: 429,
          body: '{"statusCode":429,"code":"RATE_LIMITED","message":"Slow down"}',
        );
        final unavailable = ProgressSyncErrorMapper.mapError(
          statusCode: 503,
          body: 'Service unavailable',
        );
        expect(rateLimited, isA<NetworkUnavailableException>());
        expect(unavailable, isA<NetworkUnavailableException>());
      },
    );
  });
}
