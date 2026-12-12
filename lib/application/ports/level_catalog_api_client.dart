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

/// Result of a successful Level Catalog fetch: the server's levels of one
/// `gameId` ordered by **Level Number**, and the response `ETag` if any.
final class LevelCatalogResponse {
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
  /// Fetches the active levels of [gameId].
  ///
  /// Throws `NetworkUnavailableException` when offline, on transport or
  /// non-success HTTP errors, or when the response is malformed.
  Future<LevelCatalogResponse> fetchCatalog(String gameId);
}
