import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/infrastructure/ui/game/hexa_lines_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_geometry.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
import '../_support/robots/game_robot.dart';

final Piece<HexColor> _singleCellPiece = Piece<HexColor>(<Coord, HexColor>{
  const Coord(0, 0): HexColor.cyan,
});

VariantUiRegistry _singleCellLinesUiRegistry({
  int boardRadius = 2,
  Duration highlightDuration = HexaLinesUiAdapter.defaultHighlightDuration,
  Duration trayRefillDuration = HexaLinesUiAdapter.defaultTrayRefillDuration,
}) {
  final factory = HexaLinesFactory(
    boardRadius: boardRadius,
    catalog: <Piece<HexColor>>[_singleCellPiece],
  );
  return VariantUiRegistry()..register(
    HexaLinesUiAdapter(
      factory: factory,
      highlightDuration: highlightDuration,
      trayRefillDuration: trayRefillDuration,
    ),
  );
}

extension _TrayRefillRobot on GameRobot {
  Finder traySlotClip(int index) => find.byKey(Key('tray_slot_${index}_clip'));

  Finder traySlotRefillSlide(int index) =>
      find.byKey(Key('tray_slot_${index}_refill_slide'));

  Finder get draggedPieceOverlay =>
      find.byKey(const Key('dragged_piece_overlay'));

  double readRefillSlideDy(int index) => tester
      .widget<SlideTransition>(traySlotRefillSlide(index))
      .position
      .value
      .dy;

  Offset boardCellGlobalCenter(Coord coord) {
    final board = readHexBoard();
    final rect = tester.getRect(hexBoard);
    final geometry = HexGeometry.fitRadius(
      radius: board.radius,
      viewportSize: rect.size,
      padding: board.padding,
    );
    return rect.topLeft + geometry.axialToPixel(coord);
  }

  Offset pointerPositionForBoardCell(Coord coord) =>
      boardCellGlobalCenter(coord) - HexaLinesUiAdapter.dragTouchOffset;

  Future<TestGesture> startDragToBoardCell(
    int slotIndex,
    Coord targetCoord,
  ) async {
    final start = tester.getCenter(traySlot(slotIndex));
    final gesture = await tester.startGesture(start);
    await tester.pump();
    await gesture.moveTo(pointerPositionForBoardCell(targetCoord));
    await tester.pump();
    return gesture;
  }

  /// Places all 3 single-cell pieces on non-line-completing coordinates of a
  /// radius-2 board so the tray refills immediately with `isResolving == false`.
  Future<void> triggerPlainTrayRefill() async {
    await placePieceByTap(0, const Coord(0, 0));
    await placePieceByTap(1, const Coord(1, 0));
    await placePieceByTap(2, const Coord(-1, 1));
  }
}

