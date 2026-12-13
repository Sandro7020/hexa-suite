import '../auth/auth_exceptions.dart';
import '../ports/downloaded_level_mapper.dart';
import '../ports/downloaded_level_store.dart';
import '../ports/level_catalog_api_client.dart';
import 'use_case.dart';

/// How one Level Catalog sync of a `gameId` ended.
enum LevelCatalogSyncStatus {
  /// The cached **Downloaded Level**s changed; the catalog changes on next
  /// read.
  updated,

  /// The backend answered `304 Not Modified` or served what is already
  /// cached; the catalog is the same.
  unchanged,

  /// The backend is unreachable or unconfigured; the cache is untouched.
  offline,

  /// The download or the cache write failed; the cache is untouched.
  failed,

  /// The `gameId` has no registered downloaded-level mapper; nothing ran.
  unsupported,
}

/// A served **Downloaded Level** that failed validation, or a served entry
/// whose envelope could not be read, and was not stored (ADR-0013): its last
/// valid cached copy, the **Bundled Level** or a gap stands in for it.
final class SkippedLevel {
  /// The skipped entry's **Level Number**, or `null` when even that could not
  /// be read.
  final int? levelNumber;
  final String reason;

  const SkippedLevel({required this.levelNumber, required this.reason});

  @override
  bool operator ==(Object other) =>
      other is SkippedLevel &&
      other.levelNumber == levelNumber &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(levelNumber, reason);

  @override
  String toString() => 'SkippedLevel($levelNumber, $reason)';
}

/// Output of [SyncLevelCatalogUseCase].
final class LevelCatalogSyncResult {
  final String gameId;
  final LevelCatalogSyncStatus status;

  /// Served levels or entries that failed validation, ordered by **Level
  /// Number**, entries without a readable number last.
  final List<SkippedLevel> skipped;

  const LevelCatalogSyncResult({
    required this.gameId,
    required this.status,
    this.skipped = const <SkippedLevel>[],
  });

  /// Whether the cache changed, so the catalog differs on the next read.
  bool get catalogChanged => status == LevelCatalogSyncStatus.updated;

  @override
  String toString() =>
      'LevelCatalogSyncResult($gameId, $status, '
      'skipped: $skipped)';
}

/// Syncs the **Level Catalog** of one `gameId` (RF-013, ADR-0013): the port
/// the background coordinator runs, implemented by [SyncLevelCatalogUseCase]
/// and its AOP decorators.
abstract interface class ISyncLevelCatalog
    implements IUseCase<String, LevelCatalogSyncResult> {
  /// The `gameId`s that can be synced.
  Iterable<String> get gameIds;
}

/// Generic use case downloading the **Level Catalog** of one `gameId` into
/// the local cache (RF-013, ADR-0013). Runs for guests and signed-in players
/// alike (the endpoint is public).
///
/// Only `gameId`s with a registered [IDownloadedLevelMapper] are synced.
/// Each outcome is handled as ADR-0013 decides:
/// - `304`: nothing changes ([LevelCatalogSyncStatus.unchanged]);
/// - `200 []`: the cache and `ETag` are cleared, so only **Bundled Level**s
///   remain;
/// - `200` with levels: valid levels are stored and numbers no longer
///   served are removed. An invalid level, or an entry whose envelope could
///   not be read, is a [SkippedLevel]: its last valid cached copy is kept if
///   its Level Number is known, and the rest of the download still applies. The `ETag` is stored only when nothing was
///   skipped, so the next sync is a full download;
/// - a failure leaves the cache and `ETag` untouched.
///
/// Never throws. [onCatalogChanged] fires after the cache changed so readers
/// pick it up on their next read; a running game is never altered.
final class SyncLevelCatalogUseCase implements ISyncLevelCatalog {
  final ILevelCatalogApiClient _apiClient;
  final IDownloadedLevelStore _store;
  final Map<String, IDownloadedLevelMapper> _mappers;
  final void Function(String gameId)? _onCatalogChanged;

  SyncLevelCatalogUseCase({
    required this._apiClient,
    required this._store,
    required Iterable<IDownloadedLevelMapper> mappers,
    this._onCatalogChanged,
  }) : _mappers = {for (final mapper in mappers) mapper.gameId: mapper};

  @override
  Iterable<String> get gameIds => _mappers.keys;

