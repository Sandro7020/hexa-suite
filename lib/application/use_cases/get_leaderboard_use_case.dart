import '../leaderboard/leaderboard.dart';
import '../ports/auth_session_repository.dart';
import '../ports/leaderboard_api_client.dart';
import 'use_case.dart';

/// Generic use case querying the **Leaderboard** of any registered variant
/// (`UC-017`, `RF-012`).
///
/// Sends the stored **AuthSession**'s access token only when one exists, so
/// Guests get the ranking without a **Player Standing**, marked as viewed as
/// a Guest so the screen can invite them to log in (`UC-017 E1`).
final class GetLeaderboardUseCase
    implements IUseCase<LeaderboardQuery, Leaderboard> {
  /// Number of top entries requested per **Leaderboard**.
  static const int pageSize = 50;

  final IAuthSessionRepository _authSessionRepository;
  final ILeaderboardApiClient _leaderboardApiClient;

  const GetLeaderboardUseCase({
    required this._authSessionRepository,
    required this._leaderboardApiClient,
  });

  @override
  Future<Leaderboard> call(LeaderboardQuery input) async {
    final session = await _authSessionRepository.load();
    final leaderboard = await _leaderboardApiClient.fetchLeaderboard(
      gameId: input.gameId,
      levelNumber: input.levelNumber,
      limit: pageSize,
      accessToken: session?.accessToken,
    );
    return session == null ? leaderboard.asGuestView() : leaderboard;
  }
}
