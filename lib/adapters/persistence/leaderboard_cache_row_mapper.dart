import 'dart:convert';

import 'package:hexa/application/application.dart';

import '../network/leaderboard_mapper.dart';
import 'persistence_schema.dart';

/// Maps a cached **Leaderboard** to and from a `leaderboard_cache` row
/// (`UC-017 E2`, `ADR-0009`).
///
/// The ranking is stored in the backend response shape through
/// [LeaderboardMapper], so no second ranking schema is introduced. Whether it
/// was viewed as a Guest follows from the row's **Profile**: only the Guest
/// Profile ever caches Guest views.
final class LeaderboardCacheRowMapper {
  static const LeaderboardMapper _payloadMapper = LeaderboardMapper();

  const LeaderboardCacheRowMapper();

  /// The stored [LeaderboardCacheTable.colLevelNumber] for [levelNumber].
  static int levelKey(int? levelNumber) =>
      levelNumber ?? LeaderboardCacheTable.noLevel;

  /// Encodes [leaderboard] for [profileId]; it must carry `fetchedAt`.
  Map<String, Object?> toRow(String profileId, Leaderboard leaderboard) {
    final fetchedAt = leaderboard.fetchedAt;
    if (fetchedAt == null) {
      throw ArgumentError.value(
        leaderboard,
        'leaderboard',
        'must be stamped with fetchedAt before caching',
      );
    }
    return <String, Object?>{
      LeaderboardCacheTable.colProfileId: profileId,
      LeaderboardCacheTable.colGameId: leaderboard.gameId,
      LeaderboardCacheTable.colLevelNumber: levelKey(leaderboard.levelNumber),
      LeaderboardCacheTable.colPayloadJson: jsonEncode(
        _payloadMapper.toJson(leaderboard),
      ),
      LeaderboardCacheTable.colFetchedAtMs: fetchedAt
          .toUtc()
          .millisecondsSinceEpoch,
    };
  }

  /// Restores a cached ranking (not marked stale); throws [FormatException]
  /// when the row is corrupt so the store can treat it as absent.
  Leaderboard fromRow(Map<String, Object?> row) {
    final profileId = row[LeaderboardCacheTable.colProfileId];
    final payloadJson = row[LeaderboardCacheTable.colPayloadJson];
    final fetchedAtMs = row[LeaderboardCacheTable.colFetchedAtMs];
    if (profileId is! String || payloadJson is! String || fetchedAtMs is! int) {
      throw const FormatException('Corrupt leaderboard_cache row');
    }
    final leaderboard = _payloadMapper
        .decode(payloadJson)
        .fetchedOn(
          DateTime.fromMillisecondsSinceEpoch(fetchedAtMs, isUtc: true),
        );
    return profileId == ProfileIds.guest
        ? leaderboard.asGuestView()
        : leaderboard;
  }
}
