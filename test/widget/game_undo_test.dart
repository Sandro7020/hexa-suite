import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_adapter.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/builders/board_builder.dart';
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
  group('GameScreen generic undo', () {
    testWidgets(
      'should_hide_undo_button_in_app_bar_when_playing_non_undoable_hexa_lines',
      (tester) async {
        // Given
        final robot = GameRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [42]),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');

        // Then — Hidden before any move (BR-005-3, AC-005-3)
        expect(robot.gameScreen, findsOneWidget);
        expect(robot.undoButton, findsNothing);

        // When — Make a valid move
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pumpAndSettle();

        // Then — Still completely hidden for non-undoable variant
        expect(robot.undoButton, findsNothing);
      },
    );

    testWidgets(
      'should_show_undo_button_disabled_before_first_move_and_revert_turn_after_valid_move_when_variant_supports_undo',
      (tester) async {
        // Given
        final savedSessionRepo = FakeSavedSessionRepository();
        final factory = _createUndoableFakeFactory();
        final registry = GameVariantRegistry()..register(factory);
        final uiRegistry = VariantUiRegistry()
          ..register(_FakeUndoableUiAdapter(factory: factory));
        final robot = GameRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [42]),
          registry: registry,
          uiRegistry: uiRegistry,
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome(factory.gameId);

        // Then — Visible with EN tooltip, disabled before first move (UC-005 A1)
        expect(robot.undoButton, findsOneWidget);
        final initialButton = tester.widget<IconButton>(robot.undoButton);
        expect(initialButton.tooltip, 'Undo');
        expect(initialButton.onPressed, isNull);

        // When — Execute a valid move
        await tester.tap(find.byKey(const Key('fake_place_move_button')));
        await tester.pumpAndSettle();

        // Then — Score updated, checkpoint saved, undo enabled
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('20')),
          findsOneWidget,
        );
        expect(find.text('cells:1'), findsOneWidget);
        expect(await savedSessionRepo.hasSavedSession(factory.gameId), isTrue);
        expect(
          tester.widget<IconButton>(robot.undoButton).onPressed,
          isNotNull,
        );

        // When — Tap Undo
        await robot.tapUndo();

        // Then — Turn reverted, score back to 0, undo disabled, checkpoint discarded
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('0')),
          findsOneWidget,
        );
        expect(find.text('cells:0'), findsOneWidget);
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);
        expect(await savedSessionRepo.hasSavedSession(factory.gameId), isFalse);
      },
    );

    testWidgets('should_render_spanish_undo_tooltip_when_locale_is_es', (
      tester,
    ) async {
      // Given
      final factory = _createUndoableFakeFactory();
      final registry = GameVariantRegistry()..register(factory);
      final uiRegistry = VariantUiRegistry()
        ..register(_FakeUndoableUiAdapter(factory: factory));
      final robot = GameRobot(tester);

      // When
      await robot.pumpApp(
        progressRepository: FakeProgressRepository(),
        seedGenerator: FakeSeedGenerator(const [42]),
        registry: registry,
        uiRegistry: uiRegistry,
        locale: const Locale('es'),
      );
      await robot.openVariantFromHome(factory.gameId);

      // Then
      expect(robot.undoButton, findsOneWidget);
      expect(tester.widget<IconButton>(robot.undoButton).tooltip, 'Deshacer');
    });

    testWidgets(
      'should_disable_undo_button_when_loading_resolving_or_terminal',
      (tester) async {
        // Given
        final controller = _ControllableUndoSessionController();
        final factory = _createUndoableFakeFactory();
        final registry = GameVariantRegistry()..register(factory);
        final uiRegistry = VariantUiRegistry()
          ..register(
            _ControllableUndoUiAdapter(
              gameId: factory.gameId,
              controller: controller,
            ),
          );
        final robot = GameRobot(tester);

        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [42]),
          registry: registry,
          uiRegistry: uiRegistry,
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome(factory.gameId);

        // When / Then — Loading with canUndo: true -> disabled
        controller.emit(
          GameViewState<Object?>(
            gameId: factory.gameId,
            supportsUndo: true,
            canUndo: true,
            isLoading: true,
            boardView: const Object(),
          ),
        );
        await tester.pump();
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);

        // When / Then — Resolving with canUndo: true -> disabled (UC-005 E1)
        controller.emit(
          GameViewState<Object?>(
            gameId: factory.gameId,
            supportsUndo: true,
            canUndo: true,
            isResolving: true,
            boardView: const Object(),
          ),
        );
        await tester.pump();
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);

        // When / Then — Active playing with canUndo: true -> enabled
        controller.emit(
          GameViewState<Object?>(
            gameId: factory.gameId,
            supportsUndo: true,
            canUndo: true,
            status: GameStatus.playing,
            boardView: const Object(),
          ),
        );
        await tester.pump();
        expect(
          tester.widget<IconButton>(robot.undoButton).onPressed,
          isNotNull,
        );

        // When / Then — Terminal Victory -> disabled even if canUndo were true (UC-005 E1)
        controller.emit(
          GameViewState<Object?>(
            gameId: factory.gameId,
            supportsUndo: true,
            canUndo: true,
            status: GameStatus.won,
            boardView: const Object(),
          ),
        );
        await tester.pump();
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);

        // When / Then — Terminal Game Over -> disabled even if canUndo were true (UC-005 E1)
        controller.emit(
          GameViewState<Object?>(
            gameId: factory.gameId,
            supportsUndo: true,
            canUndo: true,
            status: GameStatus.lost,
            boardView: const Object(),
          ),
        );
        await tester.pump();
        expect(tester.widget<IconButton>(robot.undoButton).onPressed, isNull);
      },
    );
  });

  group('GameScreen generic redo', () {
    testWidgets(
      'should_hide_redo_button_when_playing_non_undoable_hexa_lines',
      (tester) async {
        // Given
        final robot = GameRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [42]),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_lines');
        await robot.placePieceByTap(0, const Coord(0, 0));
        await tester.pumpAndSettle();

        // Then
        expect(robot.undoButton, findsNothing);
        expect(robot.redoButton, findsNothing);
      },
    );

    testWidgets(
      'should_show_redo_button_disabled_with_empty_redo_history_when_playing_hexa_merge',
      (tester) async {
        // Given
        final robot = GameRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [42]),
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome('hexa_merge');

        // Then
        expect(robot.undoButton, findsOneWidget);
        expect(robot.redoButton, findsOneWidget);
        final redo = tester.widget<IconButton>(robot.redoButton);
        expect(redo.tooltip, 'Redo');
        expect(redo.onPressed, isNull);
      },
    );

    testWidgets(
      'should_replay_undone_move_and_disable_redo_when_redo_is_tapped',
      (tester) async {
        // Given — Undoable fake variant after one move and one undo
        final savedSessionRepo = FakeSavedSessionRepository();
        final factory = _createUndoableFakeFactory();
        final registry = GameVariantRegistry()..register(factory);
        final uiRegistry = VariantUiRegistry()
          ..register(_FakeUndoableUiAdapter(factory: factory));
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          savedSessionRepository: savedSessionRepo,
          seedGenerator: FakeSeedGenerator(const [42]),
          registry: registry,
          uiRegistry: uiRegistry,
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome(factory.gameId);
        await tester.tap(find.byKey(const Key('fake_place_move_button')));
        await tester.pumpAndSettle();
        await robot.tapUndo();
        expect(find.text('cells:0'), findsOneWidget);
        expect(
          tester.widget<IconButton>(robot.redoButton).onPressed,
          isNotNull,
        );

        // When
        await robot.tapRedo();

        // Then — Move replayed, redo exhausted, undo available, checkpoint back
        expect(
          find.descendant(of: robot.scoreValue, matching: find.text('20')),
          findsOneWidget,
        );
        expect(find.text('cells:1'), findsOneWidget);
        expect(tester.widget<IconButton>(robot.redoButton).onPressed, isNull);
        expect(
          tester.widget<IconButton>(robot.undoButton).onPressed,
          isNotNull,
        );
        expect(await savedSessionRepo.hasSavedSession(factory.gameId), isTrue);
      },
    );

    testWidgets('should_render_spanish_redo_tooltip_when_locale_is_es', (
      tester,
    ) async {
      // Given
      final factory = _createUndoableFakeFactory();
      final registry = GameVariantRegistry()..register(factory);
      final uiRegistry = VariantUiRegistry()
        ..register(_FakeUndoableUiAdapter(factory: factory));
      final robot = GameRobot(tester);

      // When
      await robot.pumpApp(
        progressRepository: FakeProgressRepository(),
        seedGenerator: FakeSeedGenerator(const [42]),
        registry: registry,
        uiRegistry: uiRegistry,
        locale: const Locale('es'),
      );
      await robot.openVariantFromHome(factory.gameId);

      // Then
      expect(tester.widget<IconButton>(robot.redoButton).tooltip, 'Rehacer');
    });

    testWidgets(
      'should_enable_redo_only_when_can_redo_while_playing_and_idle',
      (tester) async {
        // Given
        final controller = _ControllableUndoSessionController();
        final factory = _createUndoableFakeFactory();
        final registry = GameVariantRegistry()..register(factory);
        final uiRegistry = VariantUiRegistry()
          ..register(
            _ControllableUndoUiAdapter(
              gameId: factory.gameId,
              controller: controller,
            ),
          );
        final robot = GameRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          seedGenerator: FakeSeedGenerator(const [42]),
          registry: registry,
          uiRegistry: uiRegistry,
          locale: const Locale('en'),
        );
        await robot.openVariantFromHome(factory.gameId);

        GameViewState<Object?> stateWith({
          bool canRedo = true,
          bool isLoading = false,
          bool isResolving = false,
          GameStatus status = GameStatus.playing,
        }) => GameViewState<Object?>(
          gameId: factory.gameId,
          supportsUndo: true,
          canRedo: canRedo,
          isLoading: isLoading,
          isResolving: isResolving,
          status: status,
          boardView: const Object(),
        );
        final cases = <(String, GameViewState<Object?>, bool)>[
          ('empty redo history', stateWith(canRedo: false), false),
          ('loading', stateWith(isLoading: true), false),
          ('resolving', stateWith(isResolving: true), false),
          ('won', stateWith(status: GameStatus.won), false),
          ('lost', stateWith(status: GameStatus.lost), false),
          ('playing with redo history', stateWith(), true),
        ];

        for (final (label, state, expectedEnabled) in cases) {
          // When
          controller.emit(state);
          await tester.pump();

          // Then
          expect(
            tester.widget<IconButton>(robot.redoButton).onPressed != null,
            expectedEnabled,
            reason: label,
          );
        }
      },
    );
  });
}

