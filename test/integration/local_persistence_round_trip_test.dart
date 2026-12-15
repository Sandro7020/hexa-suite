import 'dart:io';

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:test/test.dart';

import '../_support/fakes/fake_clock.dart';
import '../_support/fakes/fake_seed_generator.dart';
import '../_support/fakes/in_memory_level_document_source.dart';
import '../_support/mothers/hexa_merge_mother.dart';
import '../_support/mothers/progress_mother.dart';
import '../_support/mothers/session_mother.dart';

/// In-memory row-backed [IProgressRepository] exercising the real
/// [ProgressRowMapper] serialization/deserialization boundary without booting
/// a real SQLite engine (`ADR-0004`, `ADR-0009`).
final class _RowBackedProgressRepository implements IProgressRepository {
  static const ProgressRowMapper _mapper = ProgressRowMapper();
  static const String _profileId = PersistenceSchema.defaultProfileId;
  final Map<String, Map<String, Object?>> _progressRows =
      <String, Map<String, Object?>>{};
  final Map<String, List<Map<String, Object?>>> _levelRows =
      <String, List<Map<String, Object?>>>{};
  final Map<String, List<Map<String, Object?>>> _metricRows =
      <String, List<Map<String, Object?>>>{};
  int _clockMs = 1764500000000;

  @override
  Future<Progress?> get(String gameId) async {
    final row = _progressRows[gameId];
    if (row == null) return null;
    final levels = _levelRows[gameId] ?? const <Map<String, Object?>>[];
    final metrics = _metricRows[gameId] ?? const <Map<String, Object?>>[];
    return _mapper.fromRows(row, levels, metricRows: metrics);
  }

  @override
  Future<Map<String, Progress>> getAll() async {
    final allProgressRows = _progressRows.values.toList();
    final allLevelRows = <Map<String, Object?>>[
      for (final rows in _levelRows.values) ...rows,
    ];
    final allMetricRows = <Map<String, Object?>>[
      for (final rows in _metricRows.values) ...rows,
    ];
    return _mapper.fromAllRows(
      allProgressRows,
      allLevelRows,
      metricRows: allMetricRows,
      profileId: _profileId,
    );
  }

  @override
  Future<void> save(Progress progress) async {
    _clockMs += 1000;
    _progressRows[progress.gameId] = _mapper.toProgressRow(
      progress,
      profileId: _profileId,
      updatedAtMs: _clockMs,
    );
    _levelRows[progress.gameId] = _mapper.toLevelRecordRows(
      progress,
      profileId: _profileId,
    );
    _metricRows[progress.gameId] = _mapper.toMetricRows(
      progress,
      profileId: _profileId,
    );
  }
}

/// In-memory row-backed [ISavedSessionRepository] exercising the real
/// [SavedSessionMapper] and [SessionStateCodecRegistry], including self-healing
/// deletion of corrupt rows and safe no-op for unregistered codecs (`UC-015 E1`).
final class _RowBackedSavedSessionRepository
    implements ISavedSessionRepository {
  static const String _profileId = PersistenceSchema.defaultProfileId;
  final SavedSessionMapper _mapper;
  final Map<String, Map<String, Object?>> _rows =
      <String, Map<String, Object?>>{};
  int _clockMs = 1764500000000;

  _RowBackedSavedSessionRepository({required SessionStateCodecRegistry codecs})
    : _mapper = SavedSessionMapper(codecs: codecs);

  void putRawRow(String gameId, Map<String, Object?> row) {
    _rows[gameId] = Map<String, Object?>.of(row);
  }

  bool containsRawRow(String gameId) => _rows.containsKey(gameId);

  @override
  Future<bool> hasSavedSession(String gameId) async {
    if (!_mapper.supports(gameId)) return false;
    return _rows.containsKey(gameId);
  }

  @override
  Future<void> save<TState>(SavedSession<TState> savedSession) async {
    if (!_mapper.supports(savedSession.gameId)) return;
    _clockMs += 1000;
    _rows[savedSession.gameId] = _mapper.toRow<TState>(
      savedSession,
      profileId: _profileId,
      updatedAtMs: _clockMs,
    );
  }

  @override
  Future<SavedSession<TState>?> load<TState>(String gameId) async {
    if (!_mapper.supports(gameId)) return null;
    final row = _rows[gameId];
    if (row == null) return null;
    try {
      return _mapper.fromRow<TState>(row);
    } on FormatException {
      _rows.remove(gameId);
      return null;
    }
  }

  @override
  Future<void> delete(String gameId) async {
    _rows.remove(gameId);
  }
}

