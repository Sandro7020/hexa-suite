import 'package:hexa/adapters/persistence/persistence_schema.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Shared lazy-initialized SQLite database lifecycle helper (`C-002`,
/// `UC-015 A1`, `ADR-0009`).
///
/// Concurrent first-time callers share a single memoized `openDatabase` future;
/// failed opens clear the cached future so subsequent operations can retry.
final class AppDatabase {
  final String _databaseName;
  Future<Database>? _opening;

  AppDatabase({this._databaseName = PersistenceSchema.databaseFileName});

  /// Returns the open [Database] instance, opening and initializing the schema
  /// lazily on first access.
  Future<Database> open() {
    final existing = _opening;
    if (existing != null) {
      return existing;
    }
    late final Future<Database> future;
    future = _openInternal().catchError((Object error, StackTrace stackTrace) {
      if (identical(_opening, future)) {
        _opening = null;
      }
      Error.throwWithStackTrace(error, stackTrace);
    });
    _opening = future;
    return future;
  }

  /// Closes the underlying SQLite connection if it has been opened.
  Future<void> close() async {
    final pending = _opening;
    _opening = null;
    if (pending == null) {
      return;
    }
    try {
      final db = await pending;
      await db.close();
    } catch (_) {
      // Ignore close errors when the initial open failed.
    }
  }

  Future<Database> _openInternal() async {
    final databasesPath = await getDatabasesPath();
    final dbPath = p.join(databasesPath, _databaseName);
    return openDatabase(
      dbPath,
      version: PersistenceSchema.databaseVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
    try {
      // rawQuery is required on Android SQLite because PRAGMA journal_mode
      // returns a result row.
      await db.rawQuery('PRAGMA journal_mode = WAL');
      await db.execute('PRAGMA synchronous = NORMAL');
    } catch (_) {
      // Fall back to default journal mode if a platform SQLite build rejects WAL.
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE ${ProgressTable.tableName} (
        ${ProgressTable.colProfileId} TEXT NOT NULL DEFAULT '${PersistenceSchema.defaultProfileId}',
        ${ProgressTable.colGameId} TEXT NOT NULL,
        ${ProgressTable.colBestScore} INTEGER NOT NULL,
        ${ProgressTable.colUpdatedAt} INTEGER NOT NULL,
        ${ProgressTable.colPendingSync} INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (${ProgressTable.colProfileId}, ${ProgressTable.colGameId})
      )
    ''');

    await db.execute('''
      CREATE TABLE ${LevelRecordsTable.tableName} (
        ${LevelRecordsTable.colProfileId} TEXT NOT NULL DEFAULT '${PersistenceSchema.defaultProfileId}',
        ${LevelRecordsTable.colGameId} TEXT NOT NULL,
        ${LevelRecordsTable.colLevelId} TEXT NOT NULL,
        ${LevelRecordsTable.colStars} INTEGER NOT NULL,
        ${LevelRecordsTable.colBestScore} INTEGER NOT NULL,
        ${LevelRecordsTable.colBestMoves} INTEGER NOT NULL,
        ${LevelRecordsTable.colBestElapsedMs} INTEGER NOT NULL,
        PRIMARY KEY (
          ${LevelRecordsTable.colProfileId},
          ${LevelRecordsTable.colGameId},
          ${LevelRecordsTable.colLevelId}
        ),
        FOREIGN KEY (
          ${LevelRecordsTable.colProfileId},
          ${LevelRecordsTable.colGameId}
        ) REFERENCES ${ProgressTable.tableName} (
          ${ProgressTable.colProfileId},
          ${ProgressTable.colGameId}
        ) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE ${SavedSessionsTable.tableName} (
        ${SavedSessionsTable.colProfileId} TEXT NOT NULL DEFAULT '${PersistenceSchema.defaultProfileId}',
        ${SavedSessionsTable.colGameId} TEXT NOT NULL,
        ${SavedSessionsTable.colSeed} INTEGER NOT NULL,
        ${SavedSessionsTable.colScore} INTEGER NOT NULL,
        ${SavedSessionsTable.colStatus} TEXT NOT NULL,
        ${SavedSessionsTable.colMoveCount} INTEGER NOT NULL,
        ${SavedSessionsTable.colRngState} INTEGER,
        ${SavedSessionsTable.colStateJson} TEXT NOT NULL,
        ${SavedSessionsTable.colSchemaVersion} INTEGER NOT NULL,
        ${SavedSessionsTable.colUpdatedAt} INTEGER NOT NULL,
        PRIMARY KEY (${SavedSessionsTable.colProfileId}, ${SavedSessionsTable.colGameId})
      )
    ''');

    await _createAppPreferencesTable(db);
    await _createAuthSessionTable(db);
    await _createDownloadedLevelTables(db);
    await _createLeaderboardCacheTable(db);
    await _createProgressMetricsTable(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createAppPreferencesTable(db);
    }
    if (oldVersion < 3) {
      await _addProgressPendingSyncColumn(db);
      await _createAuthSessionTable(db);
    }
    if (oldVersion < 4) {
      await _createDownloadedLevelTables(db);
    }
    if (oldVersion < 5) {
      await _createLeaderboardCacheTable(db);
    }
    if (oldVersion < 6) {
      await _createProgressMetricsTable(db);
    }
  }

  Future<void> _createAppPreferencesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${AppPreferencesTable.tableName} (
        ${AppPreferencesTable.colKey} TEXT PRIMARY KEY,
        ${AppPreferencesTable.colValue} TEXT NOT NULL
      )
    ''');
  }

  Future<void> _addProgressPendingSyncColumn(Database db) async {
    final columns = await db.rawQuery(
      'PRAGMA table_info(${ProgressTable.tableName})',
    );
    final hasColumn = columns.any(
      (column) => column['name'] == ProgressTable.colPendingSync,
    );
    if (!hasColumn) {
      await db.execute(
        'ALTER TABLE ${ProgressTable.tableName} '
        'ADD COLUMN ${ProgressTable.colPendingSync} INTEGER NOT NULL DEFAULT 0',
      );
    }
  }

  Future<void> _createAuthSessionTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${AuthSessionTable.tableName} (
        ${AuthSessionTable.colId} INTEGER PRIMARY KEY CHECK (${AuthSessionTable.colId} = ${AuthSessionTable.singletonId}),
        ${AuthSessionTable.colAccessToken} TEXT NOT NULL,
        ${AuthSessionTable.colExpiresAtMs} INTEGER,
        ${AuthSessionTable.colAccountId} TEXT NOT NULL,
        ${AuthSessionTable.colUsername} TEXT NOT NULL,
        ${AuthSessionTable.colEmail} TEXT NOT NULL,
        ${AuthSessionTable.colRole} TEXT NOT NULL
      )
    ''');
  }

  /// Device-global **Downloaded Level** cache and **Level Catalog** `ETag`
  /// (`ADR-0013`), added in schema v4.
  Future<void> _createDownloadedLevelTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DownloadedLevelsTable.tableName} (
        ${DownloadedLevelsTable.colGameId} TEXT NOT NULL,
        ${DownloadedLevelsTable.colLevelNumber} INTEGER NOT NULL,
        ${DownloadedLevelsTable.colVersion} INTEGER NOT NULL,
        ${DownloadedLevelsTable.colConfigJson} TEXT NOT NULL,
        PRIMARY KEY (
          ${DownloadedLevelsTable.colGameId},
          ${DownloadedLevelsTable.colLevelNumber}
        )
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${LevelCatalogSyncTable.tableName} (
        ${LevelCatalogSyncTable.colGameId} TEXT PRIMARY KEY,
        ${LevelCatalogSyncTable.colEtag} TEXT NOT NULL
      )
    ''');
  }

