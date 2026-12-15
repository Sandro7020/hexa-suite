import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../_support/fakes/fake_progress_repository.dart';
import '../_support/mothers/progress_mother.dart';

void main() {
  group('RecordGameResultUseCase', () {
    test(
      'should_persist_new_best_score_and_flag_is_new_best_when_no_prior_progress_exists',
      () async {
        // Given
        final progressRepo = FakeProgressRepository();
        final IUseCase<RecordGameResultInput, RecordGameResultOutput> useCase =
            RecordGameResultUseCase(progressRepository: progressRepo);

        // When
        final output = await useCase(
          const RecordGameResultInput(
            gameId: 'hexa_lines',
            progressModel: HighScoreProgress(),
            score: Score(320),
            status: GameStatus.lost,
            moveCount: 14,
          ),
        );

        // Then
        expect(
          output.progress,
          ProgressMother.highScore(gameId: 'hexa_lines', bestScore: 320),
        );
        expect(output.isNewBest, isTrue);
        expect(progressRepo.saveCount, 1);
        expect(
          progressRepo.snapshot['hexa_lines'],
          ProgressMother.highScore(gameId: 'hexa_lines', bestScore: 320),
        );
      },
    );

    test(
      'should_update_best_score_and_flag_is_new_best_when_score_beats_stored_best',
      () async {
        // Given
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'hexa_lines': ProgressMother.highScore(
              gameId: 'hexa_lines',
              bestScore: 500,
            ),
          },
        );
        final useCase = RecordGameResultUseCase(
          progressRepository: progressRepo,
        );

        // When
        final output = await useCase(
          const RecordGameResultInput(
            gameId: 'hexa_lines',
            progressModel: HighScoreProgress(),
            score: Score(750),
            status: GameStatus.lost,
            moveCount: 22,
          ),
        );

        // Then
        expect(output.progress.bestScore, 750);
        expect(output.isNewBest, isTrue);
        expect(progressRepo.saveCount, 1);
        expect(progressRepo.snapshot['hexa_lines']!.bestScore, 750);
      },
    );

    test(
      'should_preserve_prior_best_score_and_clear_is_new_best_when_score_is_lower_or_equal',
      () async {
        // Given
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'hexa_lines': ProgressMother.highScore(
              gameId: 'hexa_lines',
              bestScore: 900,
            ),
          },
        );
        final useCase = RecordGameResultUseCase(
          progressRepository: progressRepo,
        );

        // When — Lower score
        final lowerOutput = await useCase(
          const RecordGameResultInput(
            gameId: 'hexa_lines',
            progressModel: HighScoreProgress(),
            score: Score(400),
            status: GameStatus.lost,
            moveCount: 10,
          ),
        );

        // When — Equal score
        final equalOutput = await useCase(
          const RecordGameResultInput(
            gameId: 'hexa_lines',
            progressModel: HighScoreProgress(),
            score: Score(900),
            status: GameStatus.lost,
            moveCount: 25,
          ),
        );

        // Then — BR-G3 monotonic: bestScore never decreases and ties are not new records
        expect(lowerOutput.progress.bestScore, 900);
        expect(lowerOutput.isNewBest, isFalse);
        expect(equalOutput.progress.bestScore, 900);
        expect(equalOutput.isNewBest, isFalse);
        expect(progressRepo.snapshot['hexa_lines']!.bestScore, 900);
      },
    );

    test(
      'should_remain_monotonic_across_repeated_game_results_when_scores_fluctuate',
      () async {
        // Given
        final progressRepo = FakeProgressRepository();
        final useCase = RecordGameResultUseCase(
          progressRepository: progressRepo,
        );
        final scores = const <int>[100, 450, 200, 450, 820, 50];
        final expectedBests = const <int>[100, 450, 450, 450, 820, 820];
        final expectedNewBestFlags = const <bool>[
          true,
          true,
          false,
          false,
          true,
          false,
        ];

        // When / Then
        for (var i = 0; i < scores.length; i++) {
          final output = await useCase(
            RecordGameResultInput(
              gameId: 'hexa_lines',
              progressModel: const HighScoreProgress(),
              score: Score(scores[i]),
              status: GameStatus.lost,
              moveCount: i + 1,
            ),
          );
          expect(output.progress.bestScore, expectedBests[i]);
          expect(output.isNewBest, expectedNewBestFlags[i]);
        }
        expect(progressRepo.snapshot['hexa_lines']!.bestScore, 820);
      },
    );

    test(
      'should_propagate_exception_when_progress_repository_write_fails',
      () async {
        // Given
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'hexa_lines': ProgressMother.highScore(
              gameId: 'hexa_lines',
              bestScore: 200,
            ),
          },
          writeError: StateError('disk full'),
        );
        final useCase = RecordGameResultUseCase(
          progressRepository: progressRepo,
        );

        // When / Then
        await expectLater(
          () => useCase(
            const RecordGameResultInput(
              gameId: 'hexa_lines',
              progressModel: HighScoreProgress(),
              score: Score(600),
              status: GameStatus.lost,
              moveCount: 15,
            ),
          ),
          throwsA(isA<StateError>()),
        );
        expect(progressRepo.snapshot['hexa_lines']!.bestScore, 200);
      },
    );

    test(
      'should_return_the_attempt_record_and_flag_a_new_level_record_when_a_level_is_won_for_the_first_time',
      () async {
        // Given
        final useCase = RecordGameResultUseCase(
          progressRepository: FakeProgressRepository(),
        );

        // When
        final output = await useCase(_levelWin(moves: 4, stars: 2));

        // Then
        expect(output.levelRecord, _record(stars: 2, moves: 4));
        expect(output.isNewLevelRecord, isTrue);
      },
    );

    test(
      'should_return_the_worse_attempt_record_without_a_new_level_record_when_the_stored_record_is_better',
      () async {
        // Given — a 3-star, 2-move record is stored
        final progressRepo = FakeProgressRepository(
          initial: {
            'hexa_fit': ProgressMother.withLevels(
              gameId: 'hexa_fit',
              bestScore: 3,
              levelRecords: {'fit_1': _record(stars: 3, moves: 2)},
            ),
          },
        );
        final useCase = RecordGameResultUseCase(
          progressRepository: progressRepo,
        );

        // When
        final output = await useCase(_levelWin(moves: 4, stars: 1));

        // Then
        expect(output.levelRecord, _record(stars: 1, moves: 4));
        expect(output.isNewLevelRecord, isFalse);
        expect(
          progressRepo.snapshot['hexa_fit']!.levelRecords['fit_1'],
          _record(stars: 3, moves: 2),
        );
      },
    );

    test(
      'should_flag_a_new_level_record_when_a_retry_improves_any_stored_best',
      () async {
        // Given — stored 3 stars in 5 moves; the retry needs only 4
        final useCase = RecordGameResultUseCase(
          progressRepository: FakeProgressRepository(
            initial: {
              'hexa_fit': ProgressMother.withLevels(
                gameId: 'hexa_fit',
                bestScore: 3,
                levelRecords: {'fit_1': _record(stars: 3, moves: 5)},
              ),
            },
          ),
        );

        // When
        final output = await useCase(_levelWin(moves: 4, stars: 2));

        // Then
        expect(output.isNewLevelRecord, isTrue);
      },
    );

    test(
      'should_return_no_level_record_when_the_result_has_no_level',
      () async {
        // Given
        final useCase = RecordGameResultUseCase(
          progressRepository: FakeProgressRepository(),
        );

        // When
        final output = await useCase(
          const RecordGameResultInput(
            gameId: 'hexa_lines',
            progressModel: HighScoreProgress(),
            score: Score(120),
            status: GameStatus.lost,
            moveCount: 9,
          ),
        );

        // Then
        expect(output.levelRecord, isNull);
        expect(output.isNewLevelRecord, isFalse);
      },
    );

    test(
      'should_merge_metrics_monotonically_and_preserve_higher_stored_metrics_when_recording_results',
      () async {
        // Given
        final progressRepo = FakeProgressRepository();
        final useCase = RecordGameResultUseCase(
          progressRepository: progressRepo,
        );

        // When — First win records highest_tile: 2048
        final first = await useCase(
          const RecordGameResultInput(
            gameId: 'hexa_merge',
            progressModel: HighScoreProgress(),
            score: Score(4000),
            status: GameStatus.won,
            moveCount: 50,
            metrics: <String, int>{'highest_tile': 2048},
          ),
        );

        // When — Next run loses with lower tile 512
        final lower = await useCase(
          const RecordGameResultInput(
            gameId: 'hexa_merge',
            progressModel: HighScoreProgress(),
            score: Score(1000),
            status: GameStatus.lost,
            moveCount: 20,
            metrics: <String, int>{'highest_tile': 512},
          ),
        );

        // When — Continued run ends with higher tile 8192
        final higher = await useCase(
          const RecordGameResultInput(
            gameId: 'hexa_merge',
            progressModel: HighScoreProgress(),
            score: Score(12000),
            status: GameStatus.lost,
            moveCount: 95,
            metrics: <String, int>{'highest_tile': 8192},
          ),
        );

        // Then
        expect(
          first.progress.metrics,
          equals(const <String, int>{'highest_tile': 2048}),
        );
        expect(
          lower.progress.metrics,
          equals(const <String, int>{'highest_tile': 2048}),
        );
        expect(
          higher.progress.metrics,
          equals(const <String, int>{'highest_tile': 8192}),
        );
        expect(
          progressRepo.snapshot['hexa_merge']!.metrics,
          equals(const <String, int>{'highest_tile': 8192}),
        );
      },
    );
  });
}

/// Star rule awarding a fixed number of stars.
final class _FixedStars implements IStarRule {
  final int stars;

  const _FixedStars(this.stars);

  @override
  int calculateStars(GameResult result) => stars;
}

RecordGameResultInput _levelWin({required int moves, required int stars}) =>
    RecordGameResultInput(
      gameId: 'hexa_fit',
      progressModel: LevelStarsProgress(starRule: _FixedStars(stars)),
      score: const Score(3),
      status: GameStatus.won,
      moveCount: moves,
      levelId: 'fit_1',
    );

LevelRecord _record({required int stars, required int moves}) =>
    ProgressMother.levelRecord(
      stars: stars,
      bestScore: 3,
      bestMoves: moves,
      bestElapsed: Duration.zero,
    );
