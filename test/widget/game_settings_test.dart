import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/game/hexa_lines_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/builders/board_builder.dart';
import '../_support/builders/saved_merge_session_builder.dart';
import '../_support/fakes/fake_cell.dart';
import '../_support/fakes/fake_clock.dart';
import '../_support/fakes/fake_move.dart';
import '../_support/fakes/fake_preferences_repository.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/fakes/fake_state.dart';
import '../_support/fakes/stub_rules.dart';
import '../_support/fixtures/fit_level_document.dart';
import '../_support/robots/game_robot.dart';
import '../_support/robots/hexa_fit_robot.dart';
import '../_support/robots/settings_robot.dart';
import '../_support/scenarios/engine_scenario.dart';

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
  group('GameScreen Settings integration & auto-pause', () {
    testWidgets(
      'should_retain_hexa_lines_session_and_apply_theme_and_language_immediately_when_settings_opened_mid_game',
      (tester) async {
        // Given
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(
            theme: ThemePreference.light,
            locale: LocalePreference.en,
          ),
        );
        final game = GameRobot(tester);
        final settings = SettingsRobot(tester);

        await game.pumpApp(
          progressRepository: FakeProgressRepository(),
          preferencesRepository: prefsRepo,
          uiRegistry: _singleCellUiRegistry(boardRadius: 4),
        );
        await game.openVariantFromHome('hexa_lines');
        await game.placePieceByTap(0, const Coord(0, 0));

        expect(game.settingsButton, findsOneWidget);
        expect(find.text('SCORE'), findsOneWidget);
        expect(find.text('BEST'), findsOneWidget);
        expect(find.text('STREAK'), findsOneWidget);
        expect(find.text('Pieces'), findsOneWidget);
        expect(
          find.descendant(of: game.scoreValue, matching: find.text('1')),
          findsOneWidget,
        );
        expect(
          settings.currentBrightness(game.gameScreen),
          equals(Brightness.light),
        );

        // When — Open Settings mid-game, switch to Dark theme and Español, and return
        await game.tapSettings();
        expect(settings.settingsScreen, findsOneWidget);
        await settings.selectThemeLabel('Dark');
        await settings.selectLanguageLabel('Español');
        await settings.tapBack();

        // Then — GameScreen updates theme and localization immediately with board & score intact
        expect(settings.settingsScreen, findsNothing);
        expect(game.gameScreen, findsOneWidget);
        expect(
          settings.currentBrightness(game.gameScreen),
          equals(Brightness.dark),
        );
        expect(
          settings.currentLocale(game.gameScreen),
          equals(const Locale('es')),
        );
        expect(find.text('PUNTUACIÓN'), findsOneWidget);
        expect(find.text('MEJOR'), findsOneWidget);
        expect(find.text('RACHA'), findsOneWidget);
        expect(find.text('Piezas'), findsOneWidget);
        expect(
          find.descendant(of: game.scoreValue, matching: find.text('1')),
          findsOneWidget,
        );
        expect(
          game.readHexBoard().cellColors.containsKey(const Coord(0, 0)),
          isTrue,
        );
        expect(game.trayPiecePreview(0), findsNothing);
        expect(game.trayPiecePreview(1), findsOneWidget);
        expect(game.trayPiecePreview(2), findsOneWidget);

        // When — Continue playing after returning from Settings (proving session resumed)
        await game.placePieceByTap(1, const Coord(1, 0));

        // Then
        expect(
          find.descendant(of: game.scoreValue, matching: find.text('2')),
          findsOneWidget,
        );
        expect(game.readHexBoard().cellColors.length, 2);

        // When — Re-open Settings, switch back to Claro and English, and return
        await game.tapSettings();
        await settings.selectThemeLabel('Claro');
        await settings.selectLanguageLabel('English');
        await settings.tapBack();

        // Then — GameScreen reverts to Light & English while still keeping score 2 and both cells
        expect(
          settings.currentBrightness(game.gameScreen),
          equals(Brightness.light),
        );
        expect(
          settings.currentLocale(game.gameScreen),
          equals(const Locale('en')),
        );
        expect(find.text('SCORE'), findsOneWidget);
        expect(
          find.descendant(of: game.scoreValue, matching: find.text('2')),
          findsOneWidget,
        );
        expect(game.readHexBoard().cellColors.length, 2);
      },
    );

    testWidgets(
      'should_auto_pause_timed_session_when_settings_opened_and_resume_on_return_when_playing',
      (tester) async {
        // Given — Timed variant driven by GameViewModel + FakeClock
        final clock = FakeClock();
        final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
          gameId: 'timed_spy',
          mode: GameMode.endless,
          isTimed: true,
          rulesBuilder: (rng) => StubRules(rng: rng),
          scoring: const FixedScoringPolicy(10),
          initialStateBuilder: (_) =>
              FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
        );
        late _TimedSpySessionController spyController;
        final registry = GameVariantRegistry()..register(factory);
        final uiRegistry = VariantUiRegistry()
          ..register(
            _TimedSpyUiAdapter(
              factory: factory,
              clock: clock,
              onCreated: (controller) => spyController = controller,
            ),
          );
        final game = GameRobot(tester);
        final settings = SettingsRobot(tester);

        await game.pumpApp(
          progressRepository: FakeProgressRepository(),
          preferencesRepository: FakePreferencesRepository(),
          registry: registry,
          uiRegistry: uiRegistry,
        );
        await game.openVariantFromHome(factory.gameId);

        clock.advance(const Duration(seconds: 5));
        await tester.tap(find.byKey(const Key('timed_spy_place_0')));
        await tester.pumpAndSettle();
        expect(spyController.state.moveCount, 1);
        expect(spyController.state.elapsed, const Duration(seconds: 5));
        expect(spyController.state.isPaused, isFalse);

        clock.advance(const Duration(seconds: 2));

        // When — Open Settings mid-game and let 20s pass on the clock
        await game.tapSettings();
        expect(settings.settingsScreen, findsOneWidget);
        expect(spyController.pauseCalls, 1);
        expect(spyController.resumeCalls, 0);
        expect(spyController.state.isPaused, isTrue);
        expect(spyController.state.elapsed, const Duration(seconds: 7));

        clock.advance(const Duration(seconds: 20));
        await settings.selectThemeLabel('Dark');
        await settings.selectLanguageLabel('Español');
        await settings.tapBack();

        // Then — Resumed cleanly with 20s Settings time excluded, score & moves intact
        expect(spyController.pauseCalls, 1);
        expect(spyController.resumeCalls, 1);
        expect(spyController.state.isPaused, isFalse);
        expect(spyController.state.elapsed, const Duration(seconds: 7));
        expect(spyController.state.moveCount, 1);
        expect(spyController.state.score, 10);

        // When — Advance 3s and play another move after returning
        clock.advance(const Duration(seconds: 3));
        await tester.tap(find.byKey(const Key('timed_spy_place_1')));
        await tester.pumpAndSettle();

        // Then
        expect(spyController.state.moveCount, 2);
        expect(spyController.state.score, 20);
        expect(spyController.state.elapsed, const Duration(seconds: 10));
      },
    );

    testWidgets(
      'should_retain_hexa_merge_session_and_re_localize_hud_when_settings_opened_mid_game',
      (tester) async {
        // Given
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
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(
            theme: ThemePreference.light,
            locale: LocalePreference.en,
          ),
        );
        final game = GameRobot(tester);
        final settings = SettingsRobot(tester);

        await game.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          preferencesRepository: prefsRepo,
          seedGenerator: FakeSeedGenerator(const [42]),
        );
        await game.home.tapVariant('hexa_merge');
        await game.home.tapContinue();
        expect(
          find.descendant(
            of: game.targetTileBadge,
            matching: find.text('TARGET'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: game.targetTileBadge,
            matching: find.text('2048'),
          ),
          findsOneWidget,
        );
        expect(find.text('Slide'), findsOneWidget);

        await game.tapDirection(HexDirection.e);
        expect(game.readHexBoard().cellLabels[const Coord(2, 0)], '4');
        expect(
          find.descendant(of: game.scoreValue, matching: find.text('4')),
          findsOneWidget,
        );
        expect(tester.widget<IconButton>(game.undoButton).onPressed, isNotNull);

        // When — Open Settings mid-game, switch to Dark and Español, and return
        await game.tapSettings();
        await settings.selectThemeLabel('Dark');
        await settings.selectLanguageLabel('Español');
        await settings.tapBack();

        // Then — Hexa Merge HUD, tiles, score, and undo state remain intact
        expect(
          settings.currentBrightness(game.gameScreen),
          equals(Brightness.dark),
        );
        expect(
          find.descendant(
            of: game.targetTileBadge,
            matching: find.text('OBJETIVO'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: game.targetTileBadge,
            matching: find.text('2048'),
          ),
          findsOneWidget,
        );
        expect(find.text('Deslizar'), findsOneWidget);
        expect(find.text('PUNTUACIÓN'), findsOneWidget);
        expect(
          find.descendant(of: game.scoreValue, matching: find.text('4')),
          findsOneWidget,
        );
        expect(game.readHexBoard().cellLabels[const Coord(2, 0)], '4');
        expect(tester.widget<IconButton>(game.undoButton).onPressed, isNotNull);
      },
    );

    testWidgets(
      'should_open_and_close_settings_without_pausing_when_viewing_victory_overlay',
      (tester) async {
        // Given — Terminal Victory state
        final victoryController = _SpyTerminalController(
          status: GameStatus.won,
        );
        final victoryRegistry = GameVariantRegistry()
          ..register(
            StubVariantFactory<FakeCell, FakeMove, FakeState>(
              gameId: 'spy_terminal',
              mode: GameMode.endless,
              rulesBuilder: (rng) => StubRules(rng: rng),
              scoring: const FixedScoringPolicy(10),
              initialStateBuilder: (_) => FakeState(
                board: BoardBuilder.hex<FakeCell>(radius: 1).build(),
              ),
            ),
          );
        final victoryUiRegistry = VariantUiRegistry()
          ..register(
            _SpyTerminalUiAdapter(
              gameId: 'spy_terminal',
              controller: victoryController,
            ),
          );

        final game = GameRobot(tester);
        final settings = SettingsRobot(tester);
        await game.pumpApp(
          progressRepository: FakeProgressRepository(),
          preferencesRepository: FakePreferencesRepository(),
          registry: victoryRegistry,
          uiRegistry: victoryUiRegistry,
        );
        await game.openVariantFromHome('spy_terminal');
        expect(game.gameOverOverlay, findsOneWidget);
        expect(find.text('Victory!'), findsOneWidget);

        // When — Open Settings from Victory overlay, switch language, and return
        await game.tapSettings();
        expect(settings.settingsScreen, findsOneWidget);
        await settings.selectLanguageLabel('Español');
        await settings.tapBack();

        // Then — Overlay re-localized without calling pause() or resume()
        expect(game.gameOverOverlay, findsOneWidget);
        expect(find.text('¡Victoria!'), findsOneWidget);
        expect(victoryController.pauseCalls, 0);
        expect(victoryController.resumeCalls, 0);
      },
    );

    testWidgets(
      'should_open_and_close_settings_without_pausing_when_viewing_game_over_overlay',
      (tester) async {
        // Given — Terminal GameOver state
        final gameOverController = _SpyTerminalController(
          status: GameStatus.lost,
        );
        final gameOverRegistry = GameVariantRegistry()
          ..register(
            StubVariantFactory<FakeCell, FakeMove, FakeState>(
              gameId: 'spy_terminal',
              mode: GameMode.endless,
              rulesBuilder: (rng) => StubRules(rng: rng),
              scoring: const FixedScoringPolicy(10),
              initialStateBuilder: (_) => FakeState(
                board: BoardBuilder.hex<FakeCell>(radius: 1).build(),
              ),
            ),
          );
        final gameOverUiRegistry = VariantUiRegistry()
          ..register(
            _SpyTerminalUiAdapter(
              gameId: 'spy_terminal',
              controller: gameOverController,
            ),
          );

        final game = GameRobot(tester);
        final settings = SettingsRobot(tester);
        await game.pumpApp(
          progressRepository: FakeProgressRepository(),
          preferencesRepository: FakePreferencesRepository(),
          registry: gameOverRegistry,
          uiRegistry: gameOverUiRegistry,
        );
        await game.openVariantFromHome('spy_terminal');
        expect(game.gameOverOverlay, findsOneWidget);
        expect(find.text('Game Over'), findsOneWidget);

        // When — Open Settings from GameOver overlay, switch theme & language, and return
        await game.tapSettings();
        await settings.selectThemeLabel('Dark');
        await settings.selectLanguageLabel('Español');
        await settings.tapBack();

        // Then — GameOver overlay re-localized and themed without pause/resume
        expect(
          settings.currentBrightness(game.gameScreen),
          equals(Brightness.dark),
        );
        expect(game.gameOverOverlay, findsOneWidget);
        expect(find.text('Fin de la partida'), findsOneWidget);
        expect(gameOverController.pauseCalls, 0);
        expect(gameOverController.resumeCalls, 0);
      },
    );

    testWidgets(
      'should_auto_pause_hexa_fit_level_and_apply_theme_and_locale_when_settings_opened_mid_level',
      (tester) async {
        // Given — Active timed Hexa Fit level after one rotation
        final clock = FakeClock();
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(
            theme: ThemePreference.light,
            locale: LocalePreference.en,
          ),
        );
        final fit = HexaFitRobot(tester);
        final game = GameRobot(tester);
        final settings = SettingsRobot(tester);

        await fit.home.pumpApp(
          progressRepository: FakeProgressRepository(),
          preferencesRepository: prefsRepo,
          levelDocument: numberedFitLevelDocument(2),
          clock: clock,
        );
        await fit.openLevel('fit_1');
        clock.advance(const Duration(seconds: 5));
        await fit.tapPoolPiece(0); // select
        await fit.tapPoolPiece(0); // rotate 60° CW
        expect(fit.textOf(fit.hudTime), startsWith('00:05'));
        expect(fit.textOf(fit.hudMoves), startsWith('1'));

        clock.advance(const Duration(seconds: 2));

        // When — Open Settings mid-level, advance clock 15s, change theme/language, and return
        await game.tapSettings();
        expect(settings.settingsScreen, findsOneWidget);
        clock.advance(const Duration(seconds: 15));
        await settings.selectThemeLabel('Dark');
        await settings.selectLanguageLabel('Español');
        await settings.tapBack();

        // Then — Elapsed excluded Settings time, level HUD re-localized, piece rotation preserved
        expect(
          settings.currentBrightness(game.gameScreen),
          equals(Brightness.dark),
        );
        expect(
          settings.currentLocale(game.gameScreen),
          equals(const Locale('es')),
        );
        expect(find.text('Nivel 1'), findsOneWidget);
        expect(fit.textOf(fit.hudTime), startsWith('00:07'));
        expect(fit.textOf(fit.hudMoves), startsWith('1'));
        expect(
          fit.poolPieceOffsets(0),
          equals({const Coord(0, 0), const Coord(0, 1)}),
        );

        // When — Advance 3s and rotate back
        clock.advance(const Duration(seconds: 3));
        await fit.tapRotateCounterClockwise();

        // Then — Clock resumed ticking from 00:07 to 00:10
        expect(fit.textOf(fit.hudTime), startsWith('00:10'));
        expect(fit.textOf(fit.hudMoves), startsWith('2'));
      },
    );

    testWidgets(
      'should_remain_paused_on_pause_menu_when_settings_opened_while_already_paused',
      (tester) async {
        // Given — Hexa Fit level already paused on the Pause menu
        final clock = FakeClock();
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(
            theme: ThemePreference.light,
            locale: LocalePreference.en,
          ),
        );
        final fit = HexaFitRobot(tester);
        final game = GameRobot(tester);
        final settings = SettingsRobot(tester);

        await fit.home.pumpApp(
          progressRepository: FakeProgressRepository(),
          preferencesRepository: prefsRepo,
          levelDocument: numberedFitLevelDocument(2),
          clock: clock,
        );
        await fit.openLevel('fit_1');
        clock.advance(const Duration(seconds: 4));
        await game.tapPause();
        expect(game.pauseMenu, findsOneWidget);
        expect(fit.board, findsNothing);

        // When — Open AppBar Settings while paused, switch locale, and return
        await game.tapSettings();
        clock.advance(const Duration(seconds: 12));
        await settings.selectLanguageLabel('Español');
        await settings.tapBack();

        // Then — Still paused on the Pause menu (not auto-resumed) and clock frozen
        expect(game.pauseMenu, findsOneWidget);
        expect(find.text('Pausa'), findsOneWidget);
        expect(fit.board, findsNothing);
        expect(fit.textOf(fit.hudTime), startsWith('00:04'));

        // When — Resume from Pause menu
        await game.tapPauseResume();

        // Then
        expect(game.pauseMenu, findsNothing);
        expect(fit.board, findsOneWidget);
        expect(fit.textOf(fit.hudTime), startsWith('00:04'));
      },
    );
  });
}

