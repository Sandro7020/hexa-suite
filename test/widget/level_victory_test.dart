import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/ui/game/game_screen.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_clock.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fixtures/fit_level_document.dart';
import '../_support/robots/game_robot.dart';
import '../_support/robots/hexa_fit_robot.dart';

// Fixture levels fit_1…N: Par 3 moves in 30 seconds; solution domino #0 at
// (0,0), monomino #1 at (0,1).

/// Bundled catalog that lists every level but can no longer load
/// [unloadableLevelId] (e.g. a corrupt download).
final class _UnloadableLevelCatalog implements ILevelCatalogRepository {
  final ILevelCatalogRepository inner;
  final String unloadableLevelId;

  _UnloadableLevelCatalog(this.inner, this.unloadableLevelId);

  @override
  Future<List<LevelSummary>> listLevels(String gameId) =>
      inner.listLevels(gameId);

  @override
  Future<IGameConfig?> findLevel(String gameId, String levelId) async =>
      levelId == unloadableLevelId ? null : inner.findLevel(gameId, levelId);
}

Future<HexaFitRobot> _openLevel(
  WidgetTester tester, {
  required FakeClock clock,
  String levelId = 'fit_1',
  int levelCount = 3,
  String? levelDocument,
  FakeProgressRepository? progress,
  String? unloadableLevelId,
  Locale locale = const Locale('en'),
}) async {
  final robot = HexaFitRobot(tester);
  await robot.home.pumpApp(
    progressRepository: progress ?? FakeProgressRepository(),
    levelDocument: levelDocument ?? numberedFitLevelDocument(levelCount),
    wrapLevelCatalog: unloadableLevelId == null
        ? null
        : (bundled) => _UnloadableLevelCatalog(bundled, unloadableLevelId),
    clock: clock,
    locale: locale,
  );
  await robot.openLevel(levelId);
  return robot;
}

/// Lets the HUD clock tick after the fake clock moved on.
Future<void> _tick(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 1));
}

/// Progress where level 1 of the fixture catalog is completed with 3 stars.
FakeProgressRepository _levelOneCompleted() => FakeProgressRepository(
  initial: {
    'hexa_fit': Progress(
      gameId: 'hexa_fit',
      bestScore: 3,
      levelRecords: const {
        'fit_1': LevelRecord(
          stars: 3,
          bestScore: 3,
          bestMoves: 2,
          bestElapsed: Duration.zero,
        ),
      },
    ),
  },
);

/// Wins level 1 within both pars after five seconds.
Future<HexaFitRobot> _winLevelOne(
  WidgetTester tester, {
  FakeClock? clock,
  FakeProgressRepository? progress,
  String? unloadableLevelId,
}) async {
  final effectiveClock = clock ?? FakeClock();
  final robot = await _openLevel(
    tester,
    clock: effectiveClock,
    progress: progress,
    unloadableLevelId: unloadableLevelId,
  );
  effectiveClock.advance(const Duration(seconds: 5));
  await robot.solveFixtureLevel();
  return robot;
}

