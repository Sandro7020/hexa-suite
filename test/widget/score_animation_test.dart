import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:hexa/infrastructure/ui/game/hexa_lines_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/hexa_merge_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/animated_score_metric.dart';
import 'package:hexa/infrastructure/ui/widgets/score_carousel_frame.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/builders/saved_merge_session_builder.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/robots/game_robot.dart';

final Piece<HexColor> _singleCellPiece = Piece<HexColor>(<Coord, HexColor>{
  const Coord(0, 0): HexColor.cyan,
});

VariantUiRegistry _singleCellLinesUiRegistry({int boardRadius = 2}) {
  final factory = HexaLinesFactory(
    boardRadius: boardRadius,
    catalog: <Piece<HexColor>>[_singleCellPiece],
  );
  return VariantUiRegistry()..register(HexaLinesUiAdapter(factory: factory));
}

void main() {
  group('Score carousel & delta popup math', () {
    test(
      'should_roll_only_changed_digits_upward_and_land_on_target_when_score_increases',
      () {
        // Given / When — Single-digit increment 0 -> 1
        final singleStart = ScoreCarouselFrame.compute(
          fromScore: 0,
          toScore: 1,
          progress: 0.0,
        );
        final singleMid = ScoreCarouselFrame.compute(
          fromScore: 0,
          toScore: 1,
          progress: 0.5,
        );
        final singleEnd = ScoreCarouselFrame.compute(
          fromScore: 0,
          toScore: 1,
          progress: 1.0,
        );

        // Then
        expect(singleStart.reels, hasLength(1));
        expect(singleStart.reels.single.digits, const <String?>['0', '1']);
        expect(singleStart.reels.single.outgoingChar, '0');
        expect(singleMid.reels.single.outgoingChar, '0');
        expect(singleMid.reels.single.incomingChar, '1');
        expect(singleMid.reels.single.fraction, greaterThan(0.0));
        expect(singleMid.reels.single.fraction, lessThan(1.0));
        expect(singleEnd.reels.single.outgoingChar, '1');
        expect(singleEnd.reels.single.incomingChar, isNull);

        // Given / When — Stationary prefix 120 -> 124
        final prefixMid = ScoreCarouselFrame.compute(
          fromScore: 120,
          toScore: 124,
          progress: 0.4,
        );

        // Then — Hundreds (1) and tens (2) stay stationary; units rolls 0..4
        expect(prefixMid.reels, hasLength(3));
        expect(prefixMid.reels[0].isStationary, isTrue);
        expect(prefixMid.reels[0].outgoingChar, '1');
        expect(prefixMid.reels[1].isStationary, isTrue);
        expect(prefixMid.reels[1].outgoingChar, '2');
        expect(prefixMid.reels[2].isStationary, isFalse);
        expect(prefixMid.reels[2].digits, const <String?>[
          '0',
          '1',
          '2',
          '3',
          '4',
        ]);

        // Given / When — Digit count grows 9 -> 15
        final carryStart = ScoreCarouselFrame.compute(
          fromScore: 9,
          toScore: 15,
          progress: 0.0,
        );
        final carryEnd = ScoreCarouselFrame.compute(
          fromScore: 9,
          toScore: 15,
          progress: 1.0,
        );

        // Then — Tens starts blank (null -> 1), units rolls 9 -> 0..5
        expect(carryStart.reels, hasLength(2));
        expect(carryStart.reels[0].digits, const <String?>[null, '1']);
        expect(carryStart.reels[0].outgoingChar, isNull);
        expect(carryStart.reels[1].digits, const <String?>[
          '9',
          '0',
          '1',
          '2',
          '3',
          '4',
          '5',
        ]);
        expect(carryStart.reels[1].outgoingChar, '9');
        expect(carryEnd.reels.map((r) => r.outgoingChar).join(), '15');

        // Given / When — Huge jump 0 -> 2048 stays capped & lands on target
        final hugeStart = ScoreCarouselFrame.compute(
          fromScore: 0,
          toScore: 2048,
          progress: 0.0,
        );
        final hugeEnd = ScoreCarouselFrame.compute(
          fromScore: 0,
          toScore: 2048,
          progress: 1.0,
        );

        // Then
        expect(hugeStart.reels, hasLength(4));
        expect(hugeStart.reels[0].outgoingChar, isNull);
        expect(hugeStart.reels[1].outgoingChar, isNull);
        expect(hugeStart.reels[2].outgoingChar, isNull);
        expect(hugeStart.reels[3].outgoingChar, '0');
        for (final reel in hugeStart.reels) {
          expect(reel.digits.length, lessThanOrEqualTo(14));
        }
        expect(hugeEnd.reels.map((r) => r.outgoingChar).join(), '2048');
      },
    );

    test(
      'should_pop_in_float_upward_and_fade_out_delta_frame_when_progress_advances',
      () {
        // When
        final start = ScoreDeltaPopupFrame.compute(0.0);
        final holdEarly = ScoreDeltaPopupFrame.compute(0.30);
        final holdLate = ScoreDeltaPopupFrame.compute(0.68);
        final exitMid = ScoreDeltaPopupFrame.compute(0.85);
        final end = ScoreDeltaPopupFrame.compute(1.0);

        // Then
        expect(start.opacity, 0.0);
        expect(start.scale, lessThan(1.0));
        expect(start.dy, greaterThan(0.0));

        expect(holdEarly.opacity, 1.0);
        expect(holdEarly.scale, 1.0);
        expect(holdEarly.dy, lessThan(0.0));

        expect(holdLate.opacity, 1.0);
        expect(holdLate.dy, lessThan(holdEarly.dy));

        expect(exitMid.opacity, greaterThan(0.0));
        expect(exitMid.opacity, lessThan(1.0));
        expect(exitMid.dy, lessThan(holdLate.dy));

        expect(end.opacity, 0.0);
        expect(end.dy, lessThan(exitMid.dy));
      },
    );
  });

  group('Endless HUD score animations', () {
    final carouselFinder = find.byKey(const Key('game_hud_score_carousel'));
    final deltaFinder = find.byKey(const Key('game_hud_score_delta'));

    testWidgets(
      'should_display_highlighted_plus_delta_and_rolling_carousel_when_points_scored_in_hexa_lines',
      (tester) async {
        // Given
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _singleCellLinesUiRegistry(boardRadius: 2),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        expect(carouselFinder, findsNothing);
        expect(deltaFinder, findsNothing);

        // When — Place single-cell piece (+1) and advance mid-carousel (100ms)
        await robot.placePieceByTap(0, const Coord(2, -2));
        await tester.pump(const Duration(milliseconds: 100));

        // Then — Carousel painter & bare glowing +1 text are visible without shifting HUD alignment
        expect(carouselFinder, findsOneWidget);
        expect(deltaFinder, findsOneWidget);
        final deltaText = tester.widget<Text>(deltaFinder);
        final uiTokens = HexaUiTokens.of(tester.element(deltaFinder));
        expect(deltaText.data, '+1');
        expect(deltaText.style?.color, uiTokens.scoreGainHighlight);
        expect(deltaText.style?.shadows, isNotEmpty);

        final scoreTop = tester.getTopLeft(robot.scoreValue).dy;
        final bestTop = tester.getTopLeft(robot.bestScoreValue).dy;
        final streakTop = tester.getTopLeft(robot.streakBadge).dy;
        expect((scoreTop - bestTop).abs(), lessThanOrEqualTo(2.0));
        expect((scoreTop - streakTop).abs(), lessThanOrEqualTo(2.0));

        // When — Carousel finishes (500ms total) while +1 delta is still readable
        await tester.pump(const Duration(milliseconds: 400));
        expect(carouselFinder, findsNothing);
        expect(deltaFinder, findsOneWidget);

        // When — Popup finishes
        await tester.pumpAndSettle();
        expect(carouselFinder, findsNothing);
        expect(deltaFinder, findsNothing);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('1')),
          findsOneWidget,
        );

        // When — Place two more cells to complete edge line q=2 (+11)
        await robot.placePieceByTap(1, const Coord(2, -1));
        await tester.pumpAndSettle();
        await robot.placePieceByTap(2, const Coord(2, 0));
        await tester.pump(const Duration(milliseconds: 100));

        // Then — +11 glowing indicator & multi-digit carousel active
        expect(carouselFinder, findsOneWidget);
        expect(deltaFinder, findsOneWidget);
        expect(tester.widget<Text>(deltaFinder).data, '+11');
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('13')),
          findsOneWidget,
        );

        await tester.pumpAndSettle();
        expect(carouselFinder, findsNothing);
        expect(deltaFinder, findsNothing);
      },
    );

    testWidgets(
      'should_display_highlighted_plus_delta_and_rolling_carousel_when_tiles_merge_in_hexa_merge',
      (tester) async {
        // Given — Saved Hexa Merge session with two 4-tiles that merge into 8 (+8)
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
              const Coord(-1, 0): Tile(4),
              const Coord(0, 0): Tile(4),
            },
            score: 0,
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

        // When — Slide East to merge 4 + 4 -> 8 (+8) and sample at 100ms
        await tester.tap(robot.directionButton(HexDirection.e));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Then — Score carousel & +8 indicator animate cleanly
        expect(carouselFinder, findsOneWidget);
        expect(deltaFinder, findsOneWidget);
        expect(tester.widget<Text>(deltaFinder).data, '+8');

        // When — Animations settle
        await tester.pumpAndSettle();

        // Then
        expect(carouselFinder, findsNothing);
        expect(deltaFinder, findsNothing);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('8')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_not_animate_or_show_delta_when_resuming_saved_session_or_undoing_move',
      (tester) async {
        // Given — Saved Hexa Merge session already at score 12
        final factory = HexaMergeFactory(boardRadius: 2);
        final registry = GameVariantRegistry()..register(factory);
        final uiRegistry = VariantUiRegistry()
          ..register(
            HexaMergeUiAdapter(
              factory: factory,
              slideAnimationDuration: const Duration(milliseconds: 120),
            ),
          );
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<MergeState<Tile>>(
          buildSavedMergeSession(
            boardRadius: 2,
            cells: <Coord, Tile>{
              const Coord(-1, 0): Tile(4),
              const Coord(0, 0): Tile(4),
            },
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

        // When — Continue saved session and inspect shortly after load
        await tester.tap(robot.home.variantCard('hexa_merge'));
        await tester.pumpAndSettle();
        await tester.tap(robot.home.continueButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));

        // Then — Loaded score 12 snaps silently with no carousel or +12 popup
        expect(carouselFinder, findsNothing);
        expect(deltaFinder, findsNothing);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('12')),
          findsOneWidget,
        );
        await tester.pumpAndSettle();

        // When — Merge 4 + 4 (+8 -> 20), wait for board resolution (150ms) while +8 is still active, then tap Undo
        await tester.tap(robot.directionButton(HexDirection.e));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        await tester.pump();
        expect(deltaFinder, findsOneWidget);
        expect(tester.widget<Text>(deltaFinder).data, '+8');

        await tester.tap(robot.undoButton);
        await tester.pump();

        // Then — Undo cancels both animations immediately and snaps score back to 12
        expect(carouselFinder, findsNothing);
        expect(deltaFinder, findsNothing);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('12')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_chain_smoothly_and_update_delta_when_consecutive_scores_occur_rapidly',
      (tester) async {
        // Given — Standalone AnimatedScoreMetric host
        final scoreNotifier = ValueNotifier<int>(0);
        addTearDown(scoreNotifier.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: Center(
                child: ValueListenableBuilder<int>(
                  valueListenable: scoreNotifier,
                  builder: (context, score, _) => AnimatedScoreMetric(
                    key: const Key('game_hud_score'),
                    label: 'Score',
                    score: score,
                  ),
                ),
              ),
            ),
          ),
        );

        // When — First jump 0 -> 10, sample mid-roll at 150ms
        scoreNotifier.value = 10;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(carouselFinder, findsOneWidget);
        expect(tester.widget<Text>(deltaFinder).data, '+10');

        // When — Second jump 10 -> 25 while first roll & popup are still active
        scoreNotifier.value = 25;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));

        // Then — Delta updates to +15 and carousel continues rolling to 25 without jumping back to 0
        expect(carouselFinder, findsOneWidget);
        expect(tester.widget<Text>(deltaFinder).data, '+15');
        final painter =
            tester.widget<CustomPaint>(carouselFinder).painter!
                as ScoreCarouselPainter;
        expect(painter.frame.reels, hasLength(2));
        expect(painter.frame.reels.last.digits.last, '5');
        expect(painter.frame.reels.first.digits.last, '2');

        await tester.pumpAndSettle();
        expect(carouselFinder, findsNothing);
        expect(deltaFinder, findsNothing);
        expect(find.text('25'), findsOneWidget);
      },
    );

    testWidgets(
      'should_skip_score_animations_when_reduced_motion_is_enabled',
      (tester) async {
        // Given — AnimatedScoreMetric under disableAnimations: true
        final scoreNotifier = ValueNotifier<int>(0);
        addTearDown(scoreNotifier.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: Scaffold(
                body: Center(
                  child: ValueListenableBuilder<int>(
                    valueListenable: scoreNotifier,
                    builder: (context, score, _) => AnimatedScoreMetric(
                      key: const Key('game_hud_score'),
                      label: 'Score',
                      score: score,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        // When — Score increases 0 -> 20
        scoreNotifier.value = 20;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // Then — Snaps directly to 20 with zero carousel or +delta animation
        expect(carouselFinder, findsNothing);
        expect(deltaFinder, findsNothing);
        expect(find.text('20'), findsOneWidget);
      },
    );

    testWidgets(
      'should_dispose_score_animation_controllers_cleanly_when_navigating_home_mid_animation',
      (tester) async {
        // Given
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _singleCellLinesUiRegistry(boardRadius: 3),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // When — Score points and navigate Home while both animations are running
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pump(const Duration(milliseconds: 80));
        expect(carouselFinder, findsOneWidget);
        expect(deltaFinder, findsOneWidget);

        await robot.tapBackToHome();

        // Then — Back on Home cleanly with zero exceptions or ticker leaks
        expect(tester.takeException(), isNull);
        expect(robot.gameScreen, findsNothing);
        expect(robot.home.variantCard('hexa_lines'), findsOneWidget);
      },
    );
  });
}
