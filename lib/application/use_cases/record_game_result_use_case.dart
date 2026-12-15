import 'package:hexa/domain/domain.dart';

import '../ports/progress_repository.dart';
import 'use_case.dart';

/// Input parameters for [RecordGameResultUseCase] (`UC-004`, `BR-G3`).
final class RecordGameResultInput {
  final String gameId;
  final IProgressModel progressModel;
  final Score score;
  final GameStatus status;
  final int moveCount;
  final Duration elapsed;
  final String? levelId;
  final Map<String, int> metrics;

  const RecordGameResultInput({
    required this.gameId,
    required this.progressModel,
    required this.score,
    required this.status,
    required this.moveCount,
    this.elapsed = Duration.zero,
    this.levelId,
    this.metrics = const <String, int>{},
  });
}

/// Result returned by [RecordGameResultUseCase] containing the updated
/// monotonic [Progress] and whether a new best score was achieved (`BR-G3`).
///
/// For a level result, [levelRecord] is what this attempt alone earned (e.g.
/// its stars) and [isNewLevelRecord] tells whether it improved the stored
/// [LevelRecord] (`UC-010`); both are empty when the variant's
/// [IProgressModel] keeps no per-level records.
final class RecordGameResultOutput {
  final Progress progress;
  final bool isNewBest;
  final LevelRecord? levelRecord;
  final bool isNewLevelRecord;

  const RecordGameResultOutput({
    required this.progress,
    required this.isNewBest,
    this.levelRecord,
    this.isNewLevelRecord = false,
  });
}

/// Single-responsibility use case recording terminal [Progress] monotonically
/// via the variant's [IProgressModel] and [IProgressRepository] (`BR-G3`,
/// `ADR-0008`).
final class RecordGameResultUseCase
    implements IUseCase<RecordGameResultInput, RecordGameResultOutput> {
  final IProgressRepository _progressRepository;

  const RecordGameResultUseCase({
    required this._progressRepository,
  });

  @override
  Future<RecordGameResultOutput> call(RecordGameResultInput input) async {
    final existing =
        (await _progressRepository.get(input.gameId)) ??
        Progress.empty(input.gameId);

    final result = GameResult(
      score: input.score,
      status: input.status,
      moveCount: input.moveCount,
      elapsed: input.elapsed,
      levelId: input.levelId,
      metrics: input.metrics,
    );

    final modelUpdated = input.progressModel.update(existing, result);
    final updated = existing.merge(modelUpdated);

    await _progressRepository.save(updated);

    final levelId = input.levelId;
    final LevelRecord? attempt;
    final bool isNewLevelRecord;
    if (levelId == null) {
      attempt = null;
      isNewLevelRecord = false;
    } else {
      // The attempt alone, scored by the same model against empty progress.
      attempt = input.progressModel
          .update(Progress.empty(input.gameId), result)
          .levelRecords[levelId];
      final stored = updated.levelRecords[levelId];
      isNewLevelRecord =
          stored != null && stored != existing.levelRecords[levelId];
    }

    return RecordGameResultOutput(
      progress: updated,
      isNewBest: updated.bestScore > existing.bestScore,
      levelRecord: attempt,
      isNewLevelRecord: isNewLevelRecord,
    );
  }
}
