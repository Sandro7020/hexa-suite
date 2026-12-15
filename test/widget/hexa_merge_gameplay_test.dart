import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/game/hexa_merge_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/builders/board_builder.dart';
import '../_support/builders/saved_merge_session_builder.dart';
import '../_support/fakes/fake_cell.dart';
import '../_support/fakes/fake_move.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/fakes/fake_state.dart';
import '../_support/fakes/stub_rules.dart';
import '../_support/robots/game_robot.dart';
import '../_support/scenarios/engine_scenario.dart';

void main() {
  group('GameScreen variant rejection localization', () {
    testWidgets(
      'should_show_variant_neutral_invalid_move_message_in_en_and_es_when_adapter_uses_default_rejection_hook',
      (tester) async {
        // Given — Generic variant adapter that does NOT override localizeRejection
        final factory = _createNeutralRejectFactory();
        final registry = GameVariantRegistry()..register(factory);
        final uiRegistry = VariantUiRegistry()
          ..register(_NeutralRejectUiAdapter(factory: factory));
        final robot = GameRobot(tester);

        // When — Trigger invalid move in English
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [42]),
          registry: registry,
          uiRegistry: uiRegistry,
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome(factory.gameId);
        await tester.tap(find.byKey(const Key('neutral_invalid_move_button')));
        await tester.pumpAndSettle();

        // Then — Variant-neutral English fallback shown
        expect(robot.rejectionBanner, findsOneWidget);
        expect(find.text('That move is not valid.'), findsOneWidget);

        // When — Switch locale to Spanish and trigger invalid move again
        await robot.tapBackToHome();
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [42]),
          registry: registry,
          uiRegistry: uiRegistry,
          locale: const Locale('es'),
        );
        await robot.openVariantFromHome(factory.gameId);
        await tester.tap(find.byKey(const Key('neutral_invalid_move_button')));
        await tester.pumpAndSettle();

        // Then — Variant-neutral Spanish fallback shown
        expect(robot.rejectionBanner, findsOneWidget);
        expect(find.text('Ese movimiento no es válido.'), findsOneWidget);
      },
    );
  });

  group('Hexa Merge 6-direction pad gameplay', () {
    testWidgets(
      'should_render_six_accessible_direction_buttons_slide_merge_and_checkpoint_when_direction_pad_tapped',
      (tester) async {
        // Given — Saved Hexa Merge session with two mergeable 2-tiles on row r=0
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<MergeState<Tile>>(
          buildSavedMergeSession(
            boardRadius: 2,
            cells: <Coord, Tile>{
              const Coord(-1, 0): Tile(2),
              const Coord(0, 0): Tile(2),
            },
            moveCount: 1,
          ),
        );
        final robot = GameRobot(tester);

        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [42]),
          locale: const Locale('en'),
        );
        await robot.home.tapVariant('hexa_merge');
        await robot.home.tapContinue();

        // Then — All 6 direction buttons are rendered, enabled, and have EN accessibility tooltips
        expect(robot.directionPad, findsOneWidget);
        const expectedEnTooltips = <HexDirection, String>{
          HexDirection.e: 'Slide east',
          HexDirection.se: 'Slide southeast',
          HexDirection.sw: 'Slide southwest',
          HexDirection.w: 'Slide west',
          HexDirection.nw: 'Slide northwest',
          HexDirection.ne: 'Slide northeast',
        };
        for (final entry in expectedEnTooltips.entries) {
          final finder = robot.directionButton(entry.key);
          expect(finder, findsOneWidget);
          final button = tester.widget<IconButton>(finder);
          expect(button.tooltip, entry.value);
          expect(button.onPressed, isNotNull);
        }

        // When — Tap East on the 6-direction pad
        await robot.tapDirection(HexDirection.e);

        // Then — Tiles merge into 4 at (2,0), new tile spawns, score updates to 4, SavedSession updated
        final board = robot.readHexBoard();
        expect(board.cellLabels[const Coord(2, 0)], '4');
        expect(board.cellLabels, hasLength(2));
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('4')),
          findsOneWidget,
        );
        expect(robot.rejectionBanner, findsNothing);
        expect(
          tester.widget<IconButton>(robot.undoButton).onPressed,
          isNotNull,
        );
        final saved = await savedSessionRepo.load<MergeState<Tile>>(
          'hexa_merge',
        );
        expect(saved!.snapshot.session.score.value, 4);
        expect(saved.snapshot.session.moveCount, 2);
      },
    );

    testWidgets(
      'should_show_hexa_merge_blocked_slide_banner_in_en_and_es_without_mutating_board_when_blocked_direction_tapped',
      (tester) async {
        // Given — Single tile anchored at the East corner (2, 0)
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<MergeState<Tile>>(
          buildSavedMergeSession(
            boardRadius: 2,
            cells: <Coord, Tile>{const Coord(2, 0): Tile(2)},
            score: 12,
            moveCount: 3,
          ),
        );
        final robot = GameRobot(tester);

        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [42]),
          locale: const Locale('en'),
        );
        await robot.home.tapVariant('hexa_merge');
        await robot.home.tapContinue();

        final labelsBefore = Map<Coord, String>.of(
          robot.readHexBoard().cellLabels,
        );

        // When — Tap blocked East direction button (remains clickable in active play)
        expect(
          tester
              .widget<IconButton>(robot.directionButton(HexDirection.e))
              .onPressed,
          isNotNull,
        );
        await robot.tapDirection(HexDirection.e);

        // Then — English slide rejection banner shown; board & score unchanged
        expect(robot.rejectionBanner, findsOneWidget);
        expect(
          find.text('No tiles can slide in that direction.'),
          findsOneWidget,
        );
        expect(robot.readHexBoard().cellLabels, labelsBefore);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('12')),
          findsOneWidget,
        );

        // When — Repeat in Spanish locale
        await robot.tapBackToHome();
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [42]),
          locale: const Locale('es'),
        );
        await robot.home.tapVariant('hexa_merge');
        await robot.home.tapContinue();

        expect(
          tester
              .widget<IconButton>(robot.directionButton(HexDirection.e))
              .tooltip,
          'Deslizar al este',
        );
        await robot.tapDirection(HexDirection.e);

        // Then — Spanish slide rejection banner shown; board & score unchanged
        expect(robot.rejectionBanner, findsOneWidget);
        expect(
          find.text('Ninguna ficha puede deslizarse en esa dirección.'),
          findsOneWidget,
        );
        expect(robot.readHexBoard().cellLabels, labelsBefore);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('12')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_revert_slide_restore_rng_for_identical_repeat_spawn_and_discard_move_one_checkpoint_when_undo_tapped',
      (tester) async {
        // Given — Fresh deterministic Hexa Merge session
        final savedSessionRepo = FakeSavedSessionRepository();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [77]),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_merge');

        final initialLabels = Map<Coord, String>.of(
          robot.readHexBoard().cellLabels,
        );
        expect(initialLabels, hasLength(2));
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);

        // Execute the first valid slide on the 6-direction pad
        HexDirection? chosenDirection;
        for (final direction in HexDirection.values) {
          await robot.tapDirection(direction);
          if (tester.widget<IconButton>(robot.undoButton).onPressed != null) {
            chosenDirection = direction;
            break;
          }
        }
        expect(chosenDirection, isNotNull);
        final afterFirstSlideLabels = Map<Coord, String>.of(
          robot.readHexBoard().cellLabels,
        );
        expect(await savedSessionRepo.hasSavedSession('hexa_merge'), isTrue);

        // When — Tap AppBar Undo
        await robot.tapUndo();

        // Then — Board & score restored, Undo disabled, stale move-1 SavedSession discarded
        expect(robot.readHexBoard().cellLabels, initialLabels);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('0')),
          findsOneWidget,
        );
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);
        expect(await savedSessionRepo.hasSavedSession('hexa_merge'), isFalse);

        // When — Repeat the exact same Slide after Undo (AC-005-2)
        await robot.tapDirection(chosenDirection!);

        // Then — Restored RandomSnapshot spawns the exact same Tile at the exact same Coord
        expect(robot.readHexBoard().cellLabels, afterFirstSlideLabels);
        expect(
          tester.widget<IconButton>(robot.undoButton).onPressed,
          isNotNull,
        );

        // Undo again and return to Home -> no stale "In progress" badge
        await robot.tapUndo();
        await robot.tapBackToHome();
        expect(robot.home.variantResumeBadge('hexa_merge'), findsNothing);
      },
    );

    testWidgets(
      'should_show_in_progress_badge_resume_with_undo_disabled_and_discard_on_new_game_when_leaving_hexa_merge',
      (tester) async {
        // Given — Start Hexa Merge and play at least 1 valid slide
        final savedSessionRepo = FakeSavedSessionRepository();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [108, 209]),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_merge');

        for (final direction in HexDirection.values) {
          await robot.tapDirection(direction);
          if (tester.widget<IconButton>(robot.undoButton).onPressed != null) {
            break;
          }
        }
        final savedBoardLabels = Map<Coord, String>.of(
          robot.readHexBoard().cellLabels,
        );

        // When — Leave active session to Home
        await robot.tapBackToHome();

        // Then — Highlighted Resume CTA shown on Hexa Merge Home card (UC-003 A1)
        expect(robot.home.variantResumeBadge('hexa_merge'), findsNothing);
        expect(
          find.descendant(
            of: robot.home.variantActionButton('hexa_merge'),
            matching: find.text('Resume'),
          ),
          findsOneWidget,
        );

        // When — Tap Hexa Merge card and choose Continue
        await robot.home.tapVariant('hexa_merge');
        expect(robot.home.resumeDialog, findsOneWidget);
        await robot.home.tapContinue();

        // Then — Exact board restored with Undo initially disabled
        expect(robot.gameScreen, findsOneWidget);
        expect(robot.readHexBoard().cellLabels, savedBoardLabels);
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);

        // When — Return to Home, tap card, and choose New Game
        await robot.tapBackToHome();
        await robot.home.tapVariant('hexa_merge');
        expect(robot.home.resumeDialog, findsOneWidget);
        await robot.home.tapNewGame();

        // Then — SavedSession discarded and fresh session started at score 0 with 2 tiles
        expect(robot.gameScreen, findsOneWidget);
        expect(await savedSessionRepo.hasSavedSession('hexa_merge'), isFalse);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('0')),
          findsOneWidget,
        );
        expect(robot.readHexBoard().cellLabels, hasLength(2));
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);

        // Leaving untouched session shows no "In progress" badge
        await robot.tapBackToHome();
        expect(robot.home.variantResumeBadge('hexa_merge'), findsNothing);
      },
    );

    testWidgets(
      'should_show_victory_overlay_disable_undo_and_pad_persist_best_preserve_checkpoint_and_replay_when_target_tile_reached',
      (tester) async {
        // Given — Low target (8) Hexa Merge session 1 slide away from Victory
        final factory = HexaMergeFactory(boardRadius: 2, targetTile: Tile(8));
        final registry = GameVariantRegistry()..register(factory);
        final uiRegistry = VariantUiRegistry()
          ..register(HexaMergeUiAdapter(factory: factory));
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'hexa_merge': Progress.highScore('hexa_merge', 4),
          },
        );
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<MergeState<Tile>>(
          buildSavedMergeSession(
            boardRadius: 2,
            target: Tile(8),
            cells: <Coord, Tile>{
              const Coord(-1, 0): Tile(4),
              const Coord(0, 0): Tile(4),
            },
            score: 4,
            moveCount: 2,
          ),
        );
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: progressRepo,
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [15, 16]),
          registry: registry,
          uiRegistry: uiRegistry,
          locale: const Locale('en'),
        );
        await robot.home.tapVariant('hexa_merge');
        await robot.home.tapContinue();

        // When — Slide East to merge 4 + 4 -> 8 (Target Tile)
        await robot.tapDirection(HexDirection.e);

        // Then — Victory overlay shown with Keep going, Undo & pad disabled,
        // monotonic Progress saved, continuable checkpoint preserved
        expect(robot.gameOverOverlay, findsOneWidget);
        expect(robot.keepGoingButton, findsOneWidget);
        expect(tester.widget<Text>(robot.gameOverTitle).data, 'Victory!');
        expect(robot.newRecordBadge, findsOneWidget);
        expect(
          find.descendant(
            of: robot.gameOverFinalScore,
            matching: find.text('12'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.gameOverBestScore,
            matching: find.text('12'),
          ),
          findsOneWidget,
        );
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);
        for (final direction in HexDirection.values) {
          expect(
            tester
                .widget<IconButton>(robot.directionButton(direction))
                .onPressed,
            isNull,
          );
        }
        expect(await savedSessionRepo.hasSavedSession('hexa_merge'), isTrue);
        expect(progressRepo.snapshot['hexa_merge']!.bestScore, 12);

        // When — Tap Play Again (UC-010)
        await robot.tapPlayAgain();

        // Then — Overlay dismissed, SavedSession discarded, clean session at score 0 with best 12
        expect(robot.gameOverOverlay, findsNothing);
        expect(await savedSessionRepo.hasSavedSession('hexa_merge'), isFalse);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('0')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: robot.bestScoreValue, matching: find.text('12')),
          findsOneWidget,
        );
        expect(robot.readHexBoard().cellLabels, hasLength(2));
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);
        for (final direction in HexDirection.values) {
          expect(
            tester
                .widget<IconButton>(robot.directionButton(direction))
                .onPressed,
            isNotNull,
          );
        }
      },
    );

    testWidgets(
      'should_show_game_over_overlay_disable_undo_preserve_monotonic_best_and_return_home_when_no_valid_slide_remains',
      (tester) async {
        // Given — Radius-1 board 1 East slide away from Game Over with prior higher best score 50
        final factory = HexaMergeFactory(boardRadius: 1, fourSpawnPercent: 0);
        final registry = GameVariantRegistry()..register(factory);
        final uiRegistry = VariantUiRegistry()
          ..register(HexaMergeUiAdapter(factory: factory));
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'hexa_merge': Progress.highScore('hexa_merge', 50),
          },
        );
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<MergeState<Tile>>(
          buildSavedMergeSession(
            boardRadius: 1,
            cells: <Coord, Tile>{
              const Coord(0, -1): Tile(16),
              const Coord(1, -1): Tile(32),
              const Coord(-1, 0): Tile(4),
              const Coord(0, 0): Tile(4),
              const Coord(1, 0): Tile(64),
              const Coord(-1, 1): Tile(128),
              const Coord(0, 1): Tile(256),
            },
            score: 10,
            moveCount: 5,
          ),
        );
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: progressRepo,
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [25]),
          registry: registry,
          uiRegistry: uiRegistry,
          locale: const Locale('en'),
        );
        await robot.home.tapVariant('hexa_merge');
        await robot.home.tapContinue();

        // When — Slide East produces 7 distinct tiles -> Game Over
        await robot.tapDirection(HexDirection.e);

        // Then — Game Over overlay shown, Undo & pad disabled, monotonic best 50 preserved, checkpoint deleted
        expect(robot.gameOverOverlay, findsOneWidget);
        expect(tester.widget<Text>(robot.gameOverTitle).data, 'Game Over');
        expect(robot.newRecordBadge, findsNothing);
        expect(
          find.descendant(
            of: robot.gameOverFinalScore,
            matching: find.text('18'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.gameOverBestScore,
            matching: find.text('50'),
          ),
          findsOneWidget,
        );
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);
        for (final direction in HexDirection.values) {
          expect(
            tester
                .widget<IconButton>(robot.directionButton(direction))
                .onPressed,
            isNull,
          );
        }
        expect(await savedSessionRepo.hasSavedSession('hexa_merge'), isFalse);
        expect(progressRepo.snapshot['hexa_merge']!.bestScore, 50);

        // When — Tap Home on terminal overlay (UC-009 A2)
        await robot.tapOverlayHome();

        // Then — Back on Home with best score 50 and no "In progress" badge
        expect(robot.gameScreen, findsNothing);
        expect(robot.home.variantCard('hexa_merge'), findsOneWidget);
        expect(robot.home.variantResumeBadge('hexa_merge'), findsNothing);
        expect(
          find.descendant(
            of: robot.home.variantCard('hexa_merge'),
            matching: find.text('Best score: 50'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_layout_board_and_direction_pad_without_overflow_when_viewport_is_mobile_portrait_or_wide_desktop',
      (tester) async {
        // Given
        final robot = GameRobot(tester);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        // When — Mobile portrait viewport (390x844, below 680px breakpoint)
        tester.view.physicalSize = const Size(390, 844);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [33]),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_merge');

        // Then — Zero overflow; board positioned above the 6-direction pad
        expect(tester.takeException(), isNull);
        expect(robot.hexBoard, findsOneWidget);
        expect(robot.directionPad, findsOneWidget);
        final portraitBoardRect = tester.getRect(robot.hexBoard);
        final portraitPadRect = tester.getRect(robot.directionPad);
        expect(portraitBoardRect.bottom, lessThanOrEqualTo(portraitPadRect.top + 1));
        for (final direction in HexDirection.values) {
          expect(robot.directionButton(direction), findsOneWidget);
        }

        // When — Compact mobile portrait viewport (360x640)
        tester.view.physicalSize = const Size(360, 640);
        await tester.pumpAndSettle();

        // Then — Still zero overflow
        expect(tester.takeException(), isNull);
        expect(robot.directionPad, findsOneWidget);

        // When — Wide desktop/web viewport (1280x800, above 680px breakpoint)
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpAndSettle();

        // Then — Zero overflow; board positioned left of the 6-direction pad side panel
        expect(tester.takeException(), isNull);
        expect(robot.hexBoard, findsOneWidget);
        expect(robot.directionPad, findsOneWidget);
        final wideBoardRect = tester.getRect(robot.hexBoard);
        final widePadRect = tester.getRect(robot.directionPad);
        expect(wideBoardRect.right, lessThanOrEqualTo(widePadRect.left + 1));
        for (final direction in HexDirection.values) {
          expect(robot.directionButton(direction), findsOneWidget);
        }
      },
    );

    testWidgets(
      'should_disable_all_six_direction_buttons_when_session_is_resolving_or_loading',
      (tester) async {
        // Given — Direct HexaMergeUiAdapter play-area check across resolving and loading states
        final adapter = HexaMergeUiAdapter();
        final factory = HexaMergeFactory();
        final viewModel =
            GameViewModel<Tile, Slide, MergeState<Tile>, HexaMergeBoardView>(
              gameId: factory.gameId,
              factory: factory,
              startGameUseCase: StartGameUseCase<Tile, Slide, MergeState<Tile>>(
                progressRepository: FakeProgressRepository(),
                seedGenerator: FakeSeedGenerator(const [42]),
              ),
              presenter: const HexaMergePresenter(),
            );
        await viewModel.start();
        final controller = HexaMergeSessionController(viewModel: viewModel);
        addTearDown(controller.dispose);
        final robot = GameRobot(tester);

        // When — Rendered with isResolving: true
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) => adapter.buildPlayArea(
                  context,
                  controller,
                  controller.state.copyWith(isResolving: true),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Then — All 6 direction buttons are disabled
        for (final direction in HexDirection.values) {
          expect(
            tester
                .widget<IconButton>(robot.directionButton(direction))
                .onPressed,
            isNull,
          );
        }

        // When — Rendered with isLoading: true
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) => adapter.buildPlayArea(
                  context,
                  controller,
                  controller.state.copyWith(isLoading: true),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Then — All 6 direction buttons are disabled
        for (final direction in HexDirection.values) {
          expect(
            tester
                .widget<IconButton>(robot.directionButton(direction))
                .onPressed,
            isNull,
          );
        }
      },
    );

    testWidgets(
      'should_slide_center_tile_to_exact_edge_coord_when_each_of_six_direction_buttons_tapped',
      (tester) async {
        // Given — Map of each HexDirection to the expected radius-2 edge coordinate from (0, 0)
        const expectedEdges = <HexDirection, Coord>{
          HexDirection.e: Coord(2, 0),
          HexDirection.se: Coord(0, 2),
          HexDirection.sw: Coord(-2, 2),
          HexDirection.w: Coord(-2, 0),
          HexDirection.nw: Coord(0, -2),
          HexDirection.ne: Coord(2, -2),
        };
        final robot = GameRobot(tester);

        for (final entry in expectedEdges.entries) {
          final savedSessionRepo = FakeSavedSessionRepository();
          await savedSessionRepo.save<MergeState<Tile>>(
            buildSavedMergeSession(
              boardRadius: 2,
              cells: <Coord, Tile>{const Coord(0, 0): Tile(8)},
              moveCount: 1,
            ),
          );
          await robot.pumpApp(
            progressRepository: FakeProgressRepository(),
            savedSessionRepository: savedSessionRepo,
            seedGenerator: FakeSeedGenerator(const [42]),
            locale: const Locale('en'),
          );
          await robot.home.tapVariant('hexa_merge');
          await robot.home.tapContinue();

          // When — Tap directional pad button for this HexDirection
          await robot.tapDirection(entry.key);

          // Then — Center 8-tile slid to the exact expected edge coordinate
          expect(robot.readHexBoard().cellLabels[entry.value], '8');
          await robot.tapBackToHome();
        }
      },
    );
  });
}

