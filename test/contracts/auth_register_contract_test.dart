import 'dart:convert';
import 'dart:io';

import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/network/http_auth_api_client.dart';
import 'package:hexa/infrastructure/network/unconfigured_auth_api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

String _loadFixture(String fileName) =>
    File('test/_support/fixtures/auth/$fileName').readAsStringSync();

void main() {
  final fixedNow = DateTime.utc(2026, 12, 10, 17, 30, 0);

  group('POST /api/v1/auth/register HTTP contract', () {
    test(
      'should_post_register_payload_and_parse_session_when_server_returns_201',
      () async {
        // Given
        late http.Request capturedRequest;
        final mockClient = MockClient((request) async {
          capturedRequest = request;
          return http.Response(
            _loadFixture('register_success_201.json'),
            201,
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
        final session = await apiClient.register(
          username: 'NovaHex',
          email: 'nova@example.com',
          password: 'secure-password',
        );

        // Then — Request conforms to contract
        expect(capturedRequest.method, equals('POST'));
        expect(
          capturedRequest.url,
          equals(Uri.parse('http://localhost:3000/api/v1/auth/register')),
        );
        expect(
          capturedRequest.headers['content-type'],
          contains('application/json'),
        );
        expect(
          jsonDecode(capturedRequest.body),
          equals(const <String, Object?>{
            'username': 'NovaHex',
            'email': 'nova@example.com',
            'password': 'secure-password',
          }),
        );

        // Then — Response maps to application AuthSession
        expect(
          session,
          equals(
            AuthSession(
              accessToken:
                  'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.newplayer.signature',
              expiresAt: DateTime.utc(2026, 12, 10, 18, 30, 0),
              account: const Account(
                id: 'acc_new_01',
                username: 'NovaHex',
                email: 'nova@example.com',
                role: AccountRole.player,
              ),
            ),
          ),
        );
      },
    );

    test(
      'should_resolve_base_url_with_path_prefix_and_trailing_slash_when_posting_register',
      () async {
        // Given
        Uri? requestedUri;
        final mockClient = MockClient((request) async {
          requestedUri = request.url;
          return http.Response(_loadFixture('register_success_201.json'), 201);
        });
        final apiClient = HttpAuthApiClient(
          baseUrl: Uri.parse('https://api.hexasuite.test/proxy/'),
          client: mockClient,
          now: () => fixedNow,
        );

        // When
        await apiClient.register(
          username: 'NovaHex',
          email: 'nova@example.com',
          password: 'secure-password',
        );

        // Then
        expect(
          requestedUri,
          equals(
            Uri.parse('https://api.hexasuite.test/proxy/api/v1/auth/register'),
          ),
        );
      },
    );

    test(
      'should_throw_api_validation_exception_when_server_returns_400_on_register',
      () async {
        // Given
        final mockClient = MockClient(
          (_) async =>
              http.Response(_loadFixture('register_error_400.json'), 400),
        );
        final apiClient = HttpAuthApiClient(
          baseUrl: Uri.parse('http://localhost:3000'),
          client: mockClient,
        );

        // When & Then
        await expectLater(
          () => apiClient.register(
            username: 'NovaHex',
            email: 'bad-email',
            password: 'short',
          ),
          throwsA(
            isA<ApiValidationException>()
                .having(
                  (e) => e.message,
                  'combined validation message',
                  contains('email must be an email'),
                )
                .having(
                  (e) => e.message,
                  'password validation detail',
                  contains('password must be longer than or equal to 8 characters'),
                ),
          ),
        );
      },
    );

    test(
      'should_throw_duplicate_account_without_coupling_to_error_messages_when_server_returns_409',
      () async {
        // Given
        final emailConflictClient = HttpAuthApiClient(
          baseUrl: Uri.parse('http://localhost:3000'),
          client: MockClient(
            (_) async =>
                http.Response(_loadFixture('register_error_409.json'), 409),
          ),
        );
        final usernameConflictClient = HttpAuthApiClient(
          baseUrl: Uri.parse('http://localhost:3000'),
          client: MockClient(
            (_) async => http.Response(
              _loadFixture('register_error_409_username.json'),
              409,
            ),
          ),
        );
        final genericConflictClient = HttpAuthApiClient(
          baseUrl: Uri.parse('http://localhost:3000'),
          client: MockClient(
            (_) async => http.Response(
              _loadFixture('register_error_409_generic.json'),
              409,
            ),
          ),
        );

        // When & Then — backend uses closed DUPLICATE_ACCOUNT code without `field`
        await expectLater(
          () => emailConflictClient.register(
            username: 'NovaHex',
            email: 'alice@example.com',
            password: 'secure-password',
          ),
          throwsA(
            isA<DuplicateAccountException>().having(
              (e) => e.field,
              'conflicted field',
              isNull,
            ),
          ),
        );
        await expectLater(
          () => usernameConflictClient.register(
            username: 'AliceHex',
            email: 'nova@example.com',
            password: 'secure-password',
          ),
          throwsA(
            isA<DuplicateAccountException>().having(
              (e) => e.field,
              'conflicted field',
              isNull,
            ),
          ),
        );
        await expectLater(
          () => genericConflictClient.register(
            username: 'AliceHex',
            email: 'alice@example.com',
            password: 'secure-password',
          ),
          throwsA(
            isA<DuplicateAccountException>().having(
              (e) => e.field,
              'conflicted field',
              isNull,
            ),
          ),
        );
      },
    );

    test(
      'should_throw_network_unavailable_when_server_returns_5xx_or_malformed_201_body',
      () async {
        // Given
        final serverErrorClient = HttpAuthApiClient(
          baseUrl: Uri.parse('https://api.hexasuite.test'),
          client: MockClient((_) async => http.Response('Service down', 503)),
        );
        final malformedClient = HttpAuthApiClient(
          baseUrl: Uri.parse('https://api.hexasuite.test'),
          client: MockClient((_) async => http.Response('{"broken":true}', 201)),
        );

        // When & Then
        await expectLater(
          () => serverErrorClient.register(
            username: 'NovaHex',
            email: 'nova@example.com',
            password: 'secure-password',
          ),
          throwsA(isA<NetworkUnavailableException>()),
        );
        await expectLater(
          () => malformedClient.register(
            username: 'NovaHex',
            email: 'nova@example.com',
            password: 'secure-password',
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
          () => apiClient.register(
            username: 'NovaHex',
            email: 'nova@example.com',
            password: 'secure-password',
          ),
          throwsA(isA<NetworkUnavailableException>()),
        );
      },
    );

    test(
      'should_throw_network_unavailable_when_registering_with_unconfigured_auth_api_client',
      () async {
        // Given
        const apiClient = UnconfiguredAuthApiClient();

        // When & Then
        await expectLater(
          () => apiClient.register(
            username: 'NovaHex',
            email: 'nova@example.com',
            password: 'secure-password',
          ),
          throwsA(isA<NetworkUnavailableException>()),
        );
      },
    );
  });
}
