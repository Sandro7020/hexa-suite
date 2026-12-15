import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../_support/fakes/fake_move.dart';
import '../_support/fakes/fake_state.dart';
import '../_support/harnesses/application_game_harness.dart';

void main() {
  group('PersistSessionUseCase', () {
    test(
      'should_skip_saving_when_session_is_playing_with_zero_moves',
      () async {
        // Given
        final harness = ApplicationGameHarness.fake(
          pointsPerTurn: 15,
          enableSavedSession: true,
        );
        final runningGame = await harness.startIsolatedGame();
        final repo = harness.savedSessionRepo!;
        final IUseCase<PersistSessionInput, void> useCase =
            harness.persistSessionUseCase!;

        // When
        await useCase(PersistSessionInput.checkpoint(runningGame));

        // Then
        expect(repo.saveCount, 0);
        expect(repo.deleteCount, 0);
        expect(await repo.hasSavedSession('fake_variant'), isFalse);
      },
    );

    test(
      'should_save_session_with_seed_and_random_snapshot_when_playing_with_positive_move_count',
      () async {
        // Given
        final harness = ApplicationGameHarness.fake(
          pointsPerTurn: 15,
          seeds: const [777],
          enableSavedSession: true,
        );
        final runningGame = await harness.startIsolatedGame();
        runningGame.engine.submit(const FakeMove.spawnRandom());
        final expectedRngSnapshot = runningGame.rng.snapshot();
        final repo = harness.savedSessionRepo!;

        // When
        await harness.checkpoint(runningGame);

        // Then
        expect(repo.saveCount, 1);
        expect(repo.deleteCount, 0);
        expect(await repo.hasSavedSession('fake_variant'), isTrue);
        final saved = await repo.load<FakeState>('fake_variant');
        expect(saved, isNotNull);
        expect(saved!.gameId, 'fake_variant');
        expect(saved.seed, 777);
        expect(saved.snapshot.session, runningGame.session);
        expect(saved.snapshot.session.moveCount, 1);
        expect(saved.snapshot.rng, expectedRngSnapshot);
      },
    );

    test(
      'should_delete_saved_session_when_checkpointed_after_victory_or_defeat',
      () async {
        // Given — Losing terminal game with an existing checkpoint
        final lossHarness = ApplicationGameHarness.fake(
          gameId: 'loss_game',
          pointsPerTurn: 15,
          enableSavedSession: true,
        );
        final repo = lossHarness.savedSessionRepo!;
        final losingGame = await lossHarness.startIsolatedGame();
        losingGame.engine.submit(const FakeMove.place(Coord(0, 0), 'A'));
        await lossHarness.checkpoint(losingGame);
        expect(await repo.hasSavedSession('loss_game'), isTrue);

        // When — Game reaches lost status
        losingGame.engine.submit(const FakeMove.lose());
        await lossHarness.checkpoint(losingGame);

        // Then
        expect(await repo.hasSavedSession('loss_game'), isFalse);
        expect(repo.deleteCount, 1);

        // Given — Winning terminal game sharing the same repository
        final winHarness = ApplicationGameHarness.fake(
          gameId: 'win_game',
          pointsPerTurn: 15,
          savedSessionRepo: repo,
        );
        final winningGame = await winHarness.startIsolatedGame();
        winningGame.engine.submit(const FakeMove.place(Coord(0, 0), 'B'));
        await winHarness.checkpoint(winningGame);
        expect(await repo.hasSavedSession('win_game'), isTrue);

        // When — Game reaches won status
        winningGame.engine.submit(const FakeMove.win());
        await winHarness.checkpoint(winningGame);

        // Then
        expect(await repo.hasSavedSession('win_game'), isFalse);
        expect(repo.deleteCount, 2);
      },
    );

    test(
      'should_delete_saved_session_when_explicit_discard_invoked',
      () async {
        // Given
        final harness = ApplicationGameHarness.fake(
          gameId: 'discard_game',
          pointsPerTurn: 15,
          enableSavedSession: true,
        );
        final runningGame = await harness.startIsolatedGame();
        final repo = harness.savedSessionRepo!;
        runningGame.engine.submit(const FakeMove.place(Coord(0, 0), 'A'));
        await harness.checkpoint(runningGame);
        expect(await repo.hasSavedSession('discard_game'), isTrue);

        // When
        await harness.discardSavedSession('discard_game');

        // Then
        expect(await repo.hasSavedSession('discard_game'), isFalse);
        expect(repo.deleteCount, 1);
      },
    );

    test(
      'should_checkpoint_and_preserve_saved_session_when_won_and_game_is_continuable',
      () async {
        // Given — Continuable game reaching Victory
        final harness = ApplicationGameHarness.fake(
          gameId: 'continuable_game',
          pointsPerTurn: 20,
          seeds: const [808],
          continuable: true,
          enableSavedSession: true,
        );
        final runningGame = await harness.startIsolatedGame();
        final repo = harness.savedSessionRepo!;
        runningGame.engine.submit(const FakeMove.win());
        expect(runningGame.session.status, GameStatus.won);
        expect(runningGame.continuable?.canContinue, isTrue);

        // When
        await harness.checkpoint(runningGame);

        // Then — SavedSession is checkpointed and preserved at GameStatus.won
        expect(repo.saveCount, 1);
        expect(repo.deleteCount, 0);
        expect(await repo.hasSavedSession('continuable_game'), isTrue);
        final saved = await repo.load<FakeState>('continuable_game');
        expect(saved, isNotNull);
        expect(saved!.snapshot.session.status, GameStatus.won);
        expect(saved.snapshot.session.state.continued, isFalse);
        expect(saved.snapshot.session.score, const Score(20));
      },
    );

    test(
      'should_delete_saved_session_when_continuable_game_finishes_in_game_over',
      () async {
        // Given — Continuable game that entered Continued Play and has a checkpoint
        final harness = ApplicationGameHarness.fake(
          gameId: 'continuable_game',
          pointsPerTurn: 20,
          continuable: true,
          enableSavedSession: true,
        );
        final runningGame = await harness.startIsolatedGame();
        final repo = harness.savedSessionRepo!;
        runningGame.engine.submit(const FakeMove.win());
        await harness.checkpoint(runningGame);
        await harness.continuePlayOn(runningGame);
        expect(await repo.hasSavedSession('continuable_game'), isTrue);

        // When — Continued Play ends in GameOver
        runningGame.engine.submit(const FakeMove.lose());
        await harness.checkpoint(runningGame);

        // Then — SavedSession is deleted
        expect(await repo.hasSavedSession('continuable_game'), isFalse);
        expect(repo.deleteCount, 1);
      },
    );
  });
}
