import 'package:hexa/application/ports/saved_session_repository.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';

import 'hexa_lines_mother.dart';
import 'hexa_merge_mother.dart';

/// Pure-Dart Object Mother for [GameSession], [GameSnapshot], and
/// [SavedSession] aggregates (`ADR-0004`).
///
/// Keeps `application/`-layer [SavedSession] fixtures decoupled from pure-domain
/// variant mothers ([HexaLinesMother], [HexaMergeMother]).
final class SessionMother {
  const SessionMother._();

  static GameSession<TState> session<TState>({
    required TState state,
    Score score = Score.zero,
    GameStatus status = GameStatus.playing,
    int moveCount = 0,
  }) => GameSession<TState>(
    state: state,
    score: score,
    status: status,
    moveCount: moveCount,
  );

  static GameSnapshot<TState> snapshot<TState>({
    required TState state,
    Score score = Score.zero,
    GameStatus status = GameStatus.playing,
    int moveCount = 0,
    int? seed,
    int rngSteps = 0,
    RandomSnapshot? rng,
    bool includeRng = true,
  }) {
    final effectiveRng = _resolveRngSnapshot(
      explicitRng: rng,
      seed: seed,
      rngSteps: rngSteps,
      includeRng: includeRng,
    );
    return GameSnapshot<TState>(
      session: session<TState>(
        state: state,
        score: score,
        status: status,
        moveCount: moveCount,
      ),
      rng: effectiveRng,
    );
  }

  static SavedSession<TState> savedSession<TState>({
    required String gameId,
    required TState state,
    int seed = 42,
    Score score = Score.zero,
    GameStatus status = GameStatus.playing,
    int moveCount = 1,
    int rngSteps = 0,
    RandomSnapshot? rng,
    bool includeRng = true,
  }) => SavedSession<TState>(
    gameId: gameId,
    seed: seed,
    snapshot: snapshot<TState>(
      state: state,
      score: score,
      status: status,
      moveCount: moveCount,
      seed: seed,
      rngSteps: rngSteps,
      rng: rng,
      includeRng: includeRng,
    ),
  );

  static SavedSession<LinesState> hexaLines({
    HexBoard<HexColor>? board,
    int boardRadius = 4,
    Map<Coord, HexColor>? cells,
    List<Piece<HexColor>?>? tray,
    int streak = 0,
    int seed = 42,
    int score = 0,
    int moveCount = 1,
    GameStatus status = GameStatus.playing,
    int rngSteps = 0,
    RandomSnapshot? rng,
    bool includeRng = true,
  }) => savedSession<LinesState>(
    gameId: HexaLinesFactory.defaultGameId,
    state: HexaLinesMother.state(
      board: board,
      boardRadius: boardRadius,
      cells: cells,
      tray: tray,
      streak: streak,
    ),
    seed: seed,
    score: Score(score),
    status: status,
    moveCount: moveCount,
    rngSteps: rngSteps,
    rng: rng,
    includeRng: includeRng,
  );

  static SavedSession<MergeState<Tile>> hexaMerge({
    Map<Coord, Tile> cells = const <Coord, Tile>{},
    HexBoard<Tile>? board,
    int boardRadius = 2,
    Tile? target,
    bool isContinued = false,
    int score = 0,
    int moveCount = 1,
    int seed = 42,
    GameStatus status = GameStatus.playing,
    int rngSteps = 0,
    RandomSnapshot? rng,
    bool includeRng = true,
  }) => savedSession<MergeState<Tile>>(
    gameId: HexaMergeFactory.defaultGameId,
    state: HexaMergeMother.state(
      board: board,
      boardRadius: boardRadius,
      cells: board == null ? cells : null,
      target: target,
      isContinued: isContinued,
    ),
    seed: seed,
    score: Score(score),
    status: status,
    moveCount: moveCount,
    rngSteps: rngSteps,
    rng: rng,
    includeRng: includeRng,
  );

  static RandomSnapshot? _resolveRngSnapshot({
    required RandomSnapshot? explicitRng,
    required int? seed,
    required int rngSteps,
    required bool includeRng,
  }) {
    if (explicitRng != null) {
      return explicitRng;
    }
    if (!includeRng || seed == null) {
      return null;
    }
    final rng = SeededRandom(seed);
    for (var i = 0; i < rngSteps; i++) {
      rng.nextInt(100);
    }
    return rng.snapshot();
  }
}
