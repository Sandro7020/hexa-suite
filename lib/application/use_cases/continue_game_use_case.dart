import 'package:hexa/domain/domain.dart';

import 'persist_session_use_case.dart';
import 'running_game.dart';
import 'use_case.dart';

/// Input parameters for [ContinueGameUseCase] (`ADR-0014`).
final class ContinueGameInput<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
> {
  final RunningGame<TCell, TMove, TState> runningGame;

  const ContinueGameInput({required this.runningGame});
}

/// Result returned by [ContinueGameUseCase] reporting whether the session
/// entered **Continued Play**, the resulting [GameSession], and whether
/// checkpoint persistence failed non-blockingly (`ADR-0014`).
final class ContinueGameOutput<TCell, TState extends IGameState<TCell>> {
  final bool continued;
  final GameSession<TState> session;
  final bool sessionSaveFailed;

  const ContinueGameOutput({
    required this.continued,
    required this.session,
    this.sessionSaveFailed = false,
  });
}

/// Generic use case transitioning any [RunningGame] exposing [IContinuable]
/// from `VictoryPhase` into **Continued Play** and checkpointing the resumed
/// session (`ADR-0014`).
final class ContinueGameUseCase<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
>
    implements
        IUseCase<
          ContinueGameInput<TCell, TMove, TState>,
          ContinueGameOutput<TCell, TState>
        > {
  final IUseCase<PersistSessionInput, void>? _persistSessionUseCase;

  const ContinueGameUseCase({this._persistSessionUseCase});

  @override
  Future<ContinueGameOutput<TCell, TState>> call(
    ContinueGameInput<TCell, TMove, TState> input,
  ) async {
    final continuable = input.runningGame.continuable;
    if (continuable == null || !continuable.continuePlay()) {
      return ContinueGameOutput<TCell, TState>(
        continued: false,
        session: input.runningGame.session,
      );
    }

    final resumedSession = input.runningGame.session;
    var sessionSaveFailed = false;
    final persistUseCase = _persistSessionUseCase;
    if (persistUseCase != null) {
      try {
        await persistUseCase(
          PersistSessionInput.checkpoint(input.runningGame),
        );
      } catch (_) {
        sessionSaveFailed = true;
      }
    }

    return ContinueGameOutput<TCell, TState>(
      continued: true,
      session: resumedSession,
      sessionSaveFailed: sessionSaveFailed,
    );
  }
}
