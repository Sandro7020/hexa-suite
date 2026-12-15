import 'package:hexa/domain/domain.dart';

import '../ports/saved_session_repository.dart';
import 'running_game.dart';
import 'use_case.dart';

/// Input command for [PersistSessionUseCase] (`UC-003 A1`, `ADR-0008`).
sealed class PersistSessionInput {
  const PersistSessionInput();

  /// Checkpoints [runningGame] when active with at least one move or at a
  /// continuable victory, deletes any prior checkpoint on non-continuable
  /// victories or defeat, and leaves untouched sessions unsaved.
  static PersistSessionInput checkpoint<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(RunningGame<TCell, TMove, TState> runningGame) =>
      CheckpointSessionInput<TCell, TMove, TState>(runningGame);

  /// Explicitly deletes any saved session stored for [gameId].
  const factory PersistSessionInput.discard(String gameId) =
      DiscardSessionInput;
}

/// Checkpoint command capturing a strongly-typed [RunningGame].
final class CheckpointSessionInput<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
>
    extends PersistSessionInput {
  final RunningGame<TCell, TMove, TState> runningGame;

  const CheckpointSessionInput(this.runningGame);

  Future<void> _saveSnapshot(ISavedSessionRepository repository) {
    final snapshot = GameSnapshot<TState>(
      session: runningGame.session,
      rng: runningGame.rng.snapshot(),
    );
    return repository.save<TState>(
      SavedSession<TState>(
        gameId: runningGame.gameId,
        seed: runningGame.seed,
        snapshot: snapshot,
      ),
    );
  }
}

/// Explicit discard command removing any saved session for [gameId].
final class DiscardSessionInput extends PersistSessionInput {
  final String gameId;

  const DiscardSessionInput(this.gameId);
}

/// Single-responsibility use case encapsulating the mid-session [SavedSession]
/// lifecycle exclusively over [ISavedSessionRepository] (`UC-003 A1`,
/// `ADR-0008`).
final class PersistSessionUseCase implements IUseCase<PersistSessionInput, void> {
  final ISavedSessionRepository _savedSessionRepository;

  const PersistSessionUseCase({required this._savedSessionRepository});

  @override
  Future<void> call(PersistSessionInput input) async {
    switch (input) {
      case DiscardSessionInput(:final gameId):
        await _savedSessionRepository.delete(gameId);
      case CheckpointSessionInput():
        final session = input.runningGame.session;
        if (session.status == GameStatus.won) {
          if (input.runningGame.continuable?.canContinue ?? false) {
            await input._saveSnapshot(_savedSessionRepository);
            return;
          }
          await _savedSessionRepository.delete(input.runningGame.gameId);
          return;
        }
        if (session.status == GameStatus.lost) {
          await _savedSessionRepository.delete(input.runningGame.gameId);
          return;
        }
        if (session.status == GameStatus.playing && session.moveCount > 0) {
          await input._saveSnapshot(_savedSessionRepository);
        }
    }
  }
}