StubVariantFactory<FakeCell, FakeMove, FakeState> _createUndoableFakeFactory() {
  return StubVariantFactory<FakeCell, FakeMove, FakeState>(
    gameId: 'fake_undoable',
    mode: GameMode.endless,
    rulesBuilder: (rng) => StubRules(rng: rng),
    scoring: const FixedScoringPolicy(20),
    initialStateBuilder: (_) =>
        FakeState(board: BoardBuilder.hex<FakeCell>(radius: 1).build()),
    historyBuilder: () => BoundedUndoHistory<FakeState>(limit: 1),
  );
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

final class _FakeUndoableSessionController implements IGameSessionController {
  final GameViewModel<FakeCell, FakeMove, FakeState, Map<Coord, FakeCell>>
  viewModel;
  final Map<GameSessionStateListener, GameStateListener<Map<Coord, FakeCell>>>
  _listeners =
      <GameSessionStateListener, GameStateListener<Map<Coord, FakeCell>>>{};

  _FakeUndoableSessionController({required this.viewModel});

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
  Future<void> start({bool resume = false, IGameConfig? config}) async {
    await viewModel.start(resume: resume);
  }

  @override
  Future<void> playAgain() async {
    await viewModel.playAgain();
  }

  @override
  Future<void> undo() async {
    await viewModel.undo();
  }

  @override
  Future<void> redo() async {
    await viewModel.redo();
  }

  @override
  Future<void> continuePlay() async {
    await viewModel.continuePlay();
  }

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

  Future<void> placeCenterCell() async {
    await viewModel.submitMove(const FakeMove.place(Coord(0, 0), 'A'));
  }

  @override
  void completeResolution() => viewModel.completeResolution();

  @override
  void dispose() {
    _listeners.clear();
    viewModel.dispose();
  }
}

final class _FakeUndoableUiAdapter extends IVariantUiAdapter {
  final StubVariantFactory<FakeCell, FakeMove, FakeState> factory;

  const _FakeUndoableUiAdapter({required this.factory});

  @override
  String get gameId => factory.gameId;

  @override
  String localizedTitle(AppLocalizations l10n) => 'Undoable Fake';

  @override
  String localizedDescription(AppLocalizations l10n) => 'Fake undoable variant';

  @override
  IGameSessionController createController(WidgetRef ref) {
    final persistUseCase = ref.read(persistSessionUseCaseProvider);
    final viewModel =
        GameViewModel<FakeCell, FakeMove, FakeState, Map<Coord, FakeCell>>(
          gameId: factory.gameId,
          factory: factory,
          startGameUseCase: StartGameUseCase<FakeCell, FakeMove, FakeState>(
            progressRepository: ref.read(progressRepositoryProvider),
            seedGenerator: ref.read(seedGeneratorProvider),
            savedSessionRepository: ref.read(savedSessionRepositoryProvider),
            persistSessionUseCase: persistUseCase,
          ),
          submitMoveUseCase: SubmitMoveUseCase<FakeCell, FakeMove, FakeState>(
            recordGameResultUseCase: ref.read(recordGameResultUseCaseProvider),
            persistSessionUseCase: persistUseCase,
          ),
          undoMoveUseCase: UndoMoveUseCase<FakeCell, FakeMove, FakeState>(
            persistSessionUseCase: persistUseCase,
          ),
          redoMoveUseCase: RedoMoveUseCase<FakeCell, FakeMove, FakeState>(
            persistSessionUseCase: persistUseCase,
          ),
          presenter: const _FakeBoardPresenter(),
        );
    return _FakeUndoableSessionController(viewModel: viewModel);
  }

  @override
  Widget buildPlayArea(
    BuildContext context,
    IGameSessionController controller,
    GameViewState<Object?> state, {
    Widget? actionBar,
  }) {
    final fakeController = controller as _FakeUndoableSessionController;
    final cells = state.boardView as Map<Coord, FakeCell>?;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ?actionBar,
          Text('cells:${cells?.length ?? 0}'),
          FilledButton(
            key: const Key('fake_place_move_button'),
            onPressed: fakeController.placeCenterCell,
            child: const Text('Place'),
          ),
        ],
      ),
    );
  }
}

