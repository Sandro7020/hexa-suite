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

  /// **Level Number**s offered for the selected tab; empty for endless
  /// variants and for a level-based variant whose catalog has no levels.
  final List<int> levelNumbers;
  final int? selectedLevelNumber;
  final LeaderboardStatus status;
  final Leaderboard? leaderboard;

  LeaderboardViewState({
    required Iterable<String> tabs,
    this.selectedGameId,
    Iterable<int> levelNumbers = const <int>[],
    this.selectedLevelNumber,
    this.status = LeaderboardStatus.loading,
    this.leaderboard,
  }) : tabs = List<String>.unmodifiable(tabs),
       levelNumbers = List<int>.unmodifiable(levelNumbers);

  List<LeaderboardEntry> get entries =>
      leaderboard?.entries ?? const <LeaderboardEntry>[];

  /// Whether [entry] is the signed-in player's own **Player Standing**, to be
  /// highlighted in the list.
  bool isPlayerStanding(LeaderboardEntry entry) =>
      entry.userId == leaderboard?.playerStanding?.userId;

  /// **Player Standing** to pin below the list because it falls outside the
  /// shown page; `null` when there is none or it is already highlighted.
  LeaderboardEntry? get pinnedStanding {
    if (status != LeaderboardStatus.loaded) return null;
    final standing = leaderboard?.playerStanding;
    if (standing == null || entries.any(isPlayerStanding)) return null;
    return standing;
  }

  /// Whether the shown ranking is the last cached one because the server
  /// could not be reached ("Data not up to date", `UC-017 E2`).
  bool get showsStaleNotice =>
      (status == LeaderboardStatus.loaded ||
          status == LeaderboardStatus.empty) &&
      (leaderboard?.isStale ?? false);

  /// Whether to offer the Guest "log in to appear in the ranking" call to
  /// action in place of a **Player Standing** (`UC-017 E1`).
  bool get showsGuestCallToAction =>
      (status == LeaderboardStatus.loaded ||
          status == LeaderboardStatus.empty) &&
      (leaderboard?.viewedAsGuest ?? false);

  /// Same tab, with [levelNumber] selected and the ranking about to load.
  LeaderboardViewState withLevel(int levelNumber) => LeaderboardViewState(
    tabs: tabs,
    selectedGameId: selectedGameId,
    levelNumbers: levelNumbers,
    selectedLevelNumber: levelNumber,
  );

  /// Same tab and level selection, with a new [status] and [leaderboard].
  LeaderboardViewState withResult(
    LeaderboardStatus status, [
    Leaderboard? leaderboard,
  ]) => LeaderboardViewState(
    tabs: tabs,
    selectedGameId: selectedGameId,
    levelNumbers: levelNumbers,
    selectedLevelNumber: selectedLevelNumber,
    status: status,
    leaderboard: leaderboard,
  );
}

/// Listener callback invoked whenever [LeaderboardViewModel.state] changes.
typedef LeaderboardStateListener = void Function(LeaderboardViewState state);

/// Flutter-free ViewModel driving the generic Leaderboard screen: one tab per
/// registered **GameVariant**, plus a **Level Number** choice for variants
/// whose play mode is `levels`, never branching on a variant's identity
/// (`UC-017`, `BR-017-2`, `ADR-0003`).
final class LeaderboardViewModel {
  final GameVariantRegistry _registry;
  final IUseCase<LeaderboardQuery, Leaderboard> _getLeaderboard;
  final IUseCase<String, List<int>> _listLevelNumbers;
  final List<LeaderboardStateListener> _listeners =
      <LeaderboardStateListener>[];
  late LeaderboardViewState _state;
  int _requestSerial = 0;

  LeaderboardViewModel({
    required this._registry,
    required this._getLeaderboard,
    required this._listLevelNumbers,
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

  /// Opens the selected tab: resolves its levels, then loads its ranking.
  Future<LeaderboardViewState> load() {
    final gameId = _state.selectedGameId;
    return gameId == null ? Future.value(_state) : _openTab(gameId);
  }

  /// Switches to the tab of [gameId] and loads its ranking.
  Future<LeaderboardViewState> selectTab(String gameId) {
    if (!_state.tabs.contains(gameId)) return Future.value(_state);
    return _openTab(gameId);
  }

  /// Switches the selected level-based tab to [levelNumber] and reloads.
  Future<LeaderboardViewState> selectLevel(int levelNumber) {
    if (!_state.levelNumbers.contains(levelNumber)) {
      return Future.value(_state);
    }
    _setState(_state.withLevel(levelNumber));
    return _fetch(showLoading: true);
  }

  /// Retries after a failure (`UC-017 E2`), keeping the chosen level when the
  /// tab's levels are already known.
  Future<LeaderboardViewState> retry() =>
      _state.selectedLevelNumber == null ? load() : _fetch(showLoading: true);

  /// Re-fetches while keeping the current entries visible (pull-to-refresh).
  Future<LeaderboardViewState> refresh() => _fetch(showLoading: false);

  Future<LeaderboardViewState> _openTab(String gameId) async {
    final serial = ++_requestSerial;
    _setState(LeaderboardViewState(tabs: _state.tabs, selectedGameId: gameId));

    final isLevelBased = _isLevelBased(gameId);
    final levelNumbers = isLevelBased
        ? await _listLevelNumbers(gameId)
        : const <int>[];
    if (serial != _requestSerial) return _state;

    _setState(
      LeaderboardViewState(
        tabs: _state.tabs,
        selectedGameId: gameId,
        levelNumbers: levelNumbers,
        selectedLevelNumber: levelNumbers.isEmpty ? null : levelNumbers.first,
      ),
    );
    if (isLevelBased && levelNumbers.isEmpty) {
      _setState(_state.withResult(LeaderboardStatus.empty));
      return _state;
    }
    return _fetch(showLoading: true);
  }

  Future<LeaderboardViewState> _fetch({required bool showLoading}) async {
    final gameId = _state.selectedGameId;
    if (gameId == null) return _state;
    final isLevelBased = _isLevelBased(gameId);
    if (isLevelBased && _state.selectedLevelNumber == null) return _state;

    final serial = ++_requestSerial;
    if (showLoading) {
      _setState(_state.withResult(LeaderboardStatus.loading));
    }
    final query = LeaderboardQuery(
      gameId: gameId,
      levelNumber: isLevelBased ? _state.selectedLevelNumber : null,
    );

    LeaderboardViewState next;
    try {
      final leaderboard = await _getLeaderboard(query);
      next = _state.withResult(
        leaderboard.isEmpty
            ? LeaderboardStatus.empty
            : LeaderboardStatus.loaded,
        leaderboard,
      );
    } on AuthSyncException {
      next = _state.withResult(LeaderboardStatus.error);
    }

    if (serial != _requestSerial) return _state;
    _setState(next);
    return _state;
  }

  bool _isLevelBased(String gameId) =>
      _registry.get(gameId).mode == GameMode.levels;

  void _setState(LeaderboardViewState next) {
    _state = next;
    for (final listener in List<LeaderboardStateListener>.of(_listeners)) {
      listener(_state);
    }
  }
}
