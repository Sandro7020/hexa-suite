import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:sqflite/sqflite.dart';

import 'app_database.dart';

/// Thin SQLite implementation of [ILeaderboardCacheRepository] backed by
/// [AppDatabase] and [LeaderboardCacheRowMapper]: one `leaderboard_cache` row
/// per (**Profile**, `gameId`, **Level Number**), replaced on every save
/// (`UC-017 E2`, `ADR-0009`).
final class SqliteLeaderboardCacheRepository
    implements ILeaderboardCacheRepository {
  final AppDatabase _database;
  final LeaderboardCacheRowMapper _mapper;

  SqliteLeaderboardCacheRepository({
    required this._database,
    this._mapper = const LeaderboardCacheRowMapper(),
  });

  @override
  Future<Leaderboard?> load({
    required String profileId,
    required String gameId,
    int? levelNumber,
  }) async {
    final db = await _database.open();
    final rows = await db.query(
      LeaderboardCacheTable.tableName,
      where:
          '${LeaderboardCacheTable.colProfileId} = ? AND '
          '${LeaderboardCacheTable.colGameId} = ? AND '
          '${LeaderboardCacheTable.colLevelNumber} = ?',
      whereArgs: <Object?>[
        profileId,
        gameId,
        LeaderboardCacheRowMapper.levelKey(levelNumber),
      ],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    try {
      return _mapper.fromRow(rows.first);
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> save(String profileId, Leaderboard leaderboard) async {
    final db = await _database.open();
    await db.insert(
      LeaderboardCacheTable.tableName,
      _mapper.toRow(profileId, leaderboard),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
