import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:http/http.dart' as http;

import 'http_client_support.dart';

/// REST HTTP implementation of [ILeaderboardApiClient] over
/// `GET /api/v1/leaderboard` using `package:http` (`UC-017`, `RF-012`).
///
/// The bearer token is optional: the backend serves Guests too, returning no
/// **Player Standing**. Pure Dart so contract tests run under `dart test`.
final class HttpLeaderboardApiClient implements ILeaderboardApiClient {
  final Uri _baseUrl;
  final http.Client _client;
  final bool _ownsClient;
  final Duration _timeout;
  final LeaderboardMapper _mapper;

  HttpLeaderboardApiClient({
    required Uri baseUrl,
    http.Client? client,
    this._timeout = const Duration(seconds: 15),
    this._mapper = const LeaderboardMapper(),
  }) : _baseUrl = HttpClientSupport.stripTrailingSlash(baseUrl),
       _client = client ?? http.Client(),
       _ownsClient = client == null;

  @override
  Future<Leaderboard> fetchLeaderboard({
    required String gameId,
    int? levelNumber,
    required int limit,
    String? accessToken,
  }) async {
    final uri =
        HttpClientSupport.resolveEndpoint(
          _baseUrl,
          '/api/v1/leaderboard',
        ).replace(
          queryParameters: <String, String>{
            'gameId': gameId,
            if (levelNumber != null) 'levelNumber': '$levelNumber',
            'limit': '$limit',
          },
        );
    final response = await HttpClientSupport.send(
      () => _client.get(
        uri,
        headers: <String, String>{
          'Accept': 'application/json',
          if (accessToken != null) 'Authorization': 'Bearer $accessToken',
        },
      ),
      timeout: _timeout,
    );

    if (response.statusCode == 200) {
      try {
        return _mapper.decode(response.body);
      } on FormatException {
        throw const NetworkUnavailableException(
          'Malformed leaderboard response from server',
        );
      }
    }

    throw LeaderboardErrorMapper.mapError(
      statusCode: response.statusCode,
      body: response.body,
    );
  }

  /// Releases the underlying HTTP client when owned by this instance.
  void close() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
