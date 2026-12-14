import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/infrastructure/ui/game/hexa_lines_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/animated_score_metric.dart';
import 'package:hexa/infrastructure/ui/widgets/animated_streak_metric.dart';
import 'package:hexa/infrastructure/ui/widgets/score_carousel_frame.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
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

/// Sets up a radius-2 Hexa Lines board with two edge lines (`q=2` and `r=2`)
/// each missing a single cell, then completes `q=2` so the player is ready to
/// reach streak 2 on the next placement at `(0, 2)`.
Future<void> _reachStreakOneReadyForTwo(
  WidgetTester tester,
  GameRobot robot,
) async {
  await robot.placePieceByTap(0, const Coord(2, -2));
  await robot.placePieceByTap(1, const Coord(2, -1));
  await robot.placePieceByTap(2, const Coord(-2, 2));
  await robot.placePieceByTap(0, const Coord(-1, 2));
  await robot.placePieceByTap(1, const Coord(2, 0));
  await tester.pumpAndSettle();
}

void main() {
  group('Score carousel reverse odometer math', () {
    test(
      'should_roll_digits_downward_and_drop_leading_place_when_reverse_enabled',
      () {
        // Given / When — Single-digit reverse 2 -> 1
        final singleStart = ScoreCarouselFrame.compute(
          fromScore: 2,
          toScore: 1,
          progress: 0.0,
          allowReverse: true,
        );
        final singleMid = ScoreCarouselFrame.compute(
          fromScore: 2,
          toScore: 1,
          progress: 0.4,
          allowReverse: true,
        );
        final singleEnd = ScoreCarouselFrame.compute(
          fromScore: 2,
          toScore: 1,
          progress: 1.0,
          allowReverse: true,
        );

        // Then
        expect(singleStart.isReverse, isTrue);
        expect(singleStart.reels, hasLength(1));
        expect(singleStart.reels.single.digits, const <String?>['2', '1']);
        expect(singleMid.reels.single.outgoingChar, '2');
        expect(singleMid.reels.single.incomingChar, '1');
        expect(singleMid.reels.single.fraction, greaterThan(0.0));
        expect(singleMid.reels.single.fraction, lessThan(1.0));
        expect(singleEnd.reels.single.outgoingChar, '1');
        expect(singleEnd.reels.single.incomingChar, isNull);

        // Given / When — Multi-digit shrinking reverse 10 -> 1
        final shrinkStart = ScoreCarouselFrame.compute(
          fromScore: 10,
          toScore: 1,
          progress: 0.0,
          allowReverse: true,
        );
        final shrinkEnd = ScoreCarouselFrame.compute(
          fromScore: 10,
          toScore: 1,
          progress: 1.0,
          allowReverse: true,
        );

        // Then — Tens drops '1' -> null; units counts down 0 -> 9 -> ... -> 1
        expect(shrinkStart.isReverse, isTrue);
        expect(shrinkStart.reels, hasLength(2));
        expect(shrinkStart.reels[0].digits, const <String?>['1', null]);
        expect(shrinkStart.reels[1].digits, const <String?>[
          '0',
          '9',
          '8',
          '7',
          '6',
          '5',
          '4',
          '3',
          '2',
          '1',
        ]);
        expect(shrinkEnd.reels.map((r) => r.outgoingChar).join(), '1');

        // Given / When — Large capped reverse 25 -> 1 and estimatedScore
        final cappedStart = ScoreCarouselFrame.compute(
          fromScore: 25,
          toScore: 1,
          progress: 0.0,
          allowReverse: true,
        );
        final cappedEnd = ScoreCarouselFrame.compute(
          fromScore: 25,
          toScore: 1,
          progress: 1.0,
          allowReverse: true,
        );
        final midEstimate = ScoreCarouselFrame.estimatedScore(
          fromScore: 5,
          toScore: 1,
          progress: 0.25,
          allowReverse: true,
        );

        // Then
        expect(cappedStart.reels, hasLength(2));
        expect(cappedStart.reels[0].digits, const <String?>['2', '1', null]);
        expect(cappedStart.reels[1].digits.last, '1');
        expect(cappedEnd.reels.map((r) => r.outgoingChar).join(), '1');
        expect(midEstimate, greaterThanOrEqualTo(1));
        expect(midEstimate, lessThan(5));
      },
    );
  });

  group('Hexa Lines streak odometer & color transition animations', () {
    const streakCarouselKey = AnimatedStreakMetric.defaultCarouselKey;
    final streakCarouselFinder = find.byKey(streakCarouselKey);

    testWidgets(
      'should_roll_odometer_upward_and_transition_to_orange_with_flame_when_streak_activates_from_one_to_two',
      (tester) async {
        // Given — Hexa Lines session ready to complete a second consecutive line
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _singleCellLinesUiRegistry(boardRadius: 2),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await _reachStreakOneReadyForTwo(tester, robot);

        final uiTokens = HexaUiTokens.of(tester.element(robot.streakBadge));
        final flameFinder = find.descendant(
          of: robot.streakBadge,
          matching: find.byIcon(Icons.local_fire_department_outlined),
        );
        expect(streakCarouselFinder, findsNothing);
        expect(flameFinder, findsNothing);

        // When — Complete second consecutive line (×1 -> ×2) and inspect mid-animation (100ms)
        await robot.placePieceByTap(2, const Coord(0, 2));
        await tester.pump(const Duration(milliseconds: 100));

        // Then — Upward odometer active with real paintable viewport, color
        // strictly between muted & orange, flame fading in
        expect(streakCarouselFinder, findsOneWidget);
        final carouselSize = tester.getSize(streakCarouselFinder);
        final hiddenValueSize = tester.getSize(
          find.descendant(of: robot.streakBadge, matching: find.text('×2')),
        );
        expect(carouselSize.width, greaterThan(0.0));
        expect(carouselSize.height, greaterThan(0.0));
        expect(
          (carouselSize.height - hiddenValueSize.height).abs(),
          lessThanOrEqualTo(0.5),
        );
        final painter =
            tester.widget<CustomPaint>(streakCarouselFinder).painter!
                as ScoreCarouselPainter;
        expect(painter.frame.isReverse, isFalse);
        expect(painter.frame.reels, hasLength(1));
        expect(painter.frame.reels.single.digits, const <String?>['1', '2']);
        expect(painter.style.color, isNot(uiTokens.streakInactive));
        expect(painter.style.color, isNot(uiTokens.streakActive));

        final midLabel = tester.widget<Text>(
          find.descendant(of: robot.streakBadge, matching: find.text('STREAK')),
        );
        expect(midLabel.style?.color, painter.style.color);

        expect(flameFinder, findsOneWidget);
        final flameOpacity = tester.widget<Opacity>(
          find
              .ancestor(of: flameFinder, matching: find.byType(Opacity))
              .first,
        );
        expect(flameOpacity.opacity, greaterThan(0.0));
        expect(flameOpacity.opacity, lessThan(1.0));

        // HUD row alignment remains intact during roll
        final scoreTop = tester.getTopLeft(robot.scoreValue).dy;
        final bestTop = tester.getTopLeft(robot.bestScoreValue).dy;
        final streakTop = tester.getTopLeft(robot.streakBadge).dy;
        expect((scoreTop - bestTop).abs(), lessThanOrEqualTo(2.0));
        expect((scoreTop - streakTop).abs(), lessThanOrEqualTo(2.0));

        // When — Animation settles
        await tester.pumpAndSettle();

        // Then — Carousel dismissed, full orange color on label & ×2, solid flame icon
        expect(streakCarouselFinder, findsNothing);
        final settledLabel = tester.widget<Text>(
          find.descendant(of: robot.streakBadge, matching: find.text('STREAK')),
        );
        final settledValue = tester.widget<Text>(
          find.descendant(of: robot.streakBadge, matching: find.text('×2')),
        );
        expect(settledLabel.style?.color, uiTokens.streakActive);
        expect(settledValue.style?.color, uiTokens.streakActive);
        expect(flameFinder, findsOneWidget);
        expect(
          find.ancestor(of: flameFinder, matching: find.byType(Opacity)),
          findsNothing,
        );
      },
    );

    testWidgets(
      'should_roll_digits_upward_while_keeping_orange_color_when_streak_increments_beyond_two',
      (tester) async {
        // Given — Standalone AnimatedStreakMetric starting hot at ×2
        final streakNotifier = ValueNotifier<int>(2);
        addTearDown(streakNotifier.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: Center(
                child: ValueListenableBuilder<int>(
                  valueListenable: streakNotifier,
                  builder: (context, streak, _) => AnimatedStreakMetric(
                    key: const Key('hexa_lines_streak_badge'),
                    label: 'Streak',
                    streak: streak,
                    formattedValue: '×$streak',
                  ),
                ),
              ),
            ),
          ),
        );

        final badgeFinder = find.byKey(const Key('hexa_lines_streak_badge'));
        final uiTokens = HexaUiTokens.of(tester.element(badgeFinder));
        final flameFinder = find.byIcon(Icons.local_fire_department_outlined);

        // When — Increment 2 -> 3 and sample at 120ms
        streakNotifier.value = 3;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        // Then — Upward roll active with non-zero viewport while staying solid orange
        expect(streakCarouselFinder, findsOneWidget);
        final midSize = tester.getSize(streakCarouselFinder);
        expect(midSize.width, greaterThan(0.0));
        expect(midSize.height, greaterThan(0.0));
        final painter =
            tester.widget<CustomPaint>(streakCarouselFinder).painter!
                as ScoreCarouselPainter;
        expect(painter.frame.isReverse, isFalse);
        expect(painter.frame.reels.single.digits, const <String?>['2', '3']);
        expect(painter.style.color, uiTokens.streakActive);
        expect(
          tester.widget<Text>(find.text('STREAK')).style?.color,
          uiTokens.streakActive,
        );
        expect(flameFinder, findsOneWidget);
        expect(
          find.ancestor(of: flameFinder, matching: find.byType(Opacity)),
          findsNothing,
        );

        await tester.pumpAndSettle();

        // When — Carry from 9 -> 10
        streakNotifier.value = 9;
        await tester.pumpAndSettle();
        streakNotifier.value = 10;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Then — 2 reels roll upward with non-zero viewport (null->1, 9->0) while staying solid orange
        expect(streakCarouselFinder, findsOneWidget);
        final carrySize = tester.getSize(streakCarouselFinder);
        expect(carrySize.width, greaterThan(0.0));
        expect(carrySize.height, greaterThan(0.0));
        final carryPainter =
            tester.widget<CustomPaint>(streakCarouselFinder).painter!
                as ScoreCarouselPainter;
        expect(carryPainter.frame.isReverse, isFalse);
        expect(carryPainter.frame.reels, hasLength(2));
        expect(carryPainter.frame.reels[0].digits, const <String?>[null, '1']);
        expect(carryPainter.frame.reels[1].digits, const <String?>['9', '0']);
        expect(carryPainter.style.color, uiTokens.streakActive);

        await tester.pumpAndSettle();
        expect(streakCarouselFinder, findsNothing);
        expect(find.text('×10'), findsOneWidget);
      },
    );

    testWidgets(
      'should_reverse_roll_and_transition_back_to_muted_when_streak_resets_during_active_play',
      (tester) async {
        // Given — Hexa Lines game at active streak ×2
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _singleCellLinesUiRegistry(boardRadius: 2),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await _reachStreakOneReadyForTwo(tester, robot);
        await robot.placePieceByTap(2, const Coord(0, 2));
        await tester.pumpAndSettle();

        final uiTokens = HexaUiTokens.of(tester.element(robot.streakBadge));
        final flameFinder = find.descendant(
          of: robot.streakBadge,
          matching: find.byIcon(Icons.local_fire_department_outlined),
        );
        expect(flameFinder, findsOneWidget);

        // When — Non-clearing placement resets streak ×2 -> ×1; sample mid-animation (100ms)
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pump(const Duration(milliseconds: 100));

        // Then — Reverse downward odometer plays with full line-height viewport while cooling back
        expect(streakCarouselFinder, findsOneWidget);
        final reverseSize = tester.getSize(streakCarouselFinder);
        final reverseHiddenSize = tester.getSize(
          find.descendant(of: robot.streakBadge, matching: find.text('×1')),
        );
        expect(reverseSize.width, greaterThan(0.0));
        expect(reverseSize.height, greaterThan(0.0));
        expect(
          (reverseSize.height - reverseHiddenSize.height).abs(),
          lessThanOrEqualTo(0.5),
        );
        final painter =
            tester.widget<CustomPaint>(streakCarouselFinder).painter!
                as ScoreCarouselPainter;
        expect(painter.frame.isReverse, isTrue);
        expect(painter.frame.reels.single.digits, const <String?>['2', '1']);
        expect(painter.style.color, isNot(uiTokens.streakActive));
        expect(painter.style.color, isNot(uiTokens.streakInactive));
        expect(flameFinder, findsOneWidget);
        final flameOpacity = tester.widget<Opacity>(
          find
              .ancestor(of: flameFinder, matching: find.byType(Opacity))
              .first,
        );
        expect(flameOpacity.opacity, greaterThan(0.0));
        expect(flameOpacity.opacity, lessThan(1.0));

        // When — Reverse roll completes
        await tester.pumpAndSettle();

        // Then — Settled muted ×1 without carousel or flame icon
        expect(streakCarouselFinder, findsNothing);
        expect(flameFinder, findsNothing);
        final resetValue = tester.widget<Text>(
          find.descendant(of: robot.streakBadge, matching: find.text('×1')),
        );
        expect(resetValue.style?.color, uiTokens.streakInactive);
      },
    );

    testWidgets(
      'should_reverse_roll_multi_digit_streak_to_one_without_overflow_when_shrinking_from_ten',
      (tester) async {
        // Given — Standalone AnimatedStreakMetric at ×10
        final streakNotifier = ValueNotifier<int>(10);
        addTearDown(streakNotifier.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: Center(
                child: ValueListenableBuilder<int>(
                  valueListenable: streakNotifier,
                  builder: (context, streak, _) => AnimatedStreakMetric(
                    key: const Key('hexa_lines_streak_badge'),
                    label: 'Streak',
                    streak: streak,
                    formattedValue: '×$streak',
                  ),
                ),
              ),
            ),
          ),
        );

        // When — Reset 10 -> 1 and inspect mid-animation
        streakNotifier.value = 1;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // Then — Two reverse reels roll cleanly with full viewport and without layout overflow
        expect(tester.takeException(), isNull);
        expect(streakCarouselFinder, findsOneWidget);
        final shrinkSize = tester.getSize(streakCarouselFinder);
        final shrinkHiddenSize = tester.getSize(find.text('×1'));
        expect(shrinkSize.width, greaterThan(0.0));
        expect(shrinkSize.height, greaterThan(0.0));
        expect(
          (shrinkSize.height - shrinkHiddenSize.height).abs(),
          lessThanOrEqualTo(0.5),
        );
        final painter =
            tester.widget<CustomPaint>(streakCarouselFinder).painter!
                as ScoreCarouselPainter;
        expect(painter.frame.isReverse, isTrue);
        expect(painter.frame.reels, hasLength(2));
        expect(painter.frame.reels[0].digits, const <String?>['1', null]);
        expect(painter.frame.reels[1].digits.last, '1');
        expect(find.text('×1'), findsOneWidget);

        await tester.pumpAndSettle();
        expect(streakCarouselFinder, findsNothing);
        expect(find.text('×1'), findsOneWidget);
      },
    );

    testWidgets(
      'should_snap_immediately_without_animation_when_resuming_saved_session_or_pausing',
      (tester) async {
        // Given — Hexa Lines saved session with active streak ×2
        final savedSessionRepo = FakeSavedSessionRepository();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          uiRegistry: _singleCellLinesUiRegistry(boardRadius: 2),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await _reachStreakOneReadyForTwo(tester, robot);
        await robot.placePieceByTap(2, const Coord(0, 2));
        await tester.pumpAndSettle();

        // Exit to Home and resume saved session
        await robot.tapBackToHome();
        await tester.tap(robot.home.variantCard('hexa_lines'));
        await tester.pumpAndSettle();
        await tester.tap(robot.home.continueButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));

        // Then — Resumed streak ×2 snaps directly to orange with zero carousel
        final uiTokens = HexaUiTokens.of(tester.element(robot.streakBadge));
        expect(streakCarouselFinder, findsNothing);
        expect(
          tester
              .widget<Text>(
                find.descendant(
                  of: robot.streakBadge,
                  matching: find.text('×2'),
                ),
              )
              .style
              ?.color,
          uiTokens.streakActive,
        );
        await tester.pumpAndSettle();

        // When — Trigger reverse roll (×2 -> ×1), then immediately pause mid-animation
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pump(const Duration(milliseconds: 80));
        expect(streakCarouselFinder, findsOneWidget);

        await tester.tap(robot.pauseButton);
        await tester.pump();

        // Then — Pausing snaps immediately without leaving carousel animating
        expect(streakCarouselFinder, findsNothing);
        expect(
          tester
              .widget<Text>(
                find.descendant(
                  of: robot.streakBadge,
                  matching: find.text('×1'),
                ),
              )
              .style
              ?.color,
          uiTokens.streakInactive,
        );

        // When — Resuming from pause
        await tester.tap(robot.pauseResumeButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));

        // Then — Remains snapped cleanly with no replayed carousel
        expect(streakCarouselFinder, findsNothing);
      },
    );

    testWidgets(
      'should_chain_odometer_and_color_transition_smoothly_when_streak_changes_rapidly',
      (tester) async {
        // Given — Standalone AnimatedStreakMetric starting at ×1
        final streakNotifier = ValueNotifier<int>(1);
        addTearDown(streakNotifier.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: Center(
                child: ValueListenableBuilder<int>(
                  valueListenable: streakNotifier,
                  builder: (context, streak, _) => AnimatedStreakMetric(
                    key: const Key('hexa_lines_streak_badge'),
                    label: 'Streak',
                    streak: streak,
                    formattedValue: '×$streak',
                  ),
                ),
              ),
            ),
          ),
        );

        final badgeFinder = find.byKey(const Key('hexa_lines_streak_badge'));
        final uiTokens = HexaUiTokens.of(tester.element(badgeFinder));

        // When — Jump 1 -> 2, sample at 150ms, then jump 2 -> 3 mid-animation
        streakNotifier.value = 2;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(streakCarouselFinder, findsOneWidget);

        streakNotifier.value = 3;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));

        // Then — Continues rolling upward to 3 and stays warm (does not reset back to muted)
        expect(streakCarouselFinder, findsOneWidget);
        final painter =
            tester.widget<CustomPaint>(streakCarouselFinder).painter!
                as ScoreCarouselPainter;
        expect(painter.frame.isReverse, isFalse);
        expect(painter.frame.reels.single.digits.last, '3');
        expect(painter.style.color, isNot(uiTokens.streakInactive));

        await tester.pumpAndSettle();
        expect(streakCarouselFinder, findsNothing);
        expect(
          tester.widget<Text>(find.text('×3')).style?.color,
          uiTokens.streakActive,
        );
      },
    );

    testWidgets(
      'should_skip_streak_animations_when_reduced_motion_is_enabled',
      (tester) async {
        // Given — AnimatedStreakMetric under disableAnimations: true
        final streakNotifier = ValueNotifier<int>(1);
        addTearDown(streakNotifier.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: Scaffold(
                body: Center(
                  child: ValueListenableBuilder<int>(
                    valueListenable: streakNotifier,
                    builder: (context, streak, _) => AnimatedStreakMetric(
                      key: const Key('hexa_lines_streak_badge'),
                      label: 'Streak',
                      streak: streak,
                      formattedValue: '×$streak',
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        final badgeFinder = find.byKey(const Key('hexa_lines_streak_badge'));
        final uiTokens = HexaUiTokens.of(tester.element(badgeFinder));

        // When — Streak activates 1 -> 2
        streakNotifier.value = 2;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // Then — Snaps directly to orange ×2 with zero carousel
        expect(streakCarouselFinder, findsNothing);
        expect(
          tester.widget<Text>(find.text('×2')).style?.color,
          uiTokens.streakActive,
        );

        // When — Streak resets 2 -> 1
        streakNotifier.value = 1;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // Then — Snaps directly to muted ×1 with zero reverse carousel
        expect(streakCarouselFinder, findsNothing);
        expect(
          tester.widget<Text>(find.text('×1')).style?.color,
          uiTokens.streakInactive,
        );
      },
    );

    testWidgets(
      'should_dispose_streak_animation_controller_cleanly_when_navigating_home_mid_animation',
      (tester) async {
        // Given
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: _singleCellLinesUiRegistry(boardRadius: 2),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await _reachStreakOneReadyForTwo(tester, robot);

        // When — Trigger streak ×1 -> ×2 and navigate Home mid-roll
        await robot.placePieceByTap(2, const Coord(0, 2));
        await tester.pump(const Duration(milliseconds: 80));
        expect(streakCarouselFinder, findsOneWidget);

        await robot.tapBackToHome();

        // Then — Clean navigation back with zero exceptions or ticker leaks
        expect(tester.takeException(), isNull);
        expect(robot.gameScreen, findsNothing);
        expect(robot.home.variantCard('hexa_lines'), findsOneWidget);
      },
    );
  });
}
