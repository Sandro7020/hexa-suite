import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/persistence/in_memory_downloaded_level_store.dart';

import '../../_support/fakes/fake_connectivity_monitor.dart';
import '../../_support/fakes/fake_level_catalog_api_client.dart';

/// Hand-written logger recording each message with its severity.
final class _RecordingLogger implements ILogger {
  final List<String> warnings = <String>[];
  final List<String> errors = <String>[];

  @override
  void warning(String message) => warnings.add(message);

  @override
  void error(String message) => errors.add(message);
}

void main() {
  group('Level Catalog sync logging wiring', () {
    test('should_log_offline_sync_through_decorator_when_app_start_sync_cannot_reach_backend', () async {
      // Given
      final logger = _RecordingLogger();
      final container = ProviderContainer(
        overrides: [
          loggerProvider.overrideWithValue(logger),
          levelCatalogApiClientProvider.overrideWithValue(
            FakeLevelCatalogApiClient(
              error: const NetworkUnavailableException(),
            ),
          ),
          connectivityMonitorProvider.overrideWith((ref) {
            final monitor = FakeConnectivityMonitor();
            ref.onDispose(monitor.dispose);
            return monitor;
          }),
          downloadedLevelStoreProvider.overrideWith(
            (ref) => InMemoryDownloadedLevelStore(),
          ),
        ],
      );
      addTearDown(container.dispose);

      // When
      final results = await container
          .read(levelCatalogSyncCoordinatorProvider)
          .onAppStarted();

      // Then
      expect(results.single.status, LevelCatalogSyncStatus.offline);
      expect(logger.warnings.single, contains('hexa_fit'));
      expect(logger.errors, isEmpty);
    });
  });
}