  /// Profile-scoped cache of the last **Leaderboard** per `gameId` and
  /// **Level Number** (`UC-017 E2`), added in schema v5.
  Future<void> _createLeaderboardCacheTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${LeaderboardCacheTable.tableName} (
        ${LeaderboardCacheTable.colProfileId} TEXT NOT NULL,
        ${LeaderboardCacheTable.colGameId} TEXT NOT NULL,
        ${LeaderboardCacheTable.colLevelNumber} INTEGER NOT NULL,
        ${LeaderboardCacheTable.colPayloadJson} TEXT NOT NULL,
        ${LeaderboardCacheTable.colFetchedAtMs} INTEGER NOT NULL,
        PRIMARY KEY (
          ${LeaderboardCacheTable.colProfileId},
          ${LeaderboardCacheTable.colGameId},
          ${LeaderboardCacheTable.colLevelNumber}
        )
      )
    ''');
  }

  /// Profile-scoped normalized monotonic progress metrics (`ADR-0014`), added
  /// in schema v6.
  Future<void> _createProgressMetricsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${ProgressMetricsTable.tableName} (
        ${ProgressMetricsTable.colProfileId} TEXT NOT NULL DEFAULT '${PersistenceSchema.defaultProfileId}',
        ${ProgressMetricsTable.colGameId} TEXT NOT NULL,
        ${ProgressMetricsTable.colMetricKey} TEXT NOT NULL,
        ${ProgressMetricsTable.colMetricValue} INTEGER NOT NULL,
        PRIMARY KEY (
          ${ProgressMetricsTable.colProfileId},
          ${ProgressMetricsTable.colGameId},
          ${ProgressMetricsTable.colMetricKey}
        ),
        FOREIGN KEY (
          ${ProgressMetricsTable.colProfileId},
          ${ProgressMetricsTable.colGameId}
        ) REFERENCES ${ProgressTable.tableName} (
          ${ProgressTable.colProfileId},
          ${ProgressTable.colGameId}
        ) ON DELETE CASCADE
      )
    ''');
  }
}
