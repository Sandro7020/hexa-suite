import 'dart:async';

import 'package:hexa/application/application.dart';

/// Hand-written [ILevelCatalogApiClient] serving fixed **Downloaded Level**s
/// per `gameId`, optionally failing with [error] or holding every response
/// until [release] is called (to observe the UI before a sync completes).
final class FakeLevelCatalogApiClient implements ILevelCatalogApiClient {
  final Map<String, List<DownloadedLevel>> levelsByGameId;
  final String? etag;
  Object? error;
  final List<String> requestedGameIds = <String>[];
  Completer<void>? _gate;

  FakeLevelCatalogApiClient({
    Map<String, List<DownloadedLevel>>? levelsByGameId,
    this.etag,
    this.error,
    bool holdResponses = false,
  }) : levelsByGameId = levelsByGameId ?? <String, List<DownloadedLevel>>{},
       _gate = holdResponses ? Completer<void>() : null;

  /// Lets held responses complete.
  void release() {
    final gate = _gate;
    _gate = null;
    if (gate != null && !gate.isCompleted) gate.complete();
  }

  @override
  Future<LevelCatalogResponse> fetchCatalog(String gameId) async {
    requestedGameIds.add(gameId);
    final gate = _gate;
    if (gate != null) await gate.future;
    final failure = error;
    if (failure != null) throw failure;
    return LevelCatalogResponse(
      levels: levelsByGameId[gameId] ?? const <DownloadedLevel>[],
      etag: etag,
    );
  }
}
