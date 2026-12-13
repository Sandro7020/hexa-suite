import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/network/http_leaderboard_api_client.dart';
import 'package:hexa/infrastructure/network/unconfigured_leaderboard_api_client.dart';

void main() {
  group('leaderboardApiClientProvider API_BASE_URL wiring', () {
    test('should_wire_unconfigured_leaderboard_api_client_when_api_base_url_is_empty', () async {
      // Given
      final container = ProviderContainer(
        overrides: [apiBaseUrlProvider.overrideWithValue('')],
      );
      addTearDown(container.dispose);

      // When
      final client = container.read(leaderboardApiClientProvider);

      // Then
      expect(client, isA<UnconfiguredLeaderboardApiClient>());
      await expectLater(
        () => client.fetchLeaderboard(gameId: 'hexa_lines', limit: 50),
        throwsA(isA<NetworkUnavailableException>()),
      );
    });

    test(
      'should_wire_http_leaderboard_api_client_when_api_base_url_is_configured',
      () {
        // Given
        final container = ProviderContainer(
          overrides: [
            apiBaseUrlProvider.overrideWithValue('https://api.hexasuite.test'),
          ],
        );
        addTearDown(container.dispose);

        // When
        final client = container.read(leaderboardApiClientProvider);

        // Then
        expect(client, isA<HttpLeaderboardApiClient>());
      },
    );
  });
}
