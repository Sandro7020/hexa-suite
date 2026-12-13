import '../auth/auth_exceptions.dart';
import '../auth/auth_session.dart';

/// Outbound authentication API port (`UC-012`, `UC-013`, `RF-002`, `RF-003`,
/// `ADR-0012`).
///
/// Implemented in `lib/infrastructure/network/` behind `API_BASE_URL` with an
/// explicit offline/unconfigured fallback when no backend URL is provided.
abstract interface class IAuthApiClient {
  /// Authenticates an existing **Account** using either its email address or
  /// username ([identifier]) and [password] (`UC-013`, `RF-003`).
  ///
  /// Throws:
  /// - [InvalidCredentialsException] on HTTP `401` (`BR-013-3`, `AC-013-2`).
  /// - [ApiValidationException] on HTTP `400` / `422`.
  /// - [NetworkUnavailableException] when offline, unreachable, unconfigured,
  ///   or when the backend returns a transient server error (`UC-013 E2`,
  ///   `BR-G1`).
  Future<AuthSession> login({
    required String identifier,
    required String password,
  });

  /// Creates a new **Account** with [username], [email], and [password] and
  /// returns its initial [AuthSession] (`UC-012`, `RF-002`).
  ///
  /// Throws:
  /// - [ApiValidationException] on HTTP `400` / `422`.
  /// - [DuplicateAccountException] on HTTP `409` preserving the conflicted
  ///   field when provided (`UC-012 E2`, `AC-012-2`).
  /// - [NetworkUnavailableException] when offline, unreachable, unconfigured,
  ///   or when the backend returns a transient server error (`UC-012 E3`,
  ///   `BR-G1`).
  Future<AuthSession> register({
    required String username,
    required String email,
    required String password,
  });

  /// Acknowledges stateless session logout on the backend (`UC-014`).
  ///
  /// Throws [SessionExpiredException] on HTTP `401` or
  /// [NetworkUnavailableException] when unreachable/unconfigured. Callers
  /// treat remote logout as best-effort so local sign-out always completes.
  Future<void> logout({required String accessToken});
}