final class _ScoreThresholdStarRule implements IStarRule {
  final int twoStars;
  final int threeStars;

  const _ScoreThresholdStarRule({
    required this.twoStars,
    required this.threeStars,
  });

  @override
  int calculateStars(GameResult result) {
    if (result.score.value >= threeStars) return 3;
    if (result.score.value >= twoStars) return 2;
    return 1;
  }
}

PlacePiece _findFirstValidLinesMove(LinesState state) {
  for (var slot = 0; slot < state.tray.length; slot++) {
    final piece = state.tray[slot];
    if (piece == null) continue;
    for (final origin in state.board.shape.cells()) {
      if (state.board.canPlace(piece, origin)) {
        return PlacePiece(slotIndex: slot, origin: origin);
      }
    }
  }
  throw StateError('No valid Hexa Lines move found on test board.');
}

Slide _findFirstValidMergeMove(MergeState<Tile> state) {
  final board = state.board;
  for (final direction in HexDirection.values) {
    for (final entry in board.cells.entries) {
      final next = entry.key + direction.delta;
      if (!board.shape.contains(next)) continue;
      final neighbor = board.get(next);
      if (neighbor == null || entry.value.canMerge(neighbor)) {
        return Slide(direction);
      }
    }
  }
  throw StateError('No valid Hexa Merge move found on test board.');
}