StubVariantFactory<FakeCell, FakeMove, FakeState> _createNeutralRejectFactory() {
  return StubVariantFactory<FakeCell, FakeMove, FakeState>(
    gameId: 'neutral_variant',
    mode: GameMode.endless,
    rulesBuilder: (rng) => StubRules(rng: rng),
    scoring: const FixedScoringPolicy(10),
    initialStateBuilder: (_) =>
        FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
  );
}

final class _NeutralBoardPresenter
    extends IVariantPresenter<FakeState, Map<Coord, FakeCell>> {
  const _NeutralBoardPresenter();

  @override
  Map<Coord, FakeCell> present(
    FakeState state, {
    List<IDomainEvent> lastEvents = const <IDomainEvent>[],
  }) => state.board.cells;
}

final class _NeutralSessionController implements IGameSessionController {
  final GameViewModel<FakeCell, FakeMove, FakeState, Map<Coord, FakeCell>>
  viewModel;
  final Map<GameSessionStateListener, GameStateListener<Map<Coord, FakeCell>>>
  _listeners =
      <GameSessionStateListener, GameStateListener<Map<Coord, FakeCell>>>{};

  _NeutralSessionController({required this.viewModel});

  @override
  GameViewState<Object?> get state => viewModel.state;

  @override
  void addListener(GameSessionStateListener listener) {
    void wrapped(GameViewState<Map<Coord, FakeCell>> next) => listener(next);
    _listeners[listener] = wrapped;
    viewModel.addListener(wrapped);
  }

