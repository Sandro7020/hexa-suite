import 'package:hexa/application/application.dart';

/// Volatile [ILeaderboardCacheRepository]: the last **Leaderboard** per
/// (**Profile**, `gameId`, **Level Number**) kept until the app closes. Used
/// on Flutter Web, where SQLite is unavailable (`ADR-0001`, `ADR-0009`).
final class InMemoryLeaderboardCacheRepository
    implements ILeaderboardCacheRepository {
  final Map<(String, String, int?), Leaderboard> _byKey = {};

  @override
  Future<Leaderboard?> load({
    required String profileId,
    required String gameId,
    int? levelNumber,
  }) async => _byKey[(profileId, gameId, levelNumber)];

  /// Like the SQLite store, rejects a ranking not stamped with `fetchedAt`.
  @override
  Future<void> save(String profileId, Leaderboard leaderboard) async {
    if (leaderboard.fetchedAt == null) {
      throw ArgumentError.value(
        leaderboard,
        'leaderboard',
        'must be stamped with fetchedAt before caching',
      );
    }
    _byKey[(profileId, leaderboard.gameId, leaderboard.levelNumber)] =
        leaderboard;
  }
}
