import 'package:hexa/adapters/network/level_catalog_response_mapper.dart';
import 'package:hexa/application/application.dart';
import 'package:http/http.dart' as http;

import 'http_client_support.dart';

/// Public REST implementation of [ILevelCatalogApiClient] using
/// `package:http` (RF-013, ADR-0013). Sends no `Authorization` header: the
/// endpoint is public so guests download levels too.
///
/// Pure Dart (zero `package:flutter` imports) so contract tests in
/// `test/contracts/` execute directly under `dart test`.
final class HttpLevelCatalogApiClient implements ILevelCatalogApiClient {
  final Uri _baseUrl;
  final http.Client _client;
  final bool _ownsClient;
  final Duration _timeout;

  HttpLevelCatalogApiClient({
    required Uri baseUrl,
    http.Client? client,
    this._timeout = const Duration(seconds: 15),
  }) : _baseUrl = HttpClientSupport.stripTrailingSlash(baseUrl),
       _client = client ?? http.Client(),
       _ownsClient = client == null;

  @override
  Future<LevelCatalogFetch> fetchCatalog(String gameId, {String? etag}) async {
    final uri = HttpClientSupport.resolveEndpoint(
      _baseUrl,
      '/api/v1/levels',
    ).replace(queryParameters: <String, String>{'gameId': gameId});
    final response = await HttpClientSupport.send(
      () => _client.get(
        uri,
        headers: <String, String>{
          'Accept': 'application/json',
          'If-None-Match': ?etag,
        },
      ),
      timeout: _timeout,
    );

    if (response.statusCode == 304) {
      return const LevelCatalogNotModified();
    }
    if (response.statusCode == 400 || response.statusCode == 422) {
      throw ApiValidationException(
        message: 'Level catalog request rejected (HTTP ${response.statusCode})',
      );
    }
    if (response.statusCode != 200) {
      throw NetworkUnavailableException(
        'Level catalog request failed (HTTP ${response.statusCode})',
      );
    }
    try {
      final decoded = LevelCatalogResponseMapper.decode(
        response.body,
        gameId: gameId,
      );
      return LevelCatalogResponse(
        levels: decoded.levels,
        rejected: decoded.rejected,
        etag: response.headers['etag'],
      );
    } on FormatException {
      throw const NetworkUnavailableException(
        'Malformed level catalog response from server',
      );
    }
  }

  /// Releases the underlying HTTP client when owned by this instance.
  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
