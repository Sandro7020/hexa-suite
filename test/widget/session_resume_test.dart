import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/infrastructure/ui/game/hexa_lines_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_piece_preview.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/robots/game_robot.dart';

final Piece<HexColor> _singleCellPiece = Piece<HexColor>(<Coord, HexColor>{
  const Coord(0, 0): HexColor.cyan,
});

/// 7-cell piece covering center + all 6 corners of a radius-2 board.
/// Fits ONLY at origin `(0, 0)` on a radius-2 board, completes zero lines even
/// when `(1, 0)` is already occupied, and blocks all subsequent copies of itself.
final Piece<HexColor> _radiusTwoCornersPiece = Piece<HexColor>(
  <Coord, HexColor>{
    const Coord(0, 0): HexColor.red,
    const Coord(2, 0): HexColor.red,
    const Coord(-2, 0): HexColor.red,
    const Coord(0, 2): HexColor.red,
    const Coord(0, -2): HexColor.red,
    const Coord(2, -2): HexColor.red,
    const Coord(-2, 2): HexColor.red,
  },
);

/// Finds a deterministic seed that deals `[singleCell, corners, corners]`
/// from the 2-piece catalog `[singleCell, corners]`.
int _findTwoMoveDefeatSeed() {
  for (var seed = 1; seed < 10000; seed++) {
    final rng = SeededRandom(seed);
    final s0 = rng.nextInt(2);
    final s1 = rng.nextInt(2);
    final s2 = rng.nextInt(2);
    if (s0 == 0 && s1 == 1 && s2 == 1) {
      return seed;
    }
  }
  throw StateError('No seed found for 2-move defeat tray');
}

VariantUiRegistry _singleCellUiRegistry({int boardRadius = 4}) {
  final factory = HexaLinesFactory(
    boardRadius: boardRadius,
    catalog: <Piece<HexColor>>[_singleCellPiece],
  );
  return VariantUiRegistry()..register(HexaLinesUiAdapter(factory: factory));
}

