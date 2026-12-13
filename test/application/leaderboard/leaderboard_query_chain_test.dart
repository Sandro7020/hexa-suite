import 'package:hexa/application/application.dart';
import 'package:test/test.dart';

import '../../_support/harnesses/leaderboard_query_harness.dart';

LeaderboardEntry _entry(int rank, String username, int score) =>
    LeaderboardEntry(
      rank: rank,
      userId: 'user-$username',
      username: username,
      score: score,
      achievedAt: DateTime.utc(2026, 12, 1, 10),
    );

Leaderboard _linesRanking({LeaderboardEntry? standing}) => Leaderboard(
  gameId: 'hexa_lines',
  totalEntries: 2,
  entries: [_entry(1, 'carlos', 1500), _entry(2, 'ana', 1000)],
  playerStanding: standing,
);

const _ana = Account(
  id: 'user-ana',
  username: 'ana',
  email: 'ana@example.test',
);

void main() {
  group('Leaderboard query chain', () {
    test('should_return_guest_ranking_without_expiry_notification_when_no_session_is_stored', () async {
      // Given
      final harness = LeaderboardQueryHarness();
      harness.apiClient.seed(_linesRanking());

      // When
      final result = await harness.query('hexa_lines');

      // Then
      expect(result.entries.map((e) => e.username), ['carlos', 'ana']);
      expect(result.viewedAsGuest, isTrue);
      expect(harness.expiryNotifications, 0);
      expect(harness.sessions.clearCount, 0);
      expect(harness.apiClient.requests.single.accessToken, isNull);
    });

    test('should_clear_session_notify_once_and_return_guest_ranking_when_stored_session_is_locally_expired', () async {
      // Given
      final harness = LeaderboardQueryHarness(
        session: AuthSession(
          accessToken: 'jwt-stale',
          account: _ana,
          expiresAt: LeaderboardQueryHarness.now.subtract(
            const Duration(minutes: 1),
          ),
        ),
      );
      harness.apiClient.seed(_linesRanking());

      // When
      final result = await harness.query('hexa_lines');

      // Then
      expect(result.entries, hasLength(2));
      expect(result.viewedAsGuest, isTrue);
      expect(harness.sessions.current, isNull);
      expect(harness.expiryNotifications, 1);
      expect(harness.apiClient.requests.single.accessToken, isNull);
    });

    test('should_retry_once_without_token_and_notify_once_when_server_rejects_session_with_401', () async {
      // Given
      final harness = LeaderboardQueryHarness(
        session: AuthSession(
          accessToken: 'jwt-revoked',
          account: _ana,
          expiresAt: LeaderboardQueryHarness.now.add(const Duration(hours: 1)),
        ),
      );
      harness.apiClient
        ..seed(_linesRanking())
        ..rejectedAccessTokens.add('jwt-revoked');

      // When
      final result = await harness.query('hexa_lines');

      // Then
      expect(result.entries, hasLength(2));
      expect(result.viewedAsGuest, isTrue);
      expect(harness.sessions.current, isNull);
      expect(harness.expiryNotifications, 1);
      expect(harness.apiClient.requests.map((r) => r.accessToken), [
        'jwt-revoked',
        null,
      ]);
    });

    test('should_return_standing_without_expiry_notification_when_session_is_valid', () async {
      // Given
      final standing = _entry(2, 'ana', 1000);
      final harness = LeaderboardQueryHarness(
        session: const AuthSession(accessToken: 'jwt-ana', account: _ana),
      );
      harness.apiClient.seed(_linesRanking(standing: standing));

      // When
      final result = await harness.query('hexa_lines');

      // Then
      expect(result.playerStanding, standing);
      expect(result.viewedAsGuest, isFalse);
      expect(harness.expiryNotifications, 0);
      expect(harness.apiClient.requests.single.accessToken, 'jwt-ana');
    });
  });
}