  @override
  void removeListener(GameSessionStateListener listener) {
    final wrapped = _listeners.remove(listener);
    if (wrapped != null) {
      viewModel.removeListener(wrapped);
    }
  }

  @override
  Future<void> start({bool resume = false, IGameConfig? config}) => viewModel.start(resume: resume);

  @override
  Future<void> playAgain() => viewModel.playAgain();

  @override
  Future<void> undo() => viewModel.undo();

  @override
  Future<void> redo() => viewModel.redo();

  @override
  Future<void> continuePlay() => viewModel.continuePlay();

  @override
  Future<void> discardSavedSession() => viewModel.discardSavedSession();

  @override
  Future<bool> startNextLevel() async => false;

  @override
  void refreshElapsed() {}

  @override
  void pause() => viewModel.pause();

  @override
  void resume() => viewModel.resume();

  Future<void> submitInvalid() => viewModel.submitMove(const FakeMove.invalid());

  @override
  void completeResolution() => viewModel.completeResolution();

  @override
  void dispose() {
    _listeners.clear();
    viewModel.dispose();
  }
}

final class _NeutralRejectUiAdapter extends IVariantUiAdapter {
  final StubVariantFactory<FakeCell, FakeMove, FakeState> factory;

  const _NeutralRejectUiAdapter({required this.factory});

  @override
  String get gameId => factory.gameId;

  @override
  String localizedTitle(AppLocalizations l10n) => 'Neutral Variant';

  @override
  String localizedDescription(AppLocalizations l10n) => 'Neutral test variant';

  @override
  IGameSessionController createController(WidgetRef ref) {
    final viewModel =
        GameViewModel<FakeCell, FakeMove, FakeState, Map<Coord, FakeCell>>(
          gameId: factory.gameId,
          factory: factory,
          startGameUseCase: StartGameUseCase<FakeCell, FakeMove, FakeState>(
            progressRepository: ref.read(progressRepositoryProvider),
            seedGenerator: ref.read(seedGeneratorProvider),
          ),
          presenter: const _NeutralBoardPresenter(),
        );
    return _NeutralSessionController(viewModel: viewModel);
  }

  @override
  Widget buildPlayArea(
    BuildContext context,
    IGameSessionController controller,
    GameViewState<Object?> state, {
    Widget? actionBar,
  }) {
    final neutralController = controller as _NeutralSessionController;
    return Center(
      child: FilledButton(
        key: const Key('neutral_invalid_move_button'),
        onPressed: neutralController.submitInvalid,
        child: const Text('Reject'),
      ),
    );
  }
}
