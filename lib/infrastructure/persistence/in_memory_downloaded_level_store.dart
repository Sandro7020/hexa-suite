import 'package:hexa/application/application.dart';

/// Volatile [IDownloadedLevelStore] (ADR-0013): **Downloaded Level**s kept in
/// memory per `gameId`, so a sync lasts until the app closes.
final class InMemoryDownloadedLevelStore implements IDownloadedLevelStore {
  final Map<String, List<DownloadedLevel>> _byGameId =
      <String, List<DownloadedLevel>>{};

  @override
  Future<List<DownloadedLevel>> load(String gameId) async =>
      _byGameId[gameId] ?? const <DownloadedLevel>[];

  @override
  Future<void> replace(String gameId, List<DownloadedLevel> levels) async {
    final sorted = [...levels]
      ..sort((a, b) => a.levelNumber.compareTo(b.levelNumber));
    _byGameId[gameId] = List<DownloadedLevel>.unmodifiable(sorted);
  }
}
