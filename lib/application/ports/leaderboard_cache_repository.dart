import '../leaderboard/leaderboard.dart';

/// Outbound port caching the last successfully fetched **Leaderboard** per
/// (**Profile**, `gameId`, **Level Number**), one entry per key with no
/// expiry, so the screen can still show it offline (`UC-017 E2`, `RNF-15`).
abstract interface class ILeaderboardCacheRepository {
  /// The cached ranking for the key, or `null` when nothing is cached.
  Future<Leaderboard?> load({
    required String profileId,
    required String gameId,
    int? levelNumber,
  });

  /// Stores [leaderboard] (stamped with `fetchedAt`) for [profileId],
  /// replacing any earlier ranking of the same game and level.
  Future<void> save(String profileId, Leaderboard leaderboard);
}