void main() {
  group('Level HUD', () {
    testWidgets(
      'should_show_level_number_and_time_and_moves_against_par_when_a_level_starts',
      (tester) async {
        // Given
        final clock = FakeClock();

        // When
        final robot = await _openLevel(tester, clock: clock);

        // Then — Discrete Level 1 subtitle in AppBar, compact Par HUD, and 3 live filled stars
        final error = Theme.of(tester.element(robot.hudTime)).colorScheme.error;
        expect(robot.textOf(robot.hudLevel), 'Level 1');
        expect(
          find.descendant(of: find.byType(AppBar), matching: robot.hudLevel),
          findsOneWidget,
        );
        expect(find.byKey(const Key('game_hud_level')), findsNothing);
        expect(robot.textOf(robot.hudTime), '00:00 / 00:30');
        expect(robot.textOf(robot.hudMoves), '0 / 3');
        expect(robot.colorOf(robot.hudTime), isNot(error));
        expect(robot.colorOf(robot.hudMoves), isNot(error));
        expect(robot.hudFilledStars, findsNWidgets(3));
        expect(robot.hudOutlinedStars, findsNothing);
        expect(
          find.bySemanticsLabel('3 of 3 stars remaining'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_keep_normal_color_no_plus_and_three_stars_when_time_and_moves_equal_par_exactly',
      (tester) async {
        // Given — Par is 30 seconds and 3 moves
        final clock = FakeClock();
        final robot = await _openLevel(tester, clock: clock);

        // When — Reach exact Par boundary (30s and 3 moves: select then 3 rotations)
        clock.advance(const Duration(seconds: 30));
        await _tick(tester);
        await robot.tapPoolPiece(1); // select
        for (var i = 0; i < 3; i++) {
          await robot.tapPoolPiece(1);
        }

        // Then — Strict `>` rule: exact Par keeps `/ par`, normal color, and 3 stars
        final error = Theme.of(tester.element(robot.hudTime)).colorScheme.error;
        expect(robot.textOf(robot.hudTime), '00:30 / 00:30');
        expect(robot.textOf(robot.hudMoves), '3 / 3');
        expect(robot.colorOf(robot.hudTime), isNot(error));
        expect(robot.colorOf(robot.hudMoves), isNot(error));
        expect(robot.hudFilledStars, findsNWidgets(3));
        expect(robot.hudOutlinedStars, findsNothing);
      },
    );

    testWidgets(
      'should_cap_time_with_plus_in_error_color_and_drop_one_star_when_elapsed_time_exceeds_par_time',
      (tester) async {
        // Given
        final clock = FakeClock();
        final robot = await _openLevel(tester, clock: clock);

        // When
        clock.advance(const Duration(seconds: 42));
        await _tick(tester);

        // Then — HUD caps at `00:30+` in error color without `/ par`, stars drop 3 -> 2
        final error = Theme.of(tester.element(robot.hudTime)).colorScheme.error;
        expect(robot.textOf(robot.hudTime), '00:30+');
        expect(robot.colorOf(robot.hudTime), error);
        expect(robot.colorOf(robot.hudMoves), isNot(error));
        expect(robot.hudFilledStars, findsNWidgets(2));
        expect(robot.hudOutlinedStars, findsNWidgets(1));
        expect(
          find.bySemanticsLabel('2 of 3 stars remaining'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_cap_moves_with_plus_drop_stars_and_rewind_live_when_undo_and_redo_are_tapped',
      (tester) async {
        // Given
        final clock = FakeClock();
        final robot = await _openLevel(tester, clock: clock);
        final undo = find.byKey(const Key('game_undo_button'));
        final redo = find.byKey(const Key('game_redo_button'));

        // When — four rotations against a Par of 3 moves (and over par time too)
        clock.advance(const Duration(seconds: 42));
        await _tick(tester);
        await robot.tapPoolPiece(1); // select
        for (var i = 0; i < 4; i++) {
          await robot.tapPoolPiece(1);
        }

        // Then — Both capped with `+` in error color, stars clamped at minimum 1
        final error = Theme.of(
          tester.element(robot.hudMoves),
        ).colorScheme.error;
        expect(robot.textOf(robot.hudTime), '00:30+');
        expect(robot.textOf(robot.hudMoves), '3+');
        expect(robot.colorOf(robot.hudMoves), error);
        expect(robot.hudFilledStars, findsNWidgets(1));
        expect(robot.hudOutlinedStars, findsNWidgets(2));

        // When — Undo 1 move (4 -> 3 moves, back to exact Par moves)
        await robot.tapAndSettle(undo);

        // Then — Moves revert to `3 / 3` in normal color and stars rebound 1 -> 2
        expect(robot.textOf(robot.hudMoves), '3 / 3');
        expect(robot.colorOf(robot.hudMoves), isNot(error));
        expect(robot.hudFilledStars, findsNWidgets(2));
        expect(robot.hudOutlinedStars, findsNWidgets(1));

        // When — Redo 1 move (3 -> 4 moves)
        await robot.tapAndSettle(redo);

        // Then — Moves return to `3+` in error color and stars drop 2 -> 1
        expect(robot.textOf(robot.hudMoves), '3+');
        expect(robot.colorOf(robot.hudMoves), error);
        expect(robot.hudFilledStars, findsNWidgets(1));
        expect(robot.hudOutlinedStars, findsNWidgets(2));
      },
    );

    testWidgets(
      'should_hide_dynamic_stars_when_level_defines_no_par_goals',
      (tester) async {
        // Given — A level session whose GameLevelView defines neither parTime nor parMoves
        final registry = GameVariantRegistry()
          ..register(const _NoParStubVariant());
        final uiRegistry = VariantUiRegistry()
          ..register(const _NoParStubUiAdapter());
        final game = GameRobot(tester);
        await game.pumpApp(
          progressRepository: FakeProgressRepository(),
          registry: registry,
          uiRegistry: uiRegistry,
          locale: const Locale('en'),
        );

        // When
        await game.openVariantFromHome('no_par_stub');

        // Then — Live Time and Moves appear without `/ par` and the star row is hidden
        final fit = HexaFitRobot(tester);
        expect(fit.textOf(fit.hudLevel), 'Level 1');
        expect(fit.textOf(fit.hudTime), '00:12');
        expect(fit.textOf(fit.hudMoves), '2');
        expect(fit.hudStars, findsNothing);
      },
    );
  });

  group('Level victory screen', () {
    testWidgets(
      'should_show_three_stars_par_results_a_new_record_and_all_level_actions_when_level_is_won_within_par',
      (tester) async {
        // Given
        final clock = FakeClock();
        final robot = await _openLevel(tester, clock: clock);
        clock.advance(const Duration(seconds: 5));

        // When
        await robot.solveFixtureLevel();

        // Then
        final colors = Theme.of(tester.element(robot.resultOverlay)).colorScheme;
        expect(robot.resultOverlay, findsOneWidget);
        expect(
          find.descendant(
            of: robot.resultOverlay,
            matching: find.byIcon(Icons.emoji_events_rounded),
          ),
          findsOneWidget,
        );
        expect(robot.resultFilledStars, findsNWidgets(3));
        expect(
          find.descendant(
            of: robot.resultOverlay,
            matching: find.text('TIME TAKEN'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.resultOverlay,
            matching: find.text('MOVES MADE'),
          ),
          findsOneWidget,
        );
        expect(robot.textOf(robot.resultTime), '00:05');
        expect(robot.textOf(robot.resultMoves), '2');
        expect(robot.colorOf(robot.resultTime), isNot(colors.error));
        expect(robot.colorOf(robot.resultMoves), isNot(colors.error));
        expect(robot.resultNewRecordBadge, findsOneWidget);
        expect(robot.resultAllLevelsCompleted, findsNothing);
        expect(robot.nextLevelButton, findsOneWidget);
        expect(robot.retryButton, findsOneWidget);
        expect(robot.levelsButton, findsOneWidget);
        expect(
          find.byKey(const Key('game_over_keep_going_button')),
          findsNothing,
        );

        // Next level primary button sits above side-by-side Retry & Levels
        final nextRect = tester.getRect(robot.nextLevelButton);
        final retryRect = tester.getRect(robot.retryButton);
        final levelsRect = tester.getRect(robot.levelsButton);
        expect(nextRect.bottom, lessThan(retryRect.top));
        expect(retryRect.top, closeTo(levelsRect.top, 1.0));
        expect(retryRect.right, lessThan(levelsRect.left));

        // All modal action buttons use rounded rectangles (not pills)
        for (final finder in [
          robot.nextLevelButton,
          robot.retryButton,
          robot.levelsButton,
        ]) {
          final button = tester.widget<ButtonStyleButton>(finder);
          expect(
            button.style?.shape?.resolve(<WidgetState>{}),
            isA<RoundedRectangleBorder>(),
          );
        }
      },
    );

    testWidgets(
      'should_open_the_following_level_in_a_playable_state_when_next_level_is_tapped',
      (tester) async {
        // Given
        final robot = await _winLevelOne(tester);

        // When
        await robot.tapAndSettle(robot.nextLevelButton);

        // Then
        expect(robot.resultOverlay, findsNothing);
        expect(robot.textOf(robot.hudLevel), 'Level 2');
        expect(robot.textOf(robot.hudTime), '00:00 / 00:30');
        expect(robot.textOf(robot.hudMoves), '0 / 3');
        expect(robot.poolPiece(0), findsOneWidget);
        expect(robot.poolPiece(1), findsOneWidget);
      },
    );

    testWidgets(
      'should_restart_the_same_level_at_zero_when_retry_is_tapped',
      (tester) async {
        // Given
        final robot = await _winLevelOne(tester);

        // When
        await robot.tapAndSettle(robot.retryButton);

        // Then
        expect(robot.resultOverlay, findsNothing);
        expect(robot.textOf(robot.hudLevel), 'Level 1');
        expect(robot.textOf(robot.hudTime), '00:00 / 00:30');
        expect(robot.textOf(robot.hudMoves), '0 / 3');
        expect(robot.poolPiece(0), findsOneWidget);
        expect(robot.poolPiece(1), findsOneWidget);
      },
    );

    testWidgets(
      'should_show_one_star_without_a_new_record_and_keep_the_best_stars_when_a_worse_retry_is_won',
      (tester) async {
        // Given — a 3-star win, then Retry
        final clock = FakeClock();
        final progress = FakeProgressRepository();
        final robot = await _winLevelOne(
          tester,
          clock: clock,
          progress: progress,
        );
        await robot.tapAndSettle(robot.retryButton);

        // When — 2 extra rotations (select then 2 taps) and over par time
        await robot.tapPoolPiece(1);
        await robot.tapPoolPiece(1);
        await robot.tapPoolPiece(1);
        clock.advance(const Duration(minutes: 1));
        await robot.solveFixtureLevel();

        // Then — Victory overlay shows actual time and moves without `/ par`, highlighted in error color when over par
        final error = Theme.of(
          tester.element(robot.resultTime),
        ).colorScheme.error;
        expect(robot.resultFilledStars, findsOneWidget);
        expect(robot.textOf(robot.resultTime), '01:00');
        expect(robot.textOf(robot.resultMoves), '4');
        expect(robot.colorOf(robot.resultTime), error);
        expect(robot.colorOf(robot.resultMoves), error);
        expect(robot.resultNewRecordBadge, findsNothing);
        expect(progress.snapshot['hexa_fit']!.levelRecords['fit_1']!.stars, 3);
      },
    );

    testWidgets(
      'should_hide_next_level_and_say_all_levels_are_completed_when_the_last_level_is_won',
      (tester) async {
        // Given — level 1 of 2 completed, so level 2 is available
        final robot = await _openLevel(
          tester,
          clock: FakeClock(),
          levelId: 'fit_2',
          levelCount: 2,
          progress: _levelOneCompleted(),
          locale: const Locale('es'),
        );

        // When
        await robot.solveFixtureLevel();

        // Then
        expect(robot.nextLevelButton, findsNothing);
        expect(
          find.descendant(
            of: robot.resultOverlay,
            matching: find.text('TIEMPO'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.resultOverlay,
            matching: find.text('MOVIMIENTOS'),
          ),
          findsOneWidget,
        );
        expect(robot.resultAllLevelsCompleted, findsOneWidget);
        expect(find.text('¡Completaste todos los niveles!'), findsOneWidget);
        expect(robot.retryButton, findsOneWidget);
        expect(robot.levelsButton, findsOneWidget);
        expect(tester.widget(robot.retryButton), isA<FilledButton>());
        expect(tester.widget(robot.levelsButton), isA<OutlinedButton>());
        expect(
          tester.getRect(robot.retryButton).bottom,
          lessThan(tester.getRect(robot.levelsButton).top),
        );
      },
    );

    testWidgets(
      'should_return_to_the_level_list_with_the_level_completed_when_levels_is_tapped',
      (tester) async {
        // Given
        final robot = await _winLevelOne(tester);

        // When
        await robot.tapAndSettle(robot.levelsButton);

        // Then
        expect(find.byType(GameScreen), findsNothing);
        expect(robot.home.levelList, findsOneWidget);
        expect(
          robot.home.levelStatus('fit_1', LevelStatus.completed),
          findsOneWidget,
        );
        expect(
          robot.home.levelStatus('fit_2', LevelStatus.available),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_return_to_the_level_list_with_an_error_when_the_next_level_cannot_be_loaded',
      (tester) async {
        // Given — level 1 won, but level 2 cannot be loaded
        final robot = await _winLevelOne(tester, unloadableLevelId: 'fit_2');

        // When
        await robot.tapAndSettle(robot.nextLevelButton);

        // Then
        expect(find.byType(GameScreen), findsNothing);
        expect(robot.home.levelList, findsOneWidget);
        expect(
          find.text('The next level could not be loaded.'),
          findsOneWidget,
        );
      },
    );
  });
}

final class _NoParStubVariant implements IGameVariant {
  const _NoParStubVariant();

  @override
  String get gameId => 'no_par_stub';

  @override
  GameMode get mode => GameMode.endless;
}

final class _NoParStubSessionController implements IGameSessionController {
  @override
  GameViewState<Object?> get state => GameViewState<Object?>(
    gameId: 'no_par_stub',
    moveCount: 2,
    elapsed: const Duration(seconds: 12),
    level: const GameLevelView(levelId: 'no_par_1', order: 1),
    boardView: const Object(),
  );

  @override
  void addListener(GameSessionStateListener listener) {}

  @override
  void removeListener(GameSessionStateListener listener) {}

  @override
  Future<void> start({bool resume = false, IGameConfig? config}) async {}

  @override
  Future<void> playAgain() async {}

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
  void dispose() {}
}

final class _NoParStubUiAdapter extends IVariantUiAdapter {
  const _NoParStubUiAdapter();

  @override
  String get gameId => 'no_par_stub';

  @override
  String localizedTitle(AppLocalizations l10n) => 'No Par Stub';

  @override
  String localizedDescription(AppLocalizations l10n) => 'Stub without par.';

  @override
  IGameSessionController createController(WidgetRef ref) =>
      _NoParStubSessionController();

  @override
  Widget buildPlayArea(
    BuildContext context,
    IGameSessionController controller,
    GameViewState<Object?> state, {
    Widget? actionBar,
  }) => actionBar ?? const SizedBox.shrink();
}
