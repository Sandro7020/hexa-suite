import 'dart:async';

import 'package:hexa/application/application.dart';

/// One recorded [FakeLeaderboardApiClient.fetchLeaderboard] request.
typedef LeaderboardRequest = ({
  String gameId,
  int? levelNumber,
  int limit,
  String? accessToken,
});

/// Deterministic in-memory [ILeaderboardApiClient] fake serving seeded
/// **Leaderboard**s per (`gameId`, `levelNumber`) with fault injection and an
/// optional async gate (`ADR-0004`, `UC-017`).
final class FakeLeaderboardApiClient implements ILeaderboardApiClient {
  final Map<(String, int?), Leaderboard> _byKey = {};
  final List<LeaderboardRequest> requests = <LeaderboardRequest>[];

  Object? fetchError;

  /// Access tokens the server answers with `401` ([SessionExpiredException]).
  final Set<String> rejectedAccessTokens = <String>{};
  Completer<void>? fetchGate;

  /// Gates that hold back only requests for a given `gameId`.
  final Map<String, Completer<void>> fetchGatesByGameId = {};

  FakeLeaderboardApiClient({this.fetchError, this.fetchGate});

  /// Seeds the server-side [leaderboard] returned for its game and level.
  void seed(Leaderboard leaderboard) {
    _byKey[(leaderboard.gameId, leaderboard.levelNumber)] = leaderboard;
  }

  LeaderboardRequest? get lastRequest =>
      requests.isEmpty ? null : requests.last;

  @override
  Future<Leaderboard> fetchLeaderboard({
    required String gameId,
    int? levelNumber,
    required int limit,
    String? accessToken,
  }) async {
    requests.add((
      gameId: gameId,
      levelNumber: levelNumber,
      limit: limit,
      accessToken: accessToken,
    ));
    for (final gate in [fetchGate, fetchGatesByGameId[gameId]]) {
      if (gate != null && !gate.isCompleted) {
        await gate.future;
      }
    }
    if (accessToken != null && rejectedAccessTokens.contains(accessToken)) {
      throw const SessionExpiredException();
    }
    if (fetchError != null) {
      throw fetchError!;
    }
    return _byKey[(gameId, levelNumber)] ??
        Leaderboard(
          gameId: gameId,
          levelNumber: levelNumber,
          totalEntries: 0,
          entries: const <LeaderboardEntry>[],
        );
  }
}
