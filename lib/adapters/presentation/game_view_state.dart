import 'package:hexa/domain/domain.dart';

/// Machine-readable non-blocking persistence warning codes exposed by
/// [GameViewState] for localization in the UI layer (`BR-G2`).
abstract final class GameWarningCodes {
  static const String progressLoadFailed = 'persistence.progress_load_failed';
  static const String progressSaveFailed = 'persistence.progress_save_failed';
  static const String sessionSaveFailed = 'persistence.session_save_failed';
}

/// Machine-readable error codes exposed by [GameViewState] for localization in
/// the UI layer (`UC-004 E1`, `BR-G2`).
abstract final class GameErrorCodes {
  static const String unexpectedTurnError = 'turn.unexpected_error';
}

/// Level context of a level-based session (`UC-010`, `UC-011`), derived from
/// the started config, its optional **Par** ([IParGoals]) and the catalog
/// position — never from the variant.
///
/// [stars] and [isNewRecord] are set once the **Level** is won: the stars this
/// attempt earned, and whether it improved the stored [LevelRecord].
final class GameLevelView {
  final String levelId;

  /// Display number of the level (catalog `order`); `null` when the level is
  /// not listed in the catalog.
  final int? order;
  final int? parMoves;
  final Duration? parTime;
  final String? nextLevelId;
  final int? stars;
  final bool isNewRecord;

  const GameLevelView({
    required this.levelId,
    this.order,
    this.parMoves,
    this.parTime,
    this.nextLevelId,
    this.stars,
    this.isNewRecord = false,
  });

  bool get hasNextLevel => nextLevelId != null;

  /// Whether this is known to be the catalog's last level (`UC-011 A1`);
  /// `false` when the catalog position is unknown.
  bool get isLastLevel => order != null && nextLevelId == null;

  /// Whether [moveCount] exceeds par moves (a star is lost).
  bool isOverParMoves(int moveCount) {
    final par = parMoves;
    return par != null && moveCount > par;
  }

  /// Whether [elapsed] exceeds par time (a star is lost).
  bool isOverParTime(Duration? elapsed) {
    final par = parTime;
    return par != null && elapsed != null && elapsed > par;
  }

  GameLevelView withResult({required int? stars, required bool isNewRecord}) =>
      GameLevelView(
        levelId: levelId,
        order: order,
        parMoves: parMoves,
        parTime: parTime,
        nextLevelId: nextLevelId,
        stars: stars,
        isNewRecord: isNewRecord,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GameLevelView &&
          other.levelId == levelId &&
          other.order == order &&
          other.parMoves == parMoves &&
          other.parTime == parTime &&
          other.nextLevelId == nextLevelId &&
          other.stars == stars &&
          other.isNewRecord == isNewRecord;

  @override
  int get hashCode => Object.hash(
    levelId,
    order,
    parMoves,
    parTime,
    nextLevelId,
    stars,
    isNewRecord,
  );

  @override
  String toString() =>
      'GameLevelView($levelId, order: $order, stars: $stars, '
      'isNewRecord: $isNewRecord)';
}

const Object _sentinel = Object();

/// Variant-agnostic immutable state exposed by [GameViewModel] (`ADR-0003`,
/// `ADR-0008`).
final class GameViewState<TBoardView> {
  final String gameId;
  final int score;
  final int bestScore;
  final bool isNewBest;
  final int moveCount;
  final GameStatus status;
  final bool isLoading;
  final bool isResolving;

  /// Whether play is paused (`UC-007`): the board is hidden and moves are
  /// refused until resumed.
  final bool isPaused;
  final TBoardView? boardView;
  final Rejection? lastRejection;
  final List<IDomainEvent> lastEvents;
  final String? errorCode;
  final String? persistenceWarningCode;
  final bool supportsUndo;
  final bool canUndo;
  final bool canRedo;
  final bool canContinue;
  final Duration? elapsed;

  /// Level context when playing a **Level**; `null` for endless sessions.
  final GameLevelView? level;

  GameViewState({
    required this.gameId,
    this.score = 0,
    this.bestScore = 0,
    this.isNewBest = false,
    this.moveCount = 0,
    this.status = GameStatus.playing,
    this.isLoading = false,
    this.isResolving = false,
    this.isPaused = false,
    this.boardView,
    this.lastRejection,
    Iterable<IDomainEvent> lastEvents = const <IDomainEvent>[],
    this.errorCode,
    this.persistenceWarningCode,
    this.supportsUndo = false,
    this.canUndo = false,
    this.canRedo = false,
    this.canContinue = false,
    this.elapsed,
    this.level,
  }) : lastEvents = List<IDomainEvent>.unmodifiable(lastEvents);

