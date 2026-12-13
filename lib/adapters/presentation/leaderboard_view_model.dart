import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';

/// Display status of the selected **Leaderboard** tab (`UC-017`).
enum LeaderboardStatus {
  /// The ranking is being fetched for the first time on this tab.
  loading,

  /// At least one **Leaderboard Entry** is shown.
  loaded,

  /// Nobody is ranked yet (`UC-017 A1`).
  empty,

  /// The ranking could not be fetched (`UC-017 E2`).
  error,
}

/// Immutable state exposed by [LeaderboardViewModel] (`ADR-0003`).
final class LeaderboardViewState {
  /// Registered variant `gameId`s, one tab each, in registry order.
  final List<String> tabs;
  final String? selectedGameId;
  final LeaderboardStatus status;
  final Leaderboard? leaderboard;

  LeaderboardViewState({
    required Iterable<String> tabs,
    this.selectedGameId,
    this.status = LeaderboardStatus.loading,
    this.leaderboard,
  }) : tabs = List<String>.unmodifiable(tabs);

  List<LeaderboardEntry> get entries =>
      leaderboard?.entries ?? const <LeaderboardEntry>[];
}

/// Listener callback invoked whenever [LeaderboardViewModel.state] changes.
typedef LeaderboardStateListener = void Function(LeaderboardViewState state);

/// Flutter-free ViewModel driving the generic Leaderboard screen: one tab per
/// registered **GameVariant**, never branching on a variant's identity
/// (`UC-017`, `ADR-0003`).
final class LeaderboardViewModel {
  /// **Level Number** queried for level-based variants.
  static const int defaultLevelNumber = 1;

  final GameVariantRegistry _registry;
  final IUseCase<LeaderboardQuery, Leaderboard> _getLeaderboard;
  final List<LeaderboardStateListener> _listeners =
      <LeaderboardStateListener>[];
  late LeaderboardViewState _state;
  int _requestSerial = 0;

  LeaderboardViewModel({
    required this._registry,
    required this._getLeaderboard,
  }) {
    final tabs = [for (final variant in _registry.all) variant.gameId];
    _state = LeaderboardViewState(
      tabs: tabs,
      selectedGameId: tabs.isEmpty ? null : tabs.first,
    );
  }

  LeaderboardViewState get state => _state;

  void addListener(LeaderboardStateListener listener) {
    _listeners.add(listener);
  }

  void removeListener(LeaderboardStateListener listener) {
    _listeners.remove(listener);
  }

  void dispose() {
    _listeners.clear();
  }

  /// Loads the selected tab's ranking, showing the loading status meanwhile.
  Future<LeaderboardViewState> load() => _fetch(showLoading: true);

  /// Switches to the tab of [gameId] and loads its ranking.
  Future<LeaderboardViewState> selectTab(String gameId) {
    if (!_state.tabs.contains(gameId)) return Future.value(_state);
    _setState(LeaderboardViewState(tabs: _state.tabs, selectedGameId: gameId));
    return _fetch(showLoading: true);
  }

  /// Retries after a failure (`UC-017 E2`).
  Future<LeaderboardViewState> retry() => load();

  /// Re-fetches while keeping the current entries visible (pull-to-refresh).
  Future<LeaderboardViewState> refresh() => _fetch(showLoading: false);

  Future<LeaderboardViewState> _fetch({required bool showLoading}) async {
    final gameId = _state.selectedGameId;
    if (gameId == null) return _state;
    final serial = ++_requestSerial;
    if (showLoading) {
      _setState(
        LeaderboardViewState(tabs: _state.tabs, selectedGameId: gameId),
      );
    }

    final query = LeaderboardQuery(
      gameId: gameId,
      levelNumber: _registry.get(gameId).mode == GameMode.levels
          ? defaultLevelNumber
          : null,
    );

    LeaderboardViewState next;
    try {
      final leaderboard = await _getLeaderboard(query);
      next = LeaderboardViewState(
        tabs: _state.tabs,
        selectedGameId: gameId,
        status: leaderboard.isEmpty
            ? LeaderboardStatus.empty
            : LeaderboardStatus.loaded,
        leaderboard: leaderboard,
      );
    } on AuthSyncException {
      next = LeaderboardViewState(
        tabs: _state.tabs,
        selectedGameId: gameId,
        status: LeaderboardStatus.error,
      );
    }

    if (serial != _requestSerial) return _state;
    _setState(next);
    return _state;
  }

  void _setState(LeaderboardViewState next) {
    _state = next;
    for (final listener in List<LeaderboardStateListener>.of(_listeners)) {
      listener(_state);
    }
  }
}
