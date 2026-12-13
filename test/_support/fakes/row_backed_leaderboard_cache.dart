import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';

/// In-memory stand-in for the `leaderboard_cache` SQLite table. Outlives the
/// caches built on it, like a database file outlives an app restart.
final class LeaderboardCacheTables {
  /// Rows keyed by the table's primary key
  /// `(profile_id, game_id, level_number)`.
  final Map<(String, String, int), Map<String, Object?>> rows = {};
}

/// Row-backed [ILeaderboardCacheRepository] fake exercising the real
/// [LeaderboardCacheRowMapper] without booting SQLite (`ADR-0004`,
/// `ADR-0009`).
final class RowBackedLeaderboardCache implements ILeaderboardCacheRepository {
  static const LeaderboardCacheRowMapper _mapper = LeaderboardCacheRowMapper();
  final LeaderboardCacheTables tables;

  RowBackedLeaderboardCache(this.tables);

  @override
  Future<Leaderboard?> load({
    required String profileId,
    required String gameId,
    int? levelNumber,
  }) async {
    final row =
        tables.rows[(
          profileId,
          gameId,
          LeaderboardCacheRowMapper.levelKey(levelNumber),
        )];
    return row == null ? null : _mapper.fromRow(row);
  }

  @override
  Future<void> save(String profileId, Leaderboard leaderboard) async {
    final row = _mapper.toRow(profileId, leaderboard);
    tables.rows[(
          profileId,
          leaderboard.gameId,
          LeaderboardCacheRowMapper.levelKey(leaderboard.levelNumber),
        )] =
        row;
  }
}