final class _FakeBoardPresenter
    extends IVariantPresenter<FakeState, Map<Coord, FakeCell>> {
  const _FakeBoardPresenter();

  @override
  Map<Coord, FakeCell> present(
    FakeState state, {
    List<IDomainEvent> lastEvents = const <IDomainEvent>[],
  }) => state.board.cells;
}

final class _TimedSpySessionController implements IGameSessionController {
  final GameViewModel<FakeCell, FakeMove, FakeState, Map<Coord, FakeCell>>
  viewModel;
  final IClock clock;
  final Map<GameSessionStateListener, GameStateListener<Map<Coord, FakeCell>>>
  _listeners =
      <GameSessionStateListener, GameStateListener<Map<Coord, FakeCell>>>{};

  int pauseCalls = 0;
  int resumeCalls = 0;

  _TimedSpySessionController({required this.viewModel, required this.clock});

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
  Future<void> start({bool resume = false, IGameConfig? config}) =>
      viewModel.start(clock: clock, resume: resume, config: config);

  @override
  Future<void> playAgain() => viewModel.playAgain(clock: clock);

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
  void refreshElapsed() => viewModel.refreshElapsed();

  @override
  void pause() {
    pauseCalls++;
    viewModel.pause();
  }

  @override
  void resume() {
    resumeCalls++;
    viewModel.resume();
  }

