import 'package:hexa/application/application.dart';

/// Explicit offline fallback [IAuthApiClient] wired when `API_BASE_URL` is not
/// configured (`ADR-0012`, `UC-013 E2`, `BR-G1`).
///
/// Surfaces [NetworkUnavailableException] cleanly so the app remains fully
/// playable offline as Guest without crashing or touching the network.
final class UnconfiguredAuthApiClient implements IAuthApiClient {
  const UnconfiguredAuthApiClient();

  @override
  Future<AuthSession> login({
    required String identifier,
    required String password,
  }) async {
    throw const NetworkUnavailableException(
      'Backend API_BASE_URL is not configured',
    );
  }

  @override
  Future<AuthSession> register({
    required String username,
    required String email,
    required String password,
  }) async {
    throw const NetworkUnavailableException(
      'Backend API_BASE_URL is not configured',
    );
  }

  @override
  Future<void> logout({required String accessToken}) async {
    throw const NetworkUnavailableException(
      'Backend API_BASE_URL is not configured',
    );
  }
}
