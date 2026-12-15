import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:test/test.dart';

import '../_support/builders/board_builder.dart';
import '../_support/fakes/fake_audio_service.dart';
import '../_support/fakes/fake_cell.dart';
import '../_support/fakes/fake_clock.dart';
import '../_support/fakes/fake_move.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
import '../_support/fakes/fake_state.dart';
import '../_support/fakes/stub_rules.dart';
import '../_support/harnesses/application_game_harness.dart';
import '../_support/mothers/progress_mother.dart';
import '../_support/scenarios/engine_scenario.dart';

void main() {
  group('StartGameUseCase', () {
    test(
      'should_assemble_generic_variant_with_injected_seed_when_config_omitted',
      () async {
        // Given
        final harness = ApplicationGameHarness.fake(
          gameId: 'stub_variant',
          rollInitialRandom: true,
          seeds: const [1337],
        )..givenHighScore(640);
        final IUseCase<
          StartGameInput<FakeCell, FakeMove, FakeState>,
          StartGameOutput<FakeCell, FakeMove, FakeState>
        >
        useCase = harness.startGameUseCase;

        // When
        final output = await useCase(StartGameInput(factory: harness.factory));

        // Then
        expect(harness.seedGenerator.callCount, 1);
        expect(output.runningGame.gameId, 'stub_variant');
        expect(output.runningGame.seed, 1337);
        expect(output.runningGame.rng.seed, 1337);
        expect(output.runningGame.session.score, Score.zero);
        expect(output.runningGame.session.moveCount, 0);
        expect(output.runningGame.session.status, GameStatus.playing);
        expect(output.progress.bestScore, 640);
        expect(output.progressLoadFailed, isFalse);
        expect(harness.progressRepo.saveCount, 0);
      },
    );

    test(
      'should_produce_identical_initial_state_when_started_with_same_seed',
      () async {
        // Given
        final firstHarness = ApplicationGameHarness.fake(
          gameId: 'fake_endless',
          rollInitialRandom: true,
          seeds: const [999],
        );
        final secondHarness = ApplicationGameHarness.fake(
          gameId: 'fake_endless',
          rollInitialRandom: true,
          seeds: const [999],
        );

        // When
        final first = await firstHarness.startRunningGame();
        final second = await secondHarness.startRunningGame();

        // Then
        expect(first.runningGame.seed, 999);
        expect(second.runningGame.seed, 999);
        expect(
          first.runningGame.session.state.lastSpawnedRoll,
          second.runningGame.session.state.lastSpawnedRoll,
        );
        expect(
          first.runningGame.rng.nextInt(10000),
          second.runningGame.rng.nextInt(10000),
        );
      },
    );

    test(
      'should_use_explicit_endless_config_seed_without_calling_seed_generator_when_config_provided',
      () async {
        // Given
        final harness = ApplicationGameHarness.fake(
          gameId: 'fake_endless',
          rollInitialRandom: true,
          seeds: const [1],
        );

        // When
        final output = await harness.startRunningGame(
          config: const EndlessConfig(seed: 2026),
        );

        // Then
        expect(harness.seedGenerator.callCount, 0);
        expect(output.runningGame.seed, 2026);
        expect(output.runningGame.rng.seed, 2026);
      },
    );

    test(
      'should_return_empty_progress_and_warning_flag_when_progress_read_fails',
      () async {
        // Given
        final harness = ApplicationGameHarness.fake(
          gameId: 'fault_variant',
          rollInitialRandom: true,
          seeds: const [77],
          progressRepo: FakeProgressRepository(
            readError: StateError('disk failure'),
          ),
        );

        // When
        final output = await harness.startRunningGame();

        // Then
        expect(output.progressLoadFailed, isTrue);
        expect(output.progress, ProgressMother.empty(gameId: 'fault_variant'));
        expect(output.runningGame.session.status, GameStatus.playing);
        expect(harness.progressRepo.saveCount, 0);
      },
    );

    test(
      'should_wire_optional_undo_and_timed_capabilities_when_variant_supports_them',
      () async {
        // Given
        final clock = FakeClock(const Duration(seconds: 5));
        final harness = ApplicationGameHarness.fake(
          gameId: 'capable_variant',
          isTimed: true,
          undoLimit: 3,
          rollInitialRandom: true,
          seeds: const [12],
          clock: clock,
        );

        // When
        final output = await harness.startRunningGame(clock: clock);

        // Then
        expect(output.runningGame.undoable, isNotNull);
        expect(output.runningGame.undoable!.canUndo, isFalse);
        expect(output.runningGame.timed, isNotNull);
        expect(output.runningGame.timed!.elapsed(), Duration.zero);
      },
    );

    test(
      'should_restore_saved_hexa_lines_session_and_refill_identical_tray_when_resume_true',
      () async {
        // Given — Two identical Hexa Lines games started with seed 202611
        final harness = ApplicationGameHarness.hexaLines(
          seeds: const [202611, 202611, 999999],
        );

        // Reference uninterrupted session
        final uninterrupted = (await harness.startRunningGame(
          config: const EndlessConfig(seed: 202611),
        )).runningGame;

        // Session to interrupt after 4 moves (triggering refill + advancing RNG)
        final original = (await harness.startRunningGame(
          config: const EndlessConfig(seed: 202611),
        )).runningGame;

        Coord findValidOrigin(LinesState state, int slot) {
          final piece = state.tray[slot]!;
          for (final coord in state.board.shape.cells()) {
            if (state.board.canPlace(piece, coord)) {
              return coord;
            }
          }
          throw StateError('Expected valid origin for slot $slot');
        }

        for (var turn = 0; turn < 4; turn++) {
          final slot = turn % 3;
          final origin = findValidOrigin(original.session.state, slot);
          final move = PlacePiece(slotIndex: slot, origin: origin);
          final uninterruptedOut = uninterrupted.engine.submit(move);
          final originalOut = await harness.submitMoveTo(original, move);
          expect(uninterruptedOut.accepted, isTrue);
          expect(originalOut.turnResult.accepted, isTrue);
        }

        expect(original.session.moveCount, 4);
        expect(
          await harness.savedSessionRepo!.hasSavedSession('hexa_lines'),
          isTrue,
        );

        // When — Resume saved session via StartGameUseCase(resume: true)
        final resumedOut = await harness.startRunningGame(resume: true);
        final resumed = resumedOut.runningGame;

        // Then — Restored state matches exact board, tray, streak, score, moveCount
        expect(resumed.seed, 202611);
        expect(resumed.session.moveCount, original.session.moveCount);
        expect(resumed.session.score, original.session.score);
        expect(resumed.session.status, GameStatus.playing);
        expect(
          resumed.session.state.board.cells,
          original.session.state.board.cells,
        );
        expect(resumed.session.state.tray, original.session.state.tray);
        expect(resumed.session.state.streak, original.session.state.streak);

        // When — Finish the remaining 2 tray pieces to trigger a full Tray refill
        for (final slot in const <int>[1, 2]) {
          final origin = findValidOrigin(resumed.session.state, slot);
          final move = PlacePiece(slotIndex: slot, origin: origin);
          final refTurn = uninterrupted.engine.submit(move);
          final resumedTurn = (await harness.submitMoveTo(
            resumed,
            move,
          )).turnResult;
          expect(refTurn.accepted, isTrue);
          expect(resumedTurn.accepted, isTrue);
        }

        // Then — Subsequent refilled Tray pieces match uninterrupted session bit-for-bit
        expect(
          resumed.session.state.tray,
          uninterrupted.session.state.tray,
        );
        expect(resumed.session.score, uninterrupted.session.score);
        expect(resumed.session.moveCount, uninterrupted.session.moveCount);
      },
    );

    test(
      'should_start_fresh_game_when_resume_true_and_no_saved_session_exists',
      () async {
        // Given
        final harness = ApplicationGameHarness.fake(
          gameId: 'empty_resume',
          rollInitialRandom: true,
          seeds: const [808],
          enableSavedSession: true,
        );

        // When
        final output = await harness.startRunningGame(resume: true);

        // Then
        expect(output.runningGame.seed, 808);
        expect(output.runningGame.session.moveCount, 0);
        expect(output.runningGame.session.status, GameStatus.playing);
      },
    );

    test(
      'should_discard_saved_session_and_start_fresh_when_resume_false',
      () async {
        // Given
        final harness = ApplicationGameHarness.fake(
          gameId: 'discard_on_start',
          rollInitialRandom: true,
          seeds: const [100, 200],
          enableSavedSession: true,
        );
        final first = (await harness.startRunningGame()).runningGame;
        first.engine.submit(const FakeMove.place(Coord(0, 0), 'A'));
        await harness.checkpoint(first);
        expect(
          await harness.savedSessionRepo!.hasSavedSession('discard_on_start'),
          isTrue,
        );

        // When — Start a fresh game (resume: false)
        final second = await harness.startRunningGame(resume: false);

        // Then — Previous saved session deleted and fresh seed used
        expect(
          await harness.savedSessionRepo!.hasSavedSession('discard_on_start'),
          isFalse,
        );
        expect(second.runningGame.seed, 200);
        expect(second.runningGame.session.moveCount, 0);
        expect(second.runningGame.session.score, Score.zero);
        expect(second.runningGame.session.state.board.occupiedCount, 0);
      },
    );

    test(
      'should_start_fresh_game_non_blockingly_when_discarding_saved_session_fails',
      () async {
        // Given
        final harness = ApplicationGameHarness.fake(
          gameId: 'faulty_discard',
          rollInitialRandom: true,
          seeds: const [333],
          savedSessionRepo: FakeSavedSessionRepository(
            deleteError: StateError('cannot delete'),
          ),
        );

        // When
        final output = await harness.startRunningGame(resume: false);

        // Then
        expect(output.runningGame.seed, 333);
        expect(output.runningGame.session.status, GameStatus.playing);
      },
    );

    test(
      'should_subscribe_audio_observer_when_started_and_dispose_on_running_game_dispose',
      () async {
        // Given
        final audioService = FakeAudioService();
        final createdObservers = <AudioGameObserver>[];
        final harness = ApplicationGameHarness.fake(
          gameId: 'observed_variant',
          undoLimit: 1,
          rollInitialRandom: true,
          seeds: const [404],
          audioService: audioService,
          observerFactory: (gameId) {
            final observer = AudioGameObserver(
              gameId: gameId,
              audioService: audioService,
            );
            createdObservers.add(observer);
            return observer;
          },
        );

        // When — Start game and submit a move + undo
        final output = await harness.startRunningGame();
        output.runningGame.engine.submit(
          const FakeMove.place(Coord(0, 0), 'A'),
        );
        expect(output.runningGame.undoable!.undo(), isTrue);
        await Future<void>.delayed(Duration.zero);

        // Then — Observer subscribed and emitted undo cue
        expect(createdObservers, hasLength(1));
        expect(createdObservers.single.isDisposed, isFalse);
        expect(audioService.playedCues, const <SoundCue>[SoundCue.undo]);

        // When — Dispose RunningGame (idempotently) and emit another event
        output.runningGame.dispose();
        output.runningGame.dispose();
        output.runningGame.engine.submit(const FakeMove.win());
        await Future<void>.delayed(Duration.zero);

        // Then — Observer disposed and unsubscribed; no further cues played
        expect(createdObservers.single.isDisposed, isTrue);
        expect(audioService.playedCues, const <SoundCue>[SoundCue.undo]);
      },
    );

    test(
      'should_subscribe_and_clean_up_observer_when_resuming_saved_session',
      () async {
        // Given
        final audioService = FakeAudioService();
        final createdObservers = <AudioGameObserver>[];
        final harness = ApplicationGameHarness.fake(
          gameId: 'resumed_observed',
          undoLimit: 1,
          rollInitialRandom: true,
          seeds: const [505],
          enableSavedSession: true,
          audioService: audioService,
          observerFactory: (gameId) {
            final observer = AudioGameObserver(
              gameId: gameId,
              audioService: audioService,
            );
            createdObservers.add(observer);
            return observer;
          },
        );

        final first = (await harness.startRunningGame()).runningGame;
        first.engine.submit(const FakeMove.place(Coord(0, 0), 'A'));
        await harness.checkpoint(first);
        first.dispose();
        audioService.clear();

        // When — Resume session and reach GameOver
        final resumed = (await harness.startRunningGame(
          resume: true,
        )).runningGame;
        resumed.engine.submit(const FakeMove.lose());
        await Future<void>.delayed(Duration.zero);

        // Then — Resumed engine subscribed a fresh observer and plays gameOver
        expect(createdObservers, hasLength(2));
        expect(createdObservers[0].isDisposed, isTrue);
        expect(createdObservers[1].isDisposed, isFalse);
        expect(audioService.playedCues, const <SoundCue>[SoundCue.gameOver]);

        // When — Dispose resumed session
        resumed.dispose();

        // Then
        expect(createdObservers[1].isDisposed, isTrue);
      },
    );

    test(
      'should_load_progress_before_assembling_fresh_session_and_leave_resumed_session_unchanged_when_starting_game',
      () async {
        // Given — Progress-aware stub factory that stamps initial lastSpawnedRoll from Progress.metrics
        final progressSeenByFactory = <Progress?>[];
        final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
          gameId: 'metric_aware_variant',
          rulesBuilder: (rng) => StubRules(rng: rng),
          scoring: const FixedScoringPolicy(10),
          initialStateWithProgressBuilder: (_, _, _, progress) {
            progressSeenByFactory.add(progress);
            return FakeState(
              board: BoardBuilder.hex<FakeCell>(radius: 1).build(),
              lastSpawnedRoll: progress?.metrics['milestone'] ?? 100,
            );
          },
        );
        final harness = ApplicationGameHarness<FakeCell, FakeMove, FakeState>(
          factory: factory,
          seeds: const [10, 20],
          enableSavedSession: true,
        )..givenProgress(
          Progress(
            gameId: 'metric_aware_variant',
            bestScore: 500,
            metrics: const <String, int>{'milestone': 4096},
          ),
        );

        // When — Start a fresh session
        final fresh = await harness.startRunningGame(resume: false);

        // Then — Fresh session received stored Progress before assembly
        expect(fresh.resumed, isFalse);
        expect(progressSeenByFactory.single?.metrics['milestone'], equals(4096));
        expect(fresh.runningGame.session.state.lastSpawnedRoll, equals(4096));

        // Given — Checkpoint session, then raise stored Progress to 16384
        fresh.runningGame.engine.submit(const FakeMove.place(Coord(0, 0), 'A'));
        await harness.checkpoint(fresh.runningGame);
        harness.givenProgress(
          Progress(
            gameId: 'metric_aware_variant',
            bestScore: 900,
            metrics: const <String, int>{'milestone': 16384},
          ),
        );

        // When — Resume saved session
        final resumed = await harness.startRunningGame(resume: true);

        // Then — Resumed session restores exact saved state (milestone 4096), not overwritten by 16384
        expect(resumed.resumed, isTrue);
        expect(resumed.runningGame.session.state.lastSpawnedRoll, equals(4096));
        expect(resumed.progress.metrics['milestone'], equals(16384));
      },
    );
  });
}