  Future<void> placeAt(Coord coord, String label) =>
      viewModel.submitMove(FakeMove.place(coord, label));

  @override
  void completeResolution() => viewModel.completeResolution();

  @override
  void dispose() {
    _listeners.clear();
    viewModel.dispose();
  }
}

final class _TimedSpyUiAdapter extends IVariantUiAdapter {
  final StubVariantFactory<FakeCell, FakeMove, FakeState> factory;
  final IClock clock;
  final void Function(_TimedSpySessionController controller) onCreated;

  const _TimedSpyUiAdapter({
    required this.factory,
    required this.clock,
    required this.onCreated,
  });

  @override
  String get gameId => factory.gameId;

  @override
  String localizedTitle(AppLocalizations l10n) => 'Timed Spy';

  @override
  String localizedDescription(AppLocalizations l10n) => 'Timed spy variant';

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
          presenter: const _FakeBoardPresenter(),
        );
    final controller = _TimedSpySessionController(
      viewModel: viewModel,
      clock: clock,
    );
    onCreated(controller);
    return controller;
  }

  @override
  Widget buildPlayArea(
    BuildContext context,
    IGameSessionController controller,
    GameViewState<Object?> state, {
    Widget? actionBar,
  }) {
    final spy = controller as _TimedSpySessionController;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ?actionBar,
          FilledButton(
            key: const Key('timed_spy_place_0'),
            onPressed: () => spy.placeAt(const Coord(0, 0), 'A'),
            child: const Text('Place 0'),
          ),
          FilledButton(
            key: const Key('timed_spy_place_1'),
            onPressed: () => spy.placeAt(const Coord(1, 0), 'B'),
            child: const Text('Place 1'),
          ),
        ],
      ),
    );
  }
}

