import 'dart:async';

import 'package:hexa/application/application.dart';

/// Hand-written [ILevelCatalogApiClient] scripted per sync: serves
/// [levelsByGameId] with [servedEtag], answers `304` while [notModified] is set, or
/// fails with [error]. It records each request's `gameId` and `If-None-Match`
/// ETag, and can hold every response until [release] is called (to observe
/// the UI before a sync completes).
final class FakeLevelCatalogApiClient implements ILevelCatalogApiClient {
  final Map<String, List<DownloadedLevel>> levelsByGameId;
  String? servedEtag;
  bool notModified;
  Object? error;
  final List<String> requestedGameIds = <String>[];
  final List<String?> sentEtags = <String?>[];
  Completer<void>? _gate;

  FakeLevelCatalogApiClient({
    Map<String, List<DownloadedLevel>>? levelsByGameId,
    this.servedEtag,
    this.notModified = false,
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
  Future<LevelCatalogFetch> fetchCatalog(String gameId, {String? etag}) async {
    requestedGameIds.add(gameId);
    sentEtags.add(etag);
    final gate = _gate;
    if (gate != null) await gate.future;
    final failure = error;
    if (failure != null) throw failure;
    if (notModified) return const LevelCatalogNotModified();
    return LevelCatalogResponse(
      levels: levelsByGameId[gameId] ?? const <DownloadedLevel>[],
      etag: servedEtag,
    );
  }
}