final class _ControllableUndoSessionController
    implements IGameSessionController {
  final List<GameSessionStateListener> _listeners =
      <GameSessionStateListener>[];
  GameViewState<Object?> _state = GameViewState<Object?>(
    gameId: 'fake_undoable',
    supportsUndo: true,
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

  void emit(GameViewState<Object?> next) {
    _state = next;
    for (final listener in List<GameSessionStateListener>.of(_listeners)) {
      listener(_state);
    }
  }

  @override
  Future<void> start({bool resume = false, IGameConfig? config}) async {
    emit(
      GameViewState<Object?>(
        gameId: 'fake_undoable',
        supportsUndo: true,
        canUndo: false,
        boardView: const Object(),
      ),
    );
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

final class _ControllableUndoUiAdapter extends IVariantUiAdapter {
  @override
  final String gameId;
  final _ControllableUndoSessionController controller;

  const _ControllableUndoUiAdapter({
    required this.gameId,
    required this.controller,
  });

  @override
  String localizedTitle(AppLocalizations l10n) => 'Undoable Fake';

  @override
  String localizedDescription(AppLocalizations l10n) => 'Fake undoable variant';

  @override
  IGameSessionController createController(WidgetRef ref) => controller;

  @override
  Widget buildPlayArea(
    BuildContext context,
    IGameSessionController controller,
    GameViewState<Object?> state, {
    Widget? actionBar,
  }) => actionBar ?? const SizedBox.shrink();
}
