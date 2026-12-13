import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:test/test.dart';

void main() {
  group('Auth network DTOs and error mapper', () {
    test(
      'should_serialize_login_request_dto_and_redact_password_when_converted_to_json_and_string',
      () {
        // Given
        const dto = LoginRequestDto(
          identifier: 'alice@example.com',
          password: 'my-secret-password',
        );

        // When
        final json = dto.toJson();
        final rendered = dto.toString();

        // Then
        expect(
          json,
          equals(<String, Object?>{
            'identifier': 'alice@example.com',
            'password': 'my-secret-password',
          }),
        );
        expect(rendered, contains('alice@example.com'));
        expect(rendered, isNot(contains('my-secret-password')));
      },
    );

    test(
      'should_serialize_register_request_dto_and_redact_password_when_converted_to_json_and_string',
      () {
        // Given
        const dto = RegisterRequestDto(
          username: 'AliceHex',
          email: 'alice@example.com',
          password: 'my-secret-password',
        );

        // When
        final json = dto.toJson();
        final rendered = dto.toString();

        // Then
        expect(
          json,
          equals(<String, Object?>{
            'username': 'AliceHex',
            'email': 'alice@example.com',
            'password': 'my-secret-password',
          }),
        );
        expect(rendered, contains('AliceHex'));
        expect(rendered, contains('alice@example.com'));
        expect(rendered, isNot(contains('my-secret-password')));
      },
    );

    test(
      'should_round_trip_account_dto_for_player_and_admin_roles_when_case_varies',
      () {
        // Given
        final playerDto = AccountDto.fromJson(const <String, Object?>{
          'id': 'acc_1',
          'username': 'AliceHex',
          'email': 'alice@example.com',
          'role': 'PLAYER',
        });
        final adminDto = AccountDto.fromJson(const <String, Object?>{
          'id': 'acc_2',
          'username': 'HexAdmin',
          'email': 'admin@example.com',
          'role': 'admin',
        });

        // When
        final player = playerDto.toApplication();
        final admin = adminDto.toApplication();

        // Then
        expect(
          player,
          equals(
            const Account(
              id: 'acc_1',
              username: 'AliceHex',
              email: 'alice@example.com',
              role: AccountRole.player,
            ),
          ),
        );
        expect(
          admin,
          equals(
            const Account(
              id: 'acc_2',
              username: 'HexAdmin',
              email: 'admin@example.com',
              role: AccountRole.admin,
            ),
          ),
        );
        expect(
          AccountDto.fromApplication(admin).toJson(),
          equals(const <String, Object?>{
            'id': 'acc_2',
            'username': 'HexAdmin',
            'email': 'admin@example.com',
            'role': 'admin',
          }),
        );
      },
    );

    test(
      'should_throw_format_exception_when_account_dto_has_missing_fields_or_unknown_role',
      () {
        // Given & When & Then
        expect(
          () => AccountDto.fromJson(const <String, Object?>{
            'id': '',
            'username': 'Alice',
            'email': 'alice@example.com',
            'role': 'player',
          }),
          throwsA(isA<FormatException>()),
        );
        expect(
          () => AccountDto.fromJson(const <String, Object?>{
            'id': 'acc_1',
            'username': 'Alice',
            'email': 'alice@example.com',
            'role': 'superuser',
          }),
          throwsA(isA<FormatException>()),
        );
      },
    );

    test(
      'should_parse_auth_response_dto_with_expires_in_seconds_and_redact_token_when_valid',
      () {
        // Given
        final now = DateTime.utc(2026, 12, 9, 11, 0, 0);
        final playerDto = AuthResponseDto.fromJson(const <String, Object?>{
          'accessToken': 'jwt-secret-token',
          'expiresInSeconds': 3600,
          'user': <String, Object?>{
            'id': 'acc_1',
            'username': 'AliceHex',
            'email': 'alice@example.com',
            'role': 'PLAYER',
          },
        });
        final adminDto = AuthResponseDto.fromJson(const <String, Object?>{
          'accessToken': 'jwt-admin-token',
          'expiresInSeconds': 7200,
          'user': <String, Object?>{
            'id': 'acc_2',
            'username': 'HexAdmin',
            'email': 'admin@example.com',
            'role': 'ADMIN',
          },
        });

        // When
        final sessionA = playerDto.toApplication(now: now);
        final sessionB = adminDto.toApplication(now: now);

        // Then
        expect(sessionA.accessToken, equals('jwt-secret-token'));
        expect(
          sessionA.expiresAt,
          equals(DateTime.utc(2026, 12, 9, 12, 0, 0)),
        );
        expect(
          sessionB.expiresAt,
          equals(DateTime.utc(2026, 12, 9, 13, 0, 0)),
        );
        expect(sessionB.account.role, equals(AccountRole.admin));
        expect(playerDto.toString(), isNot(contains('jwt-secret-token')));
      },
    );

    test(
      'should_throw_format_exception_when_auth_response_dto_has_invalid_token_or_expiry',
      () {
        // Given & When & Then
        expect(
          () => AuthResponseDto.fromJson(const <String, Object?>{
            'accessToken': '   ',
            'expiresInSeconds': 3600,
            'user': <String, Object?>{
              'id': 'acc_1',
              'username': 'Alice',
              'email': 'alice@example.com',
              'role': 'PLAYER',
            },
          }),
          throwsA(isA<FormatException>()),
        );
        expect(
          () => AuthResponseDto.fromJson(const <String, Object?>{
            'accessToken': 'jwt-1',
            'expiresInSeconds': 0,
            'user': <String, Object?>{
              'id': 'acc_1',
              'username': 'Alice',
              'email': 'alice@example.com',
              'role': 'PLAYER',
            },
          }),
          throwsA(isA<FormatException>()),
        );
        expect(
          () => AuthResponseDto.fromJson(const <String, Object?>{
            'accessToken': 'jwt-1',
            'expiresInSeconds': 3600,
          }),
          throwsA(isA<FormatException>()),
        );
      },
    );

    test(
      'should_map_error_envelopes_for_401_400_409_429_5xx_and_non_json_when_mapping_auth_errors',
      () {
        // Given & When
        final err401 = AuthApiErrorMapper.mapAuthError(
          statusCode: 401,
          body:
              '{"statusCode":401,"code":"INVALID_CREDENTIALS","message":"User not found"}',
        );
        final err400 = AuthApiErrorMapper.mapAuthError(
          statusCode: 400,
          body:
              '{"statusCode":400,"code":"VALIDATION_ERROR","message":"Validation failed","details":["password must be longer than or equal to 8 characters"]}',
        );
        final err409 = AuthApiErrorMapper.mapAuthError(
          statusCode: 409,
          body:
              '{"statusCode":409,"code":"DUPLICATE_ACCOUNT","message":"Email is already registered."}',
        );
        final err429 = AuthApiErrorMapper.mapAuthError(
          statusCode: 429,
          body:
              '{"statusCode":429,"code":"RATE_LIMITED","message":"Too many requests"}',
        );
        final err503 = AuthApiErrorMapper.mapAuthError(
          statusCode: 503,
          body: '<html>503 Service Unavailable</html>',
        );
        final logout401 = AuthApiErrorMapper.mapAuthenticatedAuthError(
          statusCode: 401,
          body: '{"statusCode":401,"code":"UNAUTHORIZED","message":"Expired"}',
        );

        // Then — 401 uses generic non-enumerating InvalidCredentialsException (`BR-013-3`)
        expect(err401, isA<InvalidCredentialsException>());
        expect(err401.message, isNot(contains('User not found')));

        expect(err400, isA<ApiValidationException>());
        expect(
          err400.message,
          contains('password must be longer than or equal to 8 characters'),
        );

        // 409 stays decoupled from backend message text (no field inference)
        expect(err409, isA<DuplicateAccountException>());
        expect((err409 as DuplicateAccountException).field, isNull);

        expect(err429, isA<NetworkUnavailableException>());
        expect(err503, isA<NetworkUnavailableException>());
        expect(logout401, isA<SessionExpiredException>());
      },
    );
  });
}
