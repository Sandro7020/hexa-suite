import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../_support/fakes/fake_move.dart';
import '../_support/fakes/fake_state.dart';
import '../_support/harnesses/application_game_harness.dart';

void main() {
  group('ContinueGameUseCase', () {
    test(
      'should_transition_to_playing_clear_undo_history_and_checkpoint_session_when_continued_from_victory',
      () async {
        // Given — Continuable & undoable game that has reached Victory
        final harness = ApplicationGameHarness.fake(
          gameId: 'fake_continuable_variant',
          continuable: true,
          undoLimit: 1,
          enableSavedSession: true,
        );
        final game = await harness.startIsolatedGame();
        final savedSessionRepo = harness.savedSessionRepo!;

        await harness.submitMoveTo(game, const FakeMove.win());
        expect(game.session.status, GameStatus.won);
        expect(game.continuable?.canContinue, isTrue);

        // When
        final output = await harness.continuePlayOn(game);

        // Then — Continued play active, undo cleared, checkpoint saved with
        // status=playing and continued=true
        expect(output.continued, isTrue);
        expect(output.sessionSaveFailed, isFalse);
        expect(output.session.status, GameStatus.playing);
        expect(output.session.state.continued, isTrue);
        expect(output.session.score, const Score(10));
        expect(output.session.moveCount, 1);
        expect(game.undoable!.canUndo, isFalse);
        expect(game.undoable!.canRedo, isFalse);
        expect(game.continuable!.canContinue, isFalse);
        final saved = await savedSessionRepo.load<FakeState>(game.gameId);
        expect(saved, isNotNull);
        expect(saved!.snapshot.session.status, GameStatus.playing);
        expect(saved.snapshot.session.state.continued, isTrue);
      },
    );

    test(
      'should_succeed_with_session_save_failed_flag_when_checkpoint_write_throws',
      () async {
        // Given
        final harness = ApplicationGameHarness.fake(
          gameId: 'fake_continuable_variant',
          continuable: true,
          enableSavedSession: true,
        );
        final game = await harness.startIsolatedGame();
        await harness.submitMoveTo(game, const FakeMove.win());
        harness.savedSessionRepo!.writeError = StateError('disk full');

        // When
        final output = await harness.continuePlayOn(game);

        // Then — Domain continuation still succeeds non-blockingly
        expect(output.continued, isTrue);
        expect(output.sessionSaveFailed, isTrue);
        expect(output.session.status, GameStatus.playing);
        expect(output.session.state.continued, isTrue);
      },
    );

    test(
      'should_return_not_continued_without_touching_persistence_when_not_continuable_or_not_in_victory',
      () async {
        // Given — A non-continuable won game and a continuable playing game
        final nonContinuableHarness = ApplicationGameHarness.fake(
          gameId: 'fake_non_continuable',
          continuable: false,
          enableSavedSession: true,
        );
        final nonContinuableGame = await nonContinuableHarness
            .startIsolatedGame();
        nonContinuableGame.engine.submit(const FakeMove.win());

        final playingHarness = ApplicationGameHarness.fake(
          gameId: 'fake_continuable',
          continuable: true,
          savedSessionRepo: nonContinuableHarness.savedSessionRepo,
        );
        final playingGame = await playingHarness.startIsolatedGame();

        // When
        final nonContinuableOut = await nonContinuableHarness.continuePlayOn(
          nonContinuableGame,
        );
        final playingOut = await playingHarness.continuePlayOn(playingGame);

        // Then
        expect(nonContinuableOut.continued, isFalse);
        expect(nonContinuableOut.session.status, GameStatus.won);
        expect(playingOut.continued, isFalse);
        expect(playingOut.session.status, GameStatus.playing);
        expect(nonContinuableHarness.savedSessionRepo!.saveCount, 0);
        expect(nonContinuableHarness.savedSessionRepo!.deleteCount, 0);
      },
    );
  });
}
