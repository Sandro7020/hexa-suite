import 'package:hexa/domain/domain.dart';

import 'level_catalog_api_client.dart';

/// Maps a **Downloaded Level** of one variant into its [LevelConfig]
/// (ADR-0013). One mapper per level-based variant; a `gameId` without a
/// registered mapper is never synced.
abstract interface class IDownloadedLevelMapper {
  /// The `gameId` whose server config this mapper reads.
  String get gameId;

  /// Builds the level config; its `levelId` is derived from the **Level
  /// Number**.
  ///
  /// Throws [FormatException] when the config is malformed or invalid, so the
  /// level is skipped (`UC-002 E1`).
  LevelConfig<Object?> map(DownloadedLevel level);
}
