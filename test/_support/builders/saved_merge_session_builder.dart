import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';

import '../mothers/session_mother.dart';

/// Pure-Dart test builder for deterministic Hexa Merge [SavedSession] fixtures.
///
/// Delegates to [SessionMother.hexaMerge] to keep existing widget and
/// pure-Dart test imports clean.
SavedSession<MergeState<Tile>> buildSavedMergeSession({
  required Map<Coord, Tile> cells,
  int boardRadius = 2,
  Tile? target,
  bool isContinued = false,
  int score = 0,
  int moveCount = 1,
  int seed = 42,
  GameStatus status = GameStatus.playing,
}) => SessionMother.hexaMerge(
  cells: cells,
  boardRadius: boardRadius,
  target: target,
  isContinued: isContinued,
  score: score,
  moveCount: moveCount,
  seed: seed,
  status: status,
);