void main() {
  group('Hexa Lines tray refill stage-elevator animation', () {
    testWidgets(
      'should_slide_all_three_pieces_up_inside_clipped_slots_in_unison_when_tray_refills',
      (tester) async {
        // Given — Fresh Hexa Lines game (no refill animation on initial deal)
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _singleCellLinesUiRegistry(),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        for (var i = 0; i < 3; i++) {
          expect(robot.traySlotClip(i), findsOneWidget);
          expect(robot.traySlotRefillSlide(i), findsNothing);
        }

        // When — Place all 3 pieces without clearing a line to refill the tray
        await robot.triggerPlainTrayRefill();

        // Then — All 3 slots start rising in unison from beneath the floor (dy == 1.0) inside their ClipRRect
        for (var i = 0; i < 3; i++) {
          expect(robot.traySlotRefillSlide(i), findsOneWidget);
          expect(
            find.ancestor(
              of: robot.traySlotRefillSlide(i),
              matching: robot.traySlotClip(i),
            ),
            findsOneWidget,
          );
          expect(robot.readRefillSlideDy(i), closeTo(1.0, 1e-6));
        }

        // When — Advance halfway through the 280ms animation
        await tester.pump(const Duration(milliseconds: 100));

        // Then — All 3 pieces share the same upward mid-flight translation (0 < dy < 1)
        final dy0 = robot.readRefillSlideDy(0);
        final dy1 = robot.readRefillSlideDy(1);
        final dy2 = robot.readRefillSlideDy(2);
        expect(dy0, greaterThan(0.0));
        expect(dy0, lessThan(1.0));
        expect(dy1, closeTo(dy0, 1e-6));
        expect(dy2, closeTo(dy0, 1e-6));

        // When — Animation completes
        await tester.pumpAndSettle();

        // Then — Slide wrappers clear and all 3 pieces rest in their slots
        for (var i = 0; i < 3; i++) {
          expect(robot.traySlotRefillSlide(i), findsNothing);
          expect(robot.trayPiecePreview(i), findsOneWidget);
        }
      },
    );

    testWidgets(
      'should_snap_selected_piece_immediately_while_other_slots_finish_rising_when_tapped_mid_animation',
      (tester) async {
        // Given — Tray mid-refill animation (80ms elapsed)
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _singleCellLinesUiRegistry(),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await robot.triggerPlainTrayRefill();
        await tester.pump(const Duration(milliseconds: 80));

        expect(robot.traySlotRefillSlide(0), findsOneWidget);
        expect(robot.traySlotRefillSlide(1), findsOneWidget);
        expect(robot.traySlotRefillSlide(2), findsOneWidget);
        final beforeTapDy = robot.readRefillSlideDy(0);

        // When — Tap slot 1 mid-rise to select it
        await robot.tapTraySlot(1);

        // Then — Slot 1 snaps immediately to resting position and selects, while slots 0 & 2 keep rising
        expect(robot.traySlotRefillSlide(1), findsNothing);
        expect(robot.trayPiecePreview(1), findsOneWidget);
        expect(robot.isButtonEnabled(robot.linesRotateClockwiseButton), isTrue);
        expect(robot.traySlotRefillSlide(0), findsOneWidget);
        expect(robot.traySlotRefillSlide(2), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 60));
        expect(robot.readRefillSlideDy(0), lessThan(beforeTapDy));
        expect(robot.readRefillSlideDy(2), lessThan(beforeTapDy));

        // When — Tap slots 0 and 2 mid-rise as well
        await robot.tapTraySlot(0);
        await robot.tapTraySlot(2);

        // Then — All slots snapped and controller stopped cleanly
        for (var i = 0; i < 3; i++) {
          expect(robot.traySlotRefillSlide(i), findsNothing);
        }
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'should_snap_dragged_piece_immediately_and_allow_placement_or_snap_back_when_dragged_mid_animation',
      (tester) async {
        // Given — Tray mid-refill animation (80ms elapsed)
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _singleCellLinesUiRegistry(),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await robot.triggerPlainTrayRefill();
        await tester.pump(const Duration(milliseconds: 80));

        expect(robot.traySlotRefillSlide(0), findsOneWidget);
        expect(robot.traySlotRefillSlide(1), findsOneWidget);
        expect(robot.traySlotRefillSlide(2), findsOneWidget);

        // When — Start dragging slot 1 mid-rise over valid empty cell (0, 1)
        final gesture = await robot.startDragToBoardCell(1, const Coord(0, 1));

        // Then — Slot 1 snaps immediately, drag overlay tracks normally, slots 0 & 2 continue rising
        expect(robot.traySlotRefillSlide(1), findsNothing);
        expect(robot.draggedPieceOverlay, findsOneWidget);
        expect(robot.readHexBoard().previewIsValid, isTrue);
        expect(robot.traySlotRefillSlide(0), findsOneWidget);
        expect(robot.traySlotRefillSlide(2), findsOneWidget);

        // When — Release on valid cell (0, 1)
        await gesture.up();
        await tester.pump();

        // Then — Piece places cleanly while remaining slots finish rising
        expect(robot.draggedPieceOverlay, findsNothing);
        expect(
          robot.readHexBoard().cellColors.containsKey(const Coord(0, 1)),
          isTrue,
        );
        expect(robot.trayPiecePreview(1), findsNothing);
        expect(robot.traySlotRefillSlide(0), findsOneWidget);
        expect(robot.traySlotRefillSlide(2), findsOneWidget);

        await tester.pumpAndSettle();
        expect(robot.traySlotRefillSlide(0), findsNothing);
        expect(robot.traySlotRefillSlide(2), findsNothing);
      },
    );

    testWidgets(
      'should_animate_tray_refill_alongside_line_clear_highlight_without_replaying_when_resolution_completes',
      (tester) async {
        // Given — Radius-2 board poised to clear line q=2 on the 3rd piece
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _singleCellLinesUiRegistry(boardRadius: 2),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await robot.placePieceByTap(0, const Coord(2, -2));
        await robot.placePieceByTap(1, const Coord(2, -1));

        // When — Place 3rd piece to clear line q=2 AND refill the tray simultaneously
        await robot.placePieceByTap(2, const Coord(2, 0));

        // Then — Both cleared-line highlight and all 3 tray elevator slides are active together
        expect(robot.readHexBoard().highlightedCoords, isNotEmpty);
        for (var i = 0; i < 3; i++) {
          expect(robot.traySlotRefillSlide(i), findsOneWidget);
        }

        await tester.pump(const Duration(milliseconds: 100));
        expect(robot.readHexBoard().highlightedCoords, isNotEmpty);
        for (var i = 0; i < 3; i++) {
          final dy = robot.readRefillSlideDy(i);
          expect(dy, greaterThan(0.0));
          expect(dy, lessThan(1.0));
        }

        // When — Advance past both the 280ms highlight window and refill duration
        await tester.pump(const Duration(milliseconds: 220));
        await tester.pump();

        // Then — Resolution completes cleanly and refill animation does NOT replay
        expect(robot.readHexBoard().highlightedCoords, isEmpty);
        for (var i = 0; i < 3; i++) {
          expect(robot.traySlotRefillSlide(i), findsNothing);
        }

        await tester.pump(const Duration(milliseconds: 60));
        for (var i = 0; i < 3; i++) {
          expect(robot.traySlotRefillSlide(i), findsNothing);
        }
      },
    );

    testWidgets(
      'should_not_animate_tray_refill_when_reduced_motion_enabled_or_resuming_or_pausing',
      (tester) async {
        // Part 1: Reduced motion skips refill animation
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );

        final savedSessionRepo = FakeSavedSessionRepository();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          uiRegistry: _singleCellLinesUiRegistry(),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        await robot.triggerPlainTrayRefill();
        await tester.pump(const Duration(milliseconds: 60));

        for (var i = 0; i < 3; i++) {
          expect(robot.traySlotRefillSlide(i), findsNothing);
          expect(robot.trayPiecePreview(i), findsOneWidget);
        }

        // Part 2: Re-enable animations; resuming saved session does not animate
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
        await robot.tapBackToHome();
        await tester.tap(robot.home.variantCard('hexa_lines'));
        await tester.pumpAndSettle();
        await tester.tap(robot.home.continueButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));

        for (var i = 0; i < 3; i++) {
          expect(robot.traySlotRefillSlide(i), findsNothing);
        }
        await tester.pumpAndSettle();

        // Part 3: Pausing mid-refill snaps cleanly and unpausing does not replay
        await robot.placePieceByTap(0, const Coord(0, 1));
        await robot.placePieceByTap(1, const Coord(-1, 0));
        await robot.placePieceByTap(2, const Coord(0, -1));
        await tester.pump(const Duration(milliseconds: 80));
        expect(robot.traySlotRefillSlide(0), findsOneWidget);

        await tester.tap(robot.pauseButton);
        await tester.pump();
        for (var i = 0; i < 3; i++) {
          expect(robot.traySlotRefillSlide(i), findsNothing);
        }

        await tester.tap(robot.pauseResumeButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        for (var i = 0; i < 3; i++) {
          expect(robot.traySlotRefillSlide(i), findsNothing);
        }
      },
    );

    testWidgets(
      'should_dispose_refill_animation_controller_cleanly_when_navigating_home_mid_animation',
      (tester) async {
        // Given — Tray mid-refill animation
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _singleCellLinesUiRegistry(),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await robot.triggerPlainTrayRefill();
        await tester.pump(const Duration(milliseconds: 80));
        expect(robot.traySlotRefillSlide(0), findsOneWidget);

        // When — Navigate back to Home mid-animation
        await robot.tapBackToHome();

        // Then — Clean disposal with zero exceptions or ticker leaks
        expect(tester.takeException(), isNull);
        expect(robot.gameScreen, findsNothing);
        expect(robot.home.variantCard('hexa_lines'), findsOneWidget);
      },
    );
  });
}
