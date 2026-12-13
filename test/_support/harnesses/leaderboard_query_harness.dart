import 'package:hexa/application/application.dart';

import '../fakes/fake_auth_session_repository.dart';
import '../fakes/fake_leaderboard_api_client.dart';
import '../fakes/row_backed_leaderboard_cache.dart';

/// Testing API driving the composed **Leaderboard** query chain (guest
/// fallback → authenticated decorator → get-leaderboard use case) over
/// in-memory fakes, counting session-expiry notifications. The cache rows
/// outlive the harness, like the device database (`ADR-0004`, `UC-017`).
final class LeaderboardQueryHarness {
  static final DateTime now = DateTime.utc(2026, 12, 10, 12);

  final FakeAuthSessionRepository sessions;
  final FakeLeaderboardApiClient apiClient = FakeLeaderboardApiClient();
  final LeaderboardCacheTables cacheTables;
  DateTime clock = now;
  int expiryNotifications = 0;
  late final IUseCase<LeaderboardQuery, Leaderboard> _query;

  LeaderboardQueryHarness({AuthSession? session, LeaderboardCacheTables? cache})
    : sessions = FakeAuthSessionRepository(initial: session),
      cacheTables = cache ?? LeaderboardCacheTables() {
    final cacheRepo = RowBackedLeaderboardCache(cacheTables);
    _query = GuestFallbackUseCaseDecorator<LeaderboardQuery, Leaderboard>(
      authenticated:
          AuthenticatedUseCaseDecorator<LeaderboardQuery, Leaderboard>(
            inner: GetLeaderboardUseCase(
              authSessionRepository: sessions,
              leaderboardApiClient: apiClient,
              leaderboardCache: cacheRepo,
              nowUtc: () => clock,
            ),
            authSessionRepository: sessions,
            onSessionExpired: () => expiryNotifications += 1,
            nowUtc: () => clock,
          ),
      anonymous: GetLeaderboardUseCase.anonymous(
        leaderboardApiClient: apiClient,
        leaderboardCache: cacheRepo,
        nowUtc: () => clock,
      ),
      authSessionRepository: sessions,
    );
  }

  /// Takes the device offline: every fetch fails as a transport error.
  void goOffline() {
    apiClient.fetchError = const NetworkUnavailableException('offline');
  }

  Future<Leaderboard> query(String gameId, {int? levelNumber}) =>
      _query(LeaderboardQuery(gameId: gameId, levelNumber: levelNumber));
}
