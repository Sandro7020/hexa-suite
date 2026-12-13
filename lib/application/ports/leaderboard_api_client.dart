import '../leaderboard/leaderboard.dart';

/// Outbound **Leaderboard** query API port (`GET /api/v1/leaderboard`,
/// `UC-017`, `RF-012`).
///
/// Implemented in `lib/infrastructure/network/` via `package:http` when
/// `API_BASE_URL` is configured, or an explicit offline fallback when unset.
abstract interface class ILeaderboardApiClient {
  /// Fetches the top [limit] entries of the **Leaderboard** of [gameId]
  /// (restricted to [levelNumber] when given). [accessToken], when present,
  /// lets the server include the caller's **Player Standing**.
  ///
  /// Throws [SessionExpiredException] on HTTP `401`, [ApiValidationException]
  /// on HTTP `400`, and [NetworkUnavailableException] when offline, on
  /// transport/5xx errors, or on a malformed body.
  Future<Leaderboard> fetchLeaderboard({
    required String gameId,
    int? levelNumber,
    required int limit,
    String? accessToken,
  });
}