  @override
  Future<LevelCatalogSyncResult> call(String gameId) async {
    final mapper = _mappers[gameId];
    if (mapper == null) {
      return _result(gameId, LevelCatalogSyncStatus.unsupported);
    }
    final _Applied applied;
    try {
      final fetch = await _apiClient.fetchCatalog(
        gameId,
        etag: await _store.loadEtag(gameId),
      );
      switch (fetch) {
        case LevelCatalogNotModified():
          return _result(gameId, LevelCatalogSyncStatus.unchanged);
        case LevelCatalogResponse(:final levels, :final rejected, :final etag):
          applied = await _apply(gameId, mapper, levels, rejected, etag);
      }
    } on NetworkUnavailableException {
      return _result(gameId, LevelCatalogSyncStatus.offline);
    } on Object {
      return _result(gameId, LevelCatalogSyncStatus.failed);
    }
    if (applied.changed) _onCatalogChanged?.call(gameId);
    return _result(
      gameId,
      applied.changed
          ? LevelCatalogSyncStatus.updated
          : LevelCatalogSyncStatus.unchanged,
      skipped: applied.skipped,
    );
  }

  /// Stores the valid [served] levels (falling back to the last valid cached
  /// copy of each invalid level and of each [rejected] entry with a known
  /// Level Number) and reports the skips and whether the cached levels
  /// changed.
  Future<_Applied> _apply(
    String gameId,
    IDownloadedLevelMapper mapper,
    List<DownloadedLevel> served,
    List<RejectedLevelEntry> rejected,
    String? etag,
  ) async {
    final cachedLevels = await _store.load(gameId);
    final cached = {for (final level in cachedLevels) level.levelNumber: level};
    final kept = <int, DownloadedLevel>{};
    final skipped = <SkippedLevel>[];
    void skip(int? levelNumber, String reason) {
      skipped.add(SkippedLevel(levelNumber: levelNumber, reason: reason));
      final lastValid = levelNumber == null ? null : cached[levelNumber];
      if (lastValid != null && _rejection(mapper, lastValid) == null) {
        kept.putIfAbsent(lastValid.levelNumber, () => lastValid);
      }
    }

    for (final level in served) {
      final reason = _rejection(mapper, level);
      if (reason == null) {
        kept[level.levelNumber] = level;
      } else {
        skip(level.levelNumber, reason);
      }
    }
    for (final entry in rejected) {
      skip(entry.levelNumber, entry.reason);
    }
    skipped.sort(
      (a, b) => (a.levelNumber ?? 1 << 30).compareTo(b.levelNumber ?? 1 << 30),
    );
    final allEntriesUnidentifiable =
        served.isEmpty &&
        rejected.isNotEmpty &&
        rejected.every((entry) => entry.levelNumber == null);
    final keptLevels = allEntriesUnidentifiable
        ? cachedLevels
        : kept.values.toList();
    await _store.replace(
      gameId,
      keptLevels,
      etag: served.isEmpty || skipped.isNotEmpty ? null : etag,
    );
    return (
      skipped: List<SkippedLevel>.unmodifiable(skipped),
      changed:
          !allEntriesUnidentifiable && !_sameLevels(cachedLevels, keptLevels),
    );
  }

  /// Whether [a] and [b] hold the same levels, regardless of order.
  static bool _sameLevels(List<DownloadedLevel> a, List<DownloadedLevel> b) {
    if (a.length != b.length) return false;
    final setA = a.toSet();
    return setA.length == a.length && b.every(setA.contains);
  }

  /// Why [mapper] rejects [level], or `null` when it maps.
  static String? _rejection(
    IDownloadedLevelMapper mapper,
    DownloadedLevel level,
  ) {
    try {
      mapper.map(level);
      return null;
    } on FormatException catch (error) {
      return error.message;
    } on Object catch (error) {
      return error.toString();
    }
  }

  static LevelCatalogSyncResult _result(
    String gameId,
    LevelCatalogSyncStatus status, {
    List<SkippedLevel> skipped = const <SkippedLevel>[],
  }) =>
      LevelCatalogSyncResult(gameId: gameId, status: status, skipped: skipped);
}

/// What [SyncLevelCatalogUseCase] applied from one served catalog.
typedef _Applied = ({List<SkippedLevel> skipped, bool changed});
