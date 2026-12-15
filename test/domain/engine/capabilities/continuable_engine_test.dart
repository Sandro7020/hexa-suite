import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../../../_support/builders/board_builder.dart';
import '../../../_support/fakes/fake_cell.dart';
import '../../../_support/fakes/fake_clock.dart';
import '../../../_support/fakes/fake_move.dart';
import '../../../_support/fakes/fake_state.dart';
import '../../../_support/fakes/stub_rules.dart';
import '../../../_support/scenarios/engine_scenario.dart';

void main() {
  FakeState emptyState(IGameConfig _) =>
      FakeState(board: BoardBuilder.hex<FakeCell>(radius: 2).build());

  StubVariantFactory<FakeCell, FakeMove, FakeState> continuableFactory({
    bool allowContinuation = true,
    bool withUndo = false,
    int? undoLimit = 1,
    bool isTimed = false,
  }) => StubVariantFactory<FakeCell, FakeMove, FakeState>(
    isTimed: isTimed,
    rulesBuilder: (rng) => ContinuableStubRules(
      allowContinuation: allowContinuation,
      rng: rng,
    ),
    scoring: const FixedScoringPolicy(10),
    initialStateBuilder: emptyState,
    historyBuilder: withUndo
        ? () => BoundedUndoHistory<FakeState>(limit: undoLimit, allowRedo: true)
        : null,
  );

  group('IContinuable & GameEngineAssembler', () {
    test(
      'should_omit_continuable_facet_and_reject_continue_when_rules_do_not_implement_continuable',
      () {
        // Given — non-continuable StubRules (like Hexa Fit / Hexa Lines)
        final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
          rulesBuilder: (rng) => StubRules(rng: rng),
          scoring: const FixedScoringPolicy(10),
          initialStateBuilder: emptyState,
        );
        final scenario = EngineScenario.assemble(
          factory: factory,
          config: const EndlessConfig(seed: 1),
        );

        // When
        final winTurn = scenario.play(const FakeMove.win());

        // Then
        expect(scenario.continuable, isNull);
        expect(winTurn.session.status, equals(GameStatus.won));
        expect(scenario.engine.phase, isA<VictoryPhase>());
        expect((scenario.engine as IContinuable).canContinue, isFalse);
        expect((scenario.engine as IContinuable).continuePlay(), isFalse);
        expect(scenario.engine.phase, isA<VictoryPhase>());
      },
    );

    test(
      'should_transition_from_victory_phase_back_to_playing_phase_and_preserve_score_when_continued',
      () {
        // Given
        final scenario = EngineScenario.assemble(
          factory: continuableFactory(),
          config: const EndlessConfig(seed: 2),
        );
        expect(scenario.continuable, isNotNull);
        expect(scenario.continuable!.canContinue, isFalse);
        expect(scenario.continuePlay(), isFalse);

        // When — reach victory, then enter continued play, then play another move
        final winTurn = scenario.play(const FakeMove.win());
        final canContinueAtVictory = scenario.continuable!.canContinue;
        final continued = scenario.continuePlay();
        final sessionAfterContinue = scenario.session;
        final phaseAfterContinue = scenario.engine.phase;
        final canContinueAfterContinue = scenario.continuable!.canContinue;
        final nextTurn = scenario.play(
          const FakeMove.place(Coord(0, 0), 'X'),
        );

        // Then
        expect(winTurn.events.whereType<Victory>(), hasLength(1));
        expect(canContinueAtVictory, isTrue);
        expect(continued, isTrue);
        expect(phaseAfterContinue, isA<PlayingPhase>());
        expect(sessionAfterContinue.status, equals(GameStatus.playing));
        expect(sessionAfterContinue.state.continued, isTrue);
        expect(sessionAfterContinue.score, equals(const Score(10)));
        expect(sessionAfterContinue.moveCount, equals(1));
        expect(canContinueAfterContinue, isFalse);
        expect(scenario.continuePlay(), isFalse);
        expect(nextTurn.accepted, isTrue);
        expect(nextTurn.session.status, equals(GameStatus.playing));
        expect(nextTurn.session.moveCount, equals(2));
        expect(nextTurn.session.score, equals(const Score(20)));
      },
    );

    test(
      'should_refuse_continuation_when_rules_decline_can_continue_at_victory',
      () {
        // Given
        final scenario = EngineScenario.assemble(
          factory: continuableFactory(allowContinuation: false),
          config: const EndlessConfig(seed: 3),
        );
        scenario.play(const FakeMove.win());

        // When
        final canContinue = scenario.continuable!.canContinue;
        final continued = scenario.continuePlay();

        // Then
        expect(canContinue, isFalse);
        expect(continued, isFalse);
        expect(scenario.engine.phase, isA<VictoryPhase>());
        expect(scenario.session.status, equals(GameStatus.won));
      },
    );

    test(
      'should_report_cannot_continue_in_paused_and_game_over_phases_when_rules_are_continuable',
      () {
        // Given
        final scenario = EngineScenario.assemble(
          factory: continuableFactory(),
          config: const EndlessConfig(seed: 4),
        );

        // When — pause during play, then resume and lose
        scenario.pause();
        final canContinuePaused = scenario.continuable!.canContinue;
        final continuedPaused = scenario.continuePlay();
        scenario.resume();
        scenario.play(const FakeMove.lose());
        final canContinueLost = scenario.continuable!.canContinue;
        final continuedLost = scenario.continuePlay();

        // Then
        expect(canContinuePaused, isFalse);
        expect(continuedPaused, isFalse);
        expect(canContinueLost, isFalse);
        expect(continuedLost, isFalse);
      },
    );

    test(
      'should_clear_undo_and_redo_history_across_victory_boundary_and_allow_new_undo_after_continue_when_undoable',
      () {
        // Given — undoable + continuable game: play, undo (populates redo),
        // play win (populates undo), then enter continued play
        final scenario = EngineScenario.assemble(
          factory: continuableFactory(withUndo: true, undoLimit: 1),
          config: const EndlessConfig(seed: 5),
        );
        scenario.play(const FakeMove.place(Coord(0, 0), 'A'));
        expect(scenario.undoable!.canUndo, isTrue);
        scenario.play(const FakeMove.win());
        expect(scenario.undoable!.canUndo, isFalse); // locked in VictoryPhase

        // When — continue into Continued Play
        final continued = scenario.continuePlay();
        final canUndoImmediately = scenario.undoable!.canUndo;
        final canRedoImmediately = scenario.undoable!.canRedo;
        final undoImmediately = scenario.undo();

        // And — play another move and undo/redo it
        final postContinueMove = scenario.play(
          const FakeMove.place(Coord(1, 0), 'B'),
        );
        final canUndoAfterNextMove = scenario.undoable!.canUndo;
        final undonePostContinue = scenario.undo();
        final redonePostContinue = scenario.redo();

        // Then
        expect(continued, isTrue);
        expect(canUndoImmediately, isFalse);
        expect(canRedoImmediately, isFalse);
        expect(undoImmediately, isFalse);
        expect(postContinueMove.accepted, isTrue);
        expect(canUndoAfterNextMove, isTrue);
        expect(undonePostContinue, isTrue);
        expect(redonePostContinue, isTrue);
        expect(
          scenario.session.state.board.get(const Coord(1, 0)),
          equals(const FakeCell('B')),
        );
      },
    );

    test(
      'should_resume_frozen_clock_without_counting_victory_wait_time_when_timed_engine_continues',
      () {
        // Given — timed + undoable + continuable engine
        final clock = FakeClock();
        final scenario = EngineScenario.assemble(
          factory: continuableFactory(withUndo: true, isTimed: true),
          config: const EndlessConfig(seed: 6),
          clock: clock,
        );
        clock.advance(const Duration(seconds: 10));
        scenario.play(const FakeMove.win());
        final elapsedAtVictory = scenario.timed!.elapsed();

        // Time passes while sitting at the victory prompt
        clock.advance(const Duration(seconds: 30));
        final elapsedDuringVictory = scenario.timed!.elapsed();

        // When — continue play and advance clock by 5s
        final continued = scenario.continuePlay();
        clock.advance(const Duration(seconds: 5));
        final elapsedAfterContinue = scenario.timed!.elapsed();

        // Then
        expect(elapsedAtVictory, equals(const Duration(seconds: 10)));
        expect(elapsedDuringVictory, equals(const Duration(seconds: 10)));
        expect(continued, isTrue);
        expect(elapsedAfterContinue, equals(const Duration(seconds: 15)));
      },
    );

    test(
      'should_expose_can_continue_after_restoring_won_session_when_rules_are_continuable',
      () {
        // Given
        final scenario = EngineScenario.assemble(
          factory: continuableFactory(withUndo: true),
          config: const EndlessConfig(seed: 7),
        );

        // When — restore a won session directly (as resume does)
        scenario.stage(
          state: emptyState(const EndlessConfig(seed: 7)).copyWith(won: true),
          score: const Score(100),
          moveCount: 5,
          status: GameStatus.won,
        );

        // Then
        expect(scenario.engine.phase, isA<VictoryPhase>());
        expect(scenario.continuable!.canContinue, isTrue);
        expect(scenario.continuePlay(), isTrue);
        expect(scenario.session.status, equals(GameStatus.playing));
        expect(scenario.session.score, equals(const Score(100)));
        expect(scenario.session.moveCount, equals(5));
        expect(scenario.session.state.continued, isTrue);
      },
    );
  });
}
