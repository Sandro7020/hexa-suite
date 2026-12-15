import 'package:hexa/domain/domain.dart';

import '../audio/audio_game_observer.dart';
import '../ports/progress_repository.dart';
import '../ports/saved_session_repository.dart';
import '../ports/seed_generator.dart';
import 'persist_session_use_case.dart';
import 'running_game.dart';
import 'use_case.dart';

/// Factory callback creating a session-scoped [IGameObserver] for a `gameId`.
typedef GameObserverFactory = IGameObserver Function(String gameId);

/// Input parameters for [StartGameUseCase].
final class StartGameInput<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
> {
  final IGameVariantFactory<TCell, TMove, TState> factory;
  final IGameConfig? config;
  final int? seedOverride;
  final IClock? clock;
  final bool resume;

  const StartGameInput({
    required this.factory,
    this.config,
    this.seedOverride,
    this.clock,
    this.resume = false,
  });
}

/// Result returned by [StartGameUseCase] with the assembled [RunningGame] and
/// read-only [Progress] snapshot for the variant.
final class StartGameOutput<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
> {
  final RunningGame<TCell, TMove, TState> runningGame;
  final Progress progress;
  final bool progressLoadFailed;
  final bool resumed;

  const StartGameOutput({
    required this.runningGame,
    required this.progress,
    this.progressLoadFailed = false,
    this.resumed = false,
  });
}

/// Generic use case starting a clean, deterministically seeded [GameSession]
/// or resuming a [SavedSession] for any [IGameVariantFactory] (`UC-003`,
/// `UC-003 A1`, `ADR-0008`).
///
/// Reads existing [Progress] without mutating storage (`BR-001-2`). Progress
/// read failures are non-blocking and surfaced via
/// [StartGameOutput.progressLoadFailed].
final class StartGameUseCase<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
>
    implements
        IUseCase<
          StartGameInput<TCell, TMove, TState>,
          StartGameOutput<TCell, TMove, TState>
        > {
  final IProgressRepository _progressRepository;
  final ISeedGenerator _seedGenerator;
  final GameEngineAssembler _assembler;
  final ISavedSessionRepository? _savedSessionRepository;
  final IUseCase<PersistSessionInput, void>? _persistSessionUseCase;
  final GameObserverFactory? _observerFactory;

  const StartGameUseCase({
    required this._progressRepository,
    required this._seedGenerator,
    this._assembler = const GameEngineAssembler(),
    this._savedSessionRepository,
    this._persistSessionUseCase,
    this._observerFactory,
  });

  @override
  Future<StartGameOutput<TCell, TMove, TState>> call(
    StartGameInput<TCell, TMove, TState> input,
  ) async {
    SavedSession<TState>? saved;
    if (input.resume) {
      final savedSessionRepo = _savedSessionRepository;
      if (savedSessionRepo != null) {
        try {
          saved = await savedSessionRepo.load<TState>(input.factory.gameId);
        } catch (_) {
          saved = null;
        }
      }
    } else {
      final persistUseCase = _persistSessionUseCase;
      if (persistUseCase != null) {
        try {
          await persistUseCase(
            PersistSessionInput.discard(input.factory.gameId),
          );
        } catch (_) {
          // Non-blocking: starting a fresh game is never blocked by discard errors.
        }
      }
    }

    var progressLoadFailed = false;
    Progress? stored;
    try {
      stored = await _progressRepository.get(input.factory.gameId);
    } catch (_) {
      progressLoadFailed = true;
    }
    final progress = stored ?? Progress.empty(input.factory.gameId);

    final IGameConfig effectiveConfig;
    final int seed;
    final SeededRandom rng;
    final AssembledGame<TCell, TMove, TState> assembled;
    final bool resumed;

    if (saved != null) {
      seed = saved.seed;
      effectiveConfig = input.config ?? EndlessConfig(seed: seed);
      rng = SeededRandom(seed);
      assembled = _assembler.assemble(
        input.factory,
        effectiveConfig,
        rng: rng,
        clock: input.clock,
      );
      if (saved.snapshot.rng != null) {
        rng.restore(saved.snapshot.rng!);
      }
      assembled.engine.restore(saved.snapshot.session);
      resumed = true;
    } else {
      if (input.config != null) {
        effectiveConfig = input.config!;
        seed =
            input.seedOverride ??
            (effectiveConfig is EndlessConfig ? effectiveConfig.seed : 0);
      } else {
        seed = input.seedOverride ?? _seedGenerator.nextSeed();
        effectiveConfig = EndlessConfig(seed: seed);
      }
      rng = SeededRandom(seed);
      assembled = _assembler.assemble(
        input.factory,
        effectiveConfig,
        rng: rng,
        clock: input.clock,
        progress: progress,
      );
      resumed = false;
    }

    final observer = _observerFactory?.call(input.factory.gameId);
    if (observer != null) {
      assembled.engine.subscribe(observer);
    }

    final runningGame = RunningGame<TCell, TMove, TState>(
      gameId: input.factory.gameId,
      seed: seed,
      assembled: assembled,
      rng: rng,
      progressModel: input.factory.createProgressModel(),
      levelId: effectiveConfig is LevelConfig ? effectiveConfig.levelId : null,
      metricsExtractor: input.factory.extractMetrics,
      onDispose: observer == null
          ? const <void Function()>[ ]
          : <void Function()>[
              () {
                assembled.engine.unsubscribe(observer);
                if (observer is IDisposableGameObserver) {
                  observer.dispose();
                }
              },
            ],
    );

    return StartGameOutput<TCell, TMove, TState>(
      runningGame: runningGame,
      progress: progress,
      progressLoadFailed: progressLoadFailed,
      resumed: resumed,
    );
  }
}
