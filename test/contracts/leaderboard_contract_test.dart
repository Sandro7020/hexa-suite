import 'dart:async';
import 'dart:io';

import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/network/http_leaderboard_api_client.dart';
import 'package:hexa/infrastructure/network/unconfigured_leaderboard_api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

String _fixture(String name) =>
    File('test/_support/fixtures/leaderboard/$name').readAsStringSync();

http.Response _json(String body, int status) => http.Response(
  body,
  status,
  headers: const <String, String>{'content-type': 'application/json'},
);

HttpLeaderboardApiClient _clientReturning(
  http.Response response, {
  void Function(http.Request request)? onRequest,
  Duration timeout = const Duration(seconds: 15),
}) {
  return HttpLeaderboardApiClient(
    baseUrl: Uri.parse('http://localhost:3000'),
    client: MockClient((request) async {
      onRequest?.call(request);
      return response;
    }),
    timeout: timeout,
  );
}

void main() {
  group('GET /api/v1/leaderboard HTTP contract', () {
    test('should_send_game_id_limit_and_bearer_header_and_parse_standing_when_signed_in', () async {
      // Given
      late http.Request captured;
      final client = _clientReturning(
        _json(_fixture('get_leaderboard_authenticated_200.json'), 200),
        onRequest: (request) => captured = request,
      );

      // When
      final leaderboard = await client.fetchLeaderboard(
        gameId: 'hexa_lines',
        limit: 50,
        accessToken: 'jwt-ana',
      );

      // Then — request conforms to the backend contract
      expect(captured.method, 'GET');
      expect(captured.url.path, '/api/v1/leaderboard');
      expect(captured.url.queryParameters, <String, String>{
        'gameId': 'hexa_lines',
        'limit': '50',
      });
      expect(captured.headers['authorization'], 'Bearer jwt-ana');
      expect(captured.headers['accept'], contains('application/json'));

      // Then — response maps into a Leaderboard
      expect(leaderboard.entries.map((e) => e.username), [
        'carlos',
        'ana_player',
        'luis',
      ]);
      expect(leaderboard.playerStanding?.rank, 2);
    });

    test('should_send_level_number_and_no_authorization_header_when_guest_queries_a_level', () async {
      // Given
      late http.Request captured;
      final client = _clientReturning(
        _json(_fixture('get_leaderboard_guest_level_200.json'), 200),
        onRequest: (request) => captured = request,
      );

      // When
      final leaderboard = await client.fetchLeaderboard(
        gameId: 'hexa_fit',
        levelNumber: 1,
        limit: 50,
      );

      // Then
      expect(captured.url.queryParameters, <String, String>{
        'gameId': 'hexa_fit',
        'levelNumber': '1',
        'limit': '50',
      });
      expect(captured.headers.containsKey('authorization'), isFalse);
      expect(leaderboard.levelNumber, 1);
      expect(leaderboard.playerStanding, isNull);
    });

    test(
      'should_throw_validation_exception_when_backend_returns_400',
      () async {
        // Given
        final client = _clientReturning(
          _json(_fixture('get_leaderboard_error_400.json'), 400),
        );

        // When
        final attempt = client.fetchLeaderboard(
          gameId: 'hexa_lines',
          levelNumber: 1,
          limit: 50,
        );

        // Then
        await expectLater(attempt, throwsA(isA<ApiValidationException>()));
      },
    );

    test('should_throw_session_expired_when_backend_returns_401', () async {
      // Given
      final client = _clientReturning(
        _json(_fixture('get_leaderboard_error_401.json'), 401),
      );

      // When
      final attempt = client.fetchLeaderboard(
        gameId: 'hexa_lines',
        limit: 50,
        accessToken: 'expired',
      );

      // Then
      await expectLater(attempt, throwsA(isA<SessionExpiredException>()));
    });

    test('should_throw_network_unavailable_when_backend_returns_503', () async {
      // Given
      final client = _clientReturning(_json('{"statusCode":503}', 503));

      // When
      final attempt = client.fetchLeaderboard(gameId: 'hexa_lines', limit: 50);

      // Then
      await expectLater(attempt, throwsA(isA<NetworkUnavailableException>()));
    });

    test(
      'should_throw_network_unavailable_when_200_body_is_malformed',
      () async {
        // Given
        final client = _clientReturning(_json('not-json', 200));

        // When
        final attempt = client.fetchLeaderboard(
          gameId: 'hexa_lines',
          limit: 50,
        );

        // Then
        await expectLater(attempt, throwsA(isA<NetworkUnavailableException>()));
      },
    );

    test('should_throw_network_unavailable_when_request_times_out', () async {
      // Given
      final client = HttpLeaderboardApiClient(
        baseUrl: Uri.parse('http://localhost:3000'),
        client: MockClient((_) => Completer<http.Response>().future),
        timeout: const Duration(milliseconds: 10),
      );

      // When
      final attempt = client.fetchLeaderboard(gameId: 'hexa_lines', limit: 50);

      // Then
      await expectLater(attempt, throwsA(isA<NetworkUnavailableException>()));
    });

    test(
      'should_throw_network_unavailable_when_backend_url_is_not_configured',
      () async {
        // Given
        const client = UnconfiguredLeaderboardApiClient();

        // When
        final attempt = client.fetchLeaderboard(
          gameId: 'hexa_lines',
          limit: 50,
        );

        // Then
        await expectLater(attempt, throwsA(isA<NetworkUnavailableException>()));
      },
    );
  });
}
