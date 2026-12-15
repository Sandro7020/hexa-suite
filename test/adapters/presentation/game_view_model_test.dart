import 'dart:async';

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_audio_service.dart';
import '../../_support/fakes/fake_cell.dart';
import '../../_support/fakes/fake_move.dart';
import '../../_support/fakes/fake_saved_session_repository.dart';
import '../../_support/fakes/fake_state.dart';
import '../../_support/harnesses/game_test_harness.dart';

void main() {
  group('GameViewModel (generic concurrency & error recovery)', () {
    test(
      'should_ignore_concurrent_move_when_async_turn_execution_is_in_flight',
      () async {
        // Given
        final gate = Completer<void>();
        final delayedUseCase =
            DelayedSubmitMoveUseCase<FakeCell, FakeMove, FakeState>(gate: gate);
        final harness = GameTestHarness.fake(
          seeds: const [51],
          submitMoveUseCase: delayedUseCase,
        );
        await harness.start();

        // When — Launch first move and immediately submit a second while in-flight
        final firstFuture = harness.submitMove(
          const FakeMove.place(Coord(0, 0), 'A'),
        );
        expect(harness.state.isResolving, isTrue);

        final ignoredResult = await harness.submitMove(
          const FakeMove.place(Coord(1, 0), 'B'),
        );

        gate.complete();
        final firstResult = await firstFuture;

        // Then — Only the first move executed
        expect(delayedUseCase.invocationCount, 1);
        expect(ignoredResult.isResolving, isTrue);
        expect(firstResult.moveCount, 1);
        expect(firstResult.isResolving, isFalse);
        expect(firstResult.boardView!.containsKey(const Coord(0, 0)), isTrue);
        expect(firstResult.boardView!.containsKey(const Coord(1, 0)), isFalse);
      },
    );

    test(
      'should_preserve_exact_prior_view_state_and_set_error_code_when_turn_throws_unexpected_exception',
      () async {
        // Given — Generic fake variant to test UC-004 E1 exception safety
        final harness = GameTestHarness.fake(
          gameId: 'fault_variant',
          pointsPerTurn: 20,
          seeds: const [61],
        )..givenHighScore(500);
        await harness.start();
        final beforeFailure = await harness.submitMove(
          const FakeMove.place(Coord(0, 0), 'X'),
        );

        // When — Turn execution throws an unexpected StateError
        final afterFailure = await harness.submitMove(
          const FakeMove.throwInApply(),
        );

        // Then — Exact prior game state preserved and errorCode set
        expect(afterFailure.errorCode, GameErrorCodes.unexpectedTurnError);
        expect(afterFailure.isResolving, isFalse);
        expect(afterFailure.lastRejection, isNull);
        expect(afterFailure.score, beforeFailure.score);
        expect(afterFailure.bestScore, beforeFailure.bestScore);
        expect(afterFailure.moveCount, beforeFailure.moveCount);
        expect(afterFailure.status, beforeFailure.status);
        expect(afterFailure.boardView, beforeFailure.boardView);
        expect(afterFailure.lastEvents, beforeFailure.lastEvents);
      },
    );
  });

  group('GameViewModel generic undo', () {
    test(
      'should_expose_no_undo_or_redo_and_ignore_redo_when_variant_is_not_undoable',
      () async {
        // Given — Non-undoable fake variant after one accepted move
        final harness = GameTestHarness.fake(
          gameId: 'fake_non_undoable',
          seeds: const [42],
        );
        await harness.start();
        final afterMove = await harness.submitMove(
          const FakeMove.place(Coord(0, 0), 'A'),
        );
        harness.completeResolution();

        // When
        final afterRedo = await harness.redo();

        // Then
        expect(afterMove.moveCount, 1);
        expect(afterRedo.supportsUndo, isFalse);
        expect(afterRedo.canUndo, isFalse);
        expect(afterRedo.canRedo, isFalse);
        expect(afterRedo.moveCount, 1);
        expect(afterRedo.boardView, afterMove.boardView);
      },
    );

    test(
      'should_expose_supports_undo_matching_variant_capability_when_started',
      () async {
        // Given
        final nonUndoable = GameTestHarness.fake(
          gameId: 'fake_non_undoable',
          seeds: const [42],
        );
        final undoable = GameTestHarness.fake(
          gameId: 'fake_undoable',
          undoLimit: 1,
          allowRedo: false,
          seeds: const [42],
        );

        // When
        final nonUndoableState = await nonUndoable.start();
        final undoableState = await undoable.start();

        // Then
        expect(nonUndoableState.supportsUndo, isFalse);
        expect(nonUndoableState.canUndo, isFalse);
        expect(undoableState.supportsUndo, isTrue);
        expect(undoableState.canUndo, isFalse);
      },
    );

    test(
      'should_restore_prior_state_and_clear_transient_feedback_when_undo_succeeds',
      () async {
        // Given
        final harness = GameTestHarness.fakeProjected(
          gameId: 'fake_undoable',
          pointsPerTurn: 25,
          undoLimit: 1,
          allowRedo: false,
          enableSavedSession: true,
          seeds: const [77],
        );
        await harness.start();

        // Execute valid move -> rejection -> unexpected error so all transient
        // feedback fields are populated before undo.
        final afterPlace = await harness.submitMove(
          const FakeMove.place(Coord(0, 0), 'A'),
        );
        expect(afterPlace.moveCount, 1);
        expect(afterPlace.score, 25);
        expect(afterPlace.canUndo, isTrue);
        expect(afterPlace.boardView!.lastEvents, isNotEmpty);

        final afterReject = await harness.submitMove(const FakeMove.invalid());
        expect(afterReject.lastRejection, isNotNull);

        final afterError = await harness.submitMove(
          const FakeMove.throwInApply(),
        );
        expect(afterError.errorCode, GameErrorCodes.unexpectedTurnError);

        // When
        final undone = await harness.undo();

        // Then
        expect(undone.supportsUndo, isTrue);
        expect(undone.canUndo, isFalse);
        expect(undone.canRedo, isFalse);
        expect(undone.moveCount, 0);
        expect(undone.score, 0);
        expect(undone.status, GameStatus.playing);
        expect(undone.isResolving, isFalse);
        expect(undone.lastRejection, isNull);
        expect(undone.lastEvents, isEmpty);
        expect(undone.errorCode, isNull);
        expect(undone.persistenceWarningCode, isNull);
        expect(undone.boardView!.cells, isEmpty);
        expect(undone.boardView!.lastEvents, isEmpty);
        expect(
          await harness.savedSessionRepo!.hasSavedSession('fake_undoable'),
          isFalse,
        );
      },
    );

    test(
      'should_surface_session_save_failed_warning_non_blockingly_when_undo_checkpoint_resync_fails',
      () async {
        // Given
        final harness = GameTestHarness.fake(
          gameId: 'fake_undoable',
          undoLimit: 2,
          allowRedo: false,
          enableSavedSession: true,
          seeds: const [77],
        );
        final savedSessionRepo = harness.savedSessionRepo!;
        await harness.start();
        await harness.submitMove(const FakeMove.place(Coord(0, 0), 'A'));
        await harness.submitMove(const FakeMove.place(Coord(1, 0), 'B'));

        // When — First undo hits storage write error
        savedSessionRepo.writeError = StateError('disk full');
        final firstUndo = await harness.undo();

        // Then
        expect(firstUndo.moveCount, 1);
        expect(firstUndo.score, 10);
        expect(firstUndo.canUndo, isTrue);
        expect(
          firstUndo.persistenceWarningCode,
          GameWarningCodes.sessionSaveFailed,
        );

        // When — Storage recovers and second undo succeeds
        savedSessionRepo.writeError = null;
        final secondUndo = await harness.undo();

        // Then
        expect(secondUndo.moveCount, 0);
        expect(secondUndo.score, 0);
        expect(secondUndo.canUndo, isFalse);
        expect(secondUndo.persistenceWarningCode, isNull);
      },
    );

    test(
      'should_ignore_undo_when_loading_resolving_empty_history_or_terminal',
      () async {
        // Given
        final harness = GameTestHarness.fakeProjected(
          gameId: 'fake_undoable',
          undoLimit: 2,
          allowRedo: false,
          resolveOnEvent: true,
          seeds: const [99],
        );

        // When / Then — Before start (isLoading == true, no running game)
        final beforeStart = await harness.undo();
        expect(beforeStart.isLoading, isTrue);

        // When / Then — Immediately after start (canUndo == false)
        final started = await harness.start();
        expect(started.supportsUndo, isTrue);
        expect(started.canUndo, isFalse);
        final afterEmptyUndo = await harness.undo();
        expect(afterEmptyUndo, started);

        // When / Then — During isResolving == true (UC-005 E1)
        final resolving = await harness.submitMove(
          const FakeMove.place(Coord(0, 0), 'A'),
        );
        expect(resolving.isResolving, isTrue);
        expect(resolving.canUndo, isTrue);
        expect(resolving.moveCount, 1);
        final duringResolving = await harness.undo();
        expect(duringResolving.moveCount, 1);
        expect(duringResolving.isResolving, isTrue);

        // Complete resolution -> move to terminal Victory (UC-005 E1)
        harness.completeResolution();
        final won = await harness.submitMove(const FakeMove.win());
        harness.completeResolution();
        expect(won.status, GameStatus.won);
        expect(harness.state.canUndo, isFalse);
        final afterWinUndo = await harness.undo();
        expect(afterWinUndo.status, GameStatus.won);
        expect(afterWinUndo.moveCount, 2);

        // Restart and move to terminal Game Over (UC-005 E1)
        await harness.playAgain();
        final lost = await harness.submitMove(const FakeMove.lose());
        harness.completeResolution();
        expect(lost.status, GameStatus.lost);
        expect(harness.state.canUndo, isFalse);
        final afterLossUndo = await harness.undo();
        expect(afterLossUndo.status, GameStatus.lost);
        expect(afterLossUndo.moveCount, 1);
      },
    );

    test(
      'should_start_with_supports_undo_true_and_can_undo_false_when_resuming_saved_session',
      () async {
        // Given — Play 1 move so a SavedSession checkpoint exists
        final sharedSavedSessionRepo = FakeSavedSessionRepository();
        final first = GameTestHarness.fake(
          gameId: 'fake_undoable',
          pointsPerTurn: 15,
          undoLimit: 1,
          allowRedo: false,
          savedSessionRepo: sharedSavedSessionRepo,
          seeds: const [123],
        );
        await first.start();
        await first.submitMove(const FakeMove.place(Coord(0, 0), 'A'));
        expect(first.state.canUndo, isTrue);

        // When — Resume in a fresh ViewModel
        final resumedHarness = GameTestHarness.fake(
          gameId: 'fake_undoable',
          pointsPerTurn: 15,
          undoLimit: 1,
          allowRedo: false,
          savedSessionRepo: sharedSavedSessionRepo,
          seeds: const [999],
        );
        final resumed = await resumedHarness.start(resume: true);

        // Then — Restored board/score/moveCount, supportsUndo true, canUndo false
        expect(resumed.moveCount, 1);
        expect(resumed.score, 15);
        expect(resumed.boardView![const Coord(0, 0)], const FakeCell('A'));
        expect(resumed.supportsUndo, isTrue);
        expect(resumed.canUndo, isFalse);

        final afterUndoAttempt = await resumedHarness.undo();
        expect(afterUndoAttempt.moveCount, 1);
      },
    );
  });

  group('GameViewModel audio & observer lifecycle', () {
    test(
      'should_play_invalid_move_cue_when_any_variant_returns_domain_rejection',
      () async {
        // Given — Two distinct fake variants sharing a FakeAudioService
        final audioService = FakeAudioService();
        final firstVariant = GameTestHarness.fake(
          gameId: 'fake_audio_first',
          seeds: const [42],
          audioService: audioService,
        );
        await firstVariant.start();

        final secondVariant = GameTestHarness.fake(
          gameId: 'fake_audio_second',
          seeds: const [43],
          audioService: audioService,
        );
        await secondVariant.start();

        // When — Accepted move followed by domain rejections across both variants
        await firstVariant.submitMove(const FakeMove.place(Coord(0, 0), 'A'));
        expect(audioService.playedCues, isEmpty);

        final overlapRejected = await firstVariant.submitMove(
          const FakeMove.place(Coord(0, 0), 'B'),
        );
        final invalidRejected = await secondVariant.submitMove(
          const FakeMove.invalid(),
        );

        // Then
        expect(overlapRejected.lastRejection, isNotNull);
        expect(invalidRejected.lastRejection, isNotNull);
        expect(audioService.playedCues, const <SoundCue>[
          SoundCue.invalidMove,
          SoundCue.invalidMove,
        ]);
      },
    );

    test(
      'should_dispose_previous_observer_when_restarting_or_disposing_view_model_and_emit_lifecycle_cues',
      () async {
        // Given
        final audioService = FakeAudioService();
        final observers = <AudioGameObserver>[];
        final harness = GameTestHarness.fake(
          gameId: 'lifecycle_audio',
          undoLimit: 2,
          allowRedo: false,
          seeds: const [1, 2],
          audioService: audioService,
          observerFactory: (gameId) {
            final observer = AudioGameObserver(
              gameId: gameId,
              audioService: audioService,
            );
            observers.add(observer);
            return observer;
          },
        );

        await harness.start();
        await harness.submitMove(const FakeMove.place(Coord(0, 0), 'A'));
        await harness.undo();
        await Future<void>.delayed(Duration.zero);

        expect(observers, hasLength(1));
        expect(observers[0].isDisposed, isFalse);
        expect(audioService.playedCues, const <SoundCue>[SoundCue.undo]);

        // When — Restart via playAgain()
        await harness.playAgain();

        // Then — First observer unsubscribed & disposed; second active
        expect(observers, hasLength(2));
        expect(observers[0].isDisposed, isTrue);
        expect(observers[1].isDisposed, isFalse);

        // When — Trigger GameOver on second session, then dispose ViewModel
        await harness.submitMove(const FakeMove.lose());
        await Future<void>.delayed(Duration.zero);
        expect(audioService.playedCues, const <SoundCue>[
          SoundCue.undo,
          SoundCue.gameOver,
        ]);

        harness.dispose();

        // Then — Second observer also disposed
        expect(observers[1].isDisposed, isTrue);
      },
    );
  });

  group('GameViewModel pause and resume', () {
    test(
      'should_freeze_elapsed_time_and_guard_mutations_when_paused_and_resume_ticking_when_resumed',
      () async {
        // Given
        final harness = GameTestHarness.fake(
          gameId: 'fake_timed_undoable',
          isTimed: true,
          undoLimit: 2,
          allowRedo: false,
          seeds: const [42],
        );

        final started = await harness.start();
        expect(started.isPaused, isFalse);
        expect(started.elapsed, Duration.zero);

        harness.advanceClock(const Duration(seconds: 4));
        final afterFirstMove = await harness.submitMove(
          const FakeMove.place(Coord(0, 0), 'A'),
        );
        expect(afterFirstMove.moveCount, 1);
        expect(afterFirstMove.score, 10);
        expect(afterFirstMove.canUndo, isTrue);
        expect(afterFirstMove.elapsed, const Duration(seconds: 4));

        // When — Advance 2s then pause, then advance 10s while paused
        harness.advanceClock(const Duration(seconds: 2));
        harness.pause();
        final pausedState = harness.state;
        harness.advanceClock(const Duration(seconds: 10));

        // Then — Elapsed froze at 6s, isPaused is true, moves/undo are ignored
        expect(pausedState.isPaused, isTrue);
        expect(pausedState.elapsed, const Duration(seconds: 6));
        expect(pausedState.canUndo, isFalse);

        final moveWhilePaused = await harness.submitMove(
          const FakeMove.place(Coord(1, 0), 'B'),
        );
        expect(moveWhilePaused.moveCount, 1);
        expect(moveWhilePaused.score, 10);
        expect(
          moveWhilePaused.boardView!.containsKey(const Coord(1, 0)),
          isFalse,
        );
        expect(moveWhilePaused.lastRejection, isNull);

        final undoWhilePaused = await harness.undo();
        expect(undoWhilePaused.moveCount, 1);

        // When — Resume and advance 3s before submitting next move
        harness.resume();
        expect(harness.state.isPaused, isFalse);
        expect(harness.state.elapsed, const Duration(seconds: 6));
        expect(harness.state.canUndo, isTrue);

        harness.advanceClock(const Duration(seconds: 3));
        final afterResumeMove = await harness.submitMove(
          const FakeMove.place(Coord(1, 0), 'B'),
        );

        // Then — Only post-resume 3s accrued (6s + 3s = 9s)
        expect(afterResumeMove.isPaused, isFalse);
        expect(afterResumeMove.moveCount, 2);
        expect(afterResumeMove.score, 20);
        expect(afterResumeMove.elapsed, const Duration(seconds: 9));
      },
    );

    test(
      'should_ignore_pause_and_resume_when_not_started_or_in_terminal_status',
      () async {
        // Given
        final harness = GameTestHarness.fake(
          gameId: 'fake_timed',
          isTimed: true,
          seeds: const [42],
        );

        // When / Then — Before start
        harness.pause();
        expect(harness.state.isPaused, isFalse);
        harness.resume();
        expect(harness.state.isPaused, isFalse);

        // Given — Reach Victory
        await harness.start();
        harness.advanceClock(const Duration(seconds: 5));
        final won = await harness.submitMove(const FakeMove.win());
        expect(won.status, GameStatus.won);
        expect(won.elapsed, const Duration(seconds: 5));

        // When — Attempt pause/resume on Victory
        harness.pause();
        expect(harness.state.isPaused, isFalse);
        harness.advanceClock(const Duration(seconds: 7));
        harness.resume();

        // Then — Still won, not paused, frozen timer did not restart
        expect(harness.state.isPaused, isFalse);
        expect(harness.state.status, GameStatus.won);
        expect(harness.state.elapsed, const Duration(seconds: 5));

        // Given — Play again and reach GameOver
        await harness.playAgain();
        harness.advanceClock(const Duration(seconds: 2));
        final lost = await harness.submitMove(const FakeMove.lose());
        expect(lost.status, GameStatus.lost);
        expect(lost.elapsed, const Duration(seconds: 2));

        // When — Attempt pause/resume on GameOver
        harness.pause();
        expect(harness.state.isPaused, isFalse);
        harness.advanceClock(const Duration(seconds: 8));
        harness.resume();

        // Then
        expect(harness.state.isPaused, isFalse);
        expect(harness.state.status, GameStatus.lost);
        expect(harness.state.elapsed, const Duration(seconds: 2));
      },
    );

    test(
      'should_reset_is_paused_to_false_when_start_or_play_again_called_while_paused',
      () async {
        // Given
        final harness = GameTestHarness.fake(seeds: const [11, 22]);
        await harness.start();
        harness.pause();
        expect(harness.state.isPaused, isTrue);

        // When
        final restarted = await harness.playAgain();

        // Then
        expect(restarted.isPaused, isFalse);
        expect(restarted.status, GameStatus.playing);
      },
    );

    test(
      'should_preserve_is_paused_when_complete_resolution_called_while_paused',
      () async {
        // Given
        final harness = GameTestHarness.fakeProjected(
          gameId: 'fake_resolving_pause',
          resolveOnEvent: true,
          seeds: const [77],
        );
        await harness.start();
        final resolving = await harness.submitMove(
          const FakeMove.place(Coord(0, 0), 'A'),
        );
        expect(resolving.isResolving, isTrue);

        // When — Pause while UI resolution window is active (`UC-007 A1`)
        harness.pause();
        expect(harness.state.isPaused, isTrue);
        expect(harness.state.isResolving, isFalse);

        harness.completeResolution();

        // Then — Session remains paused until resume()
        expect(harness.state.isResolving, isFalse);
        expect(harness.state.isPaused, isTrue);

        harness.resume();
        expect(harness.state.isPaused, isFalse);
      },
    );

    test(
      'should_queue_pause_while_start_is_loading_complete_paused_and_resume_when_resumed',
      () async {
        // Given
        final readGate = Completer<void>();
        final harness = GameTestHarness.fake(
          gameId: 'fake_timed_loading_pause',
          isTimed: true,
          undoLimit: 2,
          allowRedo: false,
          progressRepositoryOverride: _GatedProgressRepository(readGate),
          seeds: const [42],
        );

        // When — Start loading and call pause() before start() completes
        final startFuture = harness.start();
        expect(harness.state.isLoading, isTrue);
        expect(harness.state.canPause, isTrue);

        harness.pause();
        expect(harness.state.isLoading, isTrue);
        expect(harness.state.isPaused, isTrue);

        readGate.complete();
        final started = await startFuture;

        // Then — Start finishes already paused; timer is frozen and moves ignored
        expect(started.isLoading, isFalse);
        expect(started.isPaused, isTrue);
        expect(started.status, GameStatus.playing);
        expect(started.canPause, isTrue);
        expect(started.elapsed, Duration.zero);

        harness.advanceClock(const Duration(seconds: 10));
        final ignoredMove = await harness.submitMove(
          const FakeMove.place(Coord(0, 0), 'A'),
        );
        expect(ignoredMove.moveCount, 0);
        expect(ignoredMove.boardView, isEmpty);

        // When — Resume and advance 4s before playing
        harness.resume();
        expect(harness.state.isPaused, isFalse);
        harness.advanceClock(const Duration(seconds: 4));
        final afterMove = await harness.submitMove(
          const FakeMove.place(Coord(0, 0), 'A'),
        );

        // Then — Only post-resume 4s accrued
        expect(afterMove.moveCount, 1);
        expect(afterMove.elapsed, const Duration(seconds: 4));
      },
    );

    test(
      'should_expose_can_continue_and_resume_playing_when_continuable_variant_continues_from_victory',
      () async {
        // Given — Generic continuable + undoable fake variant
        final harness = GameTestHarness.fake(
          gameId: 'fake_continuable',
          continuable: true,
          undoLimit: 1,
          enableSavedSession: true,
        );
        final initial = await harness.start();
        expect(initial.canContinue, isFalse);

        // When — Reach victory, then continue play
        final won = await harness.submitMove(const FakeMove.win());
        expect(won.status, GameStatus.won);
        expect(won.canContinue, isTrue);
        expect(won.canUndo, isFalse);

        final continued = await harness.continuePlay();

        // Then — Resumed playing with undo/redo cleared and canContinue reset
        expect(continued.status, GameStatus.playing);
        expect(continued.canContinue, isFalse);
        expect(continued.canUndo, isFalse);
        expect(continued.canRedo, isFalse);
        expect(continued.score, 10);
        expect(continued.moveCount, 1);
        expect(continued.persistenceWarningCode, isNull);
      },
    );

    test(
      'should_surface_session_save_warning_non_blockingly_when_continue_checkpoint_fails',
      () async {
        // Given
        final harness = GameTestHarness.fake(
          gameId: 'fake_continuable',
          continuable: true,
          enableSavedSession: true,
        );
        await harness.start();
        await harness.submitMove(const FakeMove.win());
        harness.savedSessionRepo!.writeError = StateError('disk full');

        // When
        final continued = await harness.continuePlay();

        // Then
        expect(continued.status, GameStatus.playing);
        expect(continued.canContinue, isFalse);
        expect(
          continued.persistenceWarningCode,
          GameWarningCodes.sessionSaveFailed,
        );
      },
    );

    test(
      'should_keep_can_continue_false_and_ignore_continue_play_when_variant_is_non_continuable',
      () async {
        // Given — Non-continuable variant
        final harness = GameTestHarness.fake(
          gameId: 'fake_terminal',
          continuable: false,
        );
        await harness.start();
        final won = await harness.submitMove(const FakeMove.win());

        // When
        final afterAttempt = await harness.continuePlay();

        // Then
        expect(won.canContinue, isFalse);
        expect(afterAttempt.status, GameStatus.won);
        expect(afterAttempt.canContinue, isFalse);
      },
    );

    test(
      'should_discard_saved_session_non_blockingly_when_discard_saved_session_invoked',
      () async {
        // Given — Continuable game sitting on Victory with a preserved SavedSession
        final harness = GameTestHarness.fake(
          gameId: 'fake_continuable',
          continuable: true,
          enableSavedSession: true,
        );
        await harness.start();
        await harness.submitMove(const FakeMove.win());
        expect(
          await harness.savedSessionRepo!.hasSavedSession('fake_continuable'),
          isTrue,
        );

        // When — Explicitly discard the saved session
        await harness.discardSavedSession();

        // Then — SavedSession removed
        expect(
          await harness.savedSessionRepo!.hasSavedSession('fake_continuable'),
          isFalse,
        );

        // Given — Repository delete failure must not throw
        harness.savedSessionRepo!.deleteError = StateError('delete failed');

        // When / Then — Non-blocking
        await expectLater(harness.discardSavedSession(), completes);
      },
    );
  });
}

final class _GatedProgressRepository implements IProgressRepository {
  final Completer<void> readGate;

  _GatedProgressRepository(this.readGate);

  @override
  Future<Progress?> get(String gameId) async {
    await readGate.future;
    return null;
  }

  @override
  Future<Map<String, Progress>> getAll() async => const <String, Progress>{};

  @override
  Future<void> save(Progress progress) async {}
}
