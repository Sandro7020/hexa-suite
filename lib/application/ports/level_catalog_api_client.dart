/// One **Downloaded Level** as served by the backend **Level Catalog**
/// (`GET /api/v1/levels?gameId=…`, RF-013, ADR-0013).
///
/// Identified by its **Level Number**; [config] is the variant config kept in
/// its wire shape and mapped on read by an `IDownloadedLevelMapper`.
final class DownloadedLevel {
  final int levelNumber;
  final int version;
  final Map<String, Object?> config;

  DownloadedLevel({
    required this.levelNumber,
    required this.version,
    required Map<String, Object?> config,
  }) : config = Map<String, Object?>.unmodifiable(config);

  @override
  String toString() => 'DownloadedLevel($levelNumber, version: $version)';
}

/// Outcome of one Level Catalog fetch: [LevelCatalogNotModified] or
/// [LevelCatalogResponse] (ADR-0013).
sealed class LevelCatalogFetch {
  const LevelCatalogFetch();
}

/// The backend answered `304 Not Modified` to the stored `ETag`: the cached
/// **Downloaded Level**s are still current.
final class LevelCatalogNotModified extends LevelCatalogFetch {
  const LevelCatalogNotModified();
}

/// The backend served the active levels of one `gameId` ordered by **Level
/// Number** (possibly none), and the response `ETag` if any.
final class LevelCatalogResponse extends LevelCatalogFetch {
  final List<DownloadedLevel> levels;
  final String? etag;

  LevelCatalogResponse({required Iterable<DownloadedLevel> levels, this.etag})
    : levels = List<DownloadedLevel>.unmodifiable(levels);
}

/// Outbound public Level Catalog API port (RF-013, ADR-0013). No
/// authentication: guests download levels too.
///
/// Implemented in `lib/infrastructure/network/` via `package:http` when
/// `API_BASE_URL` is configured, or an explicit offline fallback when unset.
abstract interface class ILevelCatalogApiClient {
  /// Fetches the active levels of [gameId], sending [etag] (the one stored
  /// with the cache) as `If-None-Match` when given.
  ///
  /// Throws `NetworkUnavailableException` when offline, on transport errors,
  /// timeouts, `429`, `5xx` or a malformed response, and
  /// `ApiValidationException` when the backend rejects the request (`400`, `422`).
  Future<LevelCatalogFetch> fetchCatalog(String gameId, {String? etag});
}
