import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:test/test.dart';

import '../../../_support/builders/board_builder.dart';
import '../../../_support/mothers/hexa_merge_mother.dart';
import '../../../_support/scenarios/engine_scenario.dart';

void main() {
  EngineScenario<Tile, Slide, MergeState<Tile>> stagedMerge({
    required HexBoard<Tile> board,
    int boardRadius = 2,
    Tile? targetTile,
    int fourSpawnPercent = 20,
    int undoLimit = 1,
    IScoringPolicy<MergeState<Tile>>? scoringPolicy,
    Score score = Score.zero,
    int moveCount = 0,
    int seed = 1,
  }) {
    final target = targetTile ?? Tile(2048);
    return EngineScenario.staged(
      factory: HexaMergeFactory(
        boardRadius: boardRadius,
        targetTile: target,
        fourSpawnPercent: fourSpawnPercent,
        undoLimit: undoLimit,
        scoringPolicy: scoringPolicy,
      ),
      state: HexaMergeMother.state(board: board, target: target),
      score: score,
      moveCount: moveCount,
      seed: seed,
    );
  }

  group('Hexa Merge — session initialization & six-direction sliding', () {
    test(
      'should_start_radius_2_board_with_two_distinct_2_or_4_tiles_and_zero_score_when_assembled',
      () {
        // Given / When
        final scenario = EngineScenario.assemble(
          factory: HexaMergeFactory(),
          config: const EndlessConfig(seed: 101),
        );

        // Then
        expect(scenario.session.status, equals(GameStatus.playing));
        expect(scenario.session.score, equals(Score.zero));
        expect(scenario.session.moveCount, equals(0));
        expect(scenario.session.state.board.shape.cells(), hasLength(19));
        expect(scenario.session.state.board.occupiedCount, equals(2));
        expect(scenario.session.state.target, equals(Tile(2048)));
        for (final tile in scenario.session.state.board.cells.values) {
          expect(tile.value, anyOf(equals(2), equals(4)));
        }
      },
    );

    test(
      'should_produce_identical_initial_board_and_turns_when_assembled_with_same_seed',
      () {
        // Given / When
        final first = EngineScenario.assemble(
          factory: HexaMergeFactory(),
          config: const EndlessConfig(seed: 2026),
        );
        final second = EngineScenario.assemble(
          factory: HexaMergeFactory(),
          config: const EndlessConfig(seed: 2026),
        );

        // Then
        expect(first.session.state, equals(second.session.state));

        // When — perform a valid slide in both sessions
        Slide? validSlide;
        for (final dir in HexDirection.values) {
          final res = first.play(Slide(dir));
          if (res.accepted) {
            validSlide = Slide(dir);
            break;
          }
        }
        expect(validSlide, isNotNull);
        final secondResult = second.play(validSlide!);

        // Then
        expect(secondResult.accepted, isTrue);
        expect(first.session.state, equals(second.session.state));
        expect(first.session.score, equals(second.session.score));
      },
    );

    test(
      'should_slide_tile_to_leading_board_edge_along_all_six_hex_directions_when_sliding',
      () {
        // Given — single Tile(8) at center (0,0) on radius-2 board, sliding
        // toward each of the 6 HexDirection boundaries.
        const expectedEdge = <HexDirection, Coord>{
          HexDirection.e: Coord(2, 0),
          HexDirection.se: Coord(0, 2),
          HexDirection.sw: Coord(-2, 2),
          HexDirection.w: Coord(-2, 0),
          HexDirection.nw: Coord(0, -2),
          HexDirection.ne: Coord(2, -2),
        };

        for (final entry in expectedEdge.entries) {
          final direction = entry.key;
          final destination = entry.value;
          final board = HexaMergeMother.boardWithCells({
            const Coord(0, 0): Tile(8),
          });
          final scenario = stagedMerge(board: board, seed: 11);

          // When
          final result = scenario.play(Slide(direction));

          // Then
          expect(result.accepted, isTrue);
          expect(
            scenario.session.state.board.get(destination),
            equals(Tile(8)),
          );
          expect(scenario.session.state.board.occupiedCount, equals(2));

          final slidEvents = result.events
              .whereType<TilesSlid<Tile>>()
              .toList();
          expect(slidEvents, hasLength(1));
          expect(slidEvents.single.direction, equals(direction));
          expect(
            slidEvents.single.movements,
            equals([
              TileMovement<Tile>(
                from: const Coord(0, 0),
                to: destination,
                tile: Tile(8),
              ),
            ]),
          );
          expect(result.events.whereType<TileMerged<Tile>>(), isEmpty);
          final spawned = result.events
              .whereType<TileSpawned<Tile>>()
              .toList();
          expect(spawned, hasLength(1));
          expect(
            scenario.session.state.board.get(spawned.single.at),
            equals(spawned.single.tile),
          );
        }
      },
    );

    test(
      'should_compact_tiles_across_gaps_preserving_relative_order_when_sliding',
      () {
        // Given — line r=0 has tiles at (-2,0)=2, (0,0)=4, (2,0)=8 with gaps at
        // (-1,0) and (1,0). Sliding East compacts to (0,0)=2, (1,0)=4, (2,0)=8.
        final board = HexaMergeMother.boardWithCells({
          const Coord(-2, 0): Tile(2),
          const Coord(0, 0): Tile(4),
          const Coord(2, 0): Tile(8),
        });
        final scenario = stagedMerge(board: board, seed: 5);

        // When
        final result = scenario.play(const Slide(HexDirection.e));

        // Then
        expect(result.accepted, isTrue);
        expect(scenario.session.state.board.get(const Coord(2, 0)), equals(Tile(8)));
        expect(scenario.session.state.board.get(const Coord(1, 0)), equals(Tile(4)));
        expect(scenario.session.state.board.get(const Coord(0, 0)), equals(Tile(2)));
        expect(scenario.session.score, equals(Score.zero));
        final slid = result.events.whereType<TilesSlid<Tile>>().single;
        expect(
          slid.movements,
          equals([
            TileMovement<Tile>(
              from: const Coord(0, 0),
              to: const Coord(1, 0),
              tile: Tile(4),
            ),
            TileMovement<Tile>(
              from: const Coord(-2, 0),
              to: const Coord(0, 0),
              tile: Tile(2),
            ),
          ]),
        );
      },
    );

    test(
      'should_share_single_rng_stream_across_initial_setup_and_first_turn_when_assembled',
      () {
        // Given — assemble once with explicit SeededRandom to observe snapshots
        // and once with default EndlessConfig(seed) to confirm identical stream.
        final sharedRng = SeededRandom(314);
        final snapshotBeforeAssembly = sharedRng.snapshot();

        final observed = EngineScenario.assemble(
          factory: HexaMergeFactory(boardRadius: 2),
          config: const EndlessConfig(seed: 314),
          rng: sharedRng,
        );
        final snapshotAfterAssembly = sharedRng.snapshot();

        final defaultAssembled = EngineScenario.assemble(
          factory: HexaMergeFactory(boardRadius: 2),
          config: const EndlessConfig(seed: 314),
        );

        // When — perform the first valid slide in both sessions
        Slide? chosenSlide;
        TurnResult<MergeState<Tile>>? observedTurn;
        for (final dir in HexDirection.values) {
          final attempt = observed.play(Slide(dir));
          if (attempt.accepted) {
            chosenSlide = Slide(dir);
            observedTurn = attempt;
            break;
          }
        }
        final snapshotAfterFirstTurn = sharedRng.snapshot();
        final defaultTurn = defaultAssembled.play(chosenSlide!);

        // Then — RNG advanced during setup AND again during turn 1, matching
        // default assembler wiring bit-for-bit.
        expect(observedTurn, isNotNull);
        expect(snapshotAfterAssembly, isNot(equals(snapshotBeforeAssembly)));
        expect(snapshotAfterFirstTurn, isNot(equals(snapshotAfterAssembly)));
        expect(defaultAssembled.session.state, equals(observed.session.state));
        expect(
          defaultTurn.events.whereType<TileSpawned<Tile>>().single,
          equals(observedTurn!.events.whereType<TileSpawned<Tile>>().single),
        );
      },
    );
  });

  group('Hexa Merge — leading-edge merge chains, events & scoring', () {
    test(
      'should_merge_each_tile_at_most_once_per_turn_so_2_2_4_becomes_4_4_when_sliding_toward_leading_2',
      () {
        // Given — line r=0: (2,0)=2, (1,0)=2, (0,0)=4. Sliding East should merge
        // (2,0)+(1,0) into (2,0)=4 and slide (0,0)=4 to (1,0)=4 without chaining
        // into 8.
        final board = HexaMergeMother.boardWithCells({
          const Coord(2, 0): Tile(2),
          const Coord(1, 0): Tile(2),
          const Coord(0, 0): Tile(4),
        });
        final scenario = stagedMerge(board: board, seed: 3);

        // When
        final result = scenario.play(const Slide(HexDirection.e));

        // Then
        expect(result.accepted, isTrue);
        expect(scenario.session.state.board.get(const Coord(2, 0)), equals(Tile(4)));
        expect(scenario.session.state.board.get(const Coord(1, 0)), equals(Tile(4)));
        expect(scenario.session.score, equals(const Score(4)));

        final merges = result.events.whereType<TileMerged<Tile>>().toList();
        expect(
          merges,
          equals([
            TileMerged<Tile>(
              at: const Coord(2, 0),
              result: Tile(4),
              firstSource: const Coord(2, 0),
              secondSource: const Coord(1, 0),
            ),
          ]),
        );
        final slid = result.events.whereType<TilesSlid<Tile>>().single;
        expect(
          slid.movements,
          equals([
            TileMovement<Tile>(
              from: const Coord(1, 0),
              to: const Coord(2, 0),
              tile: Tile(2),
            ),
            TileMovement<Tile>(
              from: const Coord(0, 0),
              to: const Coord(1, 0),
              tile: Tile(4),
            ),
          ]),
        );
      },
    );

    test(
      'should_merge_from_leading_edge_first_so_2_2_2_becomes_4_2_when_sliding_east',
      () {
        // Given — line r=0: (1,0)=2, (0,0)=2, (-1,0)=2 with leading edge (2,0)
        // empty, so both merged sources also shift into (2,0).
        final board = HexaMergeMother.boardWithCells({
          const Coord(1, 0): Tile(2),
          const Coord(0, 0): Tile(2),
          const Coord(-1, 0): Tile(2),
        });
        final scenario = stagedMerge(board: board, seed: 8);

        // When
        final result = scenario.play(const Slide(HexDirection.e));

        // Then
        expect(result.accepted, isTrue);
        expect(scenario.session.state.board.get(const Coord(2, 0)), equals(Tile(4)));
        expect(scenario.session.state.board.get(const Coord(1, 0)), equals(Tile(2)));
        expect(scenario.session.score, equals(const Score(4)));

        final merges = result.events.whereType<TileMerged<Tile>>().toList();
        expect(
          merges,
          equals([
            TileMerged<Tile>(
              at: const Coord(2, 0),
              result: Tile(4),
              firstSource: const Coord(1, 0),
              secondSource: const Coord(0, 0),
            ),
          ]),
        );
        final slid = result.events.whereType<TilesSlid<Tile>>().single;
        expect(
          slid.movements,
          equals([
            TileMovement<Tile>(
              from: const Coord(1, 0),
              to: const Coord(2, 0),
              tile: Tile(2),
            ),
            TileMovement<Tile>(
              from: const Coord(0, 0),
              to: const Coord(2, 0),
              tile: Tile(2),
            ),
            TileMovement<Tile>(
              from: const Coord(-1, 0),
              to: const Coord(1, 0),
              tile: Tile(2),
            ),
          ]),
        );
      },
    );

    test(
      'should_merge_four_equal_tiles_into_two_independent_pairs_and_sum_both_scores_when_sliding',
      () {
        // Given — line r=0: (-2,0)=2, (-1,0)=2, (0,0)=2, (1,0)=2. Sliding West
        // merges (-2,0)+(-1,0)->(-2,0)=4 and (0,0)+(1,0)->(-1,0)=4.
        final board = HexaMergeMother.boardWithCells({
          const Coord(-2, 0): Tile(2),
          const Coord(-1, 0): Tile(2),
          const Coord(0, 0): Tile(2),
          const Coord(1, 0): Tile(2),
        });
        final scenario = stagedMerge(board: board, seed: 14);

        // When
        final result = scenario.play(const Slide(HexDirection.w));

        // Then
        expect(result.accepted, isTrue);
        expect(scenario.session.state.board.get(const Coord(-2, 0)), equals(Tile(4)));
        expect(scenario.session.state.board.get(const Coord(-1, 0)), equals(Tile(4)));
        expect(scenario.session.score, equals(const Score(8)));
        expect(
          result.events.whereType<TileMerged<Tile>>().toList(),
          equals([
            TileMerged<Tile>(
              at: const Coord(-2, 0),
              result: Tile(4),
              firstSource: const Coord(-2, 0),
              secondSource: const Coord(-1, 0),
            ),
            TileMerged<Tile>(
              at: const Coord(-1, 0),
              result: Tile(4),
              firstSource: const Coord(0, 0),
              secondSource: const Coord(1, 0),
            ),
          ]),
        );
      },
    );

    test(
      'should_resolve_simultaneous_multi_line_merges_and_sum_all_merged_values_when_sliding',
      () {
        // Given — two parallel r-lines: r=-1 has 4+4, r=1 has 8+8.
        final board = HexaMergeMother.boardWithCells({
          const Coord(1, -1): Tile(4),
          const Coord(2, -1): Tile(4),
          const Coord(-2, 1): Tile(8),
          const Coord(-1, 1): Tile(8),
        });
        final scenario = stagedMerge(board: board, seed: 17);

        // When
        final result = scenario.play(const Slide(HexDirection.e));

        // Then — 8 + 16 = 24 points
        expect(result.accepted, isTrue);
        expect(scenario.session.state.board.get(const Coord(2, -1)), equals(Tile(8)));
        expect(scenario.session.state.board.get(const Coord(1, 1)), equals(Tile(16)));
        expect(scenario.session.score, equals(const Score(24)));
        expect(result.events.whereType<TileMerged<Tile>>(), hasLength(2));
      },
    );

    test(
      'should_scale_turn_score_when_composed_with_bonus_multiplier_decorator',
      () {
        // Given
        final board = HexaMergeMother.boardWithCells({
          const Coord(1, 0): Tile(16),
          const Coord(2, 0): Tile(16),
        });
        final scenario = stagedMerge(
          board: board,
          scoringPolicy: BonusMultiplierDecorator<MergeState<Tile>>(
            inner: const HexaMergeScoringPolicy(),
            multiplier: 2,
          ),
        );

        // When — base merge score = 32, doubled = 64
        scenario.play(const Slide(HexDirection.e));

        // Then
        expect(scenario.session.score, equals(const Score(64)));
      },
    );
  });

  group('Hexa Merge — no-op rejection & deterministic 80/20 spawning', () {
    test(
      'should_reject_noop_slide_with_invalid_move_and_preserve_session_and_undo_history_when_nothing_changes',
      () {
        // Given — make one valid move first so undo history is populated, then
        // stage a board packed against the East edge with unequal tiles.
        final scenario = stagedMerge(
          board: HexaMergeMother.boardWithCells({const Coord(0, 0): Tile(2)}),
          seed: 4,
        );
        expect(scenario.play(const Slide(HexDirection.w)).accepted, isTrue);
        expect(scenario.undoable!.canUndo, isTrue);

        // Stage a board where East is a no-op: (2,0)=2, (1,0)=4.
        scenario.stage(
          state: HexaMergeMother.state(
            cells: {const Coord(2, 0): Tile(2), const Coord(1, 0): Tile(4)},
          ),
          score: const Score(12),
          moveCount: 3,
        );
        final snapshotBefore = scenario.session;
        final eventsBefore = scenario.events.length;

        // When
        final rejected = scenario.play(const Slide(HexDirection.e));

        // Then
        expect(rejected.accepted, isFalse);
        expect(rejected.rejection, equals(Rejection.invalidMove));
        expect(rejected.events, isEmpty);
        expect(scenario.session, equals(snapshotBefore));
        expect(scenario.events, hasLength(eventsBefore));
        expect(scenario.undoable!.canUndo, isTrue);
      },
    );

    test(
      'should_spawn_tiles_with_80_20_value_distribution_and_respect_custom_percentages_when_seeded',
      () {
        // Given — default 20% Tile(4) factory plus extreme 0% and 100% configs
        final factory = HexaMergeFactory(initialTileCount: 1);
        final alwaysTwoFactory = HexaMergeFactory(
          initialTileCount: 10,
          fourSpawnPercent: 0,
        );
        final alwaysFourFactory = HexaMergeFactory(
          initialTileCount: 10,
          fourSpawnPercent: 100,
        );

        // When
        var twos = 0;
        var fours = 0;
        for (var seed = 0; seed < 1000; seed++) {
          final state = factory.createInitialState(EndlessConfig(seed: seed));
          final tile = state.board.cells.values.single;
          if (tile.value == 2) {
            twos++;
          } else if (tile.value == 4) {
            fours++;
          }
        }
        final onlyTwos = alwaysTwoFactory.createInitialState(
          const EndlessConfig(seed: 1),
        );
        final onlyFours = alwaysFourFactory.createInitialState(
          const EndlessConfig(seed: 1),
        );

        // Then — 1,000 samples around 800/200 within generous statistical band
        expect(twos + fours, equals(1000));
        expect(fours, inInclusiveRange(150, 250));
        expect(twos, inInclusiveRange(750, 850));
        expect(
          onlyTwos.board.cells.values.every((t) => t == Tile(2)),
          isTrue,
        );
        expect(
          onlyFours.board.cells.values.every((t) => t == Tile(4)),
          isTrue,
        );
      },
    );
  });

  group('Hexa Merge — victory, defeat, pause & resume', () {
    test(
      'should_declare_victory_skip_spawn_and_lock_terminal_phase_when_merge_reaches_target_tile',
      () {
        // Given — target 2048; two 1024 tiles ready to merge East.
        final board = HexaMergeMother.boardWithCells({
          const Coord(1, 0): Tile(1024),
          const Coord(2, 0): Tile(1024),
        });
        final scenario = stagedMerge(
          board: board,
          targetTile: Tile(2048),
          seed: 9,
        );

        // When
        final result = scenario.play(const Slide(HexDirection.e));

        // Then
        expect(result.accepted, isTrue);
        expect(scenario.session.status, equals(GameStatus.won));
        expect(scenario.session.score, equals(const Score(2048)));
        expect(scenario.session.state.board.occupiedCount, equals(1));
        expect(
          scenario.session.state.board.get(const Coord(2, 0)),
          equals(Tile(2048)),
        );
        expect(result.events.whereType<TileSpawned<Tile>>(), isEmpty);
        expect(result.events.whereType<Victory>(), hasLength(1));
        expect(result.events.whereType<GameOver>(), isEmpty);

        // Terminal VictoryPhase refuses subsequent moves and undo
        final afterVictory = scenario.play(const Slide(HexDirection.w));
        expect(afterVictory.accepted, isFalse);
        expect(afterVictory.rejection, equals(Rejection.engineVictory));
        expect(scenario.undoable!.canUndo, isFalse);
        expect(scenario.undo(), isFalse);
      },
    );

    test(
      'should_prioritize_victory_over_deadlock_and_honor_greater_or_equal_target_when_evaluated',
      () {
        // Given — completely full, deadlocked radius-1 board containing Tile(16)
        // when target is Tile(8) (exceeds target and has zero legal slides).
        final fullDeadlockedWithTarget =
            HexaMergeMother.fullDeadlockedRadius1Board(highTile: 16);
        final rules = HexaMergeFactory(targetTile: Tile(8)).createRules(
          SeededRandom(1),
        );

        // When
        final status = rules.evaluate(
          HexaMergeMother.state(
            board: fullDeadlockedWithTarget,
            target: Tile(8),
          ),
        );

        // Then
        expect(status, equals(GameStatus.won));
      },
    );

    test(
      'should_remain_playing_on_full_board_when_adjacent_equal_pair_exists_and_allow_merging_slide',
      () {
        // Given — full radius-1 board (7/7 cells) where only (0,0)=2 and (1,0)=2
        // are adjacent and equal.
        final scenario = stagedMerge(
          board: HexaMergeMother.fullMergeableRadius1Board(),
          boardRadius: 1,
          fourSpawnPercent: 0,
          seed: 2,
        );

        // When — non-merging direction is rejected; East merges (0,0)+(1,0)
        final blockedDirection = scenario.play(const Slide(HexDirection.se));
        final validMerge = scenario.play(const Slide(HexDirection.e));

        // Then
        expect(blockedDirection.accepted, isFalse);
        expect(blockedDirection.rejection, equals(Rejection.invalidMove));
        expect(validMerge.accepted, isTrue);
        expect(scenario.session.state.board.get(const Coord(1, 0)), equals(Tile(4)));
        expect(scenario.session.score, equals(const Score(4)));
        expect(scenario.session.status, equals(GameStatus.playing));
      },
    );

    test(
      'should_declare_game_over_and_lock_terminal_phase_when_spawn_completes_deadlocked_board',
      () {
        // Given — radius-1 board with 6 distinct tiles (>=4) and (0,0) empty.
        // Sliding East shifts (-1,0)=4 to (0,0), leaving (-1,0) as the sole empty
        // cell; fourSpawnPercent=0 deterministically spawns Tile(2) at (-1,0),
        // yielding 7 distinct tiles {2,4,8,16,32,64,128} with zero legal moves.
        final scenario = stagedMerge(
          board: HexaMergeMother.almostDeadlockedRadius1Board(),
          boardRadius: 1,
          fourSpawnPercent: 0,
          seed: 1,
        );

        // When
        final result = scenario.play(const Slide(HexDirection.e));

        // Then
        expect(result.accepted, isTrue);
        expect(scenario.session.status, equals(GameStatus.lost));
        expect(result.events.whereType<GameOver>(), hasLength(1));
        expect(result.events.whereType<Victory>(), isEmpty);

        // Terminal GameOverPhase refuses moves and undo
        final afterDefeat = scenario.play(const Slide(HexDirection.w));
        expect(afterDefeat.accepted, isFalse);
        expect(afterDefeat.rejection, equals(Rejection.engineGameOver));
        expect(scenario.undoable!.canUndo, isFalse);
        expect(scenario.undo(), isFalse);
      },
    );

    test(
      'should_evaluate_empty_board_as_lost_and_reject_all_slides_when_board_has_no_tiles',
      () {
        // Given
        final emptyState = HexaMergeMother.state(
          board: HexaMergeMother.emptyBoard(radius: 2),
        );
        final rules = HexaMergeFactory().createRules(SeededRandom(1));

        // When
        final status = rules.evaluate(emptyState);
        final validations = [
          for (final direction in HexDirection.values)
            rules.validate(emptyState, Slide(direction)),
        ];

        // Then
        expect(status, equals(GameStatus.lost));
        for (final validation in validations) {
          expect(validation.ok, isFalse);
          expect(validation.reason, equals(Rejection.invalidMove));
        }
      },
    );

    test(
      'should_reject_moves_and_undo_while_paused_and_accept_when_resumed',
      () {
        // Given
        final scenario = stagedMerge(
          board: HexaMergeMother.boardWithCells({const Coord(0, 0): Tile(2)}),
          seed: 12,
        );
        expect(scenario.play(const Slide(HexDirection.e)).accepted, isTrue);
        expect(scenario.undoable!.canUndo, isTrue);

        // When
        scenario.pause();
        final rejectedWhilePaused = scenario.play(const Slide(HexDirection.w));
        final undoWhilePaused = scenario.undo();

        scenario.resume();
        final acceptedAfterResume = scenario.play(const Slide(HexDirection.w));

        // Then
        expect(rejectedWhilePaused.accepted, isFalse);
        expect(rejectedWhilePaused.rejection, equals(Rejection.enginePaused));
        expect(undoWhilePaused, isFalse);
        expect(acceptedAfterResume.accepted, isTrue);
      },
    );
  });

  group('Hexa Merge — single-step undo and redo & RNG snapshot restore', () {
    test(
      'should_restore_prior_state_and_rng_snapshot_for_identical_replay_when_undo_is_called',
      () {
        // Given
        final scenario = stagedMerge(
          board: HexaMergeMother.boardWithCells({
            const Coord(1, 0): Tile(2),
            const Coord(2, 0): Tile(2),
          }),
          seed: 77,
        );
        final beforeTurn = scenario.session;

        // When — play a slide, undo it, try a second undo, then replay
        final firstAttempt = scenario.play(const Slide(HexDirection.e));
        final firstSpawn = firstAttempt.events
            .whereType<TileSpawned<Tile>>()
            .single;
        final stateAfterFirst = scenario.session;
        final canUndoBeforeUndo = scenario.undoable!.canUndo;
        final canRedoBeforeUndo = scenario.undoable!.canRedo;

        final undone = scenario.undo();
        final sessionAfterUndo = scenario.session;
        final canUndoAfterUndo = scenario.undoable!.canUndo;
        final canRedoAfterUndo = scenario.undoable!.canRedo;
        final secondUndo = scenario.undo();
        final undoEventsAfterUndo = scenario.events
            .whereType<MoveUndone>()
            .toList();

        final replayAttempt = scenario.play(const Slide(HexDirection.e));
        final replaySpawn = replayAttempt.events
            .whereType<TileSpawned<Tile>>()
            .single;

        // Then
        expect(canUndoBeforeUndo, isTrue);
        expect(canRedoBeforeUndo, isFalse);
        expect(undone, isTrue);
        expect(sessionAfterUndo, equals(beforeTurn));
        expect(canUndoAfterUndo, isFalse);
        expect(canRedoAfterUndo, isTrue);
        expect(secondUndo, isFalse);
        expect(undoEventsAfterUndo, hasLength(1));
        expect(replaySpawn, equals(firstSpawn));
        expect(scenario.session, equals(stateAfterFirst));
      },
    );

    test(
      'should_enforce_undo_limit_of_one_when_two_consecutive_moves_are_played',
      () {
        // Given
        final scenario = stagedMerge(
          board: HexaMergeMother.boardWithCells({const Coord(0, 0): Tile(2)}),
          seed: 21,
        );
        // When — two consecutive valid moves followed by two undo attempts
        final firstMove = scenario.play(const Slide(HexDirection.e));
        final sessionAfterMove1 = scenario.session;
        final secondMove = scenario.play(const Slide(HexDirection.w));

        final firstUndo = scenario.undo();
        final sessionAfterUndo = scenario.session;
        final secondUndo = scenario.undo();

        // Then
        expect(firstMove.accepted, isTrue);
        expect(secondMove.accepted, isTrue);
        expect(firstUndo, isTrue);
        expect(sessionAfterUndo, equals(sessionAfterMove1));
        expect(secondUndo, isFalse);
        expect(scenario.undoable!.canUndo, isFalse);
        expect(scenario.undoable!.canRedo, isTrue);
      },
    );

    test(
      'should_restore_post_move_state_with_spawned_tile_when_redo_follows_undo',
      () {
        // Given — a slide that merges and spawns, then undone
        final scenario = stagedMerge(
          board: HexaMergeMother.boardWithCells({
            const Coord(1, 0): Tile(2),
            const Coord(2, 0): Tile(2),
          }),
          seed: 77,
        );
        scenario.play(const Slide(HexDirection.e));
        final stateAfterMove = scenario.session;
        scenario.undo();

        // When
        final redone = scenario.redo();
        final secondRedo = scenario.redo();

        // Then — exact post-move session (score, spawned tile, move count)
        expect(redone, isTrue);
        expect(scenario.session, equals(stateAfterMove));
        expect(secondRedo, isFalse);
        expect(scenario.undoable!.canRedo, isFalse);
        expect(scenario.undoable!.canUndo, isTrue);
        expect(scenario.events.whereType<MoveRedone>(), hasLength(1));
      },
    );

    test(
      'should_clear_redo_when_a_new_slide_is_played_after_undo',
      () {
        // Given
        final scenario = stagedMerge(
          board: HexaMergeMother.boardWithCells({const Coord(0, 0): Tile(2)}),
          seed: 21,
        );
        scenario.play(const Slide(HexDirection.e));
        scenario.undo();

        // When
        final newMove = scenario.play(const Slide(HexDirection.w));

        // Then
        expect(newMove.accepted, isTrue);
        expect(scenario.undoable!.canRedo, isFalse);
        expect(scenario.redo(), isFalse);
      },
    );
  });

  group('Hexa Merge — seeded multi-turn invariants & bounded-generic rules', () {
    test(
      'should_preserve_domain_invariants_when_playing_seeded_multi_turn_session',
      () {
        // Given — radius-1 board reaches terminal state quickly and cleanly
        final scenario = EngineScenario.assemble(
          factory: HexaMergeFactory(boardRadius: 1, targetTile: Tile(2048)),
          config: const EndlessConfig(seed: 42),
        );
        final shape = scenario.session.state.board.shape;
        var previousScore = Score.zero;
        var previousMoveCount = 0;

        // When
        const maxTurns = 300;
        for (var turn = 0; turn < maxTurns; turn++) {
          if (scenario.session.status != GameStatus.playing) {
            break;
          }
          final stateBefore = scenario.session.state;
          final cellsBefore = Map<Coord, Tile>.of(stateBefore.board.cells);

          TurnResult<MergeState<Tile>>? accepted;
          for (var offset = 0; offset < HexDirection.values.length; offset++) {
            final dir =
                HexDirection.values[(turn + offset) % HexDirection.values.length];
            final result = scenario.play(Slide(dir));
            if (result.accepted) {
              accepted = result;
              break;
            }
          }

          // Then — per-turn invariants
          expect(accepted, isNotNull);
          expect(stateBefore.board.cells, equals(cellsBefore));
          expect(
            scenario.session.score.value,
            greaterThanOrEqualTo(previousScore.value),
          );
          previousScore = scenario.session.score;
          expect(scenario.session.moveCount, equals(previousMoveCount + 1));
          previousMoveCount = scenario.session.moveCount;

          for (final entry in scenario.session.state.board.cells.entries) {
            expect(shape.contains(entry.key), isTrue);
            final v = entry.value.value;
            expect(v >= 2 && (v & (v - 1)) == 0, isTrue);
          }
        }

        expect(
          scenario.session.status,
          anyOf(equals(GameStatus.lost), equals(GameStatus.won)),
        );
        if (scenario.session.status == GameStatus.lost) {
          expect(scenario.events.whereType<GameOver>(), hasLength(1));
        } else {
          expect(scenario.events.whereType<Victory>(), hasLength(1));
        }
      },
    );

    test(
      'should_execute_slides_merges_spawns_and_default_target_victory_when_parameterized_with_fake_mergeable',
      () {
        // Given — custom non-Tile IMergeable cell type assembled through
        // StubVariantFactory + EngineScenario without referencing Tile.
        final initialBoard = BoardBuilder.hex<_FakeMergeable>(radius: 1)
            .withCells({
              const Coord(0, 0): const _FakeMergeable(1),
              const Coord(1, 0): const _FakeMergeable(1),
            })
            .buildHex();

        final factory =
            StubVariantFactory<
              _FakeMergeable,
              Slide,
              MergeState<_FakeMergeable>
            >(
              gameId: 'fake_merge',
              rulesBuilder: (rng) => HexaMergeRules<_FakeMergeable>(
                rng: rng,
                spawnCell: (_) => const _FakeMergeable(1),
              ),
              scoring: const _FakeMergeScoring(),
              initialStateBuilder: (_) => MergeState<_FakeMergeable>(
                board: initialBoard,
                target: const _FakeMergeable(2),
              ),
            );

        final scenario = EngineScenario.assemble(
          factory: factory,
          config: const EndlessConfig(seed: 1),
        );

        // When — merge rank 1 + rank 1 -> rank 2 (reaches default equality target)
        final result = scenario.play(const Slide(HexDirection.e));

        // Then
        expect(result.accepted, isTrue);
        expect(scenario.session.status, equals(GameStatus.won));
        expect(
          scenario.session.state.board.get(const Coord(1, 0)),
          equals(const _FakeMergeable(2)),
        );
        expect(scenario.session.state.board.occupiedCount, equals(1));
        expect(scenario.session.score, equals(const Score(20)));
        expect(result.events.whereType<TileMerged<_FakeMergeable>>(), hasLength(1));
        expect(result.events.whereType<TileSpawned<_FakeMergeable>>(), isEmpty);
        expect(result.events.whereType<Victory>(), hasLength(1));
      },
    );
  });

  group('Hexa Merge — 2^20 tile cap & blocker behavior', () {
    EngineScenario<Tile, Slide, MergeState<Tile>> endlessUncappedTargetScenario({
      required HexBoard<Tile> board,
      int seed = 1,
    }) {
      final factory = StubVariantFactory<Tile, Slide, MergeState<Tile>>(
        gameId: HexaMergeFactory.defaultGameId,
        rulesBuilder: (rng) => HexaMergeRules<Tile>(
          rng: rng,
          spawnCell: (_) => Tile(2),
          isTargetReached: (_, _) => false,
        ),
        scoring: const HexaMergeScoringPolicy(),
        initialStateBuilder: (_) =>
            MergeState<Tile>(board: board, target: Tile(Tile.maxValue)),
      );
      return EngineScenario.assemble(
        factory: factory,
        config: EndlessConfig(seed: seed),
      );
    }

    test(
      'should_keep_colliding_max_tiles_as_unmergeable_blockers_without_scoring_when_sliding',
      () {
        // Given — Two 1,048,576 tiles separated by an empty cell on r=0
        final scenario = endlessUncappedTargetScenario(
          board: HexaMergeMother.boardWithCells({
            const Coord(-2, 0): Tile(Tile.maxValue),
            const Coord(0, 0): Tile(Tile.maxValue),
          }),
          seed: 7,
        );

        // When — Slide East so both capped tiles collide at the East edge
        final slideResult = scenario.play(const Slide(HexDirection.e));

        // Then — Both stop side-by-side at (2,0) and (1,0) with zero merges or score
        expect(slideResult.accepted, isTrue);
        expect(scenario.session.status, equals(GameStatus.playing));
        expect(
          scenario.session.state.board.get(const Coord(2, 0)),
          equals(Tile(Tile.maxValue)),
        );
        expect(
          scenario.session.state.board.get(const Coord(1, 0)),
          equals(Tile(Tile.maxValue)),
        );
        expect(slideResult.events.whereType<TileMerged<Tile>>(), isEmpty);
        expect(scenario.session.score, equals(Score.zero));

        // Given — Board packed against East edge with ONLY two adjacent capped tiles
        scenario.stage(
          state: MergeState<Tile>(
            board: HexaMergeMother.boardWithCells({
              const Coord(1, 0): Tile(Tile.maxValue),
              const Coord(2, 0): Tile(Tile.maxValue),
            }),
            target: Tile(Tile.maxValue),
          ),
          score: Score.zero,
          moveCount: 1,
        );
        final beforeBlocked = scenario.session;

        // When — Slide East into the two adjacent capped tiles
        final blockedResult = scenario.play(const Slide(HexDirection.e));

        // Then — Rejected as invalidMove without overflowing or mutating state
        expect(blockedResult.accepted, isFalse);
        expect(blockedResult.rejection, equals(Rejection.invalidMove));
        expect(scenario.session, equals(beforeBlocked));
      },
    );

    test(
      'should_declare_game_over_when_only_adjacent_equal_tiles_on_full_board_are_capped',
      () {
        // Given — Radius-1 board with two adjacent 1,048,576 tiles at (1,0) &
        // (1,-1), 4 distinct lower tiles, and only (0,0) empty. Sliding East
        // shifts (-1,0)=8 into (0,0) and deterministically spawns Tile(2) at
        // (-1,0), leaving a full 7/7 board whose sole adjacent equal pair is
        // the two capped 1,048,576 tiles.
        final scenario = endlessUncappedTargetScenario(
          board: HexaMergeMother.boardWithCells({
            const Coord(1, 0): Tile(Tile.maxValue),
            const Coord(1, -1): Tile(Tile.maxValue),
            const Coord(0, -1): Tile(64),
            const Coord(0, 1): Tile(32),
            const Coord(-1, 1): Tile(16),
            const Coord(-1, 0): Tile(8),
          }, radius: 1),
          seed: 3,
        );

        // When
        final result = scenario.play(const Slide(HexDirection.e));

        // Then
        expect(result.accepted, isTrue);
        expect(scenario.session.state.board.occupiedCount, equals(7));
        expect(
          scenario.session.state.board.get(const Coord(1, 0)),
          equals(Tile(Tile.maxValue)),
        );
        expect(
          scenario.session.state.board.get(const Coord(1, -1)),
          equals(Tile(Tile.maxValue)),
        );
        expect(scenario.session.status, equals(GameStatus.lost));
        expect(result.events.whereType<GameOver>(), hasLength(1));
        expect(result.events.whereType<Victory>(), isEmpty);

        // Confirm direct rule evaluation agrees on the resulting full board
        final rules = HexaMergeRules<Tile>(
          rng: SeededRandom(1),
          spawnCell: (_) => Tile(2),
          isTargetReached: (_, _) => false,
        );
        expect(rules.evaluate(scenario.session.state), equals(GameStatus.lost));
        for (final direction in HexDirection.values) {
          expect(
            rules.validate(scenario.session.state, Slide(direction)).ok,
            isFalse,
          );
        }
      },
    );

    test(
      'should_merge_524288_pair_into_max_tile_and_win_when_target_is_max_value',
      () {
        // Given — Two 524,288 tiles ready to merge into 1,048,576
        final scenario = stagedMerge(
          board: HexaMergeMother.boardWithCells({
            const Coord(1, 0): Tile(524288),
            const Coord(2, 0): Tile(524288),
          }),
          targetTile: Tile(Tile.maxValue),
          seed: 5,
        );

        // When
        final result = scenario.play(const Slide(HexDirection.e));

        // Then
        expect(result.accepted, isTrue);
        expect(scenario.session.status, equals(GameStatus.won));
        expect(
          scenario.session.state.board.get(const Coord(2, 0)),
          equals(Tile(Tile.maxValue)),
        );
        expect(scenario.session.score, equals(const Score(Tile.maxValue)));
        expect(result.events.whereType<Victory>(), hasLength(1));
      },
    );
  });

  group('Hexa Merge — continued play after victory', () {
    test(
      'should_expose_can_continue_at_victory_enter_continued_play_without_spawn_and_clear_undo_history_when_continued',
      () {
        // Given — two 1024 tiles ready to merge into target 2048; play a setup
        // slide first so undo history is populated prior to victory.
        final scenario = stagedMerge(
          board: HexaMergeMother.boardWithCells({
            const Coord(0, 0): Tile(1024),
            const Coord(1, 0): Tile(1024),
          }),
          targetTile: Tile(2048),
          seed: 31,
        );
        final winningTurn = scenario.play(const Slide(HexDirection.e));
        final boardAtVictory = scenario.session.state.board;

        expect(winningTurn.accepted, isTrue);
        expect(scenario.session.status, equals(GameStatus.won));
        expect(winningTurn.events.whereType<Victory>(), hasLength(1));
        expect(winningTurn.events.whereType<TileSpawned<Tile>>(), isEmpty);
        expect(scenario.session.state.isContinued, isFalse);
        expect(scenario.continuable, isNotNull);
        expect(scenario.continuable!.canContinue, isTrue);

        // When — enter Continued Play
        final continued = scenario.continuePlay();

        // Then — active play resumed with identical board (no extra spawn),
        // isContinued == true, score/moveCount preserved, undo/redo cleared.
        expect(continued, isTrue);
        expect(scenario.session.status, equals(GameStatus.playing));
        expect(scenario.session.state.isContinued, isTrue);
        expect(scenario.session.state.board, equals(boardAtVictory));
        expect(scenario.session.state.board.occupiedCount, equals(1));
        expect(scenario.session.score, equals(const Score(2048)));
        expect(scenario.session.moveCount, equals(1));
        expect(scenario.continuable!.canContinue, isFalse);
        expect(scenario.undoable!.canUndo, isFalse);
        expect(scenario.undoable!.canRedo, isFalse);
        expect(scenario.undo(), isFalse);
      },
    );

    test(
      'should_resume_spawning_and_undo_and_suppress_further_victories_until_game_over_when_in_continued_play',
      () {
        // Given — radius-1 board with target 8: two 4s merge to 8 -> Victory -> Continue
        final scenario = stagedMerge(
          board: HexaMergeMother.boardWithCells({
            const Coord(0, 0): Tile(4),
            const Coord(1, 0): Tile(4),
          }, radius: 1),
          boardRadius: 1,
          targetTile: Tile(8),
          fourSpawnPercent: 0,
          seed: 7,
        );
        scenario.play(const Slide(HexDirection.e));
        expect(scenario.continuePlay(), isTrue);

        // When — slide West during Continued Play (board still has Tile(8) == target)
        final firstContinuedSlide = scenario.play(const Slide(HexDirection.w));

        // Then — stays playing (no re-triggered Victory), spawns a new tile,
        // and 1-step undo/redo works again
        expect(firstContinuedSlide.accepted, isTrue);
        expect(scenario.session.status, equals(GameStatus.playing));
        expect(scenario.session.state.isContinued, isTrue);
        expect(firstContinuedSlide.events.whereType<Victory>(), isEmpty);
        expect(
          firstContinuedSlide.events.whereType<TileSpawned<Tile>>(),
          hasLength(1),
        );
        expect(scenario.undoable!.canUndo, isTrue);
        expect(scenario.undo(), isTrue);
        expect(scenario.undoable!.canRedo, isTrue);
        expect(scenario.redo(), isTrue);

        // When — merge even higher than target (8 + 8 -> 16) in Continued Play
        scenario.stage(
          state: MergeState<Tile>(
            board: HexaMergeMother.boardWithCells({
              const Coord(0, 0): Tile(8),
              const Coord(1, 0): Tile(8),
            }, radius: 1),
            target: Tile(8),
            isContinued: true,
          ),
          score: const Score(16),
          moveCount: 4,
        );
        final higherMerge = scenario.play(const Slide(HexDirection.e));

        // Then — still playing, normal spawn happens, no Victory event
        expect(higherMerge.accepted, isTrue);
        expect(scenario.session.status, equals(GameStatus.playing));
        expect(higherMerge.events.whereType<Victory>(), isEmpty);
        expect(higherMerge.events.whereType<TileSpawned<Tile>>(), hasLength(1));
        expect(
          scenario.session.state.board.get(const Coord(1, 0)),
          equals(Tile(16)),
        );

        // When — board deadlocks on next slide in Continued Play (despite having tiles >= target 8)
        scenario.stage(
          state: MergeState<Tile>(
            board: HexaMergeMother.almostDeadlockedRadius1Board(),
            target: Tile(8),
            isContinued: true,
          ),
          score: const Score(32),
          moveCount: 5,
        );
        final fatalTurn = scenario.play(const Slide(HexDirection.e));

        // Then — transitions to GameOver (not Victory!)
        expect(fatalTurn.accepted, isTrue);
        expect(scenario.session.status, equals(GameStatus.lost));
        expect(fatalTurn.events.whereType<GameOver>(), hasLength(1));
        expect(fatalTurn.events.whereType<Victory>(), isEmpty);
        expect(scenario.continuable!.canContinue, isFalse);
      },
    );

    test(
      'should_report_cannot_continue_when_won_board_has_no_valid_slides',
      () {
        // Given — staged full deadlocked radius-1 board already containing Tile(16) >= target 8
        final scenario = EngineScenario.staged(
          factory: HexaMergeFactory(boardRadius: 1, targetTile: Tile(8)),
          state: MergeState<Tile>(
            board: HexaMergeMother.fullDeadlockedRadius1Board(highTile: 16),
            target: Tile(8),
          ),
          status: GameStatus.won,
        );

        // When / Then
        expect(scenario.continuable!.canContinue, isFalse);
        expect(scenario.continuePlay(), isFalse);
        expect(scenario.session.status, equals(GameStatus.won));
      },
    );

    test(
      'should_distinguish_is_continued_flag_in_merge_state_equality_and_copy_with_when_toggled',
      () {
        // Given
        final board = HexaMergeMother.boardWithCells({
          const Coord(0, 0): Tile(2048),
        });
        final initial = MergeState<Tile>(board: board, target: Tile(2048));

        // When
        final continued = initial.copyWith(isContinued: true);

        // Then
        expect(initial.isContinued, isFalse);
        expect(continued.isContinued, isTrue);
        expect(continued.board, equals(initial.board));
        expect(continued.target, equals(initial.target));
        expect(continued, isNot(equals(initial)));
        expect(
          continued,
          equals(
            MergeState<Tile>(
              board: board,
              target: Tile(2048),
              isContinued: true,
            ),
          ),
        );
      },
    );
  });
}

final class _FakeMergeable implements IMergeable<_FakeMergeable> {
  final int rank;

  const _FakeMergeable(this.rank);

  @override
  bool canMerge(_FakeMergeable other) => rank == other.rank;

  @override
  _FakeMergeable merge(_FakeMergeable other) => _FakeMergeable(rank + 1);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is _FakeMergeable && other.rank == rank;

  @override
  int get hashCode => rank.hashCode;

  @override
  String toString() => '_FakeMergeable($rank)';
}

final class _FakeMergeScoring
    implements IScoringPolicy<MergeState<_FakeMergeable>> {
  const _FakeMergeScoring();

  @override
  Score score(MergeState<_FakeMergeable> after, List<IDomainEvent> events) {
    var total = 0;
    for (final event in events) {
      if (event is TileMerged<_FakeMergeable>) {
        total += event.result.rank * 10;
      }
    }
    return Score(total);
  }
}
