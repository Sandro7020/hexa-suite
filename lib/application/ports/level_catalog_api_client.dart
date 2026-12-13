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
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DownloadedLevel &&
          other.levelNumber == levelNumber &&
          other.version == version &&
          _deepEquals(other.config, config);

  @override
  int get hashCode => Object.hash(levelNumber, version, _deepHash(config));

  @override
  String toString() => 'DownloadedLevel($levelNumber, version: $version)';
}

bool _deepEquals(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key) || !_deepEquals(entry.value, b[entry.key])) {
        return false;
      }
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_deepEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

int _deepHash(Object? value) {
  if (value is Map) {
    final entries = value.entries
        .map((entry) => Object.hash(entry.key, _deepHash(entry.value)))
        .toList()
      ..sort();
    return Object.hashAll(entries);
  }
  if (value is List) {
    return Object.hashAll(value.map(_deepHash));
  }
  return value.hashCode;
}

/// A served entry whose envelope (`gameId`, `levelNumber`, `version`,
/// `config`) could not be read. It is skipped like any invalid level, without
/// failing the rest of the download (ADR-0013).
final class RejectedLevelEntry {
  /// The entry's **Level Number** when it is readable, otherwise `null`.
  final int? levelNumber;
  final String reason;

  const RejectedLevelEntry({required this.levelNumber, required this.reason});

  @override
  String toString() => 'RejectedLevelEntry($levelNumber, $reason)';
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
/// Number** (possibly none), the entries whose envelope could not be read,
/// and the response `ETag` if any.
final class LevelCatalogResponse extends LevelCatalogFetch {
  final List<DownloadedLevel> levels;
  final List<RejectedLevelEntry> rejected;
  final String? etag;

  LevelCatalogResponse({
    required Iterable<DownloadedLevel> levels,
    Iterable<RejectedLevelEntry> rejected = const <RejectedLevelEntry>[],
    this.etag,
  }) : levels = List<DownloadedLevel>.unmodifiable(levels),
       rejected = List<RejectedLevelEntry>.unmodifiable(rejected);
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
  /// An entry with an unreadable envelope is returned in
  /// [LevelCatalogResponse.rejected] instead of failing the response.
  ///
  /// Throws `NetworkUnavailableException` when offline, on transport errors,
  /// timeouts, `429`, `5xx` or a body that is not a JSON array, and
  /// `ApiValidationException` when the backend rejects the request (`400`, `422`).
  Future<LevelCatalogFetch> fetchCatalog(String gameId, {String? etag});
}
