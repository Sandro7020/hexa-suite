import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/persistence/in_memory_leaderboard_cache_repository.dart';
import 'package:hexa/infrastructure/persistence/sqlite_leaderboard_cache_repository.dart';

Leaderboard _ranking({int? levelNumber, String leader = 'carlos'}) =>
    Leaderboard(
      gameId: levelNumber == null ? 'hexa_lines' : 'hexa_fit',
      levelNumber: levelNumber,
      totalEntries: 1,
      entries: [
        LeaderboardEntry(
          rank: 1,
          userId: 'user-$leader',
          username: leader,
          score: 1500,
          achievedAt: DateTime.utc(2026, 12, 1, 10),
        ),
      ],
    ).fetchedOn(DateTime.utc(2026, 12, 10, 12));

void main() {
  group('leaderboardCacheRepositoryProvider wiring', () {
    test('should_wire_sqlite_leaderboard_cache_when_running_off_the_web', () {
      // Given
      final container = ProviderContainer();
      addTearDown(container.dispose);

      // When
      final cache = container.read(leaderboardCacheRepositoryProvider);

      // Then
      expect(cache, isA<SqliteLeaderboardCacheRepository>());
    });
  });

  group('InMemoryLeaderboardCacheRepository', () {
    test(
      'should_keep_latest_ranking_per_profile_game_and_level_when_saved',
      () async {
        // Given
        final cache = InMemoryLeaderboardCacheRepository();
        await cache.save('user-ana', _ranking());
        await cache.save('user-ana', _ranking(leader: 'luis'));
        await cache.save('user-ana', _ranking(levelNumber: 2));

        // When
        final ana = await cache.load(
          profileId: 'user-ana',
          gameId: 'hexa_lines',
        );
        final guest = await cache.load(
          profileId: ProfileIds.guest,
          gameId: 'hexa_lines',
        );
        final levelTwo = await cache.load(
          profileId: 'user-ana',
          gameId: 'hexa_fit',
          levelNumber: 2,
        );
        final levelThree = await cache.load(
          profileId: 'user-ana',
          gameId: 'hexa_fit',
          levelNumber: 3,
        );

        // Then
        expect(ana?.entries.single.username, 'luis');
        expect(guest, isNull);
        expect(levelTwo?.levelNumber, 2);
        expect(levelThree, isNull);
      },
    );

    test('should_reject_ranking_when_it_has_no_fetched_at', () async {
      // Given
      final cache = InMemoryLeaderboardCacheRepository();
      final unstamped = Leaderboard(
        gameId: 'hexa_lines',
        totalEntries: 0,
        entries: const <LeaderboardEntry>[],
      );

      // When
      final pending = cache.save(ProfileIds.guest, unstamped);

      // Then
      await expectLater(pending, throwsArgumentError);
    });
  });
}