void main() {
  group('Session resume flow', () {
    testWidgets(
      'should_not_show_resume_badge_or_dialog_when_exiting_game_with_zero_moves',
      (tester) async {
        // Given
        final savedSessionRepo = FakeSavedSessionRepository();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [11, 12]),
          uiRegistry: _singleCellUiRegistry(),
          locale: const Locale('en'),
        );

        // When — Enter game and back out immediately without making any move
        await robot.openVariantFromHome('hexa_lines');
        expect(robot.gameScreen, findsOneWidget);
        await robot.tapBackToHome();

        // Then — No saved session, no resume badge, Play CTA shown, tapping opens GameScreen directly
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isFalse);
        expect(robot.home.variantResumeBadge('hexa_lines'), findsNothing);
        expect(
          find.descendant(
            of: robot.home.variantActionButton('hexa_lines'),
            matching: find.text('Play'),
          ),
          findsOneWidget,
        );

        await robot.home.tapVariant('hexa_lines');
        expect(robot.home.resumeDialog, findsNothing);
        expect(robot.gameScreen, findsOneWidget);
      },
    );

    testWidgets(
      'should_show_resume_badge_and_continue_dialog_in_english_when_returning_after_valid_move',
      (tester) async {
        // Given
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'hexa_lines': Progress.highScore('hexa_lines', 50),
          },
        );
        final savedSessionRepo = FakeSavedSessionRepository();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: progressRepo,
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [21]),
          uiRegistry: _singleCellUiRegistry(),
          locale: const Locale('en'),
        );

        // When — Play 1 valid move and navigate back to Home
        await robot.openVariantFromHome('hexa_lines');
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pumpAndSettle();
        await robot.tapBackToHome();

        // Then — "In progress" badge is removed; highlighted Resume CTA is shown with standard card border
        expect(robot.home.variantResumeBadge('hexa_lines'), findsNothing);
        expect(find.text('In progress'), findsNothing);
        final actionBtn = robot.home.variantActionButton('hexa_lines');
        expect(
          find.descendant(of: actionBtn, matching: find.text('Resume')),
          findsOneWidget,
        );
        final card = tester.widget<Card>(robot.home.variantCard('hexa_lines'));
        final cardShape = card.shape! as RoundedRectangleBorder;
        final colors = Theme.of(
          tester.element(robot.home.variantCard('hexa_lines')),
        ).colorScheme;
        expect(cardShape.side.color, colors.outlineVariant);
        expect(cardShape.side.width, 1.0);

        // When — Tap Resume CTA button on Home
        await tester.tap(actionBtn);
        await tester.pumpAndSettle();

        // Then — Localized English Continue / New Game dialog appears
        expect(robot.home.resumeDialog, findsOneWidget);
        expect(find.text('Resume game?'), findsOneWidget);
        expect(robot.home.continueButton, findsOneWidget);
        expect(find.text('Continue'), findsOneWidget);
        expect(robot.home.newGameButton, findsOneWidget);
        expect(find.text('New Game'), findsOneWidget);

        // When — Dismiss dialog by tapping the barrier outside
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        // Then — Stay on Home without mutating SavedSession or Progress
        expect(robot.home.resumeDialog, findsNothing);
        expect(robot.gameScreen, findsNothing);
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isTrue);
        expect(progressRepo.saveCount, 0);
      },
    );

    testWidgets(
      'should_display_spanish_resume_badge_and_continue_dialog_when_locale_is_es',
      (tester) async {
        // Given
        final savedSessionRepo = FakeSavedSessionRepository();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [31]),
          uiRegistry: _singleCellUiRegistry(),
          locale: const Locale('es'),
        );

        // When — Play 1 move, return Home, and tap variant card
        await robot.openVariantFromHome('hexa_lines');
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pumpAndSettle();
        await robot.tapBackToHome();

        expect(robot.home.variantResumeBadge('hexa_lines'), findsNothing);
        expect(find.text('En curso'), findsNothing);
        expect(
          find.descendant(
            of: robot.home.variantActionButton('hexa_lines'),
            matching: find.text('Reanudar'),
          ),
          findsOneWidget,
        );

        await robot.home.tapVariant('hexa_lines');

        // Then — Spanish dialog copy is displayed
        expect(robot.home.resumeDialog, findsOneWidget);
        expect(find.text('¿Continuar partida?'), findsOneWidget);
        expect(find.text('Continuar'), findsOneWidget);
        expect(find.text('Nueva partida'), findsOneWidget);
      },
    );

    testWidgets(
      'should_restore_exact_board_tray_and_score_when_continue_selected_in_resume_dialog',
      (tester) async {
        // Given — Play 2 moves using the full default catalog
        final savedSessionRepo = FakeSavedSessionRepository();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [42, 999]),
          uiRegistry: _singleCellUiRegistry(),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await robot.placePieceByTap(0, const Coord(0, 0));
        await robot.placePieceByTap(1, const Coord(1, 0));
        await tester.pumpAndSettle();

        final boardCellsBeforeLeave = Map<Coord, Color>.of(
          robot.readHexBoard().cellColors,
        );
        final remainingSlot2Cells = Map<Coord, Color>.of(
          tester.widget<HexPiecePreview>(robot.trayPiecePreview(2)).cells,
        );
        expect(boardCellsBeforeLeave.length, 2);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('2')),
          findsOneWidget,
        );

        // When — Return Home, tap card, and choose Continue
        await robot.tapBackToHome();
        await robot.home.tapVariant('hexa_lines');
        expect(robot.home.resumeDialog, findsOneWidget);
        await robot.home.tapContinue();

        // Then — Exact board, tray slots (0 & 1 empty, 2 occupied), and score restored
        expect(robot.gameScreen, findsOneWidget);
        expect(robot.readHexBoard().cellColors, boardCellsBeforeLeave);
        expect(robot.trayPiecePreview(0), findsNothing);
        expect(robot.trayPiecePreview(1), findsNothing);
        expect(robot.trayPiecePreview(2), findsOneWidget);
        expect(
          tester.widget<HexPiecePreview>(robot.trayPiecePreview(2)).cells,
          remainingSlot2Cells,
        );
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('2')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_discard_saved_session_and_start_fresh_at_zero_score_when_new_game_selected',
      (tester) async {
        // Given
        final savedSessionRepo = FakeSavedSessionRepository();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [51, 52]),
          uiRegistry: _singleCellUiRegistry(),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pumpAndSettle();
        await robot.tapBackToHome();
        expect(
          find.descendant(
            of: robot.home.variantActionButton('hexa_lines'),
            matching: find.text('Resume'),
          ),
          findsOneWidget,
        );

        // When — Tap card and choose New Game
        await robot.home.tapVariant('hexa_lines');
        expect(robot.home.resumeDialog, findsOneWidget);
        await robot.home.tapNewGame();

        // Then — Fresh session with score 0, empty board, 3 full tray slots, saved session deleted
        expect(robot.gameScreen, findsOneWidget);
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isFalse);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('0')),
          findsOneWidget,
        );
        expect(robot.readHexBoard().cellColors, isEmpty);
        for (var i = 0; i < 3; i++) {
          expect(robot.trayPiecePreview(i), findsOneWidget);
        }

        // When — Back out untouched (moveCount == 0)
        await robot.tapBackToHome();

        // Then — Resume CTA reverts to Play
        expect(robot.home.variantResumeBadge('hexa_lines'), findsNothing);
        expect(
          find.descendant(
            of: robot.home.variantActionButton('hexa_lines'),
            matching: find.text('Play'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_delete_saved_session_and_hide_resume_badge_when_game_reaches_game_over',
      (tester) async {
        // Given — 2-move defeat setup: move 1 auto-saves, move 2 triggers Game Over
        final factory = HexaLinesFactory(
          boardRadius: 2,
          catalog: <Piece<HexColor>>[_singleCellPiece, _radiusTwoCornersPiece],
        );
        final uiRegistry = VariantUiRegistry()
          ..register(HexaLinesUiAdapter(factory: factory));
        final savedSessionRepo = FakeSavedSessionRepository();
        final seed = _findTwoMoveDefeatSeed();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(<int>[seed]),
          uiRegistry: uiRegistry,
          locale: const Locale('en'),
        );

        // When — Move 1 (single cell at (1, 0)) auto-saves the session
        await robot.openVariantFromHome('hexa_lines');
        await robot.placePieceByTap(0, const Coord(1, 0));
        await tester.pumpAndSettle();
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isTrue);

        // When — Move 2 (7-cell corners piece at (0, 0)) triggers Game Over
        await robot.placePieceByTap(1, const Coord(0, 0));
        await tester.pumpAndSettle();
        expect(robot.gameOverOverlay, findsOneWidget);
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isFalse);

        // When — Return to Home via overlay Home button
        await robot.tapOverlayHome();

        // Then — Resume CTA reverts to Play and refreshed best score is displayed
        expect(robot.home.variantResumeBadge('hexa_lines'), findsNothing);
        expect(
          find.descendant(
            of: robot.home.variantActionButton('hexa_lines'),
            matching: find.text('Play'),
          ),
          findsOneWidget,
        );
        expect(find.text('Best score: 8'), findsOneWidget);
      },
    );

    testWidgets(
      'should_show_non_blocking_session_save_warning_and_keep_board_synced_when_checkpoint_fails',
      (tester) async {
        // Given
        final savedSessionRepo = FakeSavedSessionRepository(
          writeError: StateError('disk full'),
        );
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [61]),
          uiRegistry: _singleCellUiRegistry(),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // When — Play a valid move while session save fails
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pumpAndSettle();

        // Then — Localized non-blocking warning shown, move still reflected on board & HUD
        expect(robot.warningBanner, findsOneWidget);
        expect(
          find.text(
            'Could not save your current game. You can keep playing normally.',
          ),
          findsOneWidget,
        );
        expect(robot.readHexBoard().cellColors.containsKey(const Coord(0, 0)), isTrue);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('1')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_center_equal_full_width_buttons_in_resume_dialog_when_viewport_is_narrow_spanish',
      (tester) async {
        // Given — Narrow 360dp Spanish viewport with a saved Hexa Lines session
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final savedSessionRepo = FakeSavedSessionRepository();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [71]),
          uiRegistry: _singleCellUiRegistry(),
          locale: const Locale('es'),
        );

        await robot.openVariantFromHome('hexa_lines');
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pumpAndSettle();
        await robot.tapBackToHome();

        // When — Tap Hexa Lines card to open the continue-session modal
        await robot.home.tapVariant('hexa_lines');

        // Then — Both buttons sit on the same row, have equal width, and are centered within the dialog
        expect(tester.takeException(), isNull);
        expect(robot.home.resumeDialog, findsOneWidget);

        final dialogRect = tester.getRect(
          find
              .descendant(
                of: robot.home.resumeDialog,
                matching: find.byType(Material),
              )
              .first,
        );
        final newGameRect = tester.getRect(robot.home.newGameButton);
        final continueRect = tester.getRect(robot.home.continueButton);

        expect(newGameRect.top, closeTo(continueRect.top, 1.0));
        expect(newGameRect.width, closeTo(continueRect.width, 1.0));
        expect(newGameRect.height, closeTo(continueRect.height, 1.0));
        final leftMargin = newGameRect.left - dialogRect.left;
        final rightMargin = dialogRect.right - continueRect.right;
        expect(leftMargin, closeTo(rightMargin, 1.5));

        final continueMaterial = tester.widget<Material>(
          find.descendant(
            of: robot.home.continueButton,
            matching: find.byType(Material),
          ),
        );
        expect(continueMaterial.shape, isA<RoundedRectangleBorder>());
      },
    );
  });
}
