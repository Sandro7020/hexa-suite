import 'package:hexa/application/application.dart';

/// Explicit offline fallback [ILevelCatalogApiClient] wired when
/// `API_BASE_URL` is not configured (ADR-0012, ADR-0013, BR-G1): the
/// **Bundled Level**s stay the whole **Level Catalog**.
final class UnconfiguredLevelCatalogApiClient
    implements ILevelCatalogApiClient {
  const UnconfiguredLevelCatalogApiClient();

  @override
  Future<LevelCatalogFetch> fetchCatalog(String gameId, {String? etag}) async {
    throw const NetworkUnavailableException(
      'Backend API_BASE_URL is not configured',
    );
  }
}