void main() {
  group('Local persistence sociable round-trip', () {
    late SessionStateCodecRegistry codecs;
    late _RowBackedProgressRepository progressRepo;
    late _RowBackedSavedSessionRepository sessionRepo;
    late PersistSessionUseCase persistSession;
    late RecordGameResultUseCase recordResult;
    late GameVariantRegistry variantRegistry;

    setUp(() {
      codecs = SessionStateCodecRegistry()
        ..register(const HexaLinesSessionStateCodec())
        ..register(const HexaMergeSessionStateCodec());
      progressRepo = _RowBackedProgressRepository();
      sessionRepo = _RowBackedSavedSessionRepository(codecs: codecs);
      persistSession = PersistSessionUseCase(savedSessionRepository: sessionRepo);
      recordResult = RecordGameResultUseCase(progressRepository: progressRepo);
      variantRegistry = GameVariantRegistry()
        ..register(HexaLinesFactory())
        ..register(HexaMergeFactory());
    });

    test(
      'should_restore_hexa_lines_state_and_continue_deterministically_when_resumed_from_persisted_row',
      () async {
        // Given — Play 2 moves in Hexa Lines (leaving 2 null gaps in the Tray)
        const seed = 20261130;
        final factory = HexaLinesFactory();
        final startUseCase = StartGameUseCase<HexColor, LinesMove, LinesState>(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const <int>[seed]),
          savedSessionRepository: sessionRepo,
          persistSessionUseCase: persistSession,
        );
        final submitUseCase =
            SubmitMoveUseCase<HexColor, LinesMove, LinesState>(
              persistSessionUseCase: persistSession,
              recordGameResultUseCase: recordResult,
            );
        final loadHome = LoadHomeUseCase(
          registry: variantRegistry,
          progressRepository: progressRepo,
          savedSessionRepository: sessionRepo,
        );

        final started = await startUseCase(StartGameInput(factory: factory));
        final referenceStarted = await StartGameUseCase<
          HexColor,
          LinesMove,
          LinesState
        >(
          progressRepository: _RowBackedProgressRepository(),
          seedGenerator: FakeSeedGenerator(const <int>[seed]),
        )(StartGameInput(factory: factory));

        for (var i = 0; i < 2; i++) {
          final move = _findFirstValidLinesMove(
            started.runningGame.session.state,
          );
          await submitUseCase(
            SubmitMoveInput(runningGame: started.runningGame, move: move),
          );
          referenceStarted.runningGame.engine.submit(move);
        }
        final remainingSlot = started.runningGame.session.state.tray.indexWhere(
          (piece) => piece != null,
        );
        final rotateMove = RotatePiece(slotIndex: remainingSlot, steps: 1);
        await submitUseCase(
          SubmitMoveInput(runningGame: started.runningGame, move: rotateMove),
        );
        referenceStarted.runningGame.engine.submit(rotateMove);
        final homeBeforeResume = await loadHome();

        // When — Simulate cold restart, resume, and play 3 more moves across a tray refill
        final resumed = await startUseCase(
          StartGameInput(factory: factory, resume: true),
        );
        final restoredSessionSnapshot = resumed.runningGame.session;
        for (var i = 0; i < 3; i++) {
          final nextMove = _findFirstValidLinesMove(
            resumed.runningGame.session.state,
          );
          await submitUseCase(
            SubmitMoveInput(runningGame: resumed.runningGame, move: nextMove),
          );
          referenceStarted.runningGame.engine.submit(nextMove);
        }

        // Then — Home reported resumable state, resume matched exactly, and future turns match uninterrupted run
        final linesSummary = homeBeforeResume.variants.firstWhere(
          (v) => v.gameId == HexaLinesFactory.defaultGameId,
        );
        expect(linesSummary.hasSavedSession, isTrue);
        expect(resumed.resumed, isTrue);
        expect(restoredSessionSnapshot, equals(started.runningGame.session));
        expect(
          restoredSessionSnapshot.state.tray.where((p) => p == null),
          hasLength(2),
        );
        expect(
          resumed.runningGame.session,
          equals(referenceStarted.runningGame.session),
        );
      },
    );

    test(
      'should_restore_hexa_merge_state_and_spawn_identical_tiles_when_resumed_from_persisted_row',
      () async {
        // Given — Play 3 slides in Hexa Merge and checkpoint into serialized rows
        const seed = 88421;
        final factory = HexaMergeFactory();
        final startUseCase = StartGameUseCase<Tile, Slide, MergeState<Tile>>(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const <int>[seed]),
          savedSessionRepository: sessionRepo,
          persistSessionUseCase: persistSession,
        );
        final submitUseCase = SubmitMoveUseCase<Tile, Slide, MergeState<Tile>>(
          persistSessionUseCase: persistSession,
          recordGameResultUseCase: recordResult,
        );

        final started = await startUseCase(StartGameInput(factory: factory));
        final referenceStarted = await StartGameUseCase<
          Tile,
          Slide,
          MergeState<Tile>
        >(
          progressRepository: _RowBackedProgressRepository(),
          seedGenerator: FakeSeedGenerator(const <int>[seed]),
        )(StartGameInput(factory: factory));

        for (var i = 0; i < 3; i++) {
          final move = _findFirstValidMergeMove(
            started.runningGame.session.state,
          );
          await submitUseCase(
            SubmitMoveInput(runningGame: started.runningGame, move: move),
          );
          referenceStarted.runningGame.engine.submit(move);
        }

        // When — Simulate cold restart, resume, and play 3 more slides
        final resumed = await startUseCase(
          StartGameInput(factory: factory, resume: true),
        );
        final restoredSessionSnapshot = resumed.runningGame.session;
        final followUpAccepted = <bool>[];
        for (var i = 0; i < 3; i++) {
          final nextMove = _findFirstValidMergeMove(
            resumed.runningGame.session.state,
          );
          final outcome = await submitUseCase(
            SubmitMoveInput(runningGame: resumed.runningGame, move: nextMove),
          );
          followUpAccepted.add(outcome.turnResult.accepted);
          referenceStarted.runningGame.engine.submit(nextMove);
        }

        // Then — Restored board/target/score matched and subsequent RNG tile spawns are identical
        expect(resumed.resumed, isTrue);
        expect(restoredSessionSnapshot, equals(started.runningGame.session));
        expect(followUpAccepted, everyElement(isTrue));
        expect(
          resumed.runningGame.session,
          equals(referenceStarted.runningGame.session),
        );
      },
    );

    test(
      'should_discard_saved_session_when_starting_fresh_game',
      () async {
        // Given — A persisted mid-game Hexa Lines session
        final factory = HexaLinesFactory();
        final startUseCase = StartGameUseCase<HexColor, LinesMove, LinesState>(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const <int>[101, 202]),
          savedSessionRepository: sessionRepo,
          persistSessionUseCase: persistSession,
        );
        final submitUseCase =
            SubmitMoveUseCase<HexColor, LinesMove, LinesState>(
              persistSessionUseCase: persistSession,
              recordGameResultUseCase: recordResult,
            );
        final firstGame = await startUseCase(StartGameInput(factory: factory));
        final firstMove = _findFirstValidLinesMove(
          firstGame.runningGame.session.state,
        );
        await submitUseCase(
          SubmitMoveInput(runningGame: firstGame.runningGame, move: firstMove),
        );

        // When — Player starts a fresh game instead of resuming
        final freshGame = await startUseCase(
          StartGameInput(factory: factory, resume: false),
        );

        // Then — Stale saved session is deleted
        expect(freshGame.resumed, isFalse);
        expect(await sessionRepo.hasSavedSession('hexa_lines'), isFalse);
      },
    );

    test(
      'should_preserve_continuable_victory_round_trip_continued_play_and_persist_progress_when_merge_wins',
      () async {
        // Given — A persisted mid-game Hexa Merge session positioned one slide from Target Tile victory
        final factory = HexaMergeFactory(
          boardRadius: 1,
          targetTile: Tile(4),
          initialTileCount: 0,
        );
        final startUseCase = StartGameUseCase<Tile, Slide, MergeState<Tile>>(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const <int>[303]),
          savedSessionRepository: sessionRepo,
          persistSessionUseCase: persistSession,
        );
        final submitUseCase = SubmitMoveUseCase<Tile, Slide, MergeState<Tile>>(
          persistSessionUseCase: persistSession,
          recordGameResultUseCase: recordResult,
        );
        final continueUseCase =
            ContinueGameUseCase<Tile, Slide, MergeState<Tile>>(
              persistSessionUseCase: persistSession,
            );
        final loadHome = LoadHomeUseCase(
          registry: variantRegistry,
          progressRepository: progressRepo,
          savedSessionRepository: sessionRepo,
        );

        await sessionRepo.save<MergeState<Tile>>(
          SessionMother.hexaMerge(
            board: HexaMergeMother.mergeablePairBoard(radius: 1, value: 2),
            target: Tile(4),
            score: 100,
            moveCount: 2,
            seed: 303,
          ),
        );
        final started = await startUseCase(
          StartGameInput(factory: factory, resume: true),
        );

        // When — Winning slide reaches Target Tile(4)
        final outcome = await submitUseCase(
          SubmitMoveInput(
            runningGame: started.runningGame,
            move: const Slide(HexDirection.e),
          ),
        );
        final homeAtVictory = await loadHome();

        // Then — Continuable victory preserves SavedSession AND persists Progress for Home
        expect(outcome.turnResult.session.status, equals(GameStatus.won));
        expect(started.runningGame.continuable?.canContinue, isTrue);
        expect(await sessionRepo.hasSavedSession('hexa_merge'), isTrue);
        final mergeAtVictory = homeAtVictory.variants.firstWhere(
          (v) => v.gameId == HexaMergeFactory.defaultGameId,
        );
        expect(mergeAtVictory.bestScore, equals(104));
        expect(mergeAtVictory.hasRecord, isTrue);
        expect(mergeAtVictory.hasSavedSession, isTrue);

        // When — App relaunches and resumes from row-backed SavedSession
        final resumedAtVictory = await startUseCase(
          StartGameInput(factory: factory, resume: true),
        );

        // Then — Restored in VictoryPhase with canContinue == true
        expect(resumedAtVictory.resumed, isTrue);
        expect(
          resumedAtVictory.runningGame.session.status,
          equals(GameStatus.won),
        );
        expect(resumedAtVictory.runningGame.continuable?.canContinue, isTrue);
        expect(
          resumedAtVictory.runningGame.session.state.isContinued,
          isFalse,
        );

        // When — Player chooses Keep going -> checkpoints Continued Play through codec & mapper
        final continued = await continueUseCase(
          ContinueGameInput(runningGame: resumedAtVictory.runningGame),
        );
        expect(continued.continued, isTrue);
        expect(continued.session.status, equals(GameStatus.playing));
        expect(continued.session.state.isContinued, isTrue);

        // When — App relaunches mid-run and makes another slide
        final resumedContinued = await startUseCase(
          StartGameInput(factory: factory, resume: true),
        );
        expect(resumedContinued.resumed, isTrue);
        expect(
          resumedContinued.runningGame.session.status,
          equals(GameStatus.playing),
        );
        expect(resumedContinued.runningGame.session.state.isContinued, isTrue);
        final nextSlide = await submitUseCase(
          SubmitMoveInput(
            runningGame: resumedContinued.runningGame,
            move: const Slide(HexDirection.w),
          ),
        );
        expect(nextSlide.turnResult.session.status, equals(GameStatus.playing));
        expect(nextSlide.turnResult.events.whereType<Victory>(), isEmpty);

        // When — Explicit discard clears SavedSession for Home
        await persistSession(
          const PersistSessionInput.discard(HexaMergeFactory.defaultGameId),
        );
        final homeAfterDiscard = await loadHome();
        final mergeAfterDiscard = homeAfterDiscard.variants.firstWhere(
          (v) => v.gameId == HexaMergeFactory.defaultGameId,
        );
        expect(await sessionRepo.hasSavedSession('hexa_merge'), isFalse);
        expect(mergeAfterDiscard.hasSavedSession, isFalse);
      },
    );

    test(
      'should_preserve_monotonic_best_score_when_retry_finishes_with_lower_score',
      () async {
        // Given — Recorded high score of 1250 for hexa_lines
        await recordResult(
          const RecordGameResultInput(
            gameId: 'hexa_lines',
            progressModel: HighScoreProgress(),
            score: Score(1250),
            status: GameStatus.lost,
            moveCount: 15,
            elapsed: Duration(seconds: 90),
          ),
        );

        // When — Subsequent game ends with a lower score of 400
        final retryResult = await recordResult(
          const RecordGameResultInput(
            gameId: 'hexa_lines',
            progressModel: HighScoreProgress(),
            score: Score(400),
            status: GameStatus.lost,
            moveCount: 5,
            elapsed: Duration(seconds: 20),
          ),
        );
        final stored = await progressRepo.get('hexa_lines');

        // Then — Best score remains 1250
        expect(retryResult.isNewBest, isFalse);
        expect(stored?.bestScore, equals(1250));
      },
    );

    test(
      'should_preserve_monotonic_level_records_when_persisted_through_progress_row_mapper',
      () async {
        // Given — Level-based progress model (ready for hexa_fit)
        const progressModel = LevelStarsProgress(
          starRule: _ScoreThresholdStarRule(twoStars: 300, threeStars: 500),
        );

        // When — First win earns 3 stars in 6 moves / 25s; retry earns 2 stars in 5 moves / 30s
        await recordResult(
          const RecordGameResultInput(
            gameId: 'hexa_fit',
            progressModel: progressModel,
            score: Score(550),
            status: GameStatus.won,
            moveCount: 6,
            elapsed: Duration(seconds: 25),
            levelId: 'level_01',
          ),
        );
        await recordResult(
          const RecordGameResultInput(
            gameId: 'hexa_fit',
            progressModel: progressModel,
            score: Score(350),
            status: GameStatus.won,
            moveCount: 5,
            elapsed: Duration(seconds: 30),
            levelId: 'level_01',
          ),
        );

        // Then — Relational row round-trip preserves best stars, score, fewest moves, shortest elapsed
        final stored = await progressRepo.get('hexa_fit');
        expect(stored, isNotNull);
        expect(stored!.bestScore, equals(550));
        expect(
          stored.levelRecords['level_01'],
          equals(
            ProgressMother.levelRecord(
              stars: 3,
              bestScore: 550,
              bestMoves: 5,
              bestElapsed: const Duration(seconds: 25),
            ),
          ),
        );
      },
    );

    test(
      'should_self_heal_corrupt_saved_session_row_and_start_fresh_when_resuming',
      () async {
        // Given — Corrupt row stored in saved_sessions for hexa_lines (`UC-015 E1`)
        sessionRepo.putRawRow('hexa_lines', <String, Object?>{
          SavedSessionsTable.colProfileId: PersistenceSchema.defaultProfileId,
          SavedSessionsTable.colGameId: 'hexa_lines',
          SavedSessionsTable.colSeed: 123,
          SavedSessionsTable.colScore: 50,
          SavedSessionsTable.colStatus: 'playing',
          SavedSessionsTable.colMoveCount: 2,
          SavedSessionsTable.colRngState: 99,
          SavedSessionsTable.colStateJson: '{corrupted_json',
          SavedSessionsTable.colSchemaVersion:
              PersistenceSchema.sessionPayloadSchemaVersion,
          SavedSessionsTable.colUpdatedAt: 1764500000000,
        });

        final startUseCase = StartGameUseCase<HexColor, LinesMove, LinesState>(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const <int>[555]),
          savedSessionRepository: sessionRepo,
          persistSessionUseCase: persistSession,
        );

        // When
        final started = await startUseCase(
          StartGameInput(factory: HexaLinesFactory(), resume: true),
        );

        // Then — Corrupt row was deleted and a clean new session started
        expect(started.resumed, isFalse);
        expect(started.runningGame.seed, equals(555));
        expect(started.runningGame.session.moveCount, equals(0));
        expect(sessionRepo.containsRawRow('hexa_lines'), isFalse);
      },
    );

    test(
      'should_safely_ignore_save_and_return_empty_when_variant_has_no_registered_codec',
      () async {
        // Given — Unregistered future variant `hexa_fit`
        final unsaved = SessionMother.savedSession<String>(
          gameId: 'hexa_fit',
          state: 'placeholder',
          seed: 7,
          score: const Score(10),
          moveCount: 1,
          includeRng: false,
        );

        // When
        await sessionRepo.save(unsaved);

        // Then
        expect(await sessionRepo.hasSavedSession('hexa_fit'), isFalse);
        expect(await sessionRepo.load<String>('hexa_fit'), isNull);
      },
    );

    test(
      'should_persist_hexa_fit_level_record_and_unlock_next_level_when_solved_and_reloaded_from_rows',
      () async {
        // Given — Real bundled level catalog + HexaFitFactory wired to row-backed persistence
        final catalogRepo = CatalogLevelRepository(
          source: InMemoryLevelDocumentSource(
            File('assets/levels/levels.json').readAsStringSync(),
          ),
          mappers: const <ILevelMapper>[HexaFitLevelMapper()],
        );
        final fitFactory = HexaFitFactory(
          catalog: CatalogFitLevelCatalog(repository: catalogRepo),
        );
        variantRegistry.register(fitFactory);

        final level1Config = await FindLevelUseCase(
          catalogRepository: catalogRepo,
        )((gameId: HexaFitFactory.defaultGameId, levelId: 'hexa_fit_01'));
        expect(level1Config, isNotNull);

        final clock = FakeClock();
        final startUseCase = StartGameUseCase<PieceId, FitMove, FitState>(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const <int>[1]),
        );
        final submitUseCase = SubmitMoveUseCase<PieceId, FitMove, FitState>(
          recordGameResultUseCase: recordResult,
        );
        final loadLevels = LoadLevelListUseCase(
          catalogRepository: catalogRepo,
          progressRepository: progressRepo,
        );
        final loadHome = LoadHomeUseCase(
          registry: variantRegistry,
          progressRepository: progressRepo,
          savedSessionRepository: sessionRepo,
          levelCatalogRepository: catalogRepo,
        );

        // When — Play and solve bundled level 1 within Par, then reload Home and Level List
        final started = await startUseCase(
          StartGameInput<PieceId, FitMove, FitState>(
            factory: fitFactory,
            config: level1Config,
            clock: clock,
          ),
        );
        clock.advance(const Duration(seconds: 12));
        for (final move in const <FitMove>[
          FitPlacePiece(pieceId: PieceId(0), origin: Coord(-1, -1)),
          FitPlacePiece(pieceId: PieceId(1), origin: Coord(0, -1)),
          FitPlacePiece(pieceId: PieceId(2), origin: Coord(0, 0)),
        ]) {
          await submitUseCase(
            SubmitMoveInput<PieceId, FitMove, FitState>(
              runningGame: started.runningGame,
              move: move,
            ),
          );
        }

        final levelList = await loadLevels(HexaFitFactory.defaultGameId);
        final home = await loadHome();

        // Then — Level 1 persisted with 3 stars, Level 2 unlocked, Level 3 locked, no SavedSession
        expect(started.runningGame.session.status, equals(GameStatus.won));
        expect(levelList.levels[0].levelId, equals('hexa_fit_01'));
        expect(levelList.levels[0].status, equals(LevelStatus.completed));
        expect(levelList.levels[0].stars, equals(3));
        expect(levelList.levels[1].levelId, equals('hexa_fit_02'));
        expect(levelList.levels[1].status, equals(LevelStatus.available));
        expect(levelList.levels[2].levelId, equals('hexa_fit_03'));
        expect(levelList.levels[2].status, equals(LevelStatus.locked));

        final fitSummary = home.variants.firstWhere(
          (v) => v.gameId == HexaFitFactory.defaultGameId,
        );
        expect(fitSummary.hasSavedSession, isFalse);
        expect(fitSummary.levelProgress?.completedCount, equals(1));
        expect(fitSummary.levelProgress?.earnedStars, equals(3));
        expect(
          await sessionRepo.hasSavedSession(HexaFitFactory.defaultGameId),
          isFalse,
        );
        expect(
          sessionRepo.containsRawRow(HexaFitFactory.defaultGameId),
          isFalse,
        );
      },
    );

    test(
      'should_preserve_monotonic_hexa_fit_level_record_across_retries_when_persisted_through_progress_row_mapper',
      () async {
        // Given — Bundled hexa_fit_01 (parMoves: 4, parTime: 35s)
        final catalogRepo = CatalogLevelRepository(
          source: InMemoryLevelDocumentSource(
            File('assets/levels/levels.json').readAsStringSync(),
          ),
          mappers: const <ILevelMapper>[HexaFitLevelMapper()],
        );
        final fitFactory = HexaFitFactory(
          catalog: CatalogFitLevelCatalog(repository: catalogRepo),
        );
        final level1Config = await FindLevelUseCase(
          catalogRepository: catalogRepo,
        )((gameId: HexaFitFactory.defaultGameId, levelId: 'hexa_fit_01'));
        final startUseCase = StartGameUseCase<PieceId, FitMove, FitState>(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const <int>[1]),
        );
        final submitUseCase = SubmitMoveUseCase<PieceId, FitMove, FitState>(
          recordGameResultUseCase: recordResult,
        );

        Future<void> solveLevel({
          required int elapsedSeconds,
          required int extraRotationPairs,
        }) async {
          final clock = FakeClock();
          final started = await startUseCase(
            StartGameInput<PieceId, FitMove, FitState>(
              factory: fitFactory,
              config: level1Config,
              clock: clock,
            ),
          );
          clock.advance(Duration(seconds: elapsedSeconds));
          final moves = <FitMove>[
            for (var i = 0; i < extraRotationPairs; i++) ...const <FitMove>[
              FitRotatePiece(pieceId: PieceId(0), steps: 1),
              FitRotatePiece(pieceId: PieceId(0), steps: -1),
            ],
            const FitPlacePiece(pieceId: PieceId(0), origin: Coord(-1, -1)),
            const FitPlacePiece(pieceId: PieceId(1), origin: Coord(0, -1)),
            const FitPlacePiece(pieceId: PieceId(2), origin: Coord(0, 0)),
          ];
          for (final move in moves) {
            await submitUseCase(
              SubmitMoveInput<PieceId, FitMove, FitState>(
                runningGame: started.runningGame,
                move: move,
              ),
            );
          }
        }

        // When — Run 1: 5 moves (> par 4), 20s (<= par 35s) -> 2 stars
        await solveLevel(elapsedSeconds: 20, extraRotationPairs: 1);
        // Run 2: 3 moves (<= par 4), 50s (> par 35s) -> 2 stars
        await solveLevel(elapsedSeconds: 50, extraRotationPairs: 0);
        // Run 3: 3 moves (<= par 4), 25s (<= par 35s) -> 3 stars; keeps monotonic bestElapsed 20s
        await solveLevel(elapsedSeconds: 25, extraRotationPairs: 0);

        final stored = await progressRepo.get(HexaFitFactory.defaultGameId);

        // Then
        expect(stored, isNotNull);
        expect(
          stored!.levelRecords['hexa_fit_01'],
          equals(
            ProgressMother.levelRecord(
              stars: 3,
              bestScore: 8,
              bestMoves: 3,
              bestElapsed: const Duration(seconds: 20),
            ),
          ),
        );
      },
    );

    test(
      'should_persist_highest_tile_metric_through_row_mapper_and_raise_next_session_target_when_restarted',
      () async {
        // Given — Record hexa_merge win with highest_tile: 2048 into row-backed persistence
        await recordResult(
          const RecordGameResultInput(
            gameId: HexaMergeFactory.defaultGameId,
            progressModel: HighScoreProgress(),
            score: Score(12000),
            status: GameStatus.won,
            moveCount: 80,
            metrics: <String, int>{
              HexaMergeFactory.highestTileMetricKey: 2048,
            },
          ),
        );
        // Subsequent lower-tile loss must not downgrade highest_tile
        await recordResult(
          const RecordGameResultInput(
            gameId: HexaMergeFactory.defaultGameId,
            progressModel: HighScoreProgress(),
            score: Score(2000),
            status: GameStatus.lost,
            moveCount: 18,
            metrics: <String, int>{
              HexaMergeFactory.highestTileMetricKey: 512,
            },
          ),
        );

        final startUseCase = StartGameUseCase<Tile, Slide, MergeState<Tile>>(
          progressRepository: progressRepo,
          seedGenerator: FakeSeedGenerator(const <int>[909]),
        );

        // When — Start a fresh Hexa Merge session backed by row-mapped SQLite v6 persistence
        final fresh = await startUseCase(
          StartGameInput(factory: HexaMergeFactory()),
        );

        // Then — Persisted highest_tile stayed 2048 and raised the new Target Tile to 4096
        final stored = await progressRepo.get(HexaMergeFactory.defaultGameId);
        expect(
          stored?.metrics,
          equals(const <String, int>{
            HexaMergeFactory.highestTileMetricKey: 2048,
          }),
        );
        expect(fresh.runningGame.session.state.target, equals(Tile(4096)));
      },
    );
  });
}
