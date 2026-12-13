import 'package:hexa/application/application.dart';

import '../fakes/fake_auth_session_repository.dart';
import '../fakes/fake_leaderboard_api_client.dart';

/// Testing API driving the composed **Leaderboard** query chain (guest
/// fallback → authenticated decorator → get-leaderboard use case) over
/// in-memory fakes, counting session-expiry notifications (`ADR-0004`,
/// `UC-017`).
final class LeaderboardQueryHarness {
  static final DateTime now = DateTime.utc(2026, 12, 10, 12);

  final FakeAuthSessionRepository sessions;
  final FakeLeaderboardApiClient apiClient = FakeLeaderboardApiClient();
  int expiryNotifications = 0;
  late final IUseCase<LeaderboardQuery, Leaderboard> _query;

  LeaderboardQueryHarness({AuthSession? session})
    : sessions = FakeAuthSessionRepository(initial: session) {
    _query = composeLeaderboardUseCase(
      authSessionRepository: sessions,
      leaderboardApiClient: apiClient,
      onSessionExpired: () => expiryNotifications += 1,
      nowUtc: () => now,
    );
  }

  Future<Leaderboard> query(String gameId, {int? levelNumber}) =>
      _query(LeaderboardQuery(gameId: gameId, levelNumber: levelNumber));
}
