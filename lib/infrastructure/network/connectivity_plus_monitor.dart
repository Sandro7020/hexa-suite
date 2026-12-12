import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:hexa/application/application.dart';

/// [IConnectivityMonitor] backed by `connectivity_plus` (`UC-016 E1`,
/// `AC-016-3`, `ADR-0012`, `ADR-0013`).
///
/// Maps platform events to online (any connected interface) or offline
/// (`ConnectivityResult.none` only) and emits only real transitions: `false`
/// when connectivity is lost and `true` when it returns, once each. The app
/// is assumed online at start (its startup syncs already ran) until the
/// initial check or the first event says otherwise, so the state Android
/// reports on subscribe does not trigger a second sync. Errors delivered on
/// the event stream or by the initial check are ignored (the state stays as
/// it was).
final class ConnectivityPlusMonitor implements IConnectivityMonitor {
  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  late final StreamSubscription<List<ConnectivityResult>> _subscription;
  bool _online = true;
  bool _eventSeen = false;

  /// Listens to [events] and seeds the state from [checkConnectivity]; tests
  /// inject both, production uses [ConnectivityPlusMonitor.platform].
  ConnectivityPlusMonitor({
    required Stream<List<ConnectivityResult>> events,
    required Future<List<ConnectivityResult>> Function() checkConnectivity,
  }) {
    _subscription = events.listen(_onEvent, onError: (Object _) {});
    unawaited(_seed(checkConnectivity));
  }

  /// Monitor over the device's `connectivity_plus` plugin.
  factory ConnectivityPlusMonitor.platform() {
    final connectivity = Connectivity();
    return ConnectivityPlusMonitor(
      events: connectivity.onConnectivityChanged,
      checkConnectivity: connectivity.checkConnectivity,
    );
  }

  @override
  Stream<bool> get onConnectivityChanged => _controller.stream;

  Future<void> _seed(
    Future<List<ConnectivityResult>> Function() checkConnectivity,
  ) async {
    try {
      final results = await checkConnectivity();
      if (!_eventSeen) _online = _isOnline(results);
    } on Object {
      // Keep assuming online.
    }
  }

  void _onEvent(List<ConnectivityResult> results) {
    _eventSeen = true;
    final online = _isOnline(results);
    if (online == _online) return;
    _online = online;
    if (!_controller.isClosed) _controller.add(online);
  }

  static bool _isOnline(List<ConnectivityResult> results) =>
      results.any((result) => result != ConnectivityResult.none);

  @override
  Future<void> dispose() async {
    await _subscription.cancel();
    await _controller.close();
  }
}
