import 'game_result.dart';
import 'progress.dart';
import 'progress_model.dart';

/// Progress model for endless variants that monotonically retains the best
/// score and any variant-reported monotonic [Progress.metrics].
final class HighScoreProgress implements IProgressModel {
  const HighScoreProgress();

  @override
  Progress update(Progress current, GameResult result) => current.merge(
    Progress(
      gameId: current.gameId,
      bestScore: result.score.value,
      metrics: result.metrics,
    ),
  );
}
