import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:hexa/infrastructure/ui/game/hexa_merge_motion.dart';
import 'package:hexa/infrastructure/ui/game/hexa_merge_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/builders/saved_merge_session_builder.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/robots/game_robot.dart';

void main() {
  group('Hexa Merge motion math & frames', () {
    test(
      'should_compute_slide_stationary_merge_anchor_pop_and_spawn_phases_when_progress_advances',
      () {
        // Given — Stationary 2 at (2,0) merges with sliding 2 from (1,0) -> 4 at (2,0),
        // stationary 8 stays at (0,-2), and new 2 spawns at (-2,0).
        final boardView = HexaMergeBoardView(
          boardRadius: 2,
          boardCoords: HexagonShape(2).cells(),
          tiles: <Coord, int>{
            const Coord(2, 0): 4,
            const Coord(0, -2): 8,
            const Coord(-2, 0): 2,
          },
          targetValue: 2048,
          lastMovements: <TileMovement<Tile>>[
            TileMovement<Tile>(
              from: const Coord(1, 0),
              to: const Coord(2, 0),
              tile: Tile(2),
            ),
          ],
          lastMergedCoords: <Coord>{const Coord(2, 0)},
          lastSpawnedCoord: const Coord(-2, 0),
        );

        // When — Mid-slide phase (progress = 0.30)
        final slideFrame = HexaMergeMotionFrame.compute(
          boardView: boardView,
          progress: 0.30,
        );

        // Then — Destination (2,0) & spawned (-2,0) hidden on static board, stationary (0,-2) stays visible
        expect(slideFrame.isIdle, isFalse);
        expect(
          slideFrame.hiddenStaticCoords,
          containsAll(const <Coord>[Coord(2, 0), Coord(-2, 0)]),
        );
        expect(slideFrame.hiddenStaticCoords, isNot(contains(const Coord(0, -2))));
        expect(slideFrame.slidingTiles, hasLength(1));
        expect(slideFrame.slidingTiles.single.from, const Coord(1, 0));
        expect(slideFrame.slidingTiles.single.to, const Coord(2, 0));
        expect(slideFrame.slidingTiles.single.value, 2);
        expect(slideFrame.slidingTiles.single.t, greaterThan(0.0));
        expect(slideFrame.slidingTiles.single.t, lessThan(1.0));
        // Stationary leading merge anchor 2 stays drawn at (2,0) until merge phase
        expect(slideFrame.anchorTiles, hasLength(1));
        expect(slideFrame.anchorTiles.single.coord, const Coord(2, 0));
        expect(slideFrame.anchorTiles.single.value, 2);
        expect(slideFrame.poppingTiles, isEmpty);
        expect(slideFrame.spawningTile, isNull);

        // When — Merge-pop & spawn-in phase (progress = 0.80)
        final popSpawnFrame = HexaMergeMotionFrame.compute(
          boardView: boardView,
          progress: 0.80,
        );

        // Then — Merged tile pops with doubled value 4; spawned tile scales & fades in
        expect(popSpawnFrame.slidingTiles, isEmpty);
        expect(popSpawnFrame.poppingTiles, hasLength(1));
        expect(popSpawnFrame.poppingTiles.single.coord, const Coord(2, 0));
        expect(popSpawnFrame.poppingTiles.single.value, 4);
        expect(popSpawnFrame.poppingTiles.single.scale, greaterThan(1.0));
        expect(popSpawnFrame.spawningTile, isNotNull);
        expect(popSpawnFrame.spawningTile!.coord, const Coord(-2, 0));
        expect(popSpawnFrame.spawningTile!.value, 2);
        expect(popSpawnFrame.spawningTile!.scale, greaterThan(0.0));
        expect(popSpawnFrame.spawningTile!.scale, lessThanOrEqualTo(1.0));
        expect(popSpawnFrame.spawningTile!.opacity, greaterThan(0.0));
        expect(popSpawnFrame.spawningTile!.opacity, lessThanOrEqualTo(1.0));
      },
    );

    test(
      'should_align_directional_shake_vectors_with_six_axial_directions_and_settle_to_zero_when_completed',
      () {
        // Given — ADR-0005 screen-space unit directions (+x East, +y Down)
        final halfSqrt3 = math.sqrt(3.0) / 2.0;
        final expectedVectors = <HexDirection, Offset>{
          HexDirection.e: const Offset(1.0, 0.0),
          HexDirection.se: Offset(0.5, halfSqrt3),
          HexDirection.sw: Offset(-0.5, halfSqrt3),
          HexDirection.w: const Offset(-1.0, 0.0),
          HexDirection.nw: Offset(-0.5, -halfSqrt3),
          HexDirection.ne: Offset(0.5, -halfSqrt3),
        };

        for (final entry in expectedVectors.entries) {
          // When
          final unit = hexaMergeDirectionUnitVector(entry.key);
          final startOffset = hexaMergeShakeOffset(entry.key, 0.0);
          final peakOffset = hexaMergeShakeOffset(entry.key, 0.25);
          final endOffset = hexaMergeShakeOffset(entry.key, 1.0);

          // Then
          expect(unit.dx, closeTo(entry.value.dx, 1e-6));
          expect(unit.dy, closeTo(entry.value.dy, 1e-6));
          expect(startOffset, Offset.zero);
          expect(endOffset, Offset.zero);
          // Positive dot product confirms initial nudge points in attempted direction
          final dot = peakOffset.dx * unit.dx + peakOffset.dy * unit.dy;
          expect(dot, greaterThan(5.0));
        }
      },
    );
  });

  group('Hexa Merge resolution animation & isResolving lock', () {
    testWidgets(
      'should_animate_slide_lock_inputs_during_resolution_and_unlock_on_completion_when_valid_slide_submitted',
      (tester) async {
        // Given — Saved session with two mergeable 2-tiles and a configurable 200ms resolution window
        final factory = HexaMergeFactory(boardRadius: 2);
        final registry = GameVariantRegistry()..register(factory);
        final uiRegistry = VariantUiRegistry()
          ..register(
            HexaMergeUiAdapter(
              factory: factory,
              slideAnimationDuration: const Duration(milliseconds: 200),
            ),
          );
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<MergeState<Tile>>(
          buildSavedMergeSession(
            boardRadius: 2,
            cells: <Coord, Tile>{
              const Coord(-1, 0): Tile(2),
              const Coord(0, 0): Tile(2),
              const Coord(2, -2): Tile(8),
            },
            moveCount: 1,
          ),
        );
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [42]),
          registry: registry,
          uiRegistry: uiRegistry,
          locale: const Locale('en'),
        );
        await robot.home.tapVariant('hexa_merge');
        await robot.home.tapContinue();

        // When — Tap East and advance 60ms (mid-slide inside 200ms window)
        await tester.tap(robot.directionButton(HexDirection.e));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));

        // Then — Motion overlay active, stationary 8 stays visible, merged destination (2,0) hidden on static board
        expect(
          find.byKey(const Key('hexa_merge_motion_overlay')),
          findsOneWidget,
        );
        final midBoard = robot.readHexBoard();
        expect(midBoard.cellLabels[const Coord(2, -2)], '8');
        expect(midBoard.cellLabels.containsKey(const Coord(2, 0)), isFalse);

        // Then — All 6 direction buttons & Undo button are disabled while isResolving (UC-004 A2)
        for (final direction in HexDirection.values) {
          expect(
            tester
                .widget<IconButton>(robot.directionButton(direction))
                .onPressed,
            isNull,
          );
        }
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);

        // Concurrent tap on West direction and Undo during resolution are ignored
        await tester.tap(
          robot.directionButton(HexDirection.w),
          warnIfMissed: false,
        );
        await tester.tap(robot.undoButton, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 60));
        expect(
          find.byKey(const Key('hexa_merge_motion_overlay')),
          findsOneWidget,
        );

        // When — Advance past 200ms resolution window
        await tester.pump(const Duration(milliseconds: 120));
        await tester.pump();

        // Then — Resolution unlocked via completeResolution(), overlay gone, merged 4 & spawned tile shown, inputs re-enabled
        expect(
          find.byKey(const Key('hexa_merge_motion_overlay')),
          findsNothing,
        );
        final finalBoard = robot.readHexBoard();
        expect(finalBoard.cellLabels[const Coord(2, 0)], '4');
        expect(finalBoard.cellLabels[const Coord(2, -2)], '8');
        expect(finalBoard.cellLabels, hasLength(3));
        for (final direction in HexDirection.values) {
          expect(
            tester
                .widget<IconButton>(robot.directionButton(direction))
                .onPressed,
            isNotNull,
          );
        }
        expect(
          tester.widget<IconButton>(robot.undoButton).onPressed,
          isNotNull,
        );
      },
    );

    testWidgets(
      'should_delay_victory_overlay_until_resolution_animation_finishes_when_winning_slide_submitted',
      (tester) async {
        // Given — Session 1 East slide from target tile 8 with 200ms resolution animation
        final factory = HexaMergeFactory(boardRadius: 2, targetTile: Tile(8));
        final registry = GameVariantRegistry()..register(factory);
        final uiRegistry = VariantUiRegistry()
          ..register(
            HexaMergeUiAdapter(
              factory: factory,
              slideAnimationDuration: const Duration(milliseconds: 200),
            ),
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
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [15]),
          registry: registry,
          uiRegistry: uiRegistry,
          locale: const Locale('en'),
        );
        await robot.home.tapVariant('hexa_merge');
        await robot.home.tapContinue();

        // When — Trigger winning slide and inspect mid-animation (80ms)
        await tester.tap(robot.directionButton(HexDirection.e));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));

        // Then — Motion overlay active and Victory overlay deferred while isResolving
        expect(
          find.byKey(const Key('hexa_merge_motion_overlay')),
          findsOneWidget,
        );
        expect(robot.gameOverOverlay, findsNothing);

        // When — Resolution completes
        await tester.pumpAndSettle();

        // Then — Motion overlay dismissed and Victory overlay appears cleanly
        expect(
          find.byKey(const Key('hexa_merge_motion_overlay')),
          findsNothing,
        );
        expect(robot.gameOverOverlay, findsOneWidget);
        expect(tester.widget<Text>(robot.gameOverTitle).data, 'Victory!');
      },
    );

    testWidgets(
      'should_complete_resolution_safely_when_configured_with_zero_animation_duration',
      (tester) async {
        // Given — Adapter configured with Duration.zero for deterministic fast tests
        final factory = HexaMergeFactory(boardRadius: 2);
        final registry = GameVariantRegistry()..register(factory);
        final uiRegistry = VariantUiRegistry()
          ..register(
            HexaMergeUiAdapter(
              factory: factory,
              slideAnimationDuration: Duration.zero,
              shakeDuration: Duration.zero,
            ),
          );
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<MergeState<Tile>>(
          buildSavedMergeSession(
            boardRadius: 2,
            cells: <Coord, Tile>{const Coord(0, 0): Tile(2)},
            moveCount: 1,
          ),
        );
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [42]),
          registry: registry,
          uiRegistry: uiRegistry,
          locale: const Locale('en'),
        );
        await robot.home.tapVariant('hexa_merge');
        await robot.home.tapContinue();

        // When — Execute valid slide with Duration.zero
        await robot.tapDirection(HexDirection.e);

        // Then — No build/setState exception, tile slid, inputs unlocked
        expect(tester.takeException(), isNull);
        expect(robot.readHexBoard().cellLabels[const Coord(2, 0)], '2');
        expect(
          tester.widget<IconButton>(robot.undoButton).onPressed,
          isNotNull,
        );
      },
    );

    testWidgets(
      'should_format_compact_labels_during_slide_pop_and_rest_when_animating_high_value_tiles',
      (tester) async {
        // Given — Session containing 65536, 131072, 262144, and two 524288 tiles
        // ready to merge into 1,048,576 on an East slide with 200ms resolution.
        final factory = HexaMergeFactory(
          boardRadius: 2,
          targetTile: Tile(Tile.maxValue),
        );
        final registry = GameVariantRegistry()..register(factory);
        final uiRegistry = VariantUiRegistry()
          ..register(
            HexaMergeUiAdapter(
              factory: factory,
              slideAnimationDuration: const Duration(milliseconds: 200),
            ),
          );
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<MergeState<Tile>>(
          buildSavedMergeSession(
            boardRadius: 2,
            target: Tile(Tile.maxValue),
            cells: <Coord, Tile>{
              const Coord(1, 0): Tile(524288),
              const Coord(2, 0): Tile(524288),
              const Coord(0, -2): Tile(131072),
              const Coord(-2, 1): Tile(65536),
              const Coord(-2, 2): Tile(262144),
            },
            moveCount: 1,
          ),
        );
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [42]),
          registry: registry,
          uiRegistry: uiRegistry,
          locale: const Locale('en'),
        );
        await robot.home.tapVariant('hexa_merge');
        await robot.home.tapContinue();

        // When — Tap East and inspect mid-slide phase (60ms / 200ms = 0.30)
        await tester.tap(robot.directionButton(HexDirection.e));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));

        // Then — Motion overlay renders compact labels for sliding & anchor tiles
        final slideOverlay = tester.widget<CustomPaint>(
          find.byKey(const Key('hexa_merge_motion_overlay')),
        );
        final slidePainter = slideOverlay.painter! as HexaMergeMotionPainter;
        expect(
          slidePainter.frame.anchorTiles.map((t) => t.label).toList(),
          equals(const <String>['524K']),
        );
        expect(
          slidePainter.frame.slidingTiles.map((t) => t.label).toSet(),
          equals(const <String>{'524K', '131K', '65536', '262K'}),
        );

        // When — Advance into merge-pop phase (160ms / 200ms = 0.80)
        await tester.pump(const Duration(milliseconds: 100));

        // Then — Merged 1,048,576 popping tile formats as '1M'
        final popOverlay = tester.widget<CustomPaint>(
          find.byKey(const Key('hexa_merge_motion_overlay')),
        );
        final popPainter = popOverlay.painter! as HexaMergeMotionPainter;
        expect(popPainter.frame.poppingTiles, hasLength(1));
        expect(popPainter.frame.poppingTiles.single.value, equals(1048576));
        expect(popPainter.frame.poppingTiles.single.label, equals('1M'));

        // When — Settle to resting board
        await tester.pumpAndSettle();

        // Then — Resting board displays exact '65536' and compact '131K'/'262K'/'1M'
        expect(tester.takeException(), isNull);
        final restingLabels = robot.readHexBoard().cellLabels;
        expect(restingLabels[const Coord(2, 0)], equals('1M'));
        expect(restingLabels[const Coord(2, -2)], equals('131K'));
        expect(restingLabels[const Coord(1, 1)], equals('65536'));
        expect(restingLabels[const Coord(0, 2)], equals('262K'));
      },
    );
  });

  group('Hexa Merge directional rejection shake (UC-004 A1)', () {
    Offset readShakeTranslation(WidgetTester tester) {
      final transform = tester.widget<Transform>(
        find.byKey(const Key('hexa_merge_board_shake')),
      );
      final translation = transform.transform.getTranslation();
      return Offset(translation.x, translation.y);
    }

    testWidgets(
      'should_play_directional_shake_along_attempted_vector_replay_on_repeat_and_allow_next_slide_when_blocked',
      (tester) async {
        // Given — Single tile anchored at East corner (2, 0): East is blocked, West is valid
        final factory = HexaMergeFactory(boardRadius: 2);
        final registry = GameVariantRegistry()..register(factory);
        final uiRegistry = VariantUiRegistry()
          ..register(
            HexaMergeUiAdapter(
              factory: factory,
              slideAnimationDuration: const Duration(milliseconds: 200),
              shakeDuration: const Duration(milliseconds: 180),
            ),
          );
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
          registry: registry,
          uiRegistry: uiRegistry,
          locale: const Locale('en'),
        );
        await robot.home.tapVariant('hexa_merge');
        await robot.home.tapContinue();

        final labelsBefore = Map<Coord, String>.of(
          robot.readHexBoard().cellLabels,
        );
        expect(readShakeTranslation(tester), Offset.zero);

        // When — Tap blocked East direction and sample at 45ms (t = 0.25 of 180ms shake)
        await tester.tap(robot.directionButton(HexDirection.e));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 45));

        // Then — Board nudged positively East (+dx, ~0 dy), banner visible, board/score unchanged
        final firstShakeOffset = readShakeTranslation(tester);
        expect(firstShakeOffset.dx, greaterThan(4.0));
        expect(firstShakeOffset.dy.abs(), lessThan(0.5));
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

        // When — Shake finishes
        await tester.pumpAndSettle();

        // Then — Shake settles cleanly to Offset.zero
        expect(readShakeTranslation(tester), Offset.zero);

        // When — Tap blocked East direction a SECOND time consecutively
        await tester.tap(robot.directionButton(HexDirection.e));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 45));

        // Then — Directional shake replays cleanly along East
        final secondShakeOffset = readShakeTranslation(tester);
        expect(secondShakeOffset.dx, greaterThan(4.0));
        expect(secondShakeOffset.dy.abs(), lessThan(0.5));
        await tester.pumpAndSettle();
        expect(readShakeTranslation(tester), Offset.zero);

        // When — Submit a valid West slide afterwards
        await robot.tapDirection(HexDirection.w);

        // Then — Not blocked by prior shake; tile slides West to (-2, 0) and rejection banner clears
        expect(robot.rejectionBanner, findsNothing);
        expect(robot.readHexBoard().cellLabels[const Coord(-2, 0)], '2');
      },
    );

    testWidgets(
      'should_shake_along_southwest_diagonal_vector_when_southwest_slide_is_rejected_via_controller',
      (tester) async {
        // Given — Single tile anchored at Southwest corner (-2, 2); exercises
        // HexaMergeSessionController.submitSlide uniformly (pad/swipe/keyboard entry point)
        final factory = HexaMergeFactory(boardRadius: 2);
        late HexaMergeSessionController capturedController;
        final adapter = HexaMergeUiAdapter(
          factory: factory,
          shakeDuration: const Duration(milliseconds: 180),
        );
        final viewModel =
            GameViewModel<Tile, Slide, MergeState<Tile>, HexaMergeBoardView>(
              gameId: factory.gameId,
              factory: factory,
              startGameUseCase:
                  StartGameUseCase<Tile, Slide, MergeState<Tile>>(
                    progressRepository: FakeProgressRepository(),
                    seedGenerator: FakeSeedGenerator(const [42]),
                    savedSessionRepository: FakeSavedSessionRepository()
                      ..save<MergeState<Tile>>(
                        buildSavedMergeSession(
                          boardRadius: 2,
                          cells: <Coord, Tile>{const Coord(-2, 2): Tile(4)},
                          moveCount: 1,
                        ),
                      ),
                  ),
              presenter: const HexaMergePresenter(),
            );
        await viewModel.start(resume: true);
        capturedController = HexaMergeSessionController(viewModel: viewModel);
        addTearDown(capturedController.dispose);

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: _ControllerPlayAreaHost(
                adapter: adapter,
                controller: capturedController,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // When — Call submitSlide(HexDirection.sw) directly on controller
        await capturedController.submitSlide(HexDirection.sw);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 45));

        // Then — Controller recorded SW rejection and board translates SW (-dx, +dy)
        expect(capturedController.lastRejectedDirection, HexDirection.sw);
        expect(capturedController.rejectionVersion, 1);
        final offset = readShakeTranslation(tester);
        expect(offset.dx, lessThan(-2.0));
        expect(offset.dy, greaterThan(3.0));

        await tester.pumpAndSettle();
        expect(readShakeTranslation(tester), Offset.zero);
      },
    );
  });

  group('Hexa Merge instant Undo & clean lifecycle disposal (UC-005)', () {
    Offset readShakeTranslation(WidgetTester tester) {
      final transform = tester.widget<Transform>(
        find.byKey(const Key('hexa_merge_board_shake')),
      );
      final translation = transform.transform.getTranslation();
      return Offset(translation.x, translation.y);
    }

    testWidgets(
      'should_restore_board_instantaneously_without_reverse_animation_and_reanimate_repeat_slide_when_undo_tapped',
      (tester) async {
        // Given — Saved session with 1 tile at (0,0) so East moves it cleanly to (2,0)
        final factory = HexaMergeFactory(boardRadius: 2);
        final registry = GameVariantRegistry()..register(factory);
        final uiRegistry = VariantUiRegistry()
          ..register(
            HexaMergeUiAdapter(
              factory: factory,
              slideAnimationDuration: const Duration(milliseconds: 200),
              shakeDuration: const Duration(milliseconds: 180),
            ),
          );
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<MergeState<Tile>>(
          buildSavedMergeSession(
            boardRadius: 2,
            cells: <Coord, Tile>{const Coord(0, 0): Tile(8)},
            moveCount: 1,
          ),
        );
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [42]),
          registry: registry,
          uiRegistry: uiRegistry,
          locale: const Locale('en'),
        );
        await robot.home.tapVariant('hexa_merge');
        await robot.home.tapContinue();

        final beforeSlide = Map<Coord, String>.of(
          robot.readHexBoard().cellLabels,
        );

        // Execute valid East slide and let resolution animation finish
        await robot.tapDirection(HexDirection.e);
        expect(robot.readHexBoard().cellLabels[const Coord(2, 0)], '8');

        // When — Tap Undo
        await tester.tap(robot.undoButton);
        await tester.pump();

        // Then — Prior board restored IMMEDIATELY on first frame with zero reverse-slide overlay
        expect(robot.readHexBoard().cellLabels, beforeSlide);
        expect(
          find.byKey(const Key('hexa_merge_motion_overlay')),
          findsNothing,
        );
        expect(robot.rejectionBanner, findsNothing);
        expect(readShakeTranslation(tester), Offset.zero);
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);

        // When — Repeat the exact same East slide after Undo
        await tester.tap(robot.directionButton(HexDirection.e));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));

        // Then — Resolution animation runs again cleanly and unlocks without deadlocking
        expect(
          find.byKey(const Key('hexa_merge_motion_overlay')),
          findsOneWidget,
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('hexa_merge_motion_overlay')),
          findsNothing,
        );
        expect(robot.readHexBoard().cellLabels[const Coord(2, 0)], '8');
        expect(
          tester.widget<IconButton>(robot.undoButton).onPressed,
          isNotNull,
        );
      },
    );

    testWidgets(
      'should_cancel_active_shake_instantaneously_on_undo_when_blocked_direction_triggers_shake',
      (tester) async {
        // Given — Full row r=0 filled except (2,0) & (1,0) so after East slide, East is guaranteed blocked
        final factory = HexaMergeFactory(boardRadius: 1, fourSpawnPercent: 0);
        final registry = GameVariantRegistry()..register(factory);
        final uiRegistry = VariantUiRegistry()
          ..register(
            HexaMergeUiAdapter(
              factory: factory,
              slideAnimationDuration: const Duration(milliseconds: 200),
              shakeDuration: const Duration(milliseconds: 180),
            ),
          );
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<MergeState<Tile>>(
          buildSavedMergeSession(
            boardRadius: 1,
            cells: <Coord, Tile>{
              const Coord(0, -1): Tile(8),
              const Coord(1, -1): Tile(16),
              const Coord(-1, 0): Tile(4),
              const Coord(0, 0): Tile(4),
              const Coord(1, 0): Tile(32),
              const Coord(-1, 1): Tile(64),
              const Coord(0, 1): Tile(128),
            },
            moveCount: 2,
          ),
        );
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [42]),
          registry: registry,
          uiRegistry: uiRegistry,
          locale: const Locale('en'),
        );
        await robot.home.tapVariant('hexa_merge');
        await robot.home.tapContinue();

        final beforeSlide = Map<Coord, String>.of(
          robot.readHexBoard().cellLabels,
        );

        // Slide East: merges (-1,0)=4 + (0,0)=4 -> (0,0)=8, spawns 2 at (-1,0).
        // Now (0,-1)=8, (1,-1)=16, (-1,0)=2, (0,0)=8, (1,0)=32, (-1,1)=64, (0,1)=128 ->
        // Wait: (0,-1)=8 and (0,0)=8 can merge SE/NW, so game is STILL playing, while East is 100% blocked!
        await robot.tapDirection(HexDirection.e);
        expect(robot.gameOverOverlay, findsNothing);

        // Trigger blocked East slide -> active shake + rejection banner
        await tester.tap(robot.directionButton(HexDirection.e));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 45));
        expect(robot.rejectionBanner, findsOneWidget);
        expect(readShakeTranslation(tester).dx, greaterThan(4.0));

        // When — Tap Undo mid-shake
        await tester.tap(robot.undoButton);
        await tester.pump();

        // Then — Shake cancelled immediately, banner cleared, board restored with zero reverse animation
        expect(readShakeTranslation(tester), Offset.zero);
        expect(robot.rejectionBanner, findsNothing);
        expect(
          find.byKey(const Key('hexa_merge_motion_overlay')),
          findsNothing,
        );
        expect(robot.readHexBoard().cellLabels, beforeSlide);
      },
    );

    testWidgets(
      'should_dispose_animation_controllers_without_ticker_leaks_when_navigating_home_mid_animation_or_replaying',
      (tester) async {
        // Given — Active Hexa Merge session with 200ms slide & 180ms shake durations
        final factory = HexaMergeFactory(boardRadius: 2, targetTile: Tile(8));
        final registry = GameVariantRegistry()..register(factory);
        final uiRegistry = VariantUiRegistry()
          ..register(
            HexaMergeUiAdapter(
              factory: factory,
              slideAnimationDuration: const Duration(milliseconds: 200),
              shakeDuration: const Duration(milliseconds: 180),
            ),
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
            moveCount: 1,
          ),
        );
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [42, 43]),
          registry: registry,
          uiRegistry: uiRegistry,
          locale: const Locale('en'),
        );
        await robot.home.tapVariant('hexa_merge');
        await robot.home.tapContinue();

        // When — Start a slide animation and navigate back to Home mid-animation (at 50ms)
        await tester.tap(robot.directionButton(HexDirection.e));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          find.byKey(const Key('hexa_merge_motion_overlay')),
          findsOneWidget,
        );
        await tester.tap(robot.backButton);
        await tester.pumpAndSettle();

        // Then — Back on Home cleanly with zero exceptions or ticker leaks
        expect(tester.takeException(), isNull);
        expect(robot.gameScreen, findsNothing);
        expect(robot.home.variantCard('hexa_merge'), findsOneWidget);

        // When — Seed another near-victory session, win, tap Play Again, and animate cleanly
        await savedSessionRepo.save<MergeState<Tile>>(
          buildSavedMergeSession(
            boardRadius: 2,
            target: Tile(8),
            cells: <Coord, Tile>{
              const Coord(-1, 0): Tile(4),
              const Coord(0, 0): Tile(4),
            },
            moveCount: 1,
          ),
        );
        await robot.home.tapVariant('hexa_merge');
        if (robot.home.resumeDialog.evaluate().isNotEmpty) {
          await robot.home.tapContinue();
        }
        await robot.tapDirection(HexDirection.e);
        if (robot.gameOverOverlay.evaluate().isNotEmpty) {
          await robot.tapPlayAgain();
        }

        // Play a slide in the fresh session and navigate back mid-animation
        for (final dir in HexDirection.values) {
          await tester.tap(robot.directionButton(dir));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 45));
          break;
        }
        await tester.tap(robot.backButton);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });
}

final class _ControllerPlayAreaHost extends StatefulWidget {
  final HexaMergeUiAdapter adapter;
  final HexaMergeSessionController controller;

  const _ControllerPlayAreaHost({
    required this.adapter,
    required this.controller,
  });

  @override
  State<_ControllerPlayAreaHost> createState() =>
      _ControllerPlayAreaHostState();
}

final class _ControllerPlayAreaHostState
    extends State<_ControllerPlayAreaHost> {
  late GameViewState<Object?> _state;

  @override
  void initState() {
    super.initState();
    _state = widget.controller.state;
    widget.controller.addListener(_onChanged);
  }

  void _onChanged(GameViewState<Object?> next) {
    if (!mounted) return;
    setState(() {
      _state = next;
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.adapter.buildPlayArea(context, widget.controller, _state);
  }
}
