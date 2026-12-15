import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';

import '../builders/board_builder.dart';
import '../fakes/fake_audio_service.dart';
import '../fakes/fake_cell.dart';
import '../fakes/fake_clock.dart';
import '../fakes/fake_move.dart';
import '../fakes/fake_progress_repository.dart';
import '../fakes/fake_saved_session_repository.dart';
import '../fakes/fake_seed_generator.dart';
import '../fakes/fake_state.dart';
import '../fakes/stub_rules.dart';
import '../mothers/progress_mother.dart';
import '../scenarios/engine_scenario.dart';

/// Pure-application Testing API wiring in-memory fake ports and real generic
/// use cases without importing the outer `adapters/` layer (`ADR-0004`).
final class ApplicationGameHarness<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
> {
  final IGameVariantFactory<TCell, TMove, TState> factory;
  final FakeProgressRepository progressRepo;
  final IProgressRepository _effectiveProgressRepo;
  final FakeSavedSessionRepository? savedSessionRepo;
  final FakeSeedGenerator seedGenerator;
  final FakeClock clock;
  final FakeAudioService audioService;

  final PersistSessionUseCase? persistSessionUseCase;
  final RecordGameResultUseCase recordGameResultUseCase;
  final StartGameUseCase<TCell, TMove, TState> startGameUseCase;
  final IUseCase<
    SubmitMoveInput<TCell, TMove, TState>,
    SubmitMoveOutput<TCell, TState>
  >
  submitMoveUseCase;
  final UndoMoveUseCase<TCell, TMove, TState> undoMoveUseCase;
  final RedoMoveUseCase<TCell, TMove, TState> redoMoveUseCase;
  final ContinueGameUseCase<TCell, TMove, TState> continueGameUseCase;

  ApplicationGameHarness._({
    required this.factory,
    required this.progressRepo,
    required this._effectiveProgressRepo,
    required this.savedSessionRepo,
    required this.seedGenerator,
    required this.clock,
    required this.audioService,
    required this.persistSessionUseCase,
    required this.recordGameResultUseCase,
    required this.startGameUseCase,
    required this.submitMoveUseCase,
    required this.undoMoveUseCase,
    required this.redoMoveUseCase,
    required this.continueGameUseCase,
  });

  factory ApplicationGameHarness({
    required IGameVariantFactory<TCell, TMove, TState> factory,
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
  }) {
    final effectiveFakeProgress = progressRepo ?? FakeProgressRepository();
    final effectiveProgress =
        progressRepositoryOverride ?? effectiveFakeProgress;
    final effectiveSavedSession =
        savedSessionRepo ??
        (enableSavedSession ? FakeSavedSessionRepository() : null);
    final effectiveSeeds =
        seedGenerator ?? FakeSeedGenerator(seeds ?? const <int>[42]);
    final effectiveClock = clock ?? FakeClock();
    final effectiveAudio = audioService ?? FakeAudioService();

    final persistUseCase = effectiveSavedSession == null
        ? null
        : PersistSessionUseCase(savedSessionRepository: effectiveSavedSession);
    final recordUseCase = RecordGameResultUseCase(
      progressRepository: effectiveProgress,
    );
    final startUseCase = StartGameUseCase<TCell, TMove, TState>(
      progressRepository: effectiveProgress,
      seedGenerator: effectiveSeeds,
      savedSessionRepository: effectiveSavedSession,
      persistSessionUseCase: persistUseCase,
      observerFactory: observerFactory,
    );
    final effectiveSubmitUseCase =
        submitMoveUseCase ??
        SubmitMoveUseCase<TCell, TMove, TState>(
          recordGameResultUseCase: enableProgressRecording
              ? recordUseCase
              : null,
          persistSessionUseCase: persistUseCase,
        );
    final undoUseCase = UndoMoveUseCase<TCell, TMove, TState>(
      persistSessionUseCase: persistUseCase,
    );
    final redoUseCase = RedoMoveUseCase<TCell, TMove, TState>(
      persistSessionUseCase: persistUseCase,
    );
    final continueUseCase = ContinueGameUseCase<TCell, TMove, TState>(
      persistSessionUseCase: persistUseCase,
    );

    return ApplicationGameHarness._(
      factory: factory,
      progressRepo: effectiveFakeProgress,
      effectiveProgressRepo: effectiveProgress,
      savedSessionRepo: effectiveSavedSession,
      seedGenerator: effectiveSeeds,
      clock: effectiveClock,
      audioService: effectiveAudio,
      persistSessionUseCase: persistUseCase,
      recordGameResultUseCase: recordUseCase,
      startGameUseCase: startUseCase,
      submitMoveUseCase: effectiveSubmitUseCase,
      undoMoveUseCase: undoUseCase,
      redoMoveUseCase: redoUseCase,
      continueGameUseCase: continueUseCase,
    );
  }

  /// Builds a configurable variant-agnostic [StubVariantFactory] backed by
  /// [FakeCell], [FakeMove], [FakeState], and [StubRules].
  static StubVariantFactory<FakeCell, FakeMove, FakeState> fakeVariantFactory({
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
    IGameRules<FakeCell, FakeMove, FakeState> Function(IRandomSource rng)?
    rulesBuilder,
    IScoringPolicy<FakeState>? scoring,
    FakeState Function(
      IGameConfig cfg,
      IRandomSource? rng,
      IPieceSource<Piece<FakeCell>>? pieceSource,
    )?
    initialStateWithContextBuilder,
  }) {
    final effectiveHistoryBuilder =
        historyBuilder ??
        (undoLimit == null
            ? null
            : () => BoundedUndoHistory<FakeState>(
                limit: undoLimit,
                allowRedo: allowRedo,
              ));
    return StubVariantFactory<FakeCell, FakeMove, FakeState>(
      gameId: gameId,
      mode: mode,
      isTimed: isTimed,
      rulesBuilder:
          rulesBuilder ??
          (rng) => continuable
              ? ContinuableStubRules(rng: rng)
              : StubRules(rng: rng),
      scoring: scoring ?? FixedScoringPolicy(pointsPerTurn),
      initialStateWithContextBuilder:
          initialStateWithContextBuilder ??
          (cfg, rng, _) => FakeState(
            board: BoardBuilder.hex<FakeCell>(radius: boardRadius).build(),
            lastSpawnedRoll: rollInitialRandom ? rng?.nextInt(10000) : null,
          ),
      historyBuilder: effectiveHistoryBuilder,
    );
  }

  /// Variant-agnostic application harness preset built on [FakeCell] and
  /// [StubRules].
  static ApplicationGameHarness<FakeCell, FakeMove, FakeState> fake({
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
  }) => ApplicationGameHarness<FakeCell, FakeMove, FakeState>(
    factory:
        factory ??
        fakeVariantFactory(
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

  /// Sociable `hexa_lines` application harness preset.
  static ApplicationGameHarness<HexColor, LinesMove, LinesState> hexaLines({
    HexaLinesFactory? factory,
    FakeProgressRepository? progressRepo,
    FakeSavedSessionRepository? savedSessionRepo,
    bool enableSavedSession = true,
    FakeSeedGenerator? seedGenerator,
    Iterable<int>? seeds,
  }) => ApplicationGameHarness<HexColor, LinesMove, LinesState>(
    factory: factory ?? HexaLinesFactory(),
    progressRepo: progressRepo,
    savedSessionRepo: savedSessionRepo,
    enableSavedSession: enableSavedSession,
    seedGenerator: seedGenerator,
    seeds: seeds,
  );

  // ---------------------------------------------------------------------------
  // Intent-revealing setup helpers (do not mutate save counters)
  // ---------------------------------------------------------------------------

  void givenProgress(Progress progress) {
    if (!identical(_effectiveProgressRepo, progressRepo)) {
      throw StateError(
        'Cannot seed FakeProgressRepository when progressRepositoryOverride is configured.',
      );
    }
    progressRepo.seed(progress);
  }

  void givenHighScore(int bestScore, {String? gameId}) {
    givenProgress(
      ProgressMother.highScore(
        gameId: gameId ?? factory.gameId,
        bestScore: bestScore,
      ),
    );
  }

  void givenSavedSession(SavedSession<Object?> savedSession) {
    final repo = savedSessionRepo;
    if (repo == null) {
      throw StateError(
        'Cannot seed a SavedSession when savedSessionRepo is not enabled on this harness.',
      );
    }
    repo.seed(savedSession);
  }

  // ---------------------------------------------------------------------------
  // Direct application use-case driver methods
  // ---------------------------------------------------------------------------

  Future<StartGameOutput<TCell, TMove, TState>> startRunningGame({
    IGameConfig? config,
    int? seedOverride,
    IClock? clock,
    bool resume = false,
  }) => startGameUseCase(
    StartGameInput<TCell, TMove, TState>(
      factory: factory,
      config: config,
      seedOverride: seedOverride,
      clock: clock ?? (factory.isTimed ? this.clock : null),
      resume: resume,
    ),
  );

  /// Starts a fresh [RunningGame] through a standalone [StartGameUseCase]
  /// without reading or discarding [savedSessionRepo], isolating downstream
  /// use-case tests that assert exact fake repository counters.
  Future<RunningGame<TCell, TMove, TState>> startIsolatedGame({
    IGameConfig? config,
    int? seedOverride,
    IClock? clock,
  }) async {
    final output = await StartGameUseCase<TCell, TMove, TState>(
      progressRepository: FakeProgressRepository(),
      seedGenerator: seedGenerator,
    )(
      StartGameInput<TCell, TMove, TState>(
        factory: factory,
        config: config,
        seedOverride: seedOverride,
        clock: clock ?? (factory.isTimed ? this.clock : null),
      ),
    );
    return output.runningGame;
  }

  Future<SubmitMoveOutput<TCell, TState>> submitMoveTo(
    RunningGame<TCell, TMove, TState> runningGame,
    TMove move,
  ) => submitMoveUseCase(
    SubmitMoveInput<TCell, TMove, TState>(
      runningGame: runningGame,
      move: move,
    ),
  );

  Future<UndoMoveOutput<TCell, TState>> undoOn(
    RunningGame<TCell, TMove, TState> runningGame,
  ) => undoMoveUseCase(
    UndoMoveInput<TCell, TMove, TState>(runningGame: runningGame),
  );

  Future<RedoMoveOutput<TCell, TState>> redoOn(
    RunningGame<TCell, TMove, TState> runningGame,
  ) => redoMoveUseCase(
    RedoMoveInput<TCell, TMove, TState>(runningGame: runningGame),
  );

  Future<ContinueGameOutput<TCell, TState>> continuePlayOn(
    RunningGame<TCell, TMove, TState> runningGame,
  ) => continueGameUseCase(
    ContinueGameInput<TCell, TMove, TState>(runningGame: runningGame),
  );

  Future<void> checkpoint(RunningGame<TCell, TMove, TState> runningGame) {
    final persist = persistSessionUseCase;
    if (persist == null) {
      throw StateError(
        'Cannot checkpoint without savedSessionRepo enabled on this harness.',
      );
    }
    return persist(PersistSessionInput.checkpoint(runningGame));
  }

  Future<void> discardSavedSession([String? gameId]) {
    final persist = persistSessionUseCase;
    if (persist == null) {
      throw StateError(
        'Cannot discard SavedSession without savedSessionRepo enabled on this harness.',
      );
    }
    return persist(PersistSessionInput.discard(gameId ?? factory.gameId));
  }
}
