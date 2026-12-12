import 'level_catalog_api_client.dart';

/// Local cache of valid **Downloaded Level**s and the last **Level Catalog**
/// `ETag` per `gameId`, read for offline play (RF-013, RNF-15, ADR-0013).
abstract interface class IDownloadedLevelStore {
  /// Cached levels of [gameId] ordered by **Level Number**; empty when none.
  /// Unreadable entries are skipped.
  Future<List<DownloadedLevel>> load(String gameId);

  /// The `ETag` stored with the cached levels of [gameId], if any.
  Future<String?> loadEtag(String gameId);

  /// Atomically applies a sync result for [gameId]: upserts [levels],
  /// deletes cached Level Numbers absent from [levels], and stores [etag]
  /// (`null` clears it).
  Future<void> replace(
    String gameId,
    List<DownloadedLevel> levels, {
    required String? etag,
  });
}
