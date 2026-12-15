import 'package:hexa/domain/domain.dart';

import 'persist_session_use_case.dart';
import 'record_game_result_use_case.dart';
import 'running_game.dart';
import 'use_case.dart';

/// Input parameters for [SubmitMoveUseCase] (`UC-004`, `ADR-0008`).
final class SubmitMoveInput<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
> {
  final RunningGame<TCell, TMove, TState> runningGame;
  final TMove move;

  const SubmitMoveInput({required this.runningGame, required this.move});
}

/// Result returned by [SubmitMoveUseCase] wrapping the domain [TurnResult]
/// along with optional post-turn persistence results (`UC-004`, `UC-003 A1`,
/// `BR-G3`).
final class SubmitMoveOutput<TCell, TState extends IGameState<TCell>> {
  final TurnResult<TState> turnResult;
  final int? updatedBestScore;
  final bool isNewBest;

  /// What a winning **Level** attempt earned and whether it improved the
  /// stored record (see [RecordGameResultOutput]).
  final LevelRecord? levelRecord;
  final bool isNewLevelRecord;
  final bool progressSaveFailed;
  final bool sessionSaveFailed;

  const SubmitMoveOutput({
    required this.turnResult,
    this.updatedBestScore,
    this.isNewBest = false,
    this.levelRecord,
    this.isNewLevelRecord = false,
    this.progressSaveFailed = false,
    this.sessionSaveFailed = false,
  });
}

/// Generic use case executing a single [TMove] against any active
/// [RunningGame] (`UC-004`, `ADR-0008`).
///
/// Variant-agnostic: delegates validation, resolution, scoring, and outcome
/// evaluation strictly to [IGameEngine.submit]. After every accepted turn,
/// delegates checkpointing/cleanup to [PersistSessionUseCase], and on accepted
/// terminal turns ([GameStatus.won] or [GameStatus.lost]) delegates monotonic
/// [Progress] recording to [RecordGameResultUseCase] without touching
/// repositories directly. Persistence failures are caught non-blockingly so
/// the accepted [TurnResult] remains synchronized with [IGameEngine.session].
/// Unexpected domain exceptions propagate after the engine rolls back
/// atomically so callers can handle `UC-004 E1`.
final class SubmitMoveUseCase<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
>
    implements
        IUseCase<
          SubmitMoveInput<TCell, TMove, TState>,
          SubmitMoveOutput<TCell, TState>
        > {
  final IUseCase<RecordGameResultInput, RecordGameResultOutput>?
  _recordGameResultUseCase;
  final IUseCase<PersistSessionInput, void>? _persistSessionUseCase;

  const SubmitMoveUseCase({
    this._recordGameResultUseCase,
    this._persistSessionUseCase,
  });

  @override
  Future<SubmitMoveOutput<TCell, TState>> call(
    SubmitMoveInput<TCell, TMove, TState> input,
  ) async {
    final turnResult = input.runningGame.engine.submit(input.move);
    if (!turnResult.accepted) {
      return SubmitMoveOutput<TCell, TState>(turnResult: turnResult);
    }

    final session = turnResult.session;
    var sessionSaveFailed = false;
    final persistUseCase = _persistSessionUseCase;
    if (persistUseCase != null) {
      try {
        await persistUseCase(PersistSessionInput.checkpoint(input.runningGame));
      } catch (_) {
        final shouldCheckpoint =
            session.status == GameStatus.playing ||
            (session.status == GameStatus.won &&
                (input.runningGame.continuable?.canContinue ?? false));
        if (shouldCheckpoint) {
          sessionSaveFailed = true;
        }
      }
    }

    final isTerminal =
        session.status == GameStatus.won || session.status == GameStatus.lost;
    final recordUseCase = _recordGameResultUseCase;
    if (!isTerminal || recordUseCase == null) {
      return SubmitMoveOutput<TCell, TState>(
        turnResult: turnResult,
        sessionSaveFailed: sessionSaveFailed,
      );
    }

    try {
      final recorded = await recordUseCase(
        RecordGameResultInput(
          gameId: input.runningGame.gameId,
          progressModel: input.runningGame.progressModel,
          score: session.score,
          status: session.status,
          moveCount: session.moveCount,
          elapsed: input.runningGame.timed?.elapsed() ?? Duration.zero,
          levelId: input.runningGame.levelId,
          metrics: input.runningGame.extractProgressMetrics(),
        ),
      );
      return SubmitMoveOutput<TCell, TState>(
        turnResult: turnResult,
        updatedBestScore: recorded.progress.bestScore,
        isNewBest: recorded.isNewBest,
        levelRecord: recorded.levelRecord,
        isNewLevelRecord: recorded.isNewLevelRecord,
        sessionSaveFailed: sessionSaveFailed,
      );
    } catch (_) {
      return SubmitMoveOutput<TCell, TState>(
        turnResult: turnResult,
        progressSaveFailed: true,
        sessionSaveFailed: sessionSaveFailed,
      );
    }
  }
}
