import '../ports/logger.dart';
import '../use_cases/sync_level_catalog_use_case.dart';

/// Library-free AOP decorator over [ISyncLevelCatalog] logging what
/// developers need to diagnose bad server data or a failing backend
/// (RNF-08, ADR-0013):
/// - each [SkippedLevel] with its **Level Number** and reason, as a warning;
/// - an `offline` outcome, as a warning;
/// - a `failed` outcome, as an error.
///
/// A clean sync logs nothing. The wrapped result is always returned as is,
/// even when the logger throws.
final class LevelCatalogSyncLoggingDecorator implements ISyncLevelCatalog {
  final ISyncLevelCatalog _inner;
  final ILogger _logger;

  const LevelCatalogSyncLoggingDecorator({
    required this._inner,
    required this._logger,
  });

  @override
  Iterable<String> get gameIds => _inner.gameIds;

  @override
  Future<LevelCatalogSyncResult> call(String gameId) async {
    final result = await _inner(gameId);
    try {
      _log(result);
    } on Object {
      // Logging must never change the sync outcome.
    }
    return result;
  }

  void _log(LevelCatalogSyncResult result) {
    final gameId = result.gameId;
    for (final skip in result.skipped) {
      final what = skip.levelNumber == null
          ? 'an entry without a readable Level Number'
          : 'level ${skip.levelNumber}';
      _logger.warning(
        'Level catalog sync of $gameId skipped $what: ${skip.reason}',
      );
    }
    switch (result.status) {
      case LevelCatalogSyncStatus.offline:
        _logger.warning('Level catalog sync of $gameId is offline');
      case LevelCatalogSyncStatus.failed:
        _logger.error('Level catalog sync of $gameId failed');
      case LevelCatalogSyncStatus.updated ||
          LevelCatalogSyncStatus.unchanged ||
          LevelCatalogSyncStatus.unsupported:
        break;
    }
  }
}
