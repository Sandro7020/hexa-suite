/// One ranked row of a **Leaderboard** (`UC-017`, `RF-012`).
final class LeaderboardEntry {
  final int rank;
  final String userId;
  final String username;
  final int score;
  final DateTime achievedAt;

  const LeaderboardEntry({
    required this.rank,
    required this.userId,
    required this.username,
    required this.score,
    required this.achievedAt,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LeaderboardEntry &&
          other.rank == rank &&
          other.userId == userId &&
          other.username == username &&
          other.score == score &&
          other.achievedAt.isAtSameMomentAs(achievedAt);

  @override
  int get hashCode => Object.hash(
    rank,
    userId,
    username,
    score,
    achievedAt.toUtc().microsecondsSinceEpoch,
  );

  @override
  String toString() => 'LeaderboardEntry(#$rank $username: $score)';
}

/// Server-wide **Leaderboard** of one `gameId` (and, for level-based variants,
/// one **Level Number**), in server rank order, plus the signed-in **Account**'s
/// **Player Standing** when known (`UC-017`, `BR-017-2`, `BR-017-3`).
final class Leaderboard {
  final String gameId;
  final int? levelNumber;
  final int totalEntries;
  final List<LeaderboardEntry> entries;
  final LeaderboardEntry? playerStanding;

  /// Whether the ranking was fetched without an **AuthSession**, so it can
  /// never carry a **Player Standing** (`UC-017 E1`).
  final bool viewedAsGuest;

  /// When this ranking was fetched from the server; `null` until stamped.
  final DateTime? fetchedAt;

  /// Whether this is the last cached ranking shown because the server could
  /// not be reached (`UC-017 E2`, "Data not up to date").
  final bool isStale;

  Leaderboard({
    required this.gameId,
    this.levelNumber,
    required this.totalEntries,
    required Iterable<LeaderboardEntry> entries,
    this.playerStanding,
    this.viewedAsGuest = false,
    this.fetchedAt,
    this.isStale = false,
  }) : assert(
         !viewedAsGuest || playerStanding == null,
         'A Guest has no Player Standing',
       ),
       entries = List<LeaderboardEntry>.unmodifiable(entries);

  bool get isEmpty => entries.isEmpty;

  /// This ranking as seen by a Guest: same entries, no **Player Standing**.
  Leaderboard asGuestView() =>
      _copy(viewedAsGuest: true, dropPlayerStanding: true);

  /// This ranking stamped with the moment it was fetched.
  Leaderboard fetchedOn(DateTime moment) => _copy(fetchedAt: moment);

  /// Returns [fetchedAt], or throws [ArgumentError] if this ranking has not
  /// been stamped before caching.
  DateTime requireFetchedAt() {
    final value = fetchedAt;
    if (value == null) {
      throw ArgumentError.value(
        this,
        'leaderboard',
        'must be stamped with fetchedAt before caching',
      );
    }
    return value;
  }

  /// This cached ranking marked as not up to date.
  Leaderboard asStale() => _copy(isStale: true);

  Leaderboard _copy({
    bool? viewedAsGuest,
    bool dropPlayerStanding = false,
    DateTime? fetchedAt,
    bool? isStale,
  }) => Leaderboard(
    gameId: gameId,
    levelNumber: levelNumber,
    totalEntries: totalEntries,
    entries: entries,
    playerStanding: dropPlayerStanding ? null : playerStanding,
    viewedAsGuest: viewedAsGuest ?? this.viewedAsGuest,
    fetchedAt: fetchedAt ?? this.fetchedAt,
    isStale: isStale ?? this.isStale,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Leaderboard ||
        other.gameId != gameId ||
        other.levelNumber != levelNumber ||
        other.totalEntries != totalEntries ||
        other.playerStanding != playerStanding ||
        other.viewedAsGuest != viewedAsGuest ||
        other.isStale != isStale ||
        other.fetchedAt?.toUtc() != fetchedAt?.toUtc() ||
        other.entries.length != entries.length) {
      return false;
    }
    for (var i = 0; i < entries.length; i++) {
      if (other.entries[i] != entries[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    gameId,
    levelNumber,
    totalEntries,
    Object.hashAll(entries),
    playerStanding,
    viewedAsGuest,
    fetchedAt?.toUtc(),
    isStale,
  );

  @override
  String toString() =>
      'Leaderboard($gameId, level: $levelNumber, total: $totalEntries, '
      'entries: ${entries.length}, standing: $playerStanding, '
      'guest: $viewedAsGuest, fetchedAt: $fetchedAt, stale: $isStale)';
}

/// Parameter object selecting which **Leaderboard** to query.
final class LeaderboardQuery {
  final String gameId;
  final int? levelNumber;

  const LeaderboardQuery({required this.gameId, this.levelNumber});
}
