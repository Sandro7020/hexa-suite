import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/infrastructure/ui/game/hexa_lines_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_clock.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/fixtures/fit_level_document.dart';
import '../_support/robots/game_robot.dart';
import '../_support/robots/hexa_fit_robot.dart';

final Piece<HexColor> _singleCellPiece = Piece<HexColor>(<Coord, HexColor>{
  const Coord(0, 0): HexColor.cyan,
});

VariantUiRegistry _singleCellUiRegistry({int boardRadius = 4}) {
  final factory = HexaLinesFactory(
    boardRadius: boardRadius,
    catalog: <Piece<HexColor>>[_singleCellPiece],
  );
  return VariantUiRegistry()..register(HexaLinesUiAdapter(factory: factory));
}

void main() {
  group('GameScreen', () {
    testWidgets(
      'should_navigate_from_home_and_render_empty_61_cell_board_and_three_tray_pieces_when_hexa_lines_tapped',
      (tester) async {
        // Given
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'hexa_lines': Progress.highScore('hexa_lines', 1520),
          },
        );
        final robot = GameRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const [101]),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // Then
        expect(robot.gameScreen, findsOneWidget);
        expect(find.text('Hexa Lines'), findsOneWidget);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('0')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.bestScoreValue,
            matching: find.text('1520'),
          ),
          findsOneWidget,
        );
        expect(robot.hexBoard, findsOneWidget);
        final board = robot.readHexBoard();
        expect(board.radius, 4);
        expect(board.coords.length, 61);
        expect(board.cellColors, isEmpty);

        for (var i = 0; i < 3; i++) {
          expect(robot.traySlot(i), findsOneWidget);
          expect(robot.trayPiecePreview(i), findsOneWidget);
        }
        expect(progressRepo.saveCount, 0);
      },
    );

    testWidgets(
      'should_render_identical_initial_tray_pieces_when_started_twice_with_same_seed',
      (tester) async {
        // Given
        final firstRobot = GameRobot(tester);
        await firstRobot.pumpApp(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [777]),
          locale: const Locale('en'),
        );
        await firstRobot.openVariantFromHome('hexa_lines');
        final firstTray = firstRobot.readTrayPieceCells();

        // When — Navigate back and start again with the same deterministic seed
        await firstRobot.tapBackToHome();
        await firstRobot.openVariantFromHome('hexa_lines');
        final secondTray = firstRobot.readTrayPieceCells();

        // Then
        expect(secondTray, firstTray);
      },
    );

    testWidgets(
      'should_return_to_home_without_mutating_progress_when_back_button_is_tapped',
      (tester) async {
        // Given
        final initial = Progress.highScore('hexa_lines', 880);
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{'hexa_lines': initial},
        );
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const [55]),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // When
        await robot.tapBackToHome();

        // Then
        expect(robot.gameScreen, findsNothing);
        expect(robot.home.variantCard('hexa_lines'), findsOneWidget);
        expect(find.text('Best score: 880'), findsOneWidget);
        expect(progressRepo.saveCount, 0);
        expect(progressRepo.snapshot, <String, Progress>{
          'hexa_lines': initial,
        });
      },
    );

    testWidgets(
      'should_render_spanish_labels_on_game_screen_when_locale_is_es',
      (tester) async {
        // Given
        final progressRepo = FakeProgressRepository(
          readError: StateError('offline storage error'),
        );
        final robot = GameRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const [12]),
          locale: const Locale('es'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // Then
        expect(find.text('Hexa Lines'), findsOneWidget);
        expect(find.text('PUNTUACIÓN'), findsOneWidget);
        expect(find.text('MEJOR'), findsOneWidget);
        expect(find.text('RACHA'), findsOneWidget);
        expect(find.text('×1'), findsOneWidget);
        expect(find.text('Piezas'), findsOneWidget);
        expect(robot.warningBanner, findsOneWidget);
        expect(
          find.text(
            'No se pudo cargar el progreso guardado. Puedes seguir jugando con normalidad.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_layout_board_and_tray_without_overflow_when_viewport_is_mobile_or_wide_web',
      (tester) async {
        // Given
        final robot = GameRobot(tester);

        // When — Mobile portrait viewport
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [33]),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // Then — Mobile
        expect(tester.takeException(), isNull);
        expect(robot.hexBoard, findsOneWidget);
        expect(robot.trayPiecePreview(0), findsOneWidget);
        expect(robot.trayPiecePreview(1), findsOneWidget);
        expect(robot.trayPiecePreview(2), findsOneWidget);
        final mobileHudRect = tester.getRect(
          find.byKey(const Key('game_hud_bar')),
        );
        expect(mobileHudRect.left, greaterThanOrEqualTo(32.0));
        expect(390.0 - mobileHudRect.right, greaterThanOrEqualTo(32.0));

        // When — Wide web viewport
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpAndSettle();

        // Then — Wide web
        expect(tester.takeException(), isNull);
        expect(robot.hexBoard, findsOneWidget);
        expect(robot.trayPiecePreview(0), findsOneWidget);
        expect(robot.trayPiecePreview(1), findsOneWidget);
        expect(robot.trayPiecePreview(2), findsOneWidget);
        final wideHudRect = tester.getRect(
          find.byKey(const Key('game_hud_bar')),
        );
        expect(wideHudRect.center.dx, closeTo(640.0, 1.0));
        expect(wideHudRect.width, lessThanOrEqualTo(520.0));
      },
    );

    testWidgets(
      'should_show_localized_unavailable_message_when_variant_ui_adapter_not_registered',
      (tester) async {
        // Given
        final robot = GameRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: VariantUiRegistry(),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // Then
        expect(robot.gameScreen, findsOneWidget);
        expect(
          find.text('This game variant is not available yet.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_place_piece_clear_slot_update_score_and_refill_tray_when_three_pieces_tapped_onto_board',
      (tester) async {
        // Given
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _singleCellUiRegistry(boardRadius: 4),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // When — Place slot 0 at (0, 0)
        await robot.placePieceByTap(0, const Coord(0, 0));

        // Then — Board occupied, slot 0 empty, slots 1 & 2 still occupied, score 1
        expect(
          robot.readHexBoard().cellColors.containsKey(const Coord(0, 0)),
          isTrue,
        );
        expect(robot.trayPiecePreview(0), findsNothing);
        expect(robot.trayPiecePreview(1), findsOneWidget);
        expect(robot.trayPiecePreview(2), findsOneWidget);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('1')),
          findsOneWidget,
        );
        expect(robot.rejectionBanner, findsNothing);

        // When — Place remaining two pieces (slots 1 and 2)
        await robot.placePieceByTap(1, const Coord(1, 0));
        await robot.placePieceByTap(2, const Coord(-1, 1));

        // Then — All 3 tray slots refill together (BR-004-2) and score is 3
        expect(robot.readHexBoard().cellColors.length, 3);
        expect(robot.trayPiecePreview(0), findsOneWidget);
        expect(robot.trayPiecePreview(1), findsOneWidget);
        expect(robot.trayPiecePreview(2), findsOneWidget);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('3')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_highlight_cleared_line_lock_input_during_window_and_display_streak_badge_when_lines_completed',
      (tester) async {
        // Given — Radius-2 board with two edge lines (q=2 and r=2) missing 1 cell each
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _singleCellUiRegistry(boardRadius: 2),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // Pre-place 4 cells without completing any line
        await robot.placePieceByTap(0, const Coord(2, -2));
        await robot.placePieceByTap(1, const Coord(2, -1));
        await robot.placePieceByTap(2, const Coord(-2, 2));
        await robot.placePieceByTap(0, const Coord(-1, 2));

        final uiTokens = HexaUiTokens.of(tester.element(robot.streakBadge));
        final flameIcon = find.descendant(
          of: robot.streakBadge,
          matching: find.byIcon(Icons.local_fire_department_outlined),
        );

        // Streak is always visible at start showing ×1 in muted color without flame icon
        expect(robot.streakBadge, findsOneWidget);
        expect(
          find.descendant(of: robot.streakBadge, matching: find.text('STREAK')),
          findsOneWidget,
        );
        final initialStreakText = tester.widget<Text>(
          find.descendant(of: robot.streakBadge, matching: find.text('×1')),
        );
        expect(initialStreakText.style?.color, uiTokens.streakInactive);
        expect(flameIcon, findsNothing);

        // Score, Best, and Streak align inline on the same HUD row
        final scoreTop = tester.getTopLeft(robot.scoreValue).dy;
        final bestTop = tester.getTopLeft(robot.bestScoreValue).dy;
        final streakTop = tester.getTopLeft(robot.streakBadge).dy;
        expect((scoreTop - bestTop).abs(), lessThanOrEqualTo(2.0));
        expect((scoreTop - streakTop).abs(), lessThanOrEqualTo(2.0));

        // When — Place (2, 0) to complete line q=2: (2,-2), (2,-1), (2,0)
        await robot.placePieceByTap(1, const Coord(2, 0));

        // Then — Cleared line coords are highlighted on HexBoardWidget
        expect(
          robot.readHexBoard().highlightedCoords,
          <Coord>{
            const Coord(2, -2),
            const Coord(2, -1),
            const Coord(2, 0),
          },
        );
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('15')),
          findsOneWidget,
        );
        // Streak == 1 stays at ×1 in muted color without flame icon
        expect(robot.streakBadge, findsOneWidget);
        final singleClearStreakText = tester.widget<Text>(
          find.descendant(of: robot.streakBadge, matching: find.text('×1')),
        );
        expect(singleClearStreakText.style?.color, uiTokens.streakInactive);
        expect(flameIcon, findsNothing);

        // When — Advance 100ms (still inside ~280ms window) and attempt concurrent tap
        await tester.pump(const Duration(milliseconds: 100));
        expect(robot.readHexBoard().highlightedCoords, isNotEmpty);
        await robot.placePieceByTap(2, const Coord(0, 0));

        // Then — Concurrent tap ignored while isResolving is active (UC-004 A2)
        expect(
          robot.readHexBoard().cellColors.containsKey(const Coord(0, 0)),
          isFalse,
        );
        expect(robot.trayPiecePreview(2), findsOneWidget);

        // When — Advance past highlight window (total >= 300ms)
        await tester.pump(const Duration(milliseconds: 220));
        await tester.pump();

        // Then — Highlight cleared and input unlocked
        expect(robot.readHexBoard().highlightedCoords, isEmpty);

        // When — Place (0, 2) on consecutive turn to complete r=2 and reach streak 2
        await robot.placePieceByTap(2, const Coord(0, 2));

        // Then — Streak ×2 lives in shared HUD (not tray) and cleared line highlights
        expect(robot.streakBadge, findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('game_hud_bar')),
            matching: robot.streakBadge,
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('hexa_lines_tray')),
            matching: robot.streakBadge,
          ),
          findsNothing,
        );
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('36')),
          findsOneWidget,
        );
        expect(
          robot.readHexBoard().highlightedCoords,
          <Coord>{
            const Coord(-2, 2),
            const Coord(-1, 2),
            const Coord(0, 2),
          },
        );

        // Flush highlight window + streak animation, then verify settled warm ×2 with flame
        await tester.pumpAndSettle();
        expect(robot.readHexBoard().highlightedCoords, isEmpty);
        final hotStreakLabel = tester.widget<Text>(
          find.descendant(of: robot.streakBadge, matching: find.text('STREAK')),
        );
        final hotStreakValue = tester.widget<Text>(
          find.descendant(of: robot.streakBadge, matching: find.text('×2')),
        );
        expect(hotStreakLabel.style?.color, uiTokens.streakActive);
        expect(hotStreakValue.style?.color, uiTokens.streakActive);
        expect(flameIcon, findsOneWidget);

        // When — Place (0, 0) without completing any line and let reverse roll settle
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pumpAndSettle();

        // Then — Streak resets back to muted ×1 without flame icon
        final resetStreakValue = tester.widget<Text>(
          find.descendant(of: robot.streakBadge, matching: find.text('×1')),
        );
        expect(resetStreakValue.style?.color, uiTokens.streakInactive);
        expect(flameIcon, findsNothing);
      },
    );

    testWidgets(
      'should_show_english_rejection_feedback_without_mutating_board_when_invalid_placement_tapped',
      (tester) async {
        // Given
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _singleCellUiRegistry(boardRadius: 4),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await robot.placePieceByTap(0, const Coord(0, 0));

        // When — Tap occupied cell (0, 0) with slot 1
        await robot.placePieceByTap(1, const Coord(0, 0));

        // Then — English rejection banner shown, score and board unchanged
        expect(robot.rejectionBanner, findsOneWidget);
        expect(find.text('That piece cannot be placed there.'), findsOneWidget);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('1')),
          findsOneWidget,
        );
        expect(robot.readHexBoard().cellColors.length, 1);
        expect(robot.trayPiecePreview(1), findsOneWidget);
      },
    );

    testWidgets(
      'should_show_spanish_rejection_feedback_without_mutating_board_when_invalid_placement_tapped',
      (tester) async {
        // Given
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _singleCellUiRegistry(boardRadius: 4),
          locale: const Locale('es'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await robot.placePieceByTap(0, const Coord(0, 0));

        // When — Tap occupied cell (0, 0) with slot 1
        await robot.placePieceByTap(1, const Coord(0, 0));

        // Then — Spanish rejection banner shown, score and board unchanged
        expect(robot.rejectionBanner, findsOneWidget);
        expect(find.text('Esa pieza no se puede colocar ahí.'), findsOneWidget);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('1')),
          findsOneWidget,
        );
        expect(robot.readHexBoard().cellColors.length, 1);
        expect(robot.trayPiecePreview(1), findsOneWidget);
      },
    );

    testWidgets(
      'should_ignore_board_tap_when_no_tray_slot_is_selected',
      (tester) async {
        // Given
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _singleCellUiRegistry(boardRadius: 4),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // When — Tap a board cell without selecting any tray slot
        await robot.tapBoardCell(const Coord(0, 0));

        // Then — No piece placed
        expect(robot.readHexBoard().cellColors, isEmpty);
        expect(robot.trayPiecePreview(0), findsOneWidget);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('0')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_render_borderless_pieces_tray_keeping_individual_slot_backgrounds_when_playing_hexa_lines',
      (tester) async {
        // Given
        final robot = GameRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [42]),
          locale: const Locale('en'),
          themeMode: ThemeMode.dark,
        );
        await robot.openVariantFromHome('hexa_lines');

        // Then — Outer tray has no boxed background container
        final trayFinder = find.byKey(const Key('hexa_lines_tray'));
        expect(trayFinder, findsOneWidget);
        expect(tester.widget(trayFinder), isNot(isA<Container>()));

        // And — Each individual piece slot retains its own card background fill
        final colors = Theme.of(tester.element(trayFinder)).colorScheme;
        for (var i = 0; i < 3; i++) {
          final slotMaterial = tester.widget<Material>(
            find.descendant(
              of: robot.traySlot(i),
              matching: find.byType(Material),
            ),
          );
          expect(slotMaterial.color, colors.surfaceContainerLow);
        }
      },
    );

    for (final (viewportName, viewportSize, isWide) in <(String, Size, bool)>[
      ('portrait', const Size(420, 820), false),
      ('landscape', const Size(900, 560), true),
    ]) {
      testWidgets(
        viewportName == 'portrait'
            ? 'should_render_clean_appbar_and_shared_action_bar_when_in_portrait_viewport'
            : 'should_render_clean_appbar_and_shared_action_bar_when_in_landscape_viewport',
        (tester) async {
          // Given
          tester.view.physicalSize = viewportSize;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          Future<void> verifyGameChrome({
            required GameRobot robot,
            required Finder controlsFinder,
            required bool expectsUndo,
            String? expectedLevelSubtitle,
          }) async {
            final appBar = find.byType(AppBar);
            expect(appBar, findsOneWidget);

            // Rounded Back & Settings in AppBar
            final backBtn = tester.widget<IconButton>(robot.backButton);
            expect(backBtn.style?.backgroundColor, isNotNull);
            expect(
              backBtn.style?.shape?.resolve(<WidgetState>{}),
              isA<RoundedRectangleBorder>(),
            );
            final settingsBtn = tester.widget<IconButton>(robot.settingsButton);
            expect(settingsBtn.style?.backgroundColor, isNotNull);
            expect(
              settingsBtn.style?.shape?.resolve(<WidgetState>{}),
              isA<RoundedRectangleBorder>(),
            );
            expect(
              find.descendant(of: appBar, matching: robot.backButton),
              findsOneWidget,
            );
            expect(
              find.descendant(of: appBar, matching: robot.settingsButton),
              findsOneWidget,
            );

            // AppBar margins match Home header (20px horizontal, lowered top, 80px height)
            final appBarRect = tester.getRect(appBar);
            final backRect = tester.getRect(robot.backButton);
            final settingsRect = tester.getRect(robot.settingsButton);
            expect(appBarRect.height, closeTo(80.0, 0.5));
            expect(backRect.left, closeTo(20.0, 0.5));
            expect(backRect.top, closeTo(21.0, 0.5));
            expect(
              appBarRect.right - settingsRect.right,
              closeTo(20.0, 0.5),
            );
            expect(settingsRect.top, closeTo(21.0, 0.5));

            // No Pause / Undo / Redo inside AppBar
            expect(
              find.descendant(of: appBar, matching: robot.pauseButton),
              findsNothing,
            );
            expect(
              find.descendant(of: appBar, matching: robot.undoButton),
              findsNothing,
            );
            expect(
              find.descendant(of: appBar, matching: robot.redoButton),
              findsNothing,
            );

            if (expectedLevelSubtitle != null) {
              expect(
                find.descendant(
                  of: appBar,
                  matching: find.text(expectedLevelSubtitle),
                ),
                findsOneWidget,
              );
            }

            // Shared action bar outside AppBar
            expect(robot.actionBar, findsOneWidget);
            expect(
              find.descendant(of: robot.actionBar, matching: robot.pauseButton),
              findsOneWidget,
            );
            expect(
              find.descendant(
                of: robot.pauseButton,
                matching: find.text('Pause'),
              ),
              findsOneWidget,
            );
            if (expectsUndo) {
              expect(
                find.descendant(of: robot.actionBar, matching: robot.undoButton),
                findsOneWidget,
              );
              expect(
                find.descendant(of: robot.actionBar, matching: robot.redoButton),
                findsOneWidget,
              );
              expect(
                tester.getTopLeft(robot.undoButton).dx,
                lessThan(tester.getTopLeft(robot.pauseButton).dx),
              );
            } else {
              expect(robot.undoButton, findsNothing);
              expect(robot.redoButton, findsNothing);
            }

            final boardRect = tester.getRect(robot.hexBoard);
            final actionBarRect = tester.getRect(robot.actionBar);
            final controlsRect = tester.getRect(controlsFinder);

            if (isWide) {
              expect(actionBarRect.left, greaterThanOrEqualTo(boardRect.right));
              expect(actionBarRect.bottom, lessThanOrEqualTo(controlsRect.top + 1));
            } else {
              expect(actionBarRect.top, greaterThanOrEqualTo(boardRect.bottom - 1));
              expect(actionBarRect.bottom, lessThanOrEqualTo(controlsRect.top + 1));
            }
          }

          // When / Then — Hexa Lines (Pause only)
          final game = GameRobot(tester);
          await game.home.pumpApp(
            progressRepository: FakeProgressRepository(),
            levelDocument: numberedFitLevelDocument(2),
            clock: FakeClock(),
            locale: const Locale('en'),
          );
          await game.openVariantFromHome('hexa_lines');
          await verifyGameChrome(
            robot: game,
            controlsFinder: find.byKey(const Key('hexa_lines_tray')),
            expectsUndo: false,
          );
          await game.tapBackToHome();

          // When / Then — Hexa Merge (Undo + Redo + Pause)
          await game.openVariantFromHome('hexa_merge');
          await verifyGameChrome(
            robot: game,
            controlsFinder: game.directionPad,
            expectsUndo: true,
          );
          await game.tapBackToHome();

          // When / Then — Hexa Fit (Undo + Redo + Pause + discrete Level 1 AppBar subtitle)
          final fit = HexaFitRobot(tester);
          await fit.openLevel('fit_1');
          await verifyGameChrome(
            robot: game,
            controlsFinder: find.byKey(const Key('hexa_fit_piece_pool')),
            expectsUndo: true,
            expectedLevelSubtitle: 'Level 1',
          );
        },
      );
    }

    testWidgets(
      'should_select_rotate_via_tap_and_buttons_and_place_rotated_piece_when_interacting_with_hexa_lines_tray',
      (tester) async {
        // Given — 2-cell horizontal bar {(0,0),(1,0)} in every tray slot
        final bar2 = Piece<HexColor>(<Coord, HexColor>{
          const Coord(0, 0): HexColor.cyan,
          const Coord(1, 0): HexColor.cyan,
        });
        final east = <Coord>{const Coord(0, 0), const Coord(1, 0)};
        final southEast = <Coord>{const Coord(0, 0), const Coord(0, 1)};

        final factory = HexaLinesFactory(
          boardRadius: 3,
          catalog: <Piece<HexColor>>[bar2],
        );
        final uiRegistry = VariantUiRegistry()
          ..register(HexaLinesUiAdapter(factory: factory));
        final robot = GameRobot(tester);

        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: uiRegistry,
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // Initially no slot selected, Rotate buttons visible and disabled
        expect(robot.linesRotateCounterClockwiseButton, findsOneWidget);
        expect(robot.linesRotateClockwiseButton, findsOneWidget);
        expect(
          robot.isButtonEnabled(robot.linesRotateCounterClockwiseButton),
          isFalse,
        );
        expect(
          robot.isButtonEnabled(robot.linesRotateClockwiseButton),
          isFalse,
        );
        expect(robot.readTrayPieceCells()[0].keys.toSet(), east);

        // When — First tap selects slot 0 without rotating
        await robot.tapTraySlot(0);

        // Then
        expect(robot.readTrayPieceCells()[0].keys.toSet(), east);
        expect(
          robot.isButtonEnabled(robot.linesRotateCounterClockwiseButton),
          isTrue,
        );
        expect(
          robot.isButtonEnabled(robot.linesRotateClockwiseButton),
          isTrue,
        );

        // When — Second tap on selected slot 0 rotates 60° CW
        await robot.tapTraySlot(0);
        await tester.pumpAndSettle();

        // Then
        expect(robot.readTrayPieceCells()[0].keys.toSet(), southEast);

        // When — Tap Rotate left to return to east, then Rotate right back to SE
        await robot.tapLinesRotateCounterClockwise();
        await tester.pumpAndSettle();
        expect(robot.readTrayPieceCells()[0].keys.toSet(), east);

        await robot.tapLinesRotateClockwise();
        await tester.pumpAndSettle();
        expect(robot.readTrayPieceCells()[0].keys.toSet(), southEast);

        // When — Tap board cell (0, 0) to place rotated piece
        await robot.tapBoardCell(const Coord(0, 0));
        await tester.pumpAndSettle();

        // Then — Rotated cells {(0,0),(0,1)} placed, score is 2, Rotate buttons disabled again
        expect(robot.readHexBoard().cellColors.keys.toSet(), southEast);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('2')),
          findsOneWidget,
        );
        expect(
          robot.isButtonEnabled(robot.linesRotateCounterClockwiseButton),
          isFalse,
        );
        expect(
          robot.isButtonEnabled(robot.linesRotateClockwiseButton),
          isFalse,
        );
      },
    );
  });
}
