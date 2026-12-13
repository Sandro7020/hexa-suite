import 'package:hexa/application/application.dart';

/// Explicit offline fallback [ILeaderboardApiClient] wired when `API_BASE_URL`
/// is not configured (`ADR-0012`, `BR-G1`): the Leaderboard screen then shows
/// its offline state instead of touching the network.
final class UnconfiguredLeaderboardApiClient implements ILeaderboardApiClient {
  const UnconfiguredLeaderboardApiClient();

  @override
  Future<Leaderboard> fetchLeaderboard({
    required String gameId,
    int? levelNumber,
    required int limit,
    String? accessToken,
  }) async {
    throw const NetworkUnavailableException(
      'Backend API_BASE_URL is not configured',
    );
  }
}