  factory GameViewState.initial(String gameId) =>
      GameViewState<TBoardView>(gameId: gameId, isLoading: true);

  /// Whether the session is currently in an active playing status and may be
  /// paused (including while initial loading is still in flight), returning
  /// `false` for terminal [GameStatus.won] and [GameStatus.lost] states.
  bool get canPause => status == GameStatus.playing;

  GameViewState<TBoardView> copyWith({
    String? gameId,
    int? score,
    int? bestScore,
    bool? isNewBest,
    int? moveCount,
    GameStatus? status,
    bool? isLoading,
    bool? isResolving,
    bool? isPaused,
    Object? boardView = _sentinel,
    Object? lastRejection = _sentinel,
    Iterable<IDomainEvent>? lastEvents,
    Object? errorCode = _sentinel,
    Object? persistenceWarningCode = _sentinel,
    bool? supportsUndo,
    bool? canUndo,
    bool? canRedo,
    bool? canContinue,
    Object? elapsed = _sentinel,
    Object? level = _sentinel,
  }) => GameViewState<TBoardView>(
    gameId: gameId ?? this.gameId,
    score: score ?? this.score,
    bestScore: bestScore ?? this.bestScore,
    isNewBest: isNewBest ?? this.isNewBest,
    moveCount: moveCount ?? this.moveCount,
    status: status ?? this.status,
    isLoading: isLoading ?? this.isLoading,
    isResolving: isResolving ?? this.isResolving,
    isPaused: isPaused ?? this.isPaused,
    boardView: identical(boardView, _sentinel)
        ? this.boardView
        : boardView as TBoardView?,
    lastRejection: identical(lastRejection, _sentinel)
        ? this.lastRejection
        : lastRejection as Rejection?,
    lastEvents: lastEvents ?? this.lastEvents,
    errorCode: identical(errorCode, _sentinel)
        ? this.errorCode
        : errorCode as String?,
    persistenceWarningCode: identical(persistenceWarningCode, _sentinel)
        ? this.persistenceWarningCode
        : persistenceWarningCode as String?,
    supportsUndo: supportsUndo ?? this.supportsUndo,
    canUndo: canUndo ?? this.canUndo,
    canRedo: canRedo ?? this.canRedo,
    canContinue: canContinue ?? this.canContinue,
    elapsed: identical(elapsed, _sentinel) ? this.elapsed : elapsed as Duration?,
    level: identical(level, _sentinel) ? this.level : level as GameLevelView?,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! GameViewState<TBoardView>) return false;
    if (other.gameId != gameId ||
        other.score != score ||
        other.bestScore != bestScore ||
        other.isNewBest != isNewBest ||
        other.moveCount != moveCount ||
        other.status != status ||
        other.isLoading != isLoading ||
        other.isResolving != isResolving ||
        other.isPaused != isPaused ||
        other.boardView != boardView ||
        other.lastRejection != lastRejection ||
        other.errorCode != errorCode ||
        other.persistenceWarningCode != persistenceWarningCode ||
        other.supportsUndo != supportsUndo ||
        other.canUndo != canUndo ||
        other.canRedo != canRedo ||
        other.canContinue != canContinue ||
        other.elapsed != elapsed ||
        other.level != level) {
      return false;
    }
    if (other.lastEvents.length != lastEvents.length) return false;
    for (var i = 0; i < lastEvents.length; i++) {
      if (other.lastEvents[i] != lastEvents[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    gameId,
    score,
    bestScore,
    isNewBest,
    moveCount,
    status,
    isLoading,
    isResolving,
    isPaused,
    boardView,
    lastRejection,
    Object.hashAll(lastEvents),
    errorCode,
    persistenceWarningCode,
    supportsUndo,
    canUndo,
    canRedo,
    canContinue,
    elapsed,
    level,
  );

  @override
  String toString() =>
      'GameViewState(gameId: $gameId, score: $score, bestScore: $bestScore, '
      'moveCount: $moveCount, status: $status, isLoading: $isLoading, '
      'isResolving: $isResolving, isPaused: $isPaused, '
      'canContinue: $canContinue)';
}
