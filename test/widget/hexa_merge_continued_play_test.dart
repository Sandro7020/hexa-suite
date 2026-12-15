import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:hexa/infrastructure/ui/game/hexa_merge_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/builders/saved_merge_session_builder.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/robots/game_robot.dart';

void main() {
  Future<({GameRobot robot, FakeSavedSessionRepository savedSessionRepo})>
  pumpNearVictoryMerge(
    WidgetTester tester, {
    required Locale locale,
    int boardRadius = 2,
    int targetValue = 8,
    Map<Coord, Tile>? cells,
  }) async {
    final factory = HexaMergeFactory(
      boardRadius: boardRadius,
      targetTile: Tile(targetValue),
      fourSpawnPercent: 0,
    );
    final registry = GameVariantRegistry()..register(factory);
    final uiRegistry = VariantUiRegistry()
      ..register(HexaMergeUiAdapter(factory: factory));
    final savedSessionRepo = FakeSavedSessionRepository();
    await savedSessionRepo.save<MergeState<Tile>>(
      buildSavedMergeSession(
        boardRadius: boardRadius,
        target: Tile(targetValue),
        cells:
            cells ??
            <Coord, Tile>{
              const Coord(-1, 0): Tile(targetValue ~/ 2),
              const Coord(0, 0): Tile(targetValue ~/ 2),
            },
        score: 4,
        moveCount: 2,
      ),
    );
    final robot = GameRobot(tester);
    await robot.pumpApp(
      progressRepository: FakeProgressRepository(),
      savedSessionRepository: savedSessionRepo,
      seedGenerator: FakeSeedGenerator(const [15, 16]),
      registry: registry,
      uiRegistry: uiRegistry,
      locale: locale,
    );
    await robot.home.tapVariant('hexa_merge');
    await robot.home.tapContinue();
    return (robot: robot, savedSessionRepo: savedSessionRepo);
  }

  group('Hexa Merge Continued Play UI', () {
    testWidgets(
      'should_show_primary_keep_going_button_resume_play_and_switch_hud_to_live_highest_tile_in_english_when_tapped',
      (tester) async {
        // Given — Near-victory Hexa Merge session in English with target 8
        final (:robot, savedSessionRepo: _) = await pumpNearVictoryMerge(
          tester,
          locale: const Locale('en'),
          targetValue: 8,
          cells: <Coord, Tile>{
            const Coord(-1, 0): Tile(4),
            const Coord(0, 0): Tile(4),
            const Coord(0, -1): Tile(8),
          },
        );
        expect(
          find.descendant(
            of: robot.targetTileBadge,
            matching: find.text('TARGET'),
          ),
          findsOneWidget,
        );

        // When — Slide East to merge 4 + 4 -> 8 (reaches Target Tile)
        await robot.tapDirection(HexDirection.e);

        // Then — Victory modal shows primary Keep going button alongside secondary Play Again & Home
        expect(robot.gameOverOverlay, findsOneWidget);
        expect(robot.keepGoingButton, findsOneWidget);
        expect(
          tester.widget(robot.keepGoingButton),
          isA<FilledButton>(),
        );
        expect(find.text('Keep going'), findsOneWidget);
        expect(robot.playAgainButton, findsOneWidget);
        expect(
          tester.widget(robot.playAgainButton),
          isA<OutlinedButton>(),
        );
        expect(robot.overlayHomeButton, findsOneWidget);
        expect(
          tester.widget(robot.overlayHomeButton),
          isA<OutlinedButton>(),
        );

        // When — Tap Keep going
        await robot.tapKeepGoing();

        // Then — Overlay dismissed, undo cleared, pad active, HUD switched to live Highest tile
        expect(robot.gameOverOverlay, findsNothing);
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);
        expect(
          tester
              .widget<IconButton>(robot.directionButton(HexDirection.w))
              .onPressed,
          isNotNull,
        );
        expect(
          find.descendant(
            of: robot.targetTileBadge,
            matching: find.text('HIGHEST'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.targetTileBadge,
            matching: find.text('8'),
          ),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('Highest tile: 8'), findsOneWidget);

        // When — Slide South-West / West / South-East to keep playing & merge 8 + 8 -> 16
        await robot.tapDirection(HexDirection.se);

        // Then — No second Victory overlay, undo works again, live highest tile updates to 16
        expect(robot.gameOverOverlay, findsNothing);
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNotNull);
        expect(
          find.descendant(
            of: robot.targetTileBadge,
            matching: find.text('HIGHEST'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.targetTileBadge,
            matching: find.text('16'),
          ),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('Highest tile: 16'), findsOneWidget);
      },
    );

    testWidgets(
      'should_localize_keep_going_button_and_highest_tile_hud_in_spanish_when_es_locale_active',
      (tester) async {
        // Given — Near-victory Hexa Merge session in Spanish with target 8
        final (:robot, savedSessionRepo: _) = await pumpNearVictoryMerge(
          tester,
          locale: const Locale('es'),
          targetValue: 8,
        );

        // When — Reach victory
        await robot.tapDirection(HexDirection.e);

        // Then — Spanish Keep going button shown
        expect(robot.keepGoingButton, findsOneWidget);
        expect(find.text('Seguir jugando'), findsOneWidget);

        // When — Tap Keep going
        await robot.tapKeepGoing();

        // Then — Spanish HUD switches to MÁXIMA + localized semantics
        expect(robot.gameOverOverlay, findsNothing);
        expect(
          find.descendant(
            of: robot.targetTileBadge,
            matching: find.text('MÁXIMA'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.targetTileBadge,
            matching: find.text('8'),
          ),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('Ficha máxima: 8'), findsOneWidget);
      },
    );
  });
}
