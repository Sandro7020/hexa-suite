import 'package:hexa/application/application.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_auth_session_repository.dart';
import '../../_support/fakes/fake_leaderboard_api_client.dart';
import '../../_support/fakes/row_backed_leaderboard_cache.dart';

LeaderboardEntry _entry(int rank, String username, int score) =>
    LeaderboardEntry(
      rank: rank,
      userId: 'user-$username',
      username: username,
      score: score,
      achievedAt: DateTime.utc(2026, 12, 1, 10),
    );

AuthSession _session(String token) => AuthSession(
  accessToken: token,
  account: const Account(
    id: 'account-ana',
    username: 'ana',
    email: 'ana@example.test',
  ),
);

void main() {
  group('GetLeaderboardUseCase', () {
    late FakeLeaderboardApiClient apiClient;
    late FakeAuthSessionRepository sessions;
    late GetLeaderboardUseCase useCase;

    setUp(() {
      apiClient = FakeLeaderboardApiClient();
      sessions = FakeAuthSessionRepository();
      useCase = GetLeaderboardUseCase(
        authSessionRepository: sessions,
        leaderboardApiClient: apiClient,
        leaderboardCache: RowBackedLeaderboardCache(LeaderboardCacheTables()),
      );
    });

    test(
      'should_return_server_ranking_without_token_when_no_auth_session_exists',
      () async {
        // Given
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 2,
            entries: [_entry(1, 'carlos', 1500), _entry(2, 'ana', 1000)],
          ),
        );

        // When
        final result = await useCase(
          const LeaderboardQuery(gameId: 'hexa_lines'),
        );

        // Then
        expect(result.entries.map((e) => e.username), ['carlos', 'ana']);
        expect(result.playerStanding, isNull);
        expect(result.viewedAsGuest, isTrue);
        expect(apiClient.lastRequest?.accessToken, isNull);
        expect(apiClient.lastRequest?.limit, 50);
      },
    );

    test('should_send_access_token_and_level_number_when_signed_in_player_queries_a_level', () async {
      // Given
      sessions.seed(_session('jwt-ana'));
      final standing = _entry(7, 'ana', 300);
      apiClient.seed(
        Leaderboard(
          gameId: 'hexa_fit',
          levelNumber: 1,
          totalEntries: 7,
          entries: [_entry(1, 'luis', 900)],
          playerStanding: standing,
        ),
      );

      // When
      final result = await useCase(
        const LeaderboardQuery(gameId: 'hexa_fit', levelNumber: 1),
      );

      // Then
      expect(result.playerStanding, standing);
      expect(result.viewedAsGuest, isFalse);
      expect(apiClient.lastRequest?.accessToken, 'jwt-ana');
      expect(apiClient.lastRequest?.levelNumber, 1);
    });

    test(
      'should_surface_network_unavailable_when_backend_is_unreachable',
      () async {
        // Given
        apiClient.fetchError = const NetworkUnavailableException();

        // When
        final attempt = useCase(const LeaderboardQuery(gameId: 'hexa_lines'));

        // Then
        await expectLater(attempt, throwsA(isA<NetworkUnavailableException>()));
      },
    );
  });
}
