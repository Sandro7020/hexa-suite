import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:test/test.dart';

import '../../_support/harnesses/game_test_harness.dart';
import '../../_support/mothers/hexa_fit_mother.dart';

const _levelId = HexaFitMother.defaultLevelId;

GameTestHarness<PieceId, FitMove, FitState, FitBoardView> _createHarness() =>
    GameTestHarness.hexaFit(fitCatalog: HexaFitMother.goalsCatalog());

Future<GameTestHarness<PieceId, FitMove, FitState, FitBoardView>>
_startedHarness() async {
  final harness = _createHarness();
  await harness.start(config: HexaFitMother.minimalThreeCellLevel());
  return harness;
}

void main() {
  group('GameViewModel (HexaFit sociable)', () {
    test(
      'should_start_clean_session_projecting_shape_and_pool_when_level_is_selected',
      () async {
        // Given
        final harness = _createHarness();

        // When
        final state = await harness.start(
          config: HexaFitMother.minimalThreeCellLevel(),
        );

        // Then
        expect(state.gameId, 'hexa_fit');
        expect(state.moveCount, 0);
        expect(state.elapsed, Duration.zero);
        expect(state.status, GameStatus.playing);
        expect(state.supportsUndo, isTrue);
        expect(state.canUndo, isFalse);
        final board = state.boardView!;
        expect(board.shapeCoords.toSet(), {
          const Coord(0, 0),
          const Coord(1, 0),
          const Coord(0, 1),
        });
        expect(board.placedPieces, isEmpty);
        expect(board.poolPieces.map((p) => p.pieceId), [0, 1]);
        expect(board.poolPieces[0].offsets.toSet(), {
          const Coord(0, 0),
          const Coord(1, 0),
        });
        expect(board.poolPieces[1].offsets, [const Coord(0, 0)]);
        expect(board.poolPieces.map((p) => p.colorIndex), [0, 1]);
      },
    );

    test(
      'should_move_piece_from_pool_to_board_when_placement_fits_the_shape',
      () async {
        // Given
        final harness = await _startedHarness();

        // When
        final state = await harness.submitMove(
          const FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)),
        );

        // Then
        expect(state.lastRejection, isNull);
        expect(state.moveCount, 1);
        final board = state.boardView!;
        expect(board.poolPieces.map((p) => p.pieceId), [1]);
        expect(board.placedPieces, hasLength(1));
        expect(board.placedPieces.single.pieceId, 0);
        expect(board.placedPieces.single.coords.toSet(), {
          const Coord(0, 0),
          const Coord(1, 0),
        });
        expect(board.pieceAt(const Coord(1, 0)), 0);
        expect(board.pieceAt(const Coord(0, 1)), isNull);
      },
    );

    test(
      'should_rotate_pool_piece_clockwise_and_restore_it_after_six_rotations_when_rotated',
      () async {
        // Given
        final harness = await _startedHarness();
        const rotate = FitRotatePiece(pieceId: PieceId(0), steps: 1);

        // When
        final once = await harness.submitMove(rotate);
        for (var i = 0; i < 5; i++) {
          await harness.submitMove(rotate);
        }

        // Then — east neighbour (1,0) turns 60° clockwise to south-east (0,1)
        expect(once.boardView!.poolPieces[0].offsets.toSet(), {
          const Coord(0, 0),
          const Coord(0, 1),
        });
        expect(harness.state.boardView!.poolPieces[0].offsets.toSet(), {
          const Coord(0, 0),
          const Coord(1, 0),
        });
        expect(harness.state.moveCount, 6);
      },
    );

    test(
      'should_return_piece_to_pool_in_its_current_orientation_when_placed_piece_is_removed',
      () async {
        // Given
        final harness = await _startedHarness();
        await harness.submitMove(
          const FitRotatePiece(pieceId: PieceId(0), steps: 1),
        );
        await harness.submitMove(
          const FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)),
        );

        // When
        final state = await harness.submitMove(
          const FitRemovePiece(pieceId: PieceId(0)),
        );

        // Then
        final board = state.boardView!;
        expect(board.placedPieces, isEmpty);
        expect(board.poolPieces.map((p) => p.pieceId), [0, 1]);
        expect(board.poolPieces[0].offsets.toSet(), {
          const Coord(0, 0),
          const Coord(0, 1),
        });
        expect(state.moveCount, 3);
      },
    );

    test(
      'should_reject_and_leave_board_pool_and_moves_unchanged_when_placement_leaves_the_shape',
      () async {
        // Given
        final harness = await _startedHarness();
        final before = harness.state;

        // When — the domino's (1,0) cell would land on (2,0), outside the Shape
        final state = await harness.submitMove(
          const FitPlacePiece(pieceId: PieceId(0), origin: Coord(1, 0)),
        );

        // Then
        expect(state.lastRejection?.code, HexaFitRules.outOfShapeCode);
        expect(state.boardView, before.boardView);
        expect(state.moveCount, 0);
      },
    );

    test(
      'should_reject_and_leave_board_pool_and_moves_unchanged_when_placement_overlaps_a_piece',
      () async {
        // Given
        final harness = await _startedHarness();
        await harness.submitMove(
          const FitPlacePiece(pieceId: PieceId(0), origin: Coord(0, 0)),
        );
        final before = harness.state;

        // When
        final state = await harness.submitMove(
          const FitPlacePiece(pieceId: PieceId(1), origin: Coord(1, 0)),
        );

        // Then
        expect(state.lastRejection?.code, HexaFitRules.overlapCode);
        expect(state.boardView, before.boardView);
        expect(state.moveCount, 1);
      },
    );

    test(
      'should_preview_valid_inside_shape_and_invalid_off_shape_or_overlapping_when_dragging_a_pool_piece',
      () async {
        // Given — the monomino occupies (0,1)
        final harness = await _startedHarness();
        await harness.submitMove(
          const FitPlacePiece(pieceId: PieceId(1), origin: Coord(0, 1)),
        );
        final board = harness.state.boardView!;

        // When
        final fits = board.previewPlacement(0, const Coord(0, 0));
        final offShape = board.previewPlacement(0, const Coord(1, 0));
        final overlaps = board.previewPlacement(0, const Coord(-1, 1));
        final notInPool = board.previewPlacement(1, const Coord(0, 0));

        // Then
        expect(fits.isValid, isTrue);
        expect(fits.coords.toSet(), {const Coord(0, 0), const Coord(1, 0)});
        expect(offShape.isValid, isFalse);
        expect(offShape.coords.toSet(), {const Coord(1, 0), const Coord(2, 0)});
        expect(overlaps.isValid, isFalse);
        expect(notInPool.isEmpty, isTrue);
      },
    );

    test(
      'should_revert_every_accepted_move_and_rewind_move_count_when_undo_is_repeated',
      () async {
        // Given — three accepted moves, more than any bounded history of 1
        final harness = await _startedHarness();
        final initialBoard = harness.state.boardView;
        await harness.submitMove(
          const FitRotatePiece(pieceId: PieceId(0), steps: 1),
        );
        await harness.submitMove(
          const FitRotatePiece(pieceId: PieceId(0), steps: -1),
        );
        await harness.submitMove(
          const FitPlacePiece(pieceId: PieceId(1), origin: Coord(0, 1)),
        );

        // When
        await harness.undo();
        final afterOne = harness.state;
        await harness.undo();
        await harness.undo();

        // Then
        expect(afterOne.moveCount, 2);
        expect(afterOne.boardView!.placedPieces, isEmpty);
        expect(harness.state.moveCount, 0);
        expect(harness.state.boardView, initialBoard);
        expect(harness.state.canUndo, isFalse);
      },
    );

    test(
      'should_replay_every_undone_move_without_adding_moves_when_redo_is_repeated',
      () async {
        // Given — three accepted moves, all undone
        final harness = await _startedHarness();
        await harness.submitMove(
          const FitRotatePiece(pieceId: PieceId(0), steps: 1),
        );
        await harness.submitMove(
          const FitRotatePiece(pieceId: PieceId(0), steps: -1),
        );
        final afterThird = await harness.submitMove(
          const FitPlacePiece(pieceId: PieceId(1), origin: Coord(0, 1)),
        );
        await harness.undo();
        await harness.undo();
        await harness.undo();

        // When
        await harness.redo();
        await harness.redo();
        final afterRedos = await harness.redo();

        // Then — unlimited redo back to the post-move state; Par count unchanged
        expect(afterRedos.moveCount, 3);
        expect(afterRedos.boardView, afterThird.boardView);
        expect(afterRedos.canRedo, isFalse);
        expect(afterRedos.canUndo, isTrue);
      },
    );

    test(
      'should_clear_redo_history_when_a_new_move_is_accepted_after_undo',
      () async {
        // Given — two moves, one undone
        final harness = await _startedHarness();
        await harness.submitMove(
          const FitRotatePiece(pieceId: PieceId(0), steps: 1),
        );
        await harness.submitMove(
          const FitRotatePiece(pieceId: PieceId(0), steps: 1),
        );
        expect((await harness.undo()).canRedo, isTrue);

        // When
        final afterNewMove = await harness.submitMove(
          const FitRotatePiece(pieceId: PieceId(0), steps: -1),
        );
        final redoAttempt = await harness.redo();

        // Then
        expect(afterNewMove.canRedo, isFalse);
        expect(redoAttempt.moveCount, 2);
      },
    );

    test(
      'should_win_and_record_three_stars_when_shape_is_covered_exactly_within_par',
      () async {
        // Given
        final harness = await _startedHarness();

        // When
        await harness.submitMoves(HexaFitMother.minimalThreeCellSolution);

        // Then
        expect(harness.state.status, GameStatus.won);
        expect(harness.state.canContinue, isFalse);
        expect((await harness.continuePlay()).status, GameStatus.won);
        expect(harness.state.boardView!.poolPieces, isEmpty);
        final record =
            harness.progressRepo.snapshot['hexa_fit']!.levelRecords[_levelId]!;
        expect(record.stars, 3);
        expect(record.bestMoves, 2);
      },
    );

    test(
      'should_record_two_stars_when_shape_is_covered_over_par_moves_but_within_par_time',
      () async {
        // Given — one extra rotation makes 3 moves against a Par of 2
        final harness = await _startedHarness();
        await harness.submitMove(
          const FitRotatePiece(pieceId: PieceId(1), steps: 1),
        );

        // When
        await harness.submitMoves(HexaFitMother.minimalThreeCellSolution);

        // Then
        final record =
            harness.progressRepo.snapshot['hexa_fit']!.levelRecords[_levelId]!;
        expect(record.stars, 2);
        expect(record.bestMoves, 3);
      },
    );

    test(
      'should_keep_the_better_stored_record_when_a_retry_is_worse',
      () async {
        // Given — a 3-star win already recorded
        final harness = await _startedHarness();
        await harness.submitMoves(HexaFitMother.minimalThreeCellSolution);

        // When — retry the same level, over par in moves and time
        await harness.playAgain();
        await harness.submitMove(
          const FitRotatePiece(pieceId: PieceId(1), steps: 1),
        );
        harness.advanceClock(const Duration(minutes: 5));
        await harness.submitMoves(HexaFitMother.minimalThreeCellSolution);

        // Then
        expect(harness.state.status, GameStatus.won);
        final record =
            harness.progressRepo.snapshot['hexa_fit']!.levelRecords[_levelId]!;
        expect(record.stars, 3);
        expect(record.bestMoves, 2);
        expect(record.bestElapsed, Duration.zero);
      },
    );
  });
}
