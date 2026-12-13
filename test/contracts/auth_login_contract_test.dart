import 'dart:convert';
import 'dart:io';

import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/network/api_config.dart';
import 'package:hexa/infrastructure/network/http_auth_api_client.dart';
import 'package:hexa/infrastructure/network/unconfigured_auth_api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

String _loadFixture(String fileName) =>
    File('test/_support/fixtures/auth/$fileName').readAsStringSync();

void main() {
  final fixedNow = DateTime.utc(2026, 12, 9, 11, 0, 0);

  group('POST /api/v1/auth/login and /api/v1/auth/logout HTTP contract', () {
    test(
      'should_post_login_payload_and_parse_player_session_when_server_returns_200',
      () async {
        // Given
        late http.Request capturedRequest;
        final mockClient = MockClient((request) async {
          capturedRequest = request;
          return http.Response(
            _loadFixture('login_success_player.json'),
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        });
        final apiClient = HttpAuthApiClient(
          baseUrl: Uri.parse('http://localhost:3000'),
          client: mockClient,
          now: () => fixedNow,
        );

        // When
        final session = await apiClient.login(
          identifier: 'alice@example.com',
          password: 'password123',
        );

        // Then — Request conforms to contract
        expect(capturedRequest.method, equals('POST'));
        expect(
          capturedRequest.url,
          equals(Uri.parse('http://localhost:3000/api/v1/auth/login')),
        );
        expect(
          capturedRequest.headers['content-type'],
          contains('application/json'),
        );
        expect(
          jsonDecode(capturedRequest.body),
          equals(const <String, Object?>{
            'identifier': 'alice@example.com',
            'password': 'password123',
          }),
        );

        // Then — Response maps to application AuthSession
        expect(
          session,
          equals(
            AuthSession(
              accessToken: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.player.signature',
              expiresAt: DateTime.utc(2026, 12, 9, 12, 0, 0),
              account: const Account(
                id: 'acc_player_01',
                username: 'AliceHex',
                email: 'alice@example.com',
                role: AccountRole.player,
              ),
            ),
          ),
        );
      },
    );

    test(
      'should_parse_admin_role_and_expires_in_seconds_when_server_returns_admin_200',
      () async {
        // Given
        final mockClient = MockClient(
          (_) async => http.Response(
            _loadFixture('login_success_admin.json'),
            200,
            headers: const <String, String>{'content-type': 'application/json'},
          ),
        );
        final apiClient = HttpAuthApiClient(
          baseUrl: Uri.parse('http://localhost:3000'),
          client: mockClient,
          now: () => fixedNow,
        );

        // When
        final session = await apiClient.login(
          identifier: 'HexAdmin',
          password: 'admin-password',
        );

        // Then
        expect(session.expiresAt, equals(DateTime.utc(2026, 12, 9, 13, 0, 0)));
        expect(session.account.role, equals(AccountRole.admin));
        expect(session.account.username, equals('HexAdmin'));
      },
    );

    test(
      'should_resolve_base_url_with_path_prefix_and_trailing_slash_when_posting_login',
      () async {
        // Given
        Uri? requestedUri;
        final mockClient = MockClient((request) async {
          requestedUri = request.url;
          return http.Response(_loadFixture('login_success_player.json'), 200);
        });
        final apiClient = HttpAuthApiClient(
          baseUrl: Uri.parse('https://api.hexasuite.test/proxy/'),
          client: mockClient,
          now: () => fixedNow,
        );

        // When
        await apiClient.login(
          identifier: 'AliceHex',
          password: 'password123',
        );

        // Then
        expect(
          requestedUri,
          equals(
            Uri.parse('https://api.hexasuite.test/proxy/api/v1/auth/login'),
          ),
        );
      },
    );

    test(
      'should_post_logout_with_bearer_header_when_signing_out',
      () async {
        // Given
        late http.Request capturedRequest;
        final mockClient = MockClient((request) async {
          capturedRequest = request;
          return http.Response(
            _loadFixture('logout_success_200.json'),
            200,
            headers: const <String, String>{'content-type': 'application/json'},
          );
        });
        final apiClient = HttpAuthApiClient(
          baseUrl: Uri.parse('http://localhost:3000'),
          client: mockClient,
        );

        // When
        await apiClient.logout(accessToken: 'jwt-player-token');

        // Then
        expect(capturedRequest.method, equals('POST'));
        expect(
          capturedRequest.url,
          equals(Uri.parse('http://localhost:3000/api/v1/auth/logout')),
        );
        expect(
          capturedRequest.headers['authorization'],
          equals('Bearer jwt-player-token'),
        );
      },
    );

    test(
      'should_throw_session_expired_when_logout_returns_401',
      () async {
        // Given
        final apiClient = HttpAuthApiClient(
          baseUrl: Uri.parse('http://localhost:3000'),
          client: MockClient(
            (_) async => http.Response(
              '{"statusCode":401,"code":"UNAUTHORIZED","message":"Expired"}',
              401,
            ),
          ),
        );

        // When & Then
        await expectLater(
          () => apiClient.logout(accessToken: 'jwt-expired'),
          throwsA(isA<SessionExpiredException>()),
        );
      },
    );

    test(
      'should_throw_invalid_credentials_when_server_returns_401',
      () async {
        // Given
        final mockClient = MockClient(
          (_) async => http.Response(_loadFixture('login_error_401.json'), 401),
        );
        final apiClient = HttpAuthApiClient(
          baseUrl: Uri.parse('http://localhost:3000'),
          client: mockClient,
        );

        // When & Then
        await expectLater(
          () => apiClient.login(
            identifier: 'alice@example.com',
            password: 'wrong-password',
          ),
          throwsA(isA<InvalidCredentialsException>()),
        );
      },
    );

    test(
      'should_throw_api_validation_exception_when_server_returns_400',
      () async {
        // Given
        final mockClient = MockClient(
          (_) async => http.Response(_loadFixture('login_error_400.json'), 400),
        );
        final apiClient = HttpAuthApiClient(
          baseUrl: Uri.parse('http://localhost:3000'),
          client: mockClient,
        );

        // When & Then
        await expectLater(
          () => apiClient.login(identifier: '', password: ''),
          throwsA(
            isA<ApiValidationException>().having(
              (e) => e.message,
              'combined validation message',
              contains('identifier should not be empty'),
            ),
          ),
        );
      },
    );

    test(
      'should_throw_network_unavailable_when_server_returns_429_5xx_or_malformed_200_body',
      () async {
        // Given — 429 rate-limited, 503 backend failure, and malformed 200
        final rateLimitClient = HttpAuthApiClient(
          baseUrl: Uri.parse('http://localhost:3000'),
          client: MockClient(
            (_) async => http.Response(
              '{"statusCode":429,"code":"RATE_LIMITED","message":"Too many requests"}',
              429,
            ),
          ),
        );
        final serverErrorClient = HttpAuthApiClient(
          baseUrl: Uri.parse('http://localhost:3000'),
          client: MockClient((_) async => http.Response('Service down', 503)),
        );
        final malformedClient = HttpAuthApiClient(
          baseUrl: Uri.parse('http://localhost:3000'),
          client: MockClient((_) async => http.Response('{"broken":true}', 200)),
        );

        // When & Then
        await expectLater(
          () => rateLimitClient.login(
            identifier: 'AliceHex',
            password: 'password123',
          ),
          throwsA(isA<NetworkUnavailableException>()),
        );
        await expectLater(
          () => serverErrorClient.login(
            identifier: 'AliceHex',
            password: 'password123',
          ),
          throwsA(isA<NetworkUnavailableException>()),
        );
        await expectLater(
          () => malformedClient.login(
            identifier: 'AliceHex',
            password: 'password123',
          ),
          throwsA(isA<NetworkUnavailableException>()),
        );
      },
    );

    test(
      'should_throw_network_unavailable_when_http_transport_throws_client_exception',
      () async {
        // Given
        final mockClient = MockClient(
          (_) async => throw http.ClientException('Connection refused'),
        );
        final apiClient = HttpAuthApiClient(
          baseUrl: Uri.parse('https://api.hexasuite.test'),
          client: mockClient,
        );

        // When & Then
        await expectLater(
          () => apiClient.login(
            identifier: 'AliceHex',
            password: 'password123',
          ),
          throwsA(isA<NetworkUnavailableException>()),
        );
      },
    );

    test(
      'should_throw_network_unavailable_when_using_unconfigured_auth_api_client',
      () async {
        // Given
        const apiClient = UnconfiguredAuthApiClient();

        // When & Then
        await expectLater(
          () => apiClient.login(
            identifier: 'AliceHex',
            password: 'password123',
          ),
          throwsA(isA<NetworkUnavailableException>()),
        );
      },
    );

    test(
      'should_parse_valid_http_base_url_and_return_null_for_empty_or_invalid_url_when_reading_api_config',
      () {
        // Given & When & Then
        expect(parseApiBaseUrl(''), isNull);
        expect(parseApiBaseUrl('   '), isNull);
        expect(parseApiBaseUrl('not-a-url'), isNull);
        expect(parseApiBaseUrl('ftp://invalid.scheme'), isNull);
        expect(
          parseApiBaseUrl('  https://api.hexasuite.test/v1/  '),
          equals(Uri.parse('https://api.hexasuite.test/v1')),
        );
        expect(
          parseApiBaseUrl('http://localhost:3000'),
          equals(Uri.parse('http://localhost:3000')),
        );
      },
    );
  });
}
