import 'package:hexa/application/auth/profile_ids.dart';

/// Centralized pure-Dart metadata for local SQLite persistence (`ADR-0009`,
/// `ADR-0012`).
///
/// Shared between pure-Dart row mappers in `lib/adapters/persistence/` and the
/// thin `sqflite` infrastructure layer in `lib/infrastructure/persistence/`.
abstract final class PersistenceSchema {
  /// Relational SQLite schema version passed to `openDatabase`.
  static const int databaseVersion = 6;

  /// Default SQLite database filename under the platform databases directory.
  static const String databaseFileName = 'hexablock.db';

  /// Serialization format version stored inside `saved_sessions.schema_version`.
  static const int sessionPayloadSchemaVersion = 1;

  /// Default `profile_id` used for local guest play before account sync.
  static const String defaultProfileId = ProfileIds.guest;
}

/// Table and column constants for the `progress` SQLite table.
abstract final class ProgressTable {
  static const String tableName = 'progress';
  static const String colProfileId = 'profile_id';
  static const String colGameId = 'game_id';
  static const String colBestScore = 'best_score';
  static const String colUpdatedAt = 'updated_at';
  static const String colPendingSync = 'pending_sync';
}

/// Table and column constants for the `level_records` SQLite table.
abstract final class LevelRecordsTable {
  static const String tableName = 'level_records';
  static const String colProfileId = 'profile_id';
  static const String colGameId = 'game_id';
  static const String colLevelId = 'level_id';
  static const String colStars = 'stars';
  static const String colBestScore = 'best_score';
  static const String colBestMoves = 'best_moves';
  static const String colBestElapsedMs = 'best_elapsed_ms';
}

/// Table and column constants for the Profile-scoped `progress_metrics`
/// SQLite table storing variant-agnostic monotonic metrics, added in
/// schema v6 (`ADR-0014`).
abstract final class ProgressMetricsTable {
  static const String tableName = 'progress_metrics';
  static const String colProfileId = 'profile_id';
  static const String colGameId = 'game_id';
  static const String colMetricKey = 'metric_key';
  static const String colMetricValue = 'metric_value';
}

/// Table and column constants for the `saved_sessions` SQLite table.
abstract final class SavedSessionsTable {
  static const String tableName = 'saved_sessions';
  static const String colProfileId = 'profile_id';
  static const String colGameId = 'game_id';
  static const String colSeed = 'seed';
  static const String colScore = 'score';
  static const String colStatus = 'status';
  static const String colMoveCount = 'move_count';
  static const String colRngState = 'rng_state';
  static const String colStateJson = 'state_json';
  static const String colSchemaVersion = 'schema_version';
  static const String colUpdatedAt = 'updated_at';
}

/// Table and column constants for the device-global `app_preferences` SQLite
/// key-value table (`ADR-0010`).
abstract final class AppPreferencesTable {
  static const String tableName = 'app_preferences';
  static const String colKey = 'pref_key';
  static const String colValue = 'pref_value';

  static const String keyThemeMode = 'theme_mode';
  static const String keyLocale = 'locale';
  static const String keySfxEnabled = 'sfx_enabled';
  static const String keySfxVolume = 'sfx_volume';
}

/// Table and column constants for the single-row `auth_session` SQLite table
/// (`ADR-0012`, `UC-015`).
abstract final class AuthSessionTable {
  static const String tableName = 'auth_session';
  static const int singletonId = 1;
  static const String colId = 'id';
  static const String colAccessToken = 'access_token';
  static const String colExpiresAtMs = 'expires_at_ms';
  static const String colAccountId = 'account_id';
  static const String colUsername = 'username';
  static const String colEmail = 'email';
  static const String colRole = 'role';
}

/// Table and column constants for the device-global `downloaded_levels`
/// SQLite table: cached **Downloaded Level**s keyed by `gameId` and **Level
/// Number**, with the server `config` stored as received (`ADR-0013`).
abstract final class DownloadedLevelsTable {
  static const String tableName = 'downloaded_levels';
  static const String colGameId = 'game_id';
  static const String colLevelNumber = 'level_number';
  static const String colVersion = 'version';
  static const String colConfigJson = 'config_json';
}

/// Table and column constants for the device-global `level_catalog_sync`
/// SQLite table: the last **Level Catalog** `ETag` per `gameId` (`ADR-0013`).
abstract final class LevelCatalogSyncTable {
  static const String tableName = 'level_catalog_sync';
  static const String colGameId = 'game_id';
  static const String colEtag = 'etag';
}

/// Table and column constants for the Profile-scoped `leaderboard_cache`
/// SQLite table: the last **Leaderboard** fetched per (**Profile**, `gameId`,
/// **Level Number**), added in schema v5 (`UC-017 E2`).
abstract final class LeaderboardCacheTable {
  static const String tableName = 'leaderboard_cache';
  static const String colProfileId = 'profile_id';
  static const String colGameId = 'game_id';

  /// **Level Number**, or [noLevel] for endless variants: SQLite treats
  /// `NULL`s in a primary key as distinct, so `NULL` could never be replaced.
  static const String colLevelNumber = 'level_number';
  static const String colPayloadJson = 'payload_json';
  static const String colFetchedAtMs = 'fetched_at_ms';

  /// Stored [colLevelNumber] of a ranking that has no **Level Number**
  /// (**Level Number**s start at 1).
  static const int noLevel = 0;
}
