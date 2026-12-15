import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../_support/builders/board_builder.dart';
import '../_support/fakes/fake_cell.dart';
import '../_support/fakes/fake_move.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
import '../_support/fakes/fake_state.dart';
import '../_support/fakes/stub_rules.dart';
import '../_support/harnesses/application_game_harness.dart';
import '../_support/scenarios/engine_scenario.dart';

void main() {
  group('SubmitMoveUseCase', () {
    test(
      'should_return_accepted_turn_result_and_updated_session_when_valid_move_submitted',
      () async {
        // Given
        final harness = ApplicationGameHarness.fake(
          pointsPerTurn: 25,
          enableProgressRecording: false,
        );
        final runningGame = await harness.startIsolatedGame();
        final IUseCase<
          SubmitMoveInput<FakeCell, FakeMove, FakeState>,
          SubmitMoveOutput<FakeCell, FakeState>
        >
        useCase = harness.submitMoveUseCase;

        // When
        final output = await useCase(
          SubmitMoveInput<FakeCell, FakeMove, FakeState>(
            runningGame: runningGame,
            move: const FakeMove.place(Coord(0, 0), 'A'),
          ),
        );

        // Then
        expect(output.turnResult.accepted, isTrue);
        expect(output.turnResult.rejection, isNull);
        expect(output.turnResult.session.moveCount, 1);
        expect(output.turnResult.session.score, const Score(25));
        expect(
          output.turnResult.session.state.board.get(const Coord(0, 0)),
          const FakeCell('A'),
        );
        expect(
          output.turnResult.events,
          containsAll(<Object>[const FakeStepEvent('placed:A')]),
        );
      },
    );

    test(
      'should_return_rejected_turn_result_without_mutating_session_when_invalid_move_submitted',
      () async {
        // Given
        final harness = ApplicationGameHarness.fake(
          pointsPerTurn: 25,
          enableProgressRecording: false,
        );
        final runningGame = await harness.startIsolatedGame();
        final beforeSession = runningGame.session;

        // When
        final output = await harness.submitMoveTo(
          runningGame,
          const FakeMove.invalid(),
        );

        // Then
        expect(output.turnResult.accepted, isFalse);
        expect(output.turnResult.rejection, isNotNull);
        expect(output.turnResult.rejection!.code, 'stub.invalid_move');
        expect(output.turnResult.session, beforeSession);
        expect(runningGame.session.moveCount, 0);
        expect(runningGame.session.score, Score.zero);
        expect(runningGame.session.state.board.occupiedCount, 0);
      },
    );

    test(
      'should_rethrow_unexpected_exception_and_preserve_engine_session_when_turn_execution_fails',
      () async {
        // Given
        final harness = ApplicationGameHarness.fake(
          pointsPerTurn: 10,
          enableProgressRecording: false,
        );
        final runningGame = await harness.startIsolatedGame();
        await harness.submitMoveTo(
          runningGame,
          const FakeMove.place(Coord(0, 0), 'A'),
        );
        final sessionBeforeFailure = runningGame.session;

        // When / Then
        await expectLater(
          () => harness.submitMoveTo(runningGame, const FakeMove.throwInApply()),
          throwsA(isA<StateError>()),
        );
        expect(runningGame.session, sessionBeforeFailure);
        expect(runningGame.engine.phase.isActivePlay, isTrue);
      },
    );

    test(
      'should_not_record_game_result_when_accepted_move_is_non_terminal',
      () async {
        // Given
        final harness = ApplicationGameHarness.fake(pointsPerTurn: 30);
        final runningGame = await harness.startIsolatedGame();

        // When
        final output = await harness.submitMoveTo(
          runningGame,
          const FakeMove.place(Coord(0, 0), 'A'),
        );

        // Then
        expect(output.turnResult.accepted, isTrue);
        expect(output.turnResult.session.status, GameStatus.playing);
        expect(output.updatedBestScore, isNull);
        expect(output.isNewBest, isFalse);
        expect(output.progressSaveFailed, isFalse);
        expect(harness.progressRepo.saveCount, 0);
      },
    );

    test(
      'should_delegate_to_record_game_result_and_return_updated_best_when_move_ends_in_loss_or_victory',
      () async {
        // Given — Losing terminal move beats prior best (10 -> 40)
        final lossHarness = ApplicationGameHarness.fake(pointsPerTurn: 40)
          ..givenHighScore(10);
        final losingGame = await lossHarness.startIsolatedGame();

        // When
        final lossOutput = await lossHarness.submitMoveTo(
          losingGame,
          const FakeMove.lose(),
        );

        // Then
        expect(lossOutput.turnResult.accepted, isTrue);
        expect(lossOutput.turnResult.session.status, GameStatus.lost);
        expect(lossOutput.updatedBestScore, 40);
        expect(lossOutput.isNewBest, isTrue);
        expect(lossOutput.progressSaveFailed, isFalse);
        expect(lossHarness.progressRepo.saveCount, 1);
        expect(lossHarness.progressRepo.snapshot['fake_variant']!.bestScore, 40);

        // Given — Winning terminal move scores below prior best (100 stays 100)
        final winHarness = ApplicationGameHarness.fake(pointsPerTurn: 25)
          ..givenHighScore(100);
        final winningGame = await winHarness.startIsolatedGame();

        // When
        final winOutput = await winHarness.submitMoveTo(
          winningGame,
          const FakeMove.win(),
        );

        // Then
        expect(winOutput.turnResult.accepted, isTrue);
        expect(winOutput.turnResult.session.status, GameStatus.won);
        expect(winOutput.updatedBestScore, 100);
        expect(winOutput.isNewBest, isFalse);
        expect(winOutput.progressSaveFailed, isFalse);
        expect(winHarness.progressRepo.saveCount, 1);
        expect(winHarness.progressRepo.snapshot['fake_variant']!.bestScore, 100);
      },
    );

    test(
      'should_preserve_accepted_terminal_turn_and_flag_progress_save_failed_when_record_result_throws',
      () async {
        // Given
        final harness = ApplicationGameHarness.fake(
          pointsPerTurn: 60,
          progressRepo: FakeProgressRepository(
            writeError: StateError('storage unavailable'),
          ),
        )..givenHighScore(20);
        final runningGame = await harness.startIsolatedGame();

        // When
        final output = await harness.submitMoveTo(
          runningGame,
          const FakeMove.lose(),
        );

        // Then — Accepted terminal turn is preserved and synchronized with engine
        expect(output.turnResult.accepted, isTrue);
        expect(output.turnResult.session.status, GameStatus.lost);
        expect(output.turnResult.session.score, const Score(60));
        expect(output.turnResult.session, runningGame.session);
        expect(output.progressSaveFailed, isTrue);
        expect(output.updatedBestScore, isNull);
        expect(output.isNewBest, isFalse);
        expect(harness.progressRepo.snapshot['fake_variant']!.bestScore, 20);
      },
    );

    test(
      'should_delegate_checkpoint_to_persist_session_use_case_when_move_accepted_and_skip_when_rejected',
      () async {
        // Given
        final harness = ApplicationGameHarness.fake(
          pointsPerTurn: 20,
          enableSavedSession: true,
          enableProgressRecording: false,
        );
        final runningGame = await harness.startIsolatedGame();
        final savedSessionRepo = harness.savedSessionRepo!;

        // When — Rejected move
        final rejected = await harness.submitMoveTo(
          runningGame,
          const FakeMove.invalid(),
        );

        // Then — Rejected move does not checkpoint
        expect(rejected.turnResult.accepted, isFalse);
        expect(rejected.sessionSaveFailed, isFalse);
        expect(savedSessionRepo.saveCount, 0);
        expect(await savedSessionRepo.hasSavedSession('fake_variant'), isFalse);

        // When — Accepted non-terminal move
        final accepted = await harness.submitMoveTo(
          runningGame,
          const FakeMove.place(Coord(0, 0), 'A'),
        );

        // Then — SavedSession checkpointed with moveCount 1
        expect(accepted.turnResult.accepted, isTrue);
        expect(accepted.sessionSaveFailed, isFalse);
        expect(savedSessionRepo.saveCount, 1);
        final saved = await savedSessionRepo.load<FakeState>('fake_variant');
        expect(saved, isNotNull);
        expect(saved!.snapshot.session.moveCount, 1);
        expect(saved.snapshot.session.score, const Score(20));
      },
    );

    test(
      'should_delete_saved_session_and_record_progress_when_terminal_move_accepted',
      () async {
        // Given
        final harness = ApplicationGameHarness.fake(
          pointsPerTurn: 50,
          enableSavedSession: true,
        );
        final runningGame = await harness.startIsolatedGame();
        final savedSessionRepo = harness.savedSessionRepo!;

        // Non-terminal move creates saved session
        await harness.submitMoveTo(
          runningGame,
          const FakeMove.place(Coord(0, 0), 'A'),
        );
        expect(await savedSessionRepo.hasSavedSession('fake_variant'), isTrue);

        // When — Terminal defeat move
        final terminal = await harness.submitMoveTo(
          runningGame,
          const FakeMove.lose(),
        );

        // Then — Saved session deleted AND progress recorded
        expect(terminal.turnResult.accepted, isTrue);
        expect(terminal.turnResult.session.status, GameStatus.lost);
        expect(terminal.sessionSaveFailed, isFalse);
        expect(terminal.progressSaveFailed, isFalse);
        expect(terminal.updatedBestScore, 100);
        expect(terminal.isNewBest, isTrue);
        expect(await savedSessionRepo.hasSavedSession('fake_variant'), isFalse);
        expect(savedSessionRepo.deleteCount, 1);
      },
    );

    test(
      'should_preserve_accepted_turn_and_flag_session_save_failed_when_checkpoint_throws',
      () async {
        // Given
        final harness = ApplicationGameHarness.fake(
          pointsPerTurn: 35,
          savedSessionRepo: FakeSavedSessionRepository(
            writeError: StateError('session storage full'),
          ),
          enableProgressRecording: false,
        );
        final runningGame = await harness.startIsolatedGame();

        // When
        final output = await harness.submitMoveTo(
          runningGame,
          const FakeMove.place(Coord(0, 0), 'Z'),
        );

        // Then — Accepted turn preserved and synced with engine, warning flagged
        expect(output.turnResult.accepted, isTrue);
        expect(output.turnResult.session.score, const Score(35));
        expect(output.turnResult.session.moveCount, 1);
        expect(output.turnResult.session, runningGame.session);
        expect(output.sessionSaveFailed, isTrue);
        expect(output.progressSaveFailed, isFalse);
      },
    );

    test(
      'should_not_flag_session_save_failed_when_terminal_saved_session_delete_throws',
      () async {
        // Given — Losing session where deleting saved session fails
        final lossHarness = ApplicationGameHarness.fake(
          pointsPerTurn: 45,
          savedSessionRepo: FakeSavedSessionRepository(
            deleteError: StateError('delete failed'),
          ),
        );
        final losingGame = await lossHarness.startIsolatedGame();

        // When — Terminal defeat move triggers SavedSession.delete failure
        final lossOutput = await lossHarness.submitMoveTo(
          losingGame,
          const FakeMove.lose(),
        );

        // Then — Terminal turn & progress recording succeed without sessionSaveFailed warning
        expect(lossOutput.turnResult.accepted, isTrue);
        expect(lossOutput.turnResult.session.status, GameStatus.lost);
        expect(lossOutput.sessionSaveFailed, isFalse);
        expect(lossOutput.progressSaveFailed, isFalse);
        expect(lossOutput.updatedBestScore, 45);
        expect(lossOutput.isNewBest, isTrue);

        // Given — Winning session with same deleteError
        final winHarness = ApplicationGameHarness.fake(
          pointsPerTurn: 80,
          savedSessionRepo: FakeSavedSessionRepository(
            deleteError: StateError('delete failed'),
          ),
        );
        final winningGame = await winHarness.startIsolatedGame();

        // When
        final winOutput = await winHarness.submitMoveTo(
          winningGame,
          const FakeMove.win(),
        );

        // Then
        expect(winOutput.turnResult.accepted, isTrue);
        expect(winOutput.turnResult.session.status, GameStatus.won);
        expect(winOutput.sessionSaveFailed, isFalse);
        expect(winOutput.progressSaveFailed, isFalse);
        expect(winOutput.updatedBestScore, 80);
      },
    );

    test(
      'should_forward_extracted_metrics_on_victory_and_game_over_when_submitting_terminal_moves',
      () async {
        // Given — Variant factory extracting board occupiedCount as a monotonic metric
        final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
          gameId: 'metrics_variant',
          rulesBuilder: (rng) => ContinuableStubRules(rng: rng),
          scoring: const FixedScoringPolicy(10),
          initialStateBuilder: (_) => FakeState(
            board: BoardBuilder.hex<FakeCell>(radius: 1).build(),
          ),
          metricsExtractor: (state) => <String, int>{
            'peak_cells': state.board.occupiedCount,
          },
        );
        final harness = ApplicationGameHarness<FakeCell, FakeMove, FakeState>(
          factory: factory,
          seeds: const [1],
        );
        final started = await harness.startRunningGame();

        // Place 1 cell, then win -> records peak_cells: 1
        await harness.submitMoveTo(
          started.runningGame,
          const FakeMove.place(Coord(0, 0), 'A'),
        );
        final won = await harness.submitMoveTo(
          started.runningGame,
          const FakeMove.win(),
        );
        expect(won.turnResult.session.status, GameStatus.won);
        expect(
          harness.progressRepo.snapshot['metrics_variant']?.metrics,
          equals(const <String, int>{'peak_cells': 1}),
        );

        // When — Continue play, place 2 more cells (3 total), then lose -> records peak_cells: 3
        await harness.continuePlayOn(started.runningGame);
        await harness.submitMoveTo(
          started.runningGame,
          const FakeMove.place(Coord(1, 0), 'B'),
        );
        await harness.submitMoveTo(
          started.runningGame,
          const FakeMove.place(Coord(-1, 0), 'C'),
        );
        final lost = await harness.submitMoveTo(
          started.runningGame,
          const FakeMove.lose(),
        );

        // Then
        expect(lost.turnResult.session.status, GameStatus.lost);
        expect(
          harness.progressRepo.snapshot['metrics_variant']?.metrics,
          equals(const <String, int>{'peak_cells': 3}),
        );
      },
    );

    test(
      'should_checkpoint_saved_session_and_record_progress_when_continuable_victory_move_accepted',
      () async {
        // Given — Continuable game with SavedSession and Progress enabled
        final harness = ApplicationGameHarness.fake(
          gameId: 'continuable_variant',
          pointsPerTurn: 60,
          continuable: true,
          enableSavedSession: true,
        );
        final runningGame = await harness.startIsolatedGame();
        final savedSessionRepo = harness.savedSessionRepo!;

        // When — Winning move accepted on continuable variant
        final output = await harness.submitMoveTo(
          runningGame,
          const FakeMove.win(),
        );

        // Then — SavedSession is preserved at GameStatus.won AND Progress is recorded
        expect(output.turnResult.accepted, isTrue);
        expect(output.turnResult.session.status, GameStatus.won);
        expect(output.sessionSaveFailed, isFalse);
        expect(output.progressSaveFailed, isFalse);
        expect(output.updatedBestScore, 60);
        expect(output.isNewBest, isTrue);
        expect(
          await savedSessionRepo.hasSavedSession('continuable_variant'),
          isTrue,
        );
        final saved = await savedSessionRepo.load<FakeState>(
          'continuable_variant',
        );
        expect(saved!.snapshot.session.status, GameStatus.won);
      },
    );

    test(
      'should_flag_session_save_failed_when_continuable_victory_checkpoint_throws',
      () async {
        // Given — Continuable game whose SavedSession checkpoint write fails
        final harness = ApplicationGameHarness.fake(
          gameId: 'continuable_variant',
          pointsPerTurn: 60,
          continuable: true,
          savedSessionRepo: FakeSavedSessionRepository(
            writeError: StateError('disk full'),
          ),
        );
        final runningGame = await harness.startIsolatedGame();

        // When — Winning move triggers checkpoint failure
        final output = await harness.submitMoveTo(
          runningGame,
          const FakeMove.win(),
        );

        // Then — Victory and Progress recording succeed, sessionSaveFailed flagged
        expect(output.turnResult.accepted, isTrue);
        expect(output.turnResult.session.status, GameStatus.won);
        expect(output.sessionSaveFailed, isTrue);
        expect(output.progressSaveFailed, isFalse);
        expect(output.updatedBestScore, 60);
      },
    );
  });
}
