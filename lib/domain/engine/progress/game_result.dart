import '../../internal/value_equality.dart';
import '../core/game_status.dart';
import '../core/score.dart';

/// Immutable summary of a finished [GameSession] used to update [Progress].
final class GameResult {
  final Score score;
  final GameStatus status;
  final int moveCount;
  final Duration elapsed;
  final String? levelId;
  final Map<String, int> metrics;

  const GameResult({
    required this.score,
    required this.status,
    required this.moveCount,
    required this.elapsed,
    this.levelId,
    this.metrics = const <String, int>{},
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GameResult &&
          other.score == score &&
          other.status == status &&
          other.moveCount == moveCount &&
          other.elapsed == elapsed &&
          other.levelId == levelId &&
          mapContentEquals(metrics, other.metrics);

  @override
  int get hashCode => Object.hash(
    score,
    status,
    moveCount,
    elapsed,
    levelId,
    mapContentHash(metrics),
  );
}
