import 'package:hexa/application/application.dart';

/// Volatile [IDownloadedLevelStore] (ADR-0013): **Downloaded Level**s kept in
/// memory per `gameId`, so a sync lasts until the app closes. Used on Flutter
/// Web, where SQLite is unavailable (ADR-0001, ADR-0009).
final class InMemoryDownloadedLevelStore implements IDownloadedLevelStore {
  final Map<String, List<DownloadedLevel>> _byGameId =
      <String, List<DownloadedLevel>>{};
  final Map<String, String> _etags = <String, String>{};

  @override
  Future<List<DownloadedLevel>> load(String gameId) async =>
      _byGameId[gameId] ?? const <DownloadedLevel>[];

  @override
  Future<String?> loadEtag(String gameId) async => _etags[gameId];

  @override
  Future<void> replace(
    String gameId,
    List<DownloadedLevel> levels, {
    required String? etag,
  }) async {
    if (etag == null) {
      _etags.remove(gameId);
    } else {
      _etags[gameId] = etag;
    }
    final sorted = [...levels]
      ..sort((a, b) => a.levelNumber.compareTo(b.levelNumber));
    _byGameId[gameId] = List<DownloadedLevel>.unmodifiable(sorted);
  }
}
