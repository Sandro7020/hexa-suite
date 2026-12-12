import 'package:hexa/application/application.dart';

/// Explicit offline fallback [ILevelCatalogApiClient] wired when
/// `API_BASE_URL` is not configured (ADR-0012, ADR-0013, BR-G1): the
/// **Bundled Level**s stay the whole **Level Catalog**.
final class UnconfiguredLevelCatalogApiClient
    implements ILevelCatalogApiClient {
  const UnconfiguredLevelCatalogApiClient();

  @override
  Future<LevelCatalogResponse> fetchCatalog(String gameId) async {
    throw const NetworkUnavailableException(
      'Backend API_BASE_URL is not configured',
    );
  }
}