final class _SpyTerminalController implements IGameSessionController {
  final GameStatus status;
  final List<GameSessionStateListener> _listeners =
      <GameSessionStateListener>[];
  late GameViewState<Object?> _state;

  int pauseCalls = 0;
  int resumeCalls = 0;

  _SpyTerminalController({required this.status})
    : _state = GameViewState<Object?>(gameId: 'spy_terminal', isLoading: true);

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
      gameId: 'spy_terminal',
      score: 120,
      bestScore: 200,
      moveCount: 5,
      status: status,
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
  void pause() {
    pauseCalls++;
  }

  @override
  void resume() {
    resumeCalls++;
  }

  @override
  void completeResolution() {}

  @override
  void dispose() => _listeners.clear();
}

final class _SpyTerminalUiAdapter extends IVariantUiAdapter {
  @override
  final String gameId;
  final _SpyTerminalController controller;

  const _SpyTerminalUiAdapter({
    required this.gameId,
    required this.controller,
  });

  @override
  String localizedTitle(AppLocalizations l10n) => l10n.variantHexaLinesTitle;

  @override
  String localizedDescription(AppLocalizations l10n) =>
      l10n.variantHexaLinesDescription;

  @override
  IGameSessionController createController(WidgetRef ref) => controller;

  @override
  Widget buildPlayArea(
    BuildContext context,
    IGameSessionController controller,
    GameViewState<Object?> state, {
    Widget? actionBar,
  }) => actionBar ?? const SizedBox.expand();
}
