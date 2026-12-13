import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/infrastructure/network/connectivity_plus_monitor.dart';

const _none = [ConnectivityResult.none];
const _wifi = [ConnectivityResult.wifi];

/// Builds a monitor over an injected `connectivity_plus` event stream and
/// initial check, and records what it emits.
final class _Harness {
  final StreamController<List<ConnectivityResult>> events =
      StreamController<List<ConnectivityResult>>();
  final List<bool> emitted = <bool>[];
  late final ConnectivityPlusMonitor monitor;

  _Harness({Future<List<ConnectivityResult>> Function()? initialCheck}) {
    monitor = ConnectivityPlusMonitor(
      events: events.stream,
      checkConnectivity: initialCheck ?? () async => _wifi,
    );
    monitor.onConnectivityChanged.listen(emitted.add);
  }

  Future<void> send(List<List<ConnectivityResult>> batch) async {
    batch.forEach(events.add);
    await pumpEventQueue();
  }
}

void main() {
  group('ConnectivityPlusMonitor', () {
    test(
      'should_emit_true_once_when_connectivity_returns_after_being_lost',
      () async {
        // Given
        final harness = _Harness();
        await pumpEventQueue();

        // When
        await harness.send([
          _none,
          _wifi,
          _wifi,
          const [ConnectivityResult.mobile],
        ]);

        // Then
        expect(harness.emitted, [false, true]);
        await harness.monitor.dispose();
      },
    );

    test(
      'should_not_emit_when_first_event_repeats_initial_online_state',
      () async {
        // Given — Android reports the current state on subscribe
        final harness = _Harness();
        await pumpEventQueue();

        // When
        await harness.send([_wifi]);

        // Then
        expect(harness.emitted, isEmpty);
        await harness.monitor.dispose();
      },
    );

    test(
      'should_emit_true_when_app_started_offline_and_connectivity_arrives',
      () async {
        // Given — the initial check reports no network
        final harness = _Harness(initialCheck: () async => _none);
        await pumpEventQueue();

        // When
        await harness.send([_none, _wifi]);

        // Then
        expect(harness.emitted, [true]);
        await harness.monitor.dispose();
      },
    );

    test(
      'should_treat_mixed_results_as_online_when_any_interface_is_connected',
      () async {
        // Given
        final harness = _Harness(initialCheck: () async => _none);
        await pumpEventQueue();

        // When
        await harness.send([
          const [ConnectivityResult.vpn, ConnectivityResult.none],
        ]);

        // Then
        expect(harness.emitted, [true]);
        await harness.monitor.dispose();
      },
    );

    test(
      'should_assume_online_and_keep_listening_when_platform_reports_errors',
      () async {
        // Given — the initial check fails, as without the native plugin
        final harness = _Harness(
          initialCheck: () => Future.error(StateError('no plugin')),
        );
        await pumpEventQueue();

        // When
        harness.events.addError(StateError('stream error'));
        await harness.send([_none, _wifi]);

        // Then
        expect(harness.emitted, [false, true]);
        await harness.monitor.dispose();
      },
    );

    test(
      'should_keep_state_from_first_event_when_initial_check_resolves_later',
      () async {
        // Given — the initial check is still pending
        final check = Completer<List<ConnectivityResult>>();
        final harness = _Harness(initialCheck: () => check.future);

        // When — the platform reports offline, then the stale check online
        await harness.send([_none]);
        check.complete(_wifi);
        await pumpEventQueue();
        await harness.send([_wifi]);

        // Then — the stale check did not hide the regain
        expect(harness.emitted, [false, true]);
        await harness.monitor.dispose();
      },
    );

    test('should_close_stream_and_stop_listening_when_disposed', () async {
      // Given
      final harness = _Harness();
      final done = Completer<void>();
      harness.monitor.onConnectivityChanged.listen(null, onDone: done.complete);

      // When
      await harness.monitor.dispose();

      // Then
      await done.future;
      expect(harness.events.hasListener, isFalse);
    });
  });
}
