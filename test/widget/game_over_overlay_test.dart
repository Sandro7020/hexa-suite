import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/infrastructure/ui/game/hexa_lines_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/robots/game_robot.dart';

/// 4-cell Y-shaped piece that fits once at (0, 0) on a radius-1 board (7 cells),
/// completes zero lines, and leaves only 3 empty cells so no remaining 4-cell
/// tray piece can fit (triggering immediate `GameStatus.lost`).
final Piece<HexColor> _radiusOneDefeatPiece = Piece<HexColor>(<Coord, HexColor>{
  const Coord(0, 0): HexColor.red,
  const Coord(1, -1): HexColor.red,
  const Coord(0, 1): HexColor.red,
  const Coord(-1, 0): HexColor.red,
});

VariantUiRegistry _defeatUiRegistry({int boardRadius = 1}) {
  final factory = HexaLinesFactory(
    boardRadius: boardRadius,
    catalog: <Piece<HexColor>>[_radiusOneDefeatPiece],
  );
  return VariantUiRegistry()..register(HexaLinesUiAdapter(factory: factory));
}

void main() {
  group('GameScreen Game Over overlay', () {
    testWidgets(
      'should_display_game_over_overlay_with_new_record_badge_in_english_when_defeat_beats_best_score',
      (tester) async {
        // Given
        final progressRepo = FakeProgressRepository();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const [101]),
          uiRegistry: _defeatUiRegistry(),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // When — Place piece at (0, 0) to trigger immediate defeat with score 4
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pumpAndSettle();

        // Then
        final colors = Theme.of(
          tester.element(robot.gameOverOverlay),
        ).colorScheme;
        expect(robot.gameOverOverlay, findsOneWidget);
        expect(
          find.descendant(
            of: robot.gameOverOverlay,
            matching: find.byIcon(Icons.flag_rounded),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.gameOverOverlay,
            matching: find.text('Game Over'),
          ),
          findsOneWidget,
        );
        expect(robot.gameOverTitle, findsOneWidget);
        expect(robot.newRecordBadge, findsOneWidget);
        expect(find.text('New Record!'), findsOneWidget);
        expect(
          find.descendant(
            of: robot.gameOverFinalScore,
            matching: find.text('FINAL SCORE'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.gameOverFinalScore,
            matching: find.text('4'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.gameOverBestScore,
            matching: find.text('BEST SCORE'),
          ),
          findsOneWidget,
        );
        final bestValueFinder = find.descendant(
          of: robot.gameOverBestScore,
          matching: find.text('4'),
        );
        expect(bestValueFinder, findsOneWidget);
        expect(tester.widget<Text>(bestValueFinder).style?.color, colors.primary);
        expect(find.text('Play Again'), findsOneWidget);
        expect(find.text('Home'), findsOneWidget);
        for (final finder in [robot.playAgainButton, robot.overlayHomeButton]) {
          final button = tester.widget<ButtonStyleButton>(finder);
          expect(
            button.style?.shape?.resolve(<WidgetState>{}),
            isA<RoundedRectangleBorder>(),
          );
        }
        expect(robot.warningBanner, findsNothing);
        expect(progressRepo.snapshot['hexa_lines']!.bestScore, 4);
      },
    );

    testWidgets(
      'should_display_spanish_game_over_overlay_and_hide_new_record_when_score_below_prior_best',
      (tester) async {
        // Given — Stored best score 250 > defeat score 4
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'hexa_lines': Progress.highScore('hexa_lines', 250),
          },
        );
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const [202]),
          uiRegistry: _defeatUiRegistry(),
          locale: const Locale('es'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // When
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pumpAndSettle();

        // Then — Spanish labels shown, prior best 250 preserved, no New Record badge
        expect(robot.gameOverOverlay, findsOneWidget);
        expect(
          find.descendant(
            of: robot.gameOverOverlay,
            matching: find.text('Fin de la partida'),
          ),
          findsOneWidget,
        );
        expect(robot.gameOverTitle, findsOneWidget);
        expect(robot.newRecordBadge, findsNothing);
        expect(
          find.descendant(
            of: robot.gameOverFinalScore,
            matching: find.text('PUNTUACIÓN FINAL'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.gameOverFinalScore,
            matching: find.text('4'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.gameOverBestScore,
            matching: find.text('MEJOR PUNTUACIÓN'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.gameOverBestScore,
            matching: find.text('250'),
          ),
          findsOneWidget,
        );
        expect(find.text('Jugar de nuevo'), findsOneWidget);
        expect(find.text('Inicio'), findsOneWidget);
        expect(progressRepo.snapshot['hexa_lines']!.bestScore, 250);
      },
    );

    testWidgets(
      'should_display_spanish_new_record_badge_when_defeat_beats_best_score_in_es_locale',
      (tester) async {
        // Given
        final progressRepo = FakeProgressRepository();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const [205]),
          uiRegistry: _defeatUiRegistry(),
          locale: const Locale('es'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // When
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pumpAndSettle();

        // Then
        expect(robot.gameOverOverlay, findsOneWidget);
        expect(robot.newRecordBadge, findsOneWidget);
        expect(find.text('¡Nuevo récord!'), findsOneWidget);
      },
    );

    testWidgets(
      'should_start_clean_session_with_zero_score_refreshed_best_and_new_tray_when_play_again_tapped',
      (tester) async {
        // Given
        final progressRepo = FakeProgressRepository();
        final seedGenerator = FakeSeedGenerator(const [301, 302]);
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: progressRepo,
          seedGenerator: seedGenerator,
          uiRegistry: _defeatUiRegistry(),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pumpAndSettle();
        expect(robot.gameOverOverlay, findsOneWidget);

        // When
        await robot.tapPlayAgain();

        // Then — Overlay dismissed, score reset to 0, best refreshed to 4, board empty, 3 pieces dealt
        expect(robot.gameOverOverlay, findsNothing);
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('0')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: robot.bestScoreValue, matching: find.text('4')),
          findsOneWidget,
        );
        expect(robot.readHexBoard().cellColors, isEmpty);
        for (var i = 0; i < 3; i++) {
          expect(robot.trayPiecePreview(i), findsOneWidget);
        }
        expect(seedGenerator.callCount, 2);
      },
    );

    testWidgets(
      'should_return_to_home_and_refresh_displayed_best_score_when_overlay_home_tapped',
      (tester) async {
        // Given — Start from Home with no prior record
        final progressRepo = FakeProgressRepository();
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const [401]),
          uiRegistry: _defeatUiRegistry(),
          locale: const Locale('en'),
        );
        final linesCard = robot.home.variantCard('hexa_lines');
        expect(
          find.descendant(of: linesCard, matching: find.text('No record yet')),
          findsOneWidget,
        );

        await robot.openVariantFromHome('hexa_lines');
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pumpAndSettle();
        expect(robot.gameOverOverlay, findsOneWidget);

        // When — Tap Home on the Game Over overlay
        await robot.tapOverlayHome();

        // Then — Back on HomeScreen with refreshed Best score: 4 on the variant card
        expect(robot.gameScreen, findsNothing);
        expect(linesCard, findsOneWidget);
        expect(
          find.descendant(of: linesCard, matching: find.text('Best score: 4')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: linesCard, matching: find.text('No record yet')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'should_show_non_blocking_warning_and_keep_game_over_overlay_when_progress_save_fails',
      (tester) async {
        // Given
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'hexa_lines': Progress.highScore('hexa_lines', 2),
          },
          writeError: StateError('disk full'),
        );
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const [501]),
          uiRegistry: _defeatUiRegistry(),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // When
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pumpAndSettle();

        // Then — Both warning banner and Game Over overlay remain visible without data loss
        expect(robot.warningBanner, findsOneWidget);
        expect(
          find.text(
            'Could not save your progress. Your final score is shown below.',
          ),
          findsOneWidget,
        );
        expect(robot.gameOverOverlay, findsOneWidget);
        expect(
          find.descendant(
            of: robot.gameOverFinalScore,
            matching: find.text('4'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.gameOverBestScore,
            matching: find.text('2'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_display_localized_victory_overlay_when_variant_reaches_won_status',
      (tester) async {
        // Given — Generic stub adapter simulating a future variant winning
        final uiRegistry = VariantUiRegistry()
          ..register(_InstantVictoryUiAdapter());
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          uiRegistry: uiRegistry,
          locale: const Locale('en'),
        );

        // When
        await robot.openVariantFromHome('hexa_lines');

        // Then
        expect(robot.gameOverOverlay, findsOneWidget);
        expect(
          find.descendant(
            of: robot.gameOverOverlay,
            matching: find.byIcon(Icons.emoji_events_rounded),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.gameOverOverlay,
            matching: find.text('Victory!'),
          ),
          findsOneWidget,
        );
        expect(robot.newRecordBadge, findsOneWidget);
        expect(robot.keepGoingButton, findsNothing);
        expect(robot.pauseButton, findsNothing);
        expect(
          find.descendant(
            of: robot.gameOverFinalScore,
            matching: find.text('500'),
          ),
          findsOneWidget,
        );
      },
    );
  });
}

final class _InstantVictoryController implements IGameSessionController {
  final List<GameSessionStateListener> _listeners =
      <GameSessionStateListener>[];
  GameViewState<Object?> _state = GameViewState<Object?>(
    gameId: HexaLinesFactory.defaultGameId,
    isLoading: true,
  );

  @override
  GameViewState<Object?> get state => _state;

  @override
  void addListener(GameSessionStateListener listener) =>
      _listeners.add(listener);

  @override
  void removeListener(GameSessionStateListener listener) =>
      _listeners.remove(listener);

  @override
  Future<void> start({bool resume = false, IGameConfig? config}) async {
    _state = GameViewState<Object?>(
      gameId: HexaLinesFactory.defaultGameId,
      score: 500,
      bestScore: 500,
      isNewBest: true,
      moveCount: 5,
      status: GameStatus.won,
      boardView: const Object(),
    );
    for (final listener in List<GameSessionStateListener>.of(_listeners)) {
      listener(_state);
    }
  }

  @override
  Future<void> playAgain() => start(resume: false);

  @override
  Future<void> undo() async {}

  @override
  Future<void> redo() async {}

  @override
  Future<void> continuePlay() async {}

  @override
  Future<void> discardSavedSession() async {}

  @override
  Future<bool> startNextLevel() async => false;

  @override
  void refreshElapsed() {}

  @override
  void pause() {}

  @override
  void resume() {}

  @override
  void completeResolution() {}

  @override
  void dispose() => _listeners.clear();
}

final class _InstantVictoryUiAdapter extends IVariantUiAdapter {
  @override
  String get gameId => HexaLinesFactory.defaultGameId;

  @override
  String localizedTitle(AppLocalizations l10n) => l10n.variantHexaLinesTitle;

  @override
  String localizedDescription(AppLocalizations l10n) =>
      l10n.variantHexaLinesDescription;

  @override
  IGameSessionController createController(WidgetRef ref) =>
      _InstantVictoryController();

  @override
  Widget buildPlayArea(
    BuildContext context,
    IGameSessionController controller,
    GameViewState<Object?> state, {
    Widget? actionBar,
  }) => actionBar ?? const SizedBox.expand();
}
