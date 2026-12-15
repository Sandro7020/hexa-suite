import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_progress_repository.dart';
import '../../_support/fakes/fake_saved_session_repository.dart';
import '../../_support/harnesses/game_test_harness.dart';
import '../../_support/mothers/hexa_merge_mother.dart';
import '../../_support/mothers/session_mother.dart';

void main() {
  group('GameViewModel (HexaMerge sociable)', () {
    test(
      'should_slide_merge_tiles_spawn_new_tile_update_score_and_checkpoint_when_valid_slide_submitted',
      () async {
        // Given — Saved radius-2 session with two mergeable 2-tiles on row r=0
        final harness = GameTestHarness.hexaMerge(seeds: const [42])
          ..givenSavedSession(
            SessionMother.hexaMerge(
              board: HexaMergeMother.mergeablePairBoard(radius: 2, value: 2),
              moveCount: 1,
            ),
          );
        await harness.start(resume: true);

        // When — Slide East to merge (0,0) and (-1,0) into 4 at (2,0)
        final afterSlide = await harness.submitMove(
          const Slide(HexDirection.e),
        );

        // Then — Tile 4 at (2,0), 1 new tile spawned (2 total), score +4, checkpoint updated
        expect(afterSlide.status, GameStatus.playing);
        expect(afterSlide.isResolving, isTrue);
        expect(afterSlide.score, 4);
        expect(afterSlide.moveCount, 2);
        expect(afterSlide.lastRejection, isNull);
        expect(afterSlide.canUndo, isTrue);
        expect(afterSlide.supportsUndo, isTrue);
        expect(afterSlide.boardView!.tiles[const Coord(2, 0)], 4);
        expect(afterSlide.boardView!.tiles.length, 2);
        expect(afterSlide.boardView!.lastMergedCoords, <Coord>{
          const Coord(2, 0),
        });
        expect(afterSlide.boardView!.lastSpawnedCoord, isNotNull);
        expect(
          await harness.savedSessionRepo!.hasSavedSession('hexa_merge'),
          isTrue,
        );
        final saved = await harness.savedSessionRepo!.load<MergeState<Tile>>(
          'hexa_merge',
        );
        expect(saved!.snapshot.session.score.value, 4);
        expect(saved.snapshot.session.moveCount, 2);

        // Concurrent slide and undo are ignored while isResolving is active (UC-004 A2)
        final ignoredSlide = await harness.submitMove(
          const Slide(HexDirection.w),
        );
        final ignoredUndo = await harness.undo();
        expect(ignoredSlide.moveCount, 2);
        expect(ignoredSlide.isResolving, isTrue);
        expect(ignoredUndo.moveCount, 2);
        expect(ignoredUndo.isResolving, isTrue);

        // When — UI completes resolution window
        harness.completeResolution();

        // Then — Resolution lock released
        expect(harness.state.isResolving, isFalse);
      },
    );

    test(
      'should_reject_blocked_slide_without_mutating_board_score_or_move_count_when_no_tile_can_move',
      () async {
        // Given — Single tile anchored at the East edge (2, 0)
        final harness = GameTestHarness.hexaMerge(seeds: const [42])
          ..givenSavedSession(
            SessionMother.hexaMerge(
              boardRadius: 2,
              cells: <Coord, Tile>{const Coord(2, 0): Tile(2)},
              score: 12,
              moveCount: 3,
            ),
          );
        final before = await harness.start(resume: true);

        // When — Attempt blocked East slide
        final afterBlocked = await harness.submitMove(
          const Slide(HexDirection.e),
        );

        // Then — Rejected with invalidMove; board, score, and moveCount untouched
        expect(afterBlocked.lastRejection, Rejection.invalidMove);
        expect(afterBlocked.score, before.score);
        expect(afterBlocked.moveCount, before.moveCount);
        expect(afterBlocked.boardView!.tiles, before.boardView!.tiles);
        expect(afterBlocked.lastEvents, isEmpty);
      },
    );

    test(
      'should_revert_slide_restore_rng_for_identical_repeat_spawn_and_discard_checkpoint_on_move_one_when_undone',
      () async {
        // Given — Fresh session with deterministic seed
        final harness = GameTestHarness.hexaMerge(seeds: const [77]);
        final initial = await harness.start();
        expect(initial.supportsUndo, isTrue);
        expect(initial.canUndo, isFalse);

        // Find a direction that produces a valid first slide
        HexDirection? chosenDirection;
        late GameViewState<HexaMergeBoardView> afterFirstSlide;
        for (final direction in HexDirection.values) {
          final candidate = await harness.submitMove(Slide(direction));
          if (candidate.moveCount == 1) {
            chosenDirection = direction;
            afterFirstSlide = candidate;
            break;
          }
        }
        expect(chosenDirection, isNotNull);
        expect(afterFirstSlide.isResolving, isTrue);
        expect(afterFirstSlide.canUndo, isTrue);
        expect(
          await harness.savedSessionRepo!.hasSavedSession('hexa_merge'),
          isTrue,
        );
        final firstSpawnCoord = afterFirstSlide.boardView!.lastSpawnedCoord!;
        final firstTilesSnapshot = Map<Coord, int>.of(
          afterFirstSlide.boardView!.tiles,
        );
        final firstScore = afterFirstSlide.score;

        // Release resolution window before Undo
        harness.completeResolution();

        // When — Undo move 1
        final afterUndo = await harness.undo();

        // Then — Exact initial board/score/moveCount restored, undo disabled, stale checkpoint discarded
        expect(afterUndo.moveCount, 0);
        expect(afterUndo.score, 0);
        expect(afterUndo.canUndo, isFalse);
        expect(afterUndo.boardView!.tiles, initial.boardView!.tiles);
        expect(
          await harness.savedSessionRepo!.hasSavedSession('hexa_merge'),
          isFalse,
        );

        // When — Repeat the exact same Slide after Undo (AC-005-2)
        final afterRepeatedSlide = await harness.submitMove(
          Slide(chosenDirection!),
        );

        // Then — Restored RandomSnapshot spawns the exact same Tile at the exact same Coord
        expect(afterRepeatedSlide.score, firstScore);
        expect(afterRepeatedSlide.moveCount, 1);
        expect(afterRepeatedSlide.boardView!.lastSpawnedCoord, firstSpawnCoord);
        expect(afterRepeatedSlide.boardView!.tiles, firstTilesSnapshot);
      },
    );

    test(
      'should_restore_post_move_board_score_spawned_tile_and_checkpoint_when_redo_follows_undo',
      () async {
        // Given — A valid first slide, resolved, then undone
        final harness = GameTestHarness.hexaMerge(seeds: const [77]);
        final initial = await harness.start();
        expect(initial.canRedo, isFalse);
        late GameViewState<HexaMergeBoardView> afterSlide;
        for (final direction in HexDirection.values) {
          final candidate = await harness.submitMove(Slide(direction));
          if (candidate.moveCount == 1) {
            afterSlide = candidate;
            break;
          }
        }
        expect(afterSlide.canRedo, isFalse);
        harness.completeResolution();
        final afterUndo = await harness.undo();
        expect(afterUndo.moveCount, 0);
        expect(afterUndo.canRedo, isTrue);
        expect(
          await harness.savedSessionRepo!.hasSavedSession('hexa_merge'),
          isFalse,
        );

        // When
        final afterRedo = await harness.redo();

        // Then — Exact post-move state (incl. spawned tile) restored, Par not bumped
        expect(afterRedo.moveCount, 1);
        expect(afterRedo.score, afterSlide.score);
        expect(afterRedo.boardView!.tiles, afterSlide.boardView!.tiles);
        expect(afterRedo.canRedo, isFalse);
        expect(afterRedo.canUndo, isTrue);
        final saved = await harness.savedSessionRepo!.load<MergeState<Tile>>(
          'hexa_merge',
        );
        expect(saved!.snapshot.session.moveCount, 1);
        expect(saved.snapshot.session.score.value, afterSlide.score);
      },
    );

    test(
      'should_disable_redo_when_a_new_move_is_accepted_after_undo',
      () async {
        // Given — Slide, undo (redo becomes available)
        final harness = GameTestHarness.hexaMerge(
          seeds: const [77],
          enableSavedSession: false,
        );
        await harness.start();
        HexDirection? chosen;
        for (final direction in HexDirection.values) {
          final candidate = await harness.submitMove(Slide(direction));
          if (candidate.moveCount == 1) {
            chosen = direction;
            break;
          }
        }
        harness.completeResolution();
        expect((await harness.undo()).canRedo, isTrue);

        // When — A new move is accepted
        final afterNewMove = await harness.submitMove(Slide(chosen!));
        harness.completeResolution();
        final redoAttempt = await harness.redo();

        // Then — Redo history cleared and redo ignored
        expect(afterNewMove.canRedo, isFalse);
        expect(redoAttempt.moveCount, 1);
        expect(redoAttempt.canRedo, isFalse);
      },
    );

    test(
      'should_restore_saved_board_score_and_rng_with_undo_disabled_when_resumed_and_discard_on_new_game',
      () async {
        // Given — Play one valid move in session 1 so a SavedSession exists
        final sharedSavedRepo = FakeSavedSessionRepository();
        final first = GameTestHarness.hexaMerge(
          seeds: const [108],
          savedSessionRepo: sharedSavedRepo,
        );
        await first.start();
        late GameViewState<HexaMergeBoardView> checkpointed;
        for (final direction in HexDirection.values) {
          final next = await first.submitMove(Slide(direction));
          if (next.moveCount == 1) {
            checkpointed = next;
            break;
          }
        }
        expect(await sharedSavedRepo.hasSavedSession('hexa_merge'), isTrue);

        // When — Resume in a fresh ViewModel (UC-003 A1)
        final resumedHarness = GameTestHarness.hexaMerge(
          seeds: const [999],
          savedSessionRepo: sharedSavedRepo,
        );
        final resumed = await resumedHarness.start(resume: true);

        // Then — Board, score, moveCount restored; supportsUndo true; canUndo false
        expect(resumed.score, checkpointed.score);
        expect(resumed.moveCount, checkpointed.moveCount);
        expect(resumed.boardView!.tiles, checkpointed.boardView!.tiles);
        expect(resumed.supportsUndo, isTrue);
        expect(resumed.canUndo, isFalse);
        expect(resumedHarness.seedGenerator.callCount, 0);

        // When — Start a New Game (resume: false)
        final fresh = await resumedHarness.start(resume: false);

        // Then — SavedSession discarded and fresh session started at score 0
        expect(await sharedSavedRepo.hasSavedSession('hexa_merge'), isFalse);
        expect(fresh.score, 0);
        expect(fresh.moveCount, 0);
        expect(fresh.boardView!.tiles, hasLength(2));
        expect(fresh.canUndo, isFalse);
      },
    );

    test(
      'should_reach_victory_disable_undo_record_monotonic_best_preserve_saved_session_and_discard_on_replay_when_target_tile_created',
      () async {
        // Given — Pre-seeded near-victory board with target 8
        final harness = GameTestHarness.hexaMerge(
          boardRadius: 2,
          targetTile: Tile(8),
          seeds: const [15, 16],
        )
          ..givenHighScore(4)
          ..givenSavedSession(
            SessionMother.hexaMerge(
              board: HexaMergeMother.mergeablePairBoard(radius: 2, value: 4),
              target: Tile(8),
              score: 4,
              moveCount: 2,
            ),
          );
        await harness.start(resume: true);

        // When — Slide East to merge 4 + 4 -> 8 (Target Tile reached)
        final won = await harness.submitMove(const Slide(HexDirection.e));

        // Then — Victory declared, Undo disabled (UC-005 E1), best score recorded,
        // continuable SavedSession preserved
        expect(won.status, GameStatus.won);
        expect(won.canContinue, isTrue);
        expect(won.score, 12);
        expect(won.bestScore, 12);
        expect(won.isNewBest, isTrue);
        expect(won.canUndo, isFalse);
        expect(
          await harness.savedSessionRepo!.hasSavedSession('hexa_merge'),
          isTrue,
        );
        final savedAtVictory = await harness.savedSessionRepo!
            .load<MergeState<Tile>>('hexa_merge');
        expect(savedAtVictory!.snapshot.session.status, GameStatus.won);
        expect(savedAtVictory.snapshot.session.state.isContinued, isFalse);
        expect(harness.progressRepo.snapshot['hexa_merge']!.bestScore, 12);

        // Undo attempt after victory is ignored
        final afterUndoAttempt = await harness.undo();
        expect(afterUndoAttempt.status, GameStatus.won);
        expect(afterUndoAttempt.score, 12);

        // When — Play Again starts fresh preserving best score 12 and discarding SavedSession
        final replayed = await harness.playAgain();
        expect(replayed.status, GameStatus.playing);
        expect(replayed.score, 0);
        expect(replayed.bestScore, 12);
        expect(replayed.canUndo, isFalse);
        expect(
          await harness.savedSessionRepo!.hasSavedSession('hexa_merge'),
          isFalse,
        );
      },
    );

    test(
      'should_reach_game_over_disable_undo_record_monotonic_best_and_delete_saved_session_when_no_valid_slide_remains',
      () async {
        // Given — Radius-1 board where 1 East slide merges 4+4->8 and spawns 2 into (-1,0), leaving all 7 tiles distinct
        final harness = GameTestHarness.hexaMerge(
          boardRadius: 1,
          fourSpawnPercent: 0,
          seeds: const [25, 26],
        )
          ..givenHighScore(50)
          ..givenSavedSession(
            SessionMother.hexaMerge(
              board: HexaMergeMother.oneSlideFromGameOverRadius1Board(),
              score: 10,
              moveCount: 5,
            ),
          );
        await harness.start(resume: true);

        // When — Slide East fills the board with 7 distinct tiles -> no valid slide remains
        final lost = await harness.submitMove(const Slide(HexDirection.e));

        // Then — Game Over declared, Undo disabled, prior higher best 50 preserved monotonically, SavedSession deleted
        expect(lost.status, GameStatus.lost);
        expect(lost.score, 18);
        expect(lost.bestScore, 50);
        expect(lost.isNewBest, isFalse);
        expect(lost.canUndo, isFalse);
        expect(
          await harness.savedSessionRepo!.hasSavedSession('hexa_merge'),
          isFalse,
        );
        expect(harness.progressRepo.snapshot['hexa_merge']!.bestScore, 50);
      },
    );

    test(
      'should_re_checkpoint_move_one_and_restore_rng_across_resume_when_move_two_undone',
      () async {
        // Given — Two identical sessions from seed 303: reference plays 2 moves directly
        final reference = GameTestHarness.hexaMerge(
          seeds: const [303],
          enableSavedSession: false,
        );
        await reference.start();
        late HexDirection moveOneDir;
        for (final dir in HexDirection.values) {
          final next = await reference.submitMove(Slide(dir));
          if (next.moveCount == 1) {
            moveOneDir = dir;
            reference.completeResolution();
            break;
          }
        }
        late HexDirection moveTwoDir;
        late GameViewState<HexaMergeBoardView> referenceAfterMoveTwo;
        for (final dir in HexDirection.values) {
          final next = await reference.submitMove(Slide(dir));
          if (next.moveCount == 2) {
            moveTwoDir = dir;
            referenceAfterMoveTwo = next;
            reference.completeResolution();
            break;
          }
        }

        // Session under test plays move 1 -> move 2 -> undoes move 2 -> resumes from checkpoint -> plays move 2
        final sharedSavedRepo = FakeSavedSessionRepository();
        final session = GameTestHarness.hexaMerge(
          seeds: const [303],
          savedSessionRepo: sharedSavedRepo,
        );
        await session.start();
        final afterMoveOne = await session.submitMove(Slide(moveOneDir));
        session.completeResolution();
        await session.submitMove(Slide(moveTwoDir));
        session.completeResolution();

        // When — Undo move 2 back to moveCount == 1
        final afterUndo = await session.undo();

        // Then — Checkpoint updated back to moveCount == 1 (NOT discarded)
        expect(afterUndo.moveCount, 1);
        expect(afterUndo.boardView!.tiles, afterMoveOne.boardView!.tiles);
        expect(await sharedSavedRepo.hasSavedSession('hexa_merge'), isTrue);
        final saved = await sharedSavedRepo.load<MergeState<Tile>>(
          'hexa_merge',
        );
        expect(saved!.snapshot.session.moveCount, 1);

        // When — Fresh ViewModel resumes the re-checkpointed session and plays move 2
        final resumedHarness = GameTestHarness.hexaMerge(
          seeds: const [999],
          savedSessionRepo: sharedSavedRepo,
        );
        final resumed = await resumedHarness.start(resume: true);
        expect(resumed.canUndo, isFalse);
        final resumedAfterMoveTwo = await resumedHarness.submitMove(
          Slide(moveTwoDir),
        );

        // Then — Restored RNG yields the exact same board & spawn as uninterrupted reference
        expect(resumedAfterMoveTwo.score, referenceAfterMoveTwo.score);
        expect(
          resumedAfterMoveTwo.boardView!.tiles,
          referenceAfterMoveTwo.boardView!.tiles,
        );
        expect(
          resumedAfterMoveTwo.boardView!.lastSpawnedCoord,
          referenceAfterMoveTwo.boardView!.lastSpawnedCoord,
        );
      },
    );

    test(
      'should_enter_continued_play_clear_undo_expose_live_highest_tile_and_run_until_game_over_when_continue_play_invoked',
      () async {
        // Given — Pre-seeded near-victory board with target 8
        final harness = GameTestHarness.hexaMerge(
          boardRadius: 1,
          targetTile: Tile(8),
          fourSpawnPercent: 0,
          seeds: const [15],
        )
          ..givenSavedSession(
            SessionMother.hexaMerge(
              board: HexaMergeMother.mergeablePairBoard(radius: 1, value: 4),
              target: Tile(8),
              score: 4,
              moveCount: 2,
            ),
          );
        await harness.start(resume: true);

        // When — Reach target 8 -> Victory
        final won = await harness.submitMove(const Slide(HexDirection.e));
        expect(won.status, GameStatus.won);
        expect(won.canContinue, isTrue);
        expect(won.canUndo, isFalse);
        expect(won.boardView!.isContinued, isFalse);
        expect(won.boardView!.highestTile, 8);
        expect(won.boardView!.tiles, hasLength(1));

        // Finish resolution window, then choose Keep going
        harness.completeResolution();
        final continued = await harness.continuePlay();

        // Then — Playing again in Continued Play with identical board (no extra spawn),
        // cleared undo history, and live highest tile projected
        expect(continued.status, GameStatus.playing);
        expect(continued.canContinue, isFalse);
        expect(continued.canUndo, isFalse);
        expect(continued.canRedo, isFalse);
        expect(continued.score, 12);
        expect(continued.moveCount, 3);
        expect(continued.boardView!.isContinued, isTrue);
        expect(continued.boardView!.highestTile, 8);
        expect(continued.boardView!.tiles, won.boardView!.tiles);
        expect(continued.lastEvents, isEmpty);

        // When — Next slide in Continued Play spawns a tile, enables undo, and
        // does not re-trigger Victory despite Tile(8) still on board
        final nextSlide = await harness.submitMove(const Slide(HexDirection.w));
        expect(nextSlide.status, GameStatus.playing);
        expect(nextSlide.canContinue, isFalse);
        expect(nextSlide.canUndo, isTrue);
        expect(nextSlide.boardView!.isContinued, isTrue);
        expect(nextSlide.boardView!.tiles, hasLength(2));
        expect(nextSlide.boardView!.highestTile, 8);
        expect(nextSlide.lastEvents.whereType<Victory>(), isEmpty);
      },
    );

    test(
      'should_record_highest_tile_through_continued_play_and_raise_next_session_target_to_16384_when_reaching_8192_before_game_over',
      () async {
        // Given — No explicit targetTile override (uses progressive Target Tile derivation).
        // Pre-stage a radius-2 board where:
        // - r = 0 and r = -1 each hold four 1024 tiles (merging East -> four 2048s = Victory at 2048)
        // - Remaining cells hold distinct non-adjacent filler values <= 512 so total filler < 8192
        final harness = GameTestHarness.hexaMerge(
          boardRadius: 2,
          fourSpawnPercent: 50,
          seeds: const [101, 202],
        )..givenSavedSession(
          SessionMother.hexaMerge(
            boardRadius: 2,
            target: Tile(2048),
            cells: <Coord, Tile>{
              // Row r = 0: four 1024s -> East merges to (2,0):2048, (1,0):2048
              const Coord(-2, 0): Tile(1024),
              const Coord(-1, 0): Tile(1024),
              const Coord(0, 0): Tile(1024),
              const Coord(1, 0): Tile(1024),
              // Row r = -1: four 1024s -> East merges to (2,-1):2048, (1,-1):2048
              const Coord(-1, -1): Tile(1024),
              const Coord(0, -1): Tile(1024),
              const Coord(1, -1): Tile(1024),
              const Coord(2, -1): Tile(1024),
              // Non-mergeable filler tiles on r = -2, r = 1, r = 2
              const Coord(0, -2): Tile(16),
              const Coord(1, -2): Tile(32),
              const Coord(2, -2): Tile(64),
              const Coord(-2, 1): Tile(128),
              const Coord(-1, 1): Tile(256),
              const Coord(0, 1): Tile(512),
              const Coord(1, 1): Tile(16),
              const Coord(-2, 2): Tile(32),
              const Coord(-1, 2): Tile(64),
              const Coord(0, 2): Tile(128),
            },
            score: 1000,
            moveCount: 10,
          ),
        );
        await harness.start(resume: true);

        // When — Step 1: Slide East reaches 2048 -> Victory + records highest_tile: 2048
        final won = await harness.submitMove(const Slide(HexDirection.e));
        expect(won.status, GameStatus.won);
        expect(won.canContinue, isTrue);
        expect(won.boardView!.highestTile, 2048);
        expect(
          harness.progressRepo.snapshot['hexa_merge']?.metrics[
              HexaMergeFactory.highestTileMetricKey],
          equals(2048),
        );

        // When — Step 2: Enter Continued Play, merge East -> 4096, then SE -> 8192
        harness.completeResolution();
        final continued = await harness.continuePlay();
        expect(continued.status, GameStatus.playing);
        expect(continued.boardView!.isContinued, isTrue);

        final mergedTo4096 = await harness.submitMove(
          const Slide(HexDirection.e),
        );
        expect(mergedTo4096.status, GameStatus.playing);
        expect(mergedTo4096.boardView!.highestTile, 4096);
        harness.completeResolution();

        final mergedTo8192 = await harness.submitMove(
          const Slide(HexDirection.se),
        );
        expect(mergedTo8192.status, GameStatus.playing);
        expect(mergedTo8192.boardView!.highestTile, 8192);
        harness.completeResolution();

        // When — Step 3: Continue sliding deterministically until GameOver
        var turns = 0;
        while (harness.state.status == GameStatus.playing && turns < 300) {
          var moved = false;
          for (final dir in HexDirection.values) {
            final next = await harness.submitMove(Slide(dir));
            if (next.lastRejection == null) {
              moved = true;
              if (next.isResolving) {
                harness.completeResolution();
              }
              break;
            }
          }
          expect(moved, isTrue);
          turns++;
        }

        // Then — GameOver recorded highest_tile: 8192
        expect(harness.state.status, GameStatus.lost);
        expect(harness.state.boardView!.highestTile, 8192);
        expect(
          harness.progressRepo.snapshot['hexa_merge']?.metrics[
              HexaMergeFactory.highestTileMetricKey],
          equals(8192),
        );

        // When — Step 4: Start the next fresh session
        final nextSession = await harness.playAgain();

        // Then — Next fresh session derives Target Tile = 16384 from recorded Highest Tile 8192
        expect(nextSession.status, GameStatus.playing);
        expect(nextSession.boardView!.targetValue, equals(16384));
        expect(nextSession.boardView!.isContinued, isFalse);
      },
    );

    test(
      'should_restore_victory_prompt_with_can_continue_enabled_and_discard_on_explicit_exit_when_resumed_after_victory',
      () async {
        // Given — Session 1 reaches Victory on target 8 and closes without tapping Keep going
        final sharedSavedRepo = FakeSavedSessionRepository();
        final sharedProgressRepo = FakeProgressRepository();
        final session1 = GameTestHarness.hexaMerge(
          boardRadius: 1,
          targetTile: Tile(8),
          fourSpawnPercent: 0,
          seeds: const [15],
          progressRepo: sharedProgressRepo,
          savedSessionRepo: sharedSavedRepo,
        )
          ..givenSavedSession(
            SessionMother.hexaMerge(
              board: HexaMergeMother.mergeablePairBoard(radius: 1, value: 4),
              target: Tile(8),
              score: 4,
              moveCount: 2,
            ),
          );
        await session1.start(resume: true);
        final won = await session1.submitMove(const Slide(HexDirection.e));
        expect(won.status, GameStatus.won);
        expect(won.canContinue, isTrue);
        expect(await sharedSavedRepo.hasSavedSession('hexa_merge'), isTrue);
        session1.dispose();

        // When — Fresh ViewModel relaunches and resumes from SavedSession
        final session2 = GameTestHarness.hexaMerge(
          boardRadius: 1,
          targetTile: Tile(8),
          fourSpawnPercent: 0,
          seeds: const [99],
          progressRepo: sharedProgressRepo,
          savedSessionRepo: sharedSavedRepo,
        );
        final resumed = await session2.start(resume: true);

        // Then — Restored directly at Victory prompt with Keep going enabled
        expect(resumed.status, GameStatus.won);
        expect(resumed.canContinue, isTrue);
        expect(resumed.canUndo, isFalse);
        expect(resumed.score, won.score);
        expect(resumed.moveCount, won.moveCount);
        expect(resumed.boardView!.tiles, won.boardView!.tiles);
        expect(resumed.boardView!.isContinued, isFalse);

        // When — Player explicitly leaves via Home (discardSavedSession)
        await session2.discardSavedSession();

        // Then — SavedSession is discarded
        expect(await sharedSavedRepo.hasSavedSession('hexa_merge'), isFalse);
        session2.dispose();
      },
    );

    test(
      'should_resume_directly_in_continued_play_without_retriggering_victory_and_delete_on_game_over_when_reopened_mid_run',
      () async {
        // Given — Session 1 reaches Victory on radius-1 target 8, taps Keep going, and closes immediately
        final sharedSavedRepo = FakeSavedSessionRepository();
        final sharedProgressRepo = FakeProgressRepository();
        final session1 = GameTestHarness.hexaMerge(
          boardRadius: 1,
          targetTile: Tile(8),
          fourSpawnPercent: 0,
          seeds: const [15],
          progressRepo: sharedProgressRepo,
          savedSessionRepo: sharedSavedRepo,
        )
          ..givenSavedSession(
            SessionMother.hexaMerge(
              board: HexaMergeMother.oneSlideFromGameOverRadius1Board(),
              target: Tile(8),
              score: 10,
              moveCount: 5,
            ),
          );
        await session1.start(resume: true);
        // Slide East merges (-1,0)=4 + (0,0)=4 -> (0,0)=8 (target reached, no spawn -> (-1,0) open)
        final won = await session1.submitMove(const Slide(HexDirection.e));
        expect(won.status, GameStatus.won);
        expect(won.canContinue, isTrue);
        session1.completeResolution();

        // Continue Play immediately checkpoints active Continued Play session
        final continued = await session1.continuePlay();
        expect(continued.status, GameStatus.playing);
        expect(continued.boardView!.isContinued, isTrue);
        final checkpoint = await sharedSavedRepo.load<MergeState<Tile>>(
          'hexa_merge',
        );
        expect(checkpoint, isNotNull);
        expect(checkpoint!.snapshot.session.status, GameStatus.playing);
        expect(checkpoint.snapshot.session.state.isContinued, isTrue);
        session1.dispose();

        // When — Session 2 reopens mid-run in Continued Play
        final session2 = GameTestHarness.hexaMerge(
          boardRadius: 1,
          targetTile: Tile(8),
          fourSpawnPercent: 0,
          seeds: const [99],
          progressRepo: sharedProgressRepo,
          savedSessionRepo: sharedSavedRepo,
        );
        final resumed = await session2.start(resume: true);

        // Then — Resumes directly in Continued Play without Victory prompt
        expect(resumed.status, GameStatus.playing);
        expect(resumed.canContinue, isFalse);
        expect(resumed.boardView!.isContinued, isTrue);
        expect(resumed.boardView!.highestTile, 256);
        expect(resumed.boardView!.tiles, continued.boardView!.tiles);

        // When — Slide West shifts (0,0)=8 to (-1,0) and (1,0)=64 to (0,0),
        // spawning Tile(2) at (1,0) -> all 7 distinct tiles -> GameOver!
        final lost = await session2.submitMove(const Slide(HexDirection.w));

        // Then — No Victory re-triggered, GameOver reached, SavedSession deleted
        expect(lost.status, GameStatus.lost);
        expect(lost.lastEvents.whereType<Victory>(), isEmpty);
        expect(await sharedSavedRepo.hasSavedSession('hexa_merge'), isFalse);
        session2.dispose();
      },
    );
  });
}
