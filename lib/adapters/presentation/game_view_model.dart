import 'dart:async';

import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';

import 'game_view_state.dart';
import 'variant_presenter.dart';

/// Listener callback invoked whenever [GameViewModel.state] changes.
typedef GameStateListener<TBoardView> =
    void Function(GameViewState<TBoardView> state);

/// Generic Flutter-free ViewModel driving the shared Game screen for any
/// registered variant (`ADR-0003`, `ADR-0008`).
final class GameViewModel<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>,
  TBoardView
> {
  final IGameVariantFactory<TCell, TMove, TState> _factory;
  final StartGameUseCase<TCell, TMove, TState> _startGameUseCase;
  final IUseCase<
    SubmitMoveInput<TCell, TMove, TState>,
    SubmitMoveOutput<TCell, TState>
  >
  _submitMoveUseCase;
  final IUseCase<
    UndoMoveInput<TCell, TMove, TState>,
    UndoMoveOutput<TCell, TState>
  >
  _undoMoveUseCase;
  final IUseCase<
    RedoMoveInput<TCell, TMove, TState>,
    RedoMoveOutput<TCell, TState>
  >
  _redoMoveUseCase;
  final IUseCase<
    ContinueGameInput<TCell, TMove, TState>,
    ContinueGameOutput<TCell, TState>
  >
  _continueGameUseCase;
  final IUseCase<PersistSessionInput, void>? _persistSessionUseCase;
  final IUseCase<LevelRef, LevelPosition?>? _locateLevelUseCase;
  final IUseCase<LevelRef, IGameConfig?>? _findLevelUseCase;
  final IVariantPresenter<TState, TBoardView> _presenter;
  final IAudioService? _audioService;
  final List<GameStateListener<TBoardView>> _listeners =
      <GameStateListener<TBoardView>>[];

  GameViewState<TBoardView> _state;
  RunningGame<TCell, TMove, TState>? _runningGame;
  IGameConfig? _config;
  IClock? _clock;
  bool _isNavigatingHistory = false;
  bool _isContinuing = false;
  bool _isStarting = false;
  bool _pauseRequested = false;
  int _startEpoch = 0;
  bool _disposed = false;

  GameViewModel({
    required String gameId,
    required this._factory,
    required this._startGameUseCase,
    IUseCase<
      SubmitMoveInput<TCell, TMove, TState>,
      SubmitMoveOutput<TCell, TState>
    >?
    submitMoveUseCase,
    IUseCase<
      UndoMoveInput<TCell, TMove, TState>,
      UndoMoveOutput<TCell, TState>
    >?
    undoMoveUseCase,
    IUseCase<
      RedoMoveInput<TCell, TMove, TState>,
      RedoMoveOutput<TCell, TState>
    >?
    redoMoveUseCase,
    IUseCase<
      ContinueGameInput<TCell, TMove, TState>,
      ContinueGameOutput<TCell, TState>
    >?
    continueGameUseCase,
    this._persistSessionUseCase,
    this._locateLevelUseCase,
    this._findLevelUseCase,
    required this._presenter,
    this._audioService,
  }) : _submitMoveUseCase =
           submitMoveUseCase ?? SubmitMoveUseCase<TCell, TMove, TState>(),
       _undoMoveUseCase =
           undoMoveUseCase ?? UndoMoveUseCase<TCell, TMove, TState>(),
       _redoMoveUseCase =
           redoMoveUseCase ?? RedoMoveUseCase<TCell, TMove, TState>(),
       _continueGameUseCase =
           continueGameUseCase ?? ContinueGameUseCase<TCell, TMove, TState>(),
       _state = GameViewState<TBoardView>.initial(gameId);

  GameViewState<TBoardView> get state => _state;

  void addListener(GameStateListener<TBoardView> listener) {
    _listeners.add(listener);
  }

  void removeListener(GameStateListener<TBoardView> listener) {
    _listeners.remove(listener);
  }

  void dispose() {
    _disposed = true;
    _runningGame?.dispose();
    _runningGame = null;
    _listeners.clear();
  }

  /// Starts a fresh deterministically seeded [GameSession] (`UC-003`) or
  /// resumes a [SavedSession] when [resume] is `true` (`UC-003 A1`), projecting
  /// its state into [state].
  Future<GameViewState<TBoardView>> start({
    IGameConfig? config,
    int? seedOverride,
    IClock? clock,
    bool resume = false,
  }) async {
    final epoch = ++_startEpoch;
    _isStarting = true;
    _pauseRequested = false;
    _runningGame?.dispose();
    _runningGame = null;
    _config = config;
    _clock = clock;
    _setState(
      _state.copyWith(
        isLoading: true,
        isResolving: false,
        isPaused: false,
        isNewBest: false,
        lastRejection: null,
        errorCode: null,
        persistenceWarningCode: null,
      ),
    );

    final StartGameOutput<TCell, TMove, TState> output;
    final GameLevelView? level;
    try {
      output = await _startGameUseCase(
        StartGameInput<TCell, TMove, TState>(
          factory: _factory,
          config: config,
          seedOverride: seedOverride,
          clock: clock,
          resume: resume,
        ),
      );
      if (_disposed || epoch != _startEpoch) {
        output.runningGame.dispose();
        return _state;
      }
      level = await _levelView(output.runningGame, config);
    } finally {
      if (epoch == _startEpoch) {
        _isStarting = false;
      }
    }

    if (_disposed || epoch != _startEpoch) {
      output.runningGame.dispose();
      return _state;
    }

    _runningGame?.dispose();
    _runningGame = output.runningGame;
    final session = output.runningGame.session;
    final shouldPause = _pauseRequested && session.status == GameStatus.playing;
    _pauseRequested = false;
    if (shouldPause) {
      output.runningGame.engine.pause();
    }
    final boardView = _presenter.present(
      session.state,
      lastEvents: const <IDomainEvent>[],
    );

    final nextState = GameViewState<TBoardView>(
      gameId: output.runningGame.gameId,
      score: session.score.value,
      bestScore: output.progress.bestScore,
      isNewBest: false,
      moveCount: session.moveCount,
      status: session.status,
      isLoading: false,
      isResolving: false,
      isPaused: shouldPause,
      boardView: boardView,
      lastRejection: null,
      lastEvents: const <IDomainEvent>[],
      errorCode: null,
      persistenceWarningCode: output.progressLoadFailed
          ? GameWarningCodes.progressLoadFailed
          : null,
      supportsUndo: output.runningGame.undoable != null,
      canUndo: shouldPause
          ? false
          : (output.runningGame.undoable?.canUndo ?? false),
      canRedo: shouldPause
          ? false
          : (output.runningGame.undoable?.canRedo ?? false),
      canContinue: output.runningGame.continuable?.canContinue ?? false,
      elapsed: output.runningGame.timed?.elapsed(),
      level: level,
    );

    _setState(nextState);
    return _state;
  }

  /// Level context of a level-based [running] game: **Par** comes from the
  /// started [config]'s [IParGoals], order and next level from the catalog.
  Future<GameLevelView?> _levelView(
    RunningGame<TCell, TMove, TState> running,
    IGameConfig? config,
  ) async {
    final levelId = running.levelId;
    if (levelId == null) return null;
    final goals = config is LevelConfig ? config.goals : null;
    final par = goals is IParGoals ? goals : null;
    final position = await _locateLevelUseCase?.call((
      gameId: running.gameId,
      levelId: levelId,
    ));
    return GameLevelView(
      levelId: levelId,
      order: position?.order,
      parMoves: par?.parMoves,
      parTime: par?.parTime,
      nextLevelId: position?.nextLevelId,
    );
  }

  /// Starts a fresh clean [GameSession] with refreshed [Progress], score `0`,
  /// cleared transient feedback, discarded saved session, and a newly dealt
  /// initial state (`UC-004`). Without a [config] or [clock] it replays those
  /// of the previous [start] (e.g. retrying the same **Level**).
  Future<GameViewState<TBoardView>> playAgain({
    IGameConfig? config,
    int? seedOverride,
    IClock? clock,
  }) => start(
    config: config ?? _config,
    seedOverride: seedOverride,
    clock: clock ?? _clock,
    resume: false,
  );

  /// Starts the **Level** that follows the current one by catalog `order`
  /// (`UC-011`), with the same clock. Returns `false` and leaves [state]
  /// untouched when there is no next level or it cannot be loaded
  /// (`UC-011 A1`, `UC-011 E1`).
  Future<bool> startNextLevel() async {
    final running = _runningGame;
    final nextLevelId = _state.level?.nextLevelId;
    final findLevel = _findLevelUseCase;
    if (running == null || nextLevelId == null || findLevel == null) {
      return false;
    }
    final config = await findLevel((
      gameId: running.gameId,
      levelId: nextLevelId,
    ));
    if (config == null || !identical(_runningGame, running)) return false;
    await start(config: config, clock: _clock);
    return true;
  }

  /// Submits a single [move] through the generic [SubmitMoveUseCase] (`UC-004`).
  ///
  /// - Ignores concurrent calls while [GameViewState.isResolving] is active,
  ///   while paused (`UC-007`), or when no session is running (`UC-004 A2`).
  /// - Leaves board, score, move count, and status unchanged on domain
  ///   [Rejection] (`UC-004 A1`).
  /// - Preserves the exact prior [GameViewState] and surfaces
  ///   [GameErrorCodes.unexpectedTurnError] on unexpected exceptions (`UC-004 E1`).
  Future<GameViewState<TBoardView>> submitMove(TMove move) async {
    final running = _runningGame;
    if (running == null ||
        _isNavigatingHistory ||
        _isContinuing ||
        _state.isLoading ||
        _state.isResolving ||
        _state.isPaused) {
      return _state;
    }

    final previousState = _state;
    _setState(
      previousState.copyWith(
        isResolving: true,
        lastRejection: null,
        lastEvents: const <IDomainEvent>[],
        errorCode: null,
      ),
    );

    try {
      final output = await _submitMoveUseCase(
        SubmitMoveInput<TCell, TMove, TState>(
          runningGame: running,
          move: move,
        ),
      );

      if (!identical(_runningGame, running)) {
        return _state;
      }

      final isPaused = _state.isPaused;
      final result = output.turnResult;
      if (result.accepted) {
        final session = result.session;
        final boardView = _presenter.present(
          session.state,
          lastEvents: result.events,
        );
        final needsResolution = _presenter.hasResolutionFeedback(result.events);
        final updatedBestScore =
            output.updatedBestScore ?? previousState.bestScore;
        final level = previousState.level;
        final levelRecord = output.levelRecord;
        final persistenceWarningCode = output.progressSaveFailed
            ? GameWarningCodes.progressSaveFailed
            : output.sessionSaveFailed
            ? GameWarningCodes.sessionSaveFailed
            : previousState.persistenceWarningCode ==
                  GameWarningCodes.sessionSaveFailed
            ? null
            : previousState.persistenceWarningCode;

        _setState(
          previousState.copyWith(
            score: session.score.value,
            bestScore: updatedBestScore,
            isNewBest: output.isNewBest ? true : previousState.isNewBest,
            moveCount: session.moveCount,
            status: session.status,
            isResolving: needsResolution && !isPaused,
            // A terminal outcome ends play, so its result screen wins.
            isPaused: isPaused && session.status == GameStatus.playing,
            boardView: boardView,
            lastRejection: null,
            lastEvents: result.events,
            errorCode: null,
            persistenceWarningCode: persistenceWarningCode,
            canUndo: running.undoable?.canUndo ?? false,
            canRedo: running.undoable?.canRedo ?? false,
            canContinue: running.continuable?.canContinue ?? false,
            elapsed: running.timed?.elapsed(),
            level: level != null && levelRecord != null
                ? level.withResult(
                    stars: levelRecord.stars,
                    isNewRecord: output.isNewLevelRecord,
                  )
                : level,
          ),
        );
      } else {
        final boardView = _presenter.present(
          result.session.state,
          lastEvents: const <IDomainEvent>[],
        );
        _setState(
          previousState.copyWith(
            isResolving: false,
            isPaused: isPaused,
            boardView: boardView,
            lastRejection: result.rejection,
            lastEvents: const <IDomainEvent>[],
            errorCode: null,
          ),
        );
        unawaited(_audioService?.playSafely(SoundCue.invalidMove));
      }
    } catch (_) {
      if (!identical(_runningGame, running)) {
        return _state;
      }
      _setState(
        previousState.copyWith(
          isResolving: false,
          isPaused: _state.isPaused,
          lastRejection: null,
          errorCode: GameErrorCodes.unexpectedTurnError,
        ),
      );
    }
    if (_state.isPaused) _keepEnginePausedAndRefreshCapabilities(running);

    return _state;
  }

  /// Reverts the most recent accepted move through the generic
  /// [UndoMoveUseCase] when the active variant exposes [IUndoable] (`UC-005`).
  ///
  /// Ignores calls when no session is running, while loading or resolving,
  /// when `!state.canUndo`, or after reaching a terminal status
  /// ([GameStatus.won] or [GameStatus.lost]) (`UC-005 E1`).
  Future<GameViewState<TBoardView>> undo() => _stepHistory(
    enabled: _state.canUndo,
    step: (running) async {
      final output = await _undoMoveUseCase(
        UndoMoveInput<TCell, TMove, TState>(runningGame: running),
      );
      return (
        applied: output.undone,
        session: output.session,
        sessionSaveFailed: output.sessionSaveFailed,
      );
    },
  );

  /// Replays the most recently undone move through the generic
  /// [RedoMoveUseCase] when the active variant exposes [IUndoable] and its
  /// history allows redo (`UC-006`). Like [undo], it never adds to the move
  /// count (**Par**).
  ///
  /// Ignores calls when no session is running, while loading or resolving,
  /// when `!state.canRedo`, or after reaching a terminal status
  /// (`UC-006 E1`).
  Future<GameViewState<TBoardView>> redo() => _stepHistory(
    enabled: _state.canRedo,
    step: (running) async {
      final output = await _redoMoveUseCase(
        RedoMoveInput<TCell, TMove, TState>(runningGame: running),
      );
      return (
        applied: output.redone,
        session: output.session,
        sessionSaveFailed: output.sessionSaveFailed,
      );
    },
  );

  /// Transitions a won session into **Continued Play** through the generic
  /// [ContinueGameUseCase] when the active variant exposes [IContinuable]
  /// (`ADR-0014`).
  Future<GameViewState<TBoardView>> continuePlay() async {
    final running = _runningGame;
    if (running == null ||
        _isNavigatingHistory ||
        _isContinuing ||
        _state.isLoading ||
        _state.isResolving ||
        _state.isPaused ||
        !_state.canContinue) {
      return _state;
    }

    final previousState = _state;
    _isContinuing = true;
    try {
      final output = await _continueGameUseCase(
        ContinueGameInput<TCell, TMove, TState>(runningGame: running),
      );
      if (!identical(_runningGame, running)) {
        return _state;
      }

      if (!output.continued) {
        _setState(
          previousState.copyWith(
            canContinue: running.continuable?.canContinue ?? false,
          ),
        );
        return _state;
      }

      final session = output.session;
      final boardView = _presenter.present(
        session.state,
        lastEvents: const <IDomainEvent>[],
      );
      final persistenceWarningCode = output.sessionSaveFailed
          ? GameWarningCodes.sessionSaveFailed
          : previousState.persistenceWarningCode ==
                GameWarningCodes.sessionSaveFailed
          ? null
          : previousState.persistenceWarningCode;

      _setState(
        previousState.copyWith(
          score: session.score.value,
          moveCount: session.moveCount,
          status: session.status,
          isResolving: false,
          isPaused: false,
          boardView: boardView,
          lastRejection: null,
          lastEvents: const <IDomainEvent>[],
          errorCode: null,
          persistenceWarningCode: persistenceWarningCode,
          canUndo: running.undoable?.canUndo ?? false,
          canRedo: running.undoable?.canRedo ?? false,
          canContinue: running.continuable?.canContinue ?? false,
          elapsed: running.timed?.elapsed(),
        ),
      );
    } finally {
      _isContinuing = false;
    }

    return _state;
  }

  /// Explicitly discards any persisted [SavedSession] for this variant's
  /// `gameId` (e.g. when leaving from a continuable victory prompt via Home)
  /// (`ADR-0014`). Persistence failures are swallowed non-blockingly so exit
  /// navigation is never blocked.
  Future<void> discardSavedSession() async {
    final persistUseCase = _persistSessionUseCase;
    if (persistUseCase == null) {
      return;
    }
    try {
      await persistUseCase(PersistSessionInput.discard(_state.gameId));
    } catch (_) {
      // Non-blocking: exiting to Home must never be blocked by storage errors.
    }
  }

  /// Shared undo/redo flow: guards, runs one history [step] and projects the
  /// restored session into [state].
  Future<GameViewState<TBoardView>> _stepHistory({
    required bool enabled,
    required Future<
      ({bool applied, GameSession<TState> session, bool sessionSaveFailed})
    >
    Function(RunningGame<TCell, TMove, TState> running)
    step,
  }) async {
    final running = _runningGame;
    if (running == null ||
        _isNavigatingHistory ||
        _isContinuing ||
        _state.isLoading ||
        _state.isResolving ||
        _state.isPaused ||
        !enabled ||
        _state.status == GameStatus.won ||
        _state.status == GameStatus.lost) {
      return _state;
    }

    final previousState = _state;
    _isNavigatingHistory = true;
    try {
      final output = await step(running);

      if (!identical(_runningGame, running)) {
        return _state;
      }

      final isPaused = _state.isPaused;
      if (!output.applied) {
        _setState(
          previousState.copyWith(
            isPaused: isPaused,
            canUndo: running.undoable?.canUndo ?? false,
            canRedo: running.undoable?.canRedo ?? false,
          ),
        );
        return _state;
      }

      final session = output.session;
      final boardView = _presenter.present(
        session.state,
        lastEvents: const <IDomainEvent>[],
      );
      final persistenceWarningCode = output.sessionSaveFailed
          ? GameWarningCodes.sessionSaveFailed
          : previousState.persistenceWarningCode ==
                GameWarningCodes.sessionSaveFailed
          ? null
          : previousState.persistenceWarningCode;

      _setState(
        previousState.copyWith(
          score: session.score.value,
          moveCount: session.moveCount,
          status: session.status,
          isResolving: false,
          isPaused: isPaused,
          boardView: boardView,
          lastRejection: null,
          lastEvents: const <IDomainEvent>[],
          errorCode: null,
          persistenceWarningCode: persistenceWarningCode,
          canUndo: running.undoable?.canUndo ?? false,
          canRedo: running.undoable?.canRedo ?? false,
          canContinue: running.continuable?.canContinue ?? false,
          elapsed: running.timed?.elapsed(),
        ),
      );
    } finally {
      _isNavigatingHistory = false;
    }
    if (_state.isPaused && identical(_runningGame, running)) {
      _keepEnginePausedAndRefreshCapabilities(running);
    }

    return _state;
  }

  /// Re-reads elapsed play time from the [ITimed] capability so the HUD clock
  /// advances between moves; a no-op for untimed variants or without a
  /// running session.
  GameViewState<TBoardView> refreshElapsed() {
    final timed = _runningGame?.timed;
    if (timed == null || _state.isLoading) return _state;
    _setState(_state.copyWith(elapsed: timed.elapsed()));
    return _state;
  }

  /// Pauses active play (`UC-007`) by delegating to the engine, which freezes
  /// elapsed time while paused; the UI hides the board and moves, undo and
  /// redo are refused until [resume].
  ///
  /// A pause during the post-turn feedback window first completes that
  /// resolution (`UC-007 A1`). A pause requested while loading applies once
  /// the session is ready. Pausing an already paused game or one at a
  /// terminal status changes nothing (`UC-007 A3`).
  GameViewState<TBoardView> pause() => _setPaused(true);

  /// Resumes paused play (`UC-007`); elapsed time ticks again from now.
  ///
  /// Clears any pending pause queued during loading and ignores calls before
  /// [start] is invoked or when the session has already reached a terminal
  /// status ([GameStatus.won] or [GameStatus.lost]).
  GameViewState<TBoardView> resume() => _setPaused(false);

  GameViewState<TBoardView> _setPaused(bool paused) {
    if (!paused) {
      _pauseRequested = false;
    }
    if (!_state.canPause) {
      return _state;
    }
    final running = _runningGame;
    if (running == null || _state.isLoading) {
      if (!_isStarting) {
        return _state;
      }
      _pauseRequested = paused;
      _setState(_state.copyWith(isPaused: paused));
      return _state;
    }
    if (_state.isPaused == paused) {
      return _state;
    }
    if (paused) {
      completeResolution();
      running.engine.pause();
    } else {
      running.engine.resume();
    }
    _setState(_state.copyWith(isPaused: paused));
    _keepEnginePausedAndRefreshCapabilities(running);
    return _state;
  }

  /// Keeps the engine paused when [state] says so (a turn or history step
  /// that completes after [pause] may restore an active phase) and re-reads
  /// undo/redo availability and elapsed time.
  void _keepEnginePausedAndRefreshCapabilities(
    RunningGame<TCell, TMove, TState> running,
  ) {
    if (_state.isPaused && running.engine.phase.isActivePlay) {
      running.engine.pause();
    }
    _setState(
      _state.copyWith(
        canUndo: running.undoable?.canUndo ?? false,
        canRedo: running.undoable?.canRedo ?? false,
        canContinue: running.continuable?.canContinue ?? false,
        elapsed: running.timed?.elapsed(),
      ),
    );
  }

  /// Releases the transient resolution lock (`isResolving`) after the UI
  /// completes its post-turn feedback window (`UC-004 A2`).
  void completeResolution() {
    if (!_state.isResolving) {
      return;
    }
    _setState(_state.copyWith(isResolving: false));
  }

  void _setState(GameViewState<TBoardView> next) {
    if (_state == next) return;
    _state = next;
    for (final listener in List<GameStateListener<TBoardView>>.of(_listeners)) {
      listener(_state);
    }
  }
}
