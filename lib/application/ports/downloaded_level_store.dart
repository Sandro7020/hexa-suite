import 'level_catalog_api_client.dart';

/// Local cache of valid **Downloaded Level**s per `gameId`, read for offline
/// play (RF-013, ADR-0013).
abstract interface class IDownloadedLevelStore {
  /// Cached levels of [gameId] ordered by **Level Number**; empty when none.
  Future<List<DownloadedLevel>> load(String gameId);

  /// Replaces every cached level of [gameId] with [levels].
  Future<void> replace(String gameId, List<DownloadedLevel> levels);
}
