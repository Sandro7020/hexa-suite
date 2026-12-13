import 'package:hexa/application/application.dart';
import 'package:test/test.dart';

import '../../_support/fakes/row_backed_leaderboard_cache.dart';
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

  group('Leaderboard query cache', () {
    test(
      'should_overwrite_cached_ranking_with_latest_fetch_when_fetch_succeeds',
      () async {
        // Given
        final harness = LeaderboardQueryHarness();
        harness.apiClient.seed(_linesRanking());
        await harness.query('hexa_lines');
        harness.apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 1,
            entries: [_entry(1, 'luis', 2000)],
          ),
        );
        harness.clock = LeaderboardQueryHarness.now.add(
          const Duration(hours: 1),
        );
        await harness.query('hexa_lines');
        harness.goOffline();

        // When
        final cached = await harness.query('hexa_lines');

        // Then
        expect(harness.cacheTables.rows, hasLength(1));
        expect(cached.entries.single.username, 'luis');
        expect(
          cached.fetchedAt,
          LeaderboardQueryHarness.now.add(const Duration(hours: 1)),
        );
      },
    );

    test(
      'should_return_cached_ranking_marked_stale_when_server_cannot_be_reached',
      () async {
        // Given
        final harness = LeaderboardQueryHarness();
        harness.apiClient.seed(_linesRanking());
        final fresh = await harness.query('hexa_lines');
        harness.goOffline();

        // When
        final result = await harness.query('hexa_lines');

        // Then
        expect(fresh.isStale, isFalse);
        expect(result.isStale, isTrue);
        expect(result.entries.map((e) => e.username), ['carlos', 'ana']);
        expect(result.viewedAsGuest, isTrue);
        expect(result.fetchedAt, LeaderboardQueryHarness.now);
      },
    );

    test(
      'should_surface_network_unavailable_when_offline_and_nothing_is_cached',
      () async {
        // Given
        final harness = LeaderboardQueryHarness()..goOffline();

        // When
        final pending = harness.query('hexa_lines');

        // Then
        await expectLater(pending, throwsA(isA<NetworkUnavailableException>()));
      },
    );

    test('should_not_serve_another_profiles_cached_standing_when_offline_on_same_device', () async {
      // Given — Ana fetched her standing on this device
      final device = LeaderboardCacheTables();
      final anaHarness = LeaderboardQueryHarness(
        session: const AuthSession(accessToken: 'jwt-ana', account: _ana),
        cache: device,
      );
      anaHarness.apiClient.seed(
        _linesRanking(standing: _entry(2, 'ana', 1000)),
      );
      await anaHarness.query('hexa_lines');
      final guestHarness = LeaderboardQueryHarness(cache: device)..goOffline();

      // When
      final pending = guestHarness.query('hexa_lines');

      // Then
      await expectLater(pending, throwsA(isA<NetworkUnavailableException>()));
      expect(device.rows.keys.map((key) => key.$1), ['user-ana']);
    });

    test('should_serve_only_the_requested_levels_cache_when_offline', () async {
      // Given
      final harness = LeaderboardQueryHarness();
      harness.apiClient
        ..seed(
          Leaderboard(
            gameId: 'hexa_fit',
            levelNumber: 1,
            totalEntries: 1,
            entries: [_entry(1, 'maria', 450)],
          ),
        )
        ..seed(
          Leaderboard(
            gameId: 'hexa_fit',
            levelNumber: 2,
            totalEntries: 1,
            entries: [_entry(1, 'pablo', 820)],
          ),
        );
      await harness.query('hexa_fit', levelNumber: 1);
      await harness.query('hexa_fit', levelNumber: 2);
      harness.goOffline();

      // When
      final levelOne = await harness.query('hexa_fit', levelNumber: 1);
      final levelThree = harness.query('hexa_fit', levelNumber: 3);

      // Then
      expect(levelOne.entries.single.username, 'maria');
      expect(levelOne.levelNumber, 1);
      await expectLater(
        levelThree,
        throwsA(isA<NetworkUnavailableException>()),
      );
    });
  });
}
