import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:test/test.dart';

LeaderboardEntry _entry(int rank, String username, int score) =>
    LeaderboardEntry(
      rank: rank,
      userId: 'user-$username',
      username: username,
      score: score,
      achievedAt: DateTime.utc(2026, 12, 1, 10, 30),
    );

void main() {
  const mapper = LeaderboardCacheRowMapper();
  final fetchedAt = DateTime.utc(2026, 12, 10, 12, 15, 30, 250);

  group('LeaderboardCacheRowMapper', () {
    test('should_declare_schema_v5_leaderboard_cache_table_when_checked', () {
      // Given / When / Then — v5 adds the Leaderboard cache (UC-017 E2)
      expect(PersistenceSchema.databaseVersion, greaterThanOrEqualTo(5));
      expect(LeaderboardCacheTable.tableName, equals('leaderboard_cache'));
    });

    test('should_restore_ranking_standing_and_fetched_at_when_account_row_round_trips', () {
      // Given
      final standing = _entry(87, 'ana', 300);
      final leaderboard = Leaderboard(
        gameId: 'hexa_fit',
        levelNumber: 3,
        totalEntries: 120,
        entries: [_entry(1, 'carlos', 1500), _entry(2, 'luis', 1000)],
        playerStanding: standing,
      ).fetchedOn(fetchedAt);

      // When
      final row = mapper.toRow('user-ana', leaderboard);
      final restored = mapper.fromRow(row);

      // Then
      expect(restored, leaderboard);
      expect(restored.fetchedAt, fetchedAt);
      expect(restored.isStale, isFalse);
      expect(row[LeaderboardCacheTable.colLevelNumber], 3);
    });

    test(
      'should_restore_guest_view_without_level_when_guest_row_round_trips',
      () {
        // Given
        final leaderboard = Leaderboard(
          gameId: 'hexa_lines',
          totalEntries: 1,
          entries: [_entry(1, 'carlos', 1500)],
        ).asGuestView().fetchedOn(fetchedAt);

        // When
        final row = mapper.toRow(ProfileIds.guest, leaderboard);
        final restored = mapper.fromRow(row);

        // Then
        expect(restored, leaderboard);
        expect(restored.levelNumber, isNull);
        expect(
          row[LeaderboardCacheTable.colLevelNumber],
          LeaderboardCacheTable.noLevel,
        );
      },
    );

    test('should_reject_ranking_when_it_has_no_fetched_at', () {
      // Given
      final unstamped = Leaderboard(
        gameId: 'hexa_lines',
        totalEntries: 0,
        entries: const <LeaderboardEntry>[],
      );

      // When
      Map<String, Object?> encode() =>
          mapper.toRow(ProfileIds.guest, unstamped);

      // Then
      expect(encode, throwsArgumentError);
    });

    test('should_throw_format_exception_when_row_is_corrupt', () {
      // Given
      final corruptRows = <Map<String, Object?>>[
        {
          LeaderboardCacheTable.colProfileId: 'guest',
          LeaderboardCacheTable.colPayloadJson: 'not json',
          LeaderboardCacheTable.colFetchedAtMs: 1,
        },
        {
          LeaderboardCacheTable.colProfileId: 'guest',
          LeaderboardCacheTable.colPayloadJson: '{"gameId":"hexa_lines"}',
          LeaderboardCacheTable.colFetchedAtMs: 1,
        },
        {
          LeaderboardCacheTable.colProfileId: 'guest',
          LeaderboardCacheTable.colPayloadJson: '{}',
        },
      ];

      // When
      final outcomes = [
        for (final row in corruptRows)
          () {
            try {
              mapper.fromRow(row);
              return 'decoded';
            } on FormatException {
              return 'rejected';
            }
          }(),
      ];

      // Then
      expect(outcomes, ['rejected', 'rejected', 'rejected']);
    });
  });
}
