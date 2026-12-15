import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';

import '../fakes/fake_audio_service.dart';
import '../fakes/fake_cell.dart';
import '../fakes/fake_clock.dart';
import '../fakes/fake_move.dart';
import '../fakes/fake_presentation_doubles.dart';
import '../fakes/fake_progress_repository.dart';
import '../fakes/fake_saved_session_repository.dart';
import '../fakes/fake_seed_generator.dart';
import '../fakes/fake_state.dart';
import '../fakes/in_memory_level_document_source.dart';
import '../fixtures/fit_level_document.dart';
import '../scenarios/engine_scenario.dart';
import 'application_game_harness.dart';

export '../fakes/fake_presentation_doubles.dart';
export 'application_game_harness.dart';

/// Shared pure-Dart presentation Testing API wiring [ApplicationGameHarness],
/// optional level-catalog use cases, and [GameViewModel] in one place
/// (`ADR-0004`).
///
/// Use the named presets ([GameTestHarness.fake], [GameTestHarness.fakeProjected],
/// [GameTestHarness.hexaLines], [GameTestHarness.hexaMerge],
/// [GameTestHarness.hexaFit]) to keep presentation suites sociable and
/// insulated from constructor signature changes.
final class GameTestHarness<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>,
  TBoardView
> {
  final ApplicationGameHarness<TCell, TMove, TState> _app;
  final IUseCase<LevelRef, IGameConfig?>? _catalogFindLevel;
  final GameViewModel<TCell, TMove, TState, TBoardView> viewModel;

  GameTestHarness._({
    required this._app,
    required this._catalogFindLevel,
    required this.viewModel,
  });

  factory GameTestHarness({
    required IGameVariantFactory<TCell, TMove, TState> factory,
    required IVariantPresenter<TState, TBoardView> presenter,
    FakeProgressRepository? progressRepo,
    IProgressRepository? progressRepositoryOverride,
    FakeSavedSessionRepository? savedSessionRepo,
    bool enableSavedSession = false,
    FakeSeedGenerator? seedGenerator,
    Iterable<int>? seeds,
    FakeClock? clock,
    FakeAudioService? audioService,
    GameObserverFactory? observerFactory,
    bool enableProgressRecording = true,
    IUseCase<
      SubmitMoveInput<TCell, TMove, TState>,
      SubmitMoveOutput<TCell, TState>
    >?
    submitMoveUseCase,
    IUseCase<LevelRef, LevelPosition?>? locateLevelUseCase,
    IUseCase<LevelRef, IGameConfig?>? findLevelUseCase,
    IUseCase<LevelRef, IGameConfig?>? catalogFindLevel,
  }) {
    final app = ApplicationGameHarness<TCell, TMove, TState>(
      factory: factory,
      progressRepo: progressRepo,
      progressRepositoryOverride: progressRepositoryOverride,
      savedSessionRepo: savedSessionRepo,
      enableSavedSession: enableSavedSession,
      seedGenerator: seedGenerator,
      seeds: seeds,
      clock: clock,
      audioService: audioService,
      observerFactory: observerFactory,
      enableProgressRecording: enableProgressRecording,
      submitMoveUseCase: submitMoveUseCase,
    );

    final vm = GameViewModel<TCell, TMove, TState, TBoardView>(
      gameId: factory.gameId,
      factory: factory,
      startGameUseCase: app.startGameUseCase,
      submitMoveUseCase: app.submitMoveUseCase,
      undoMoveUseCase: app.undoMoveUseCase,
      redoMoveUseCase: app.redoMoveUseCase,
      continueGameUseCase: app.continueGameUseCase,
      persistSessionUseCase: app.persistSessionUseCase,
      locateLevelUseCase: locateLevelUseCase,
      findLevelUseCase: findLevelUseCase,
      presenter: presenter,
      audioService: app.audioService,
    );

    return GameTestHarness._(
      app: app,
      catalogFindLevel: catalogFindLevel ?? findLevelUseCase,
      viewModel: vm,
    );
  }

  /// Variant-agnostic harness preset built on [FakeCell] and [StubRules].
  static GameTestHarness<FakeCell, FakeMove, FakeState, Map<Coord, FakeCell>>
  fake({
    StubVariantFactory<FakeCell, FakeMove, FakeState>? factory,
    String gameId = 'fake_variant',
    GameMode mode = GameMode.endless,
    bool isTimed = false,
    int boardRadius = 1,
    int pointsPerTurn = 10,
    int? undoLimit,
    bool allowRedo = true,
    bool rollInitialRandom = false,
    bool continuable = false,
    IUndoHistory<FakeState>? Function()? historyBuilder,
    FakeProgressRepository? progressRepo,
    IProgressRepository? progressRepositoryOverride,
    FakeSavedSessionRepository? savedSessionRepo,
    bool enableSavedSession = false,
    FakeSeedGenerator? seedGenerator,
    Iterable<int>? seeds,
    FakeClock? clock,
    FakeAudioService? audioService,
    GameObserverFactory? observerFactory,
    bool enableProgressRecording = true,
    IUseCase<
      SubmitMoveInput<FakeCell, FakeMove, FakeState>,
      SubmitMoveOutput<FakeCell, FakeState>
    >?
    submitMoveUseCase,
  }) => _fakeWithPresenter<Map<Coord, FakeCell>>(
    presenter: const FakeBoardPresenter(),
    factory: factory,
    gameId: gameId,
    mode: mode,
    isTimed: isTimed,
    boardRadius: boardRadius,
    pointsPerTurn: pointsPerTurn,
    undoLimit: undoLimit,
    allowRedo: allowRedo,
    rollInitialRandom: rollInitialRandom,
    continuable: continuable,
    historyBuilder: historyBuilder,
    progressRepo: progressRepo,
    progressRepositoryOverride: progressRepositoryOverride,
    savedSessionRepo: savedSessionRepo,
    enableSavedSession: enableSavedSession,
    seedGenerator: seedGenerator,
    seeds: seeds,
    clock: clock,
    audioService: audioService,
    observerFactory: observerFactory,
    enableProgressRecording: enableProgressRecording,
    submitMoveUseCase: submitMoveUseCase,
  );

  /// Variant-agnostic harness preset projecting [ProjectedFakeBoardView] for
  /// testing resolution locks (`isResolving`) and transient feedback resets.
  static GameTestHarness<FakeCell, FakeMove, FakeState, ProjectedFakeBoardView>
  fakeProjected({
    StubVariantFactory<FakeCell, FakeMove, FakeState>? factory,
    String gameId = 'fake_variant',
    bool isTimed = false,
    int boardRadius = 1,
    int pointsPerTurn = 10,
    int? undoLimit,
    bool allowRedo = true,
    bool resolveOnEvent = false,
    bool continuable = false,
    IUndoHistory<FakeState>? Function()? historyBuilder,
    FakeProgressRepository? progressRepo,
    IProgressRepository? progressRepositoryOverride,
    FakeSavedSessionRepository? savedSessionRepo,
    bool enableSavedSession = false,
    FakeSeedGenerator? seedGenerator,
    Iterable<int>? seeds,
    FakeClock? clock,
    FakeAudioService? audioService,
    GameObserverFactory? observerFactory,
    bool enableProgressRecording = true,
    IUseCase<
      SubmitMoveInput<FakeCell, FakeMove, FakeState>,
      SubmitMoveOutput<FakeCell, FakeState>
    >?
    submitMoveUseCase,
  }) => _fakeWithPresenter<ProjectedFakeBoardView>(
    presenter: ProjectedFakePresenter(resolveOnEvent: resolveOnEvent),
    factory: factory,
    gameId: gameId,
    mode: GameMode.endless,
    isTimed: isTimed,
    boardRadius: boardRadius,
    pointsPerTurn: pointsPerTurn,
    undoLimit: undoLimit,
    allowRedo: allowRedo,
    rollInitialRandom: false,
    continuable: continuable,
    historyBuilder: historyBuilder,
    progressRepo: progressRepo,
    progressRepositoryOverride: progressRepositoryOverride,
    savedSessionRepo: savedSessionRepo,
    enableSavedSession: enableSavedSession,
    seedGenerator: seedGenerator,
    seeds: seeds,
    clock: clock,
    audioService: audioService,
    observerFactory: observerFactory,
    enableProgressRecording: enableProgressRecording,
    submitMoveUseCase: submitMoveUseCase,
  );

  static GameTestHarness<FakeCell, FakeMove, FakeState, TBoardView>
  _fakeWithPresenter<TBoardView>({
    required IVariantPresenter<FakeState, TBoardView> presenter,
    required StubVariantFactory<FakeCell, FakeMove, FakeState>? factory,
    required String gameId,
    required GameMode mode,
    required bool isTimed,
    required int boardRadius,
    required int pointsPerTurn,
    required int? undoLimit,
    required bool allowRedo,
    required bool rollInitialRandom,
    required bool continuable,
    required IUndoHistory<FakeState>? Function()? historyBuilder,
    required FakeProgressRepository? progressRepo,
    required IProgressRepository? progressRepositoryOverride,
    required FakeSavedSessionRepository? savedSessionRepo,
    required bool enableSavedSession,
    required FakeSeedGenerator? seedGenerator,
    required Iterable<int>? seeds,
    required FakeClock? clock,
    required FakeAudioService? audioService,
    required GameObserverFactory? observerFactory,
    required bool enableProgressRecording,
    required IUseCase<
      SubmitMoveInput<FakeCell, FakeMove, FakeState>,
      SubmitMoveOutput<FakeCell, FakeState>
    >?
    submitMoveUseCase,
  }) => GameTestHarness<FakeCell, FakeMove, FakeState, TBoardView>(
    factory:
        factory ??
        ApplicationGameHarness.fakeVariantFactory(
          gameId: gameId,
          mode: mode,
          isTimed: isTimed,
          boardRadius: boardRadius,
          pointsPerTurn: pointsPerTurn,
          undoLimit: undoLimit,
          allowRedo: allowRedo,
          rollInitialRandom: rollInitialRandom,
          continuable: continuable,
          historyBuilder: historyBuilder,
        ),
    presenter: presenter,
    progressRepo: progressRepo,
    progressRepositoryOverride: progressRepositoryOverride,
    savedSessionRepo: savedSessionRepo,
    enableSavedSession: enableSavedSession,
    seedGenerator: seedGenerator,
    seeds: seeds,
    clock: clock,
    audioService: audioService,
    observerFactory: observerFactory,
    enableProgressRecording: enableProgressRecording,
    submitMoveUseCase: submitMoveUseCase,
  );

  /// Sociable `hexa_lines` harness preset wired to real [HexaLinesFactory],
  /// [HexaLinesPresenter], and in-memory fakes.
  static GameTestHarness<HexColor, LinesMove, LinesState, HexaLinesBoardView>
  hexaLines({
    HexaLinesFactory? factory,
    int? boardRadius,
    int? traySize,
    List<Piece<HexColor>>? catalog,
    FakeProgressRepository? progressRepo,
    FakeSavedSessionRepository? savedSessionRepo,
    bool enableSavedSession = true,
    FakeSeedGenerator? seedGenerator,
    Iterable<int>? seeds,
    FakeClock? clock,
    FakeAudioService? audioService,
    GameObserverFactory? observerFactory,
    IUseCase<
      SubmitMoveInput<HexColor, LinesMove, LinesState>,
      SubmitMoveOutput<HexColor, LinesState>
    >?
    submitMoveUseCase,
  }) => GameTestHarness<HexColor, LinesMove, LinesState, HexaLinesBoardView>(
    factory:
        factory ??
        HexaLinesFactory(
          boardRadius: boardRadius ?? HexaLinesFactory.defaultBoardRadius,
          traySize: traySize ?? HexaLinesFactory.defaultTraySize,
          catalog: catalog,
        ),
    presenter: const HexaLinesPresenter(),
    progressRepo: progressRepo,
    savedSessionRepo: savedSessionRepo,
    enableSavedSession: enableSavedSession,
    seedGenerator: seedGenerator,
    seeds: seeds,
    clock: clock,
    audioService: audioService,
    observerFactory: observerFactory,
    submitMoveUseCase: submitMoveUseCase,
  );

  /// Sociable `hexa_merge` harness preset wired to real [HexaMergeFactory],
  /// [HexaMergePresenter], undo/redo/persistence use cases, and in-memory fakes.
  static GameTestHarness<Tile, Slide, MergeState<Tile>, HexaMergeBoardView>
  hexaMerge({
    HexaMergeFactory? factory,
    int? boardRadius,
    Tile? targetTile,
    int? fourSpawnPercent,
    int? undoLimit,
    FakeProgressRepository? progressRepo,
    FakeSavedSessionRepository? savedSessionRepo,
    bool enableSavedSession = true,
    FakeSeedGenerator? seedGenerator,
    Iterable<int>? seeds,
    FakeClock? clock,
    FakeAudioService? audioService,
    GameObserverFactory? observerFactory,
    IUseCase<
      SubmitMoveInput<Tile, Slide, MergeState<Tile>>,
      SubmitMoveOutput<Tile, MergeState<Tile>>
    >?
    submitMoveUseCase,
  }) => GameTestHarness<Tile, Slide, MergeState<Tile>, HexaMergeBoardView>(
    factory:
        factory ??
        HexaMergeFactory(
          boardRadius: boardRadius ?? HexaMergeFactory.defaultBoardRadius,
          targetTile: targetTile,
          fourSpawnPercent:
              fourSpawnPercent ?? HexaMergeFactory.defaultFourSpawnPercent,
          undoLimit: undoLimit ?? HexaMergeFactory.defaultUndoLimit,
        ),
    presenter: const HexaMergePresenter(),
    progressRepo: progressRepo,
    savedSessionRepo: savedSessionRepo,
    enableSavedSession: enableSavedSession,
    seedGenerator: seedGenerator,
    seeds: seeds,
    clock: clock,
    audioService: audioService,
    observerFactory: observerFactory,
    submitMoveUseCase: submitMoveUseCase,
  );

  /// Sociable `hexa_fit` harness preset wired to real [HexaFitFactory],
  /// [HexaFitPresenter], [FakeClock], and either an explicit [fitCatalog] or an
  /// in-memory [CatalogLevelRepository] backed by fixture levels `fit_1…N`.
  ///
  /// When [nextLevelLookup] is overridden (e.g. to simulate a failing
  /// `startNextLevel`), [findLevel] and [startLevel] continue reading from the
  /// underlying catalog so tests can still open the initial level cleanly.
  static GameTestHarness<PieceId, FitMove, FitState, FitBoardView> hexaFit({
    IFitLevelCatalog? fitCatalog,
    int levelCount = 2,
    String? levelDocument,
    FakeProgressRepository? progressRepo,
    FakeSeedGenerator? seedGenerator,
    Iterable<int>? seeds,
    FakeClock? clock,
    FakeAudioService? audioService,
    GameObserverFactory? observerFactory,
    IUseCase<LevelRef, LevelPosition?>? levelLocator,
    IUseCase<LevelRef, IGameConfig?>? nextLevelLookup,
  }) {
    late final IFitLevelCatalog effectiveFitCatalog;
    IUseCase<LevelRef, LevelPosition?>? locateUseCase = levelLocator;
    IUseCase<LevelRef, IGameConfig?>? vmFindUseCase = nextLevelLookup;
    IUseCase<LevelRef, IGameConfig?>? catalogFind;

    if (fitCatalog != null) {
      effectiveFitCatalog = fitCatalog;
    } else {
      final catalogRepo = CatalogLevelRepository(
        source: InMemoryLevelDocumentSource(
          levelDocument ?? numberedFitLevelDocument(levelCount),
        ),
        mappers: const <ILevelMapper>[HexaFitLevelMapper()],
      );
      effectiveFitCatalog = CatalogFitLevelCatalog(repository: catalogRepo);
      catalogFind = FindLevelUseCase(catalogRepository: catalogRepo);
      locateUseCase ??= LocateLevelUseCase(catalogRepository: catalogRepo);
      vmFindUseCase ??= catalogFind;
    }

    return GameTestHarness<PieceId, FitMove, FitState, FitBoardView>(
      factory: HexaFitFactory(catalog: effectiveFitCatalog),
      presenter: const HexaFitPresenter(),
      progressRepo: progressRepo,
      enableSavedSession: false,
      seedGenerator: seedGenerator,
      seeds: seeds ?? const <int>[1],
      clock: clock,
      audioService: audioService,
      observerFactory: observerFactory,
      locateLevelUseCase: locateUseCase,
      findLevelUseCase: vmFindUseCase,
      catalogFindLevel: catalogFind,
    );
  }

  // ---------------------------------------------------------------------------
  // Exposed fake ports for state assertions
  // ---------------------------------------------------------------------------

  FakeProgressRepository get progressRepo => _app.progressRepo;
  FakeSavedSessionRepository? get savedSessionRepo => _app.savedSessionRepo;
  FakeSeedGenerator get seedGenerator => _app.seedGenerator;
  FakeClock get clock => _app.clock;
  FakeAudioService get audioService => _app.audioService;

  // ---------------------------------------------------------------------------
  // Intent-revealing setup helpers (do not mutate save counters)
  // ---------------------------------------------------------------------------

  void givenProgress(Progress progress) => _app.givenProgress(progress);

  void givenHighScore(int bestScore, {String? gameId}) =>
      _app.givenHighScore(bestScore, gameId: gameId);

  void givenSavedSession(SavedSession<Object?> savedSession) =>
      _app.givenSavedSession(savedSession);

  // ---------------------------------------------------------------------------
  // ViewModel driver methods
  // ---------------------------------------------------------------------------

  GameViewState<TBoardView> get state => viewModel.state;

  Future<GameViewState<TBoardView>> start({
    IGameConfig? config,
    int? seedOverride,
    IClock? clock,
    bool resume = false,
  }) => viewModel.start(
    config: config,
    seedOverride: seedOverride,
    clock: clock ?? (_app.factory.isTimed ? _app.clock : null),
    resume: resume,
  );

  /// Looks up [levelId] from the harness's underlying level catalog.
  Future<IGameConfig?> findLevel(String levelId) async {
    final finder = _catalogFindLevel;
    if (finder == null) {
      throw StateError(
        'Cannot find level "$levelId" without a level catalog on this harness.',
      );
    }
    return finder((gameId: _app.factory.gameId, levelId: levelId));
  }

  Future<GameViewState<TBoardView>> startLevel(
    String levelId, {
    IClock? clock,
  }) async {
    final config = await findLevel(levelId);
    return start(config: config, clock: clock ?? _app.clock);
  }

  Future<GameViewState<TBoardView>> submitMove(TMove move) =>
      viewModel.submitMove(move);

  Future<void> submitMoves(Iterable<TMove> moves) async {
    for (final move in moves) {
      await viewModel.submitMove(move);
    }
  }

  Future<GameViewState<TBoardView>> undo() => viewModel.undo();

  Future<GameViewState<TBoardView>> redo() => viewModel.redo();

  Future<GameViewState<TBoardView>> continuePlay() => viewModel.continuePlay();

  Future<void> discardSavedSession() => viewModel.discardSavedSession();

  GameViewState<TBoardView> pause() => viewModel.pause();

  GameViewState<TBoardView> resume() => viewModel.resume();

  Future<GameViewState<TBoardView>> playAgain({IClock? clock}) =>
      viewModel.playAgain(
        clock: clock ?? (_app.factory.isTimed ? _app.clock : null),
      );

  Future<bool> startNextLevel() => viewModel.startNextLevel();

  void advanceClock(Duration delta) => _app.clock.advance(delta);

  GameViewState<TBoardView> refreshElapsed() => viewModel.refreshElapsed();

  void completeResolution() => viewModel.completeResolution();

  void dispose() => viewModel.dispose();
}
