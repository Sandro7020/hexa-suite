import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/network/connectivity_plus_monitor.dart';
import 'package:hexa/infrastructure/network/manual_connectivity_monitor.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('connectivityMonitorProvider platform wiring', () {
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    test('should_wire_connectivity_plus_monitor_when_running_on_android', () {
      // Given
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final container = ProviderContainer();
      addTearDown(container.dispose);

      // When
      final monitor = container.read(connectivityMonitorProvider);

      // Then
      expect(monitor, isA<ConnectivityPlusMonitor>());
    });

    test(
      'should_close_monitor_stream_when_provider_container_is_disposed',
      () async {
        // Given
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        final container = ProviderContainer();
        final monitor = container.read(connectivityMonitorProvider);
        final closed = Completer<void>();
        monitor.onConnectivityChanged.listen(null, onDone: closed.complete);

        // When
        container.dispose();

        // Then
        await closed.future;
      },
    );

    test(
      'should_wire_idle_manual_monitor_when_running_on_another_platform',
      () {
        // Given
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        final container = ProviderContainer();
        addTearDown(container.dispose);

        // When
        final monitor = container.read(connectivityMonitorProvider);

        // Then
        expect(monitor, isA<ManualConnectivityMonitor>());
      },
    );
  });
}
