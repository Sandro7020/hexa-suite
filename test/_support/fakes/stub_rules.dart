import 'package:hexa/domain/engine/core/domain_event.dart';
import 'package:hexa/domain/engine/core/game_status.dart';
import 'package:hexa/domain/engine/core/rejection.dart';
import 'package:hexa/domain/engine/core/score.dart';
import 'package:hexa/domain/engine/core/transition.dart';
import 'package:hexa/domain/engine/core/validation_result.dart';
import 'package:hexa/domain/engine/random/random_source.dart';
import 'package:hexa/domain/engine/rules/continuable_rules.dart';
import 'package:hexa/domain/engine/rules/game_rules.dart';
import 'package:hexa/domain/engine/rules/scoring_policy.dart';

import 'fake_cell.dart';
import 'fake_move.dart';
import 'fake_state.dart';

/// Configurable variant-agnostic stub rules for testing [GameEngine] and decorators.
class StubRules implements IGameRules<FakeCell, FakeMove, FakeState> {
  final int resolutionStepsPerTurn;
  final bool infiniteResolution;
  final bool throwInResolve;
  final bool throwInEvaluate;
  final void Function(int stepIndex)? onResolveStep;
  final IRandomSource? rng;

  int resolutionStepsExecuted = 0;

  StubRules({
    this.resolutionStepsPerTurn = 0,
    this.infiniteResolution = false,
    this.throwInResolve = false,
    this.throwInEvaluate = false,
    this.onResolveStep,
    this.rng,
  });

  factory StubRules.withInfiniteResolution() =>
      StubRules(infiniteResolution: true);

  @override
  ValidationResult validate(FakeState state, FakeMove move) {
    if (move.kind == 'invalid') {
      return const ValidationResult.rejected(
        Rejection('stub.invalid_move', details: {'reason': 'rejected'}),
      );
    }
    if (move.kind == 'place') {
      final target = move.target!;
      if (!state.board.isEmpty(target)) {
        return const ValidationResult.rejected(
          Rejection('stub.cell_unavailable'),
        );
      }
    }
    return const ValidationResult.valid();
  }

  @override
  Transition<FakeState> apply(FakeState state, FakeMove move) {
    switch (move.kind) {
      case 'throw_apply':
        throw StateError('Simulated failure in apply');
      case 'place':
        final updated = state.board.withCell(
          move.target!,
          FakeCell(move.label!),
        );
        return Transition(
          state: state.copyWith(
            board: updated,
            pendingResolutions: resolutionStepsPerTurn,
          ),
          events: [FakeStepEvent('placed:${move.label}')],
        );
      case 'spawn_random':
        final roll = rng!.nextInt(10000);
        return Transition(
          state: state.copyWith(
            lastSpawnedRoll: roll,
            pendingResolutions: resolutionStepsPerTurn,
          ),
          events: [FakeStepEvent('spawn:$roll')],
        );
      case 'win':
        return Transition(
          state: state.copyWith(
            won: true,
            pendingResolutions: resolutionStepsPerTurn,
          ),
          events: const [FakeStepEvent('win_trigger')],
        );
      case 'lose':
        return Transition(
          state: state.copyWith(
            lost: true,
            pendingResolutions: resolutionStepsPerTurn,
          ),
          events: const [FakeStepEvent('lose_trigger')],
        );
      default:
        return Transition(
          state: state.copyWith(pendingResolutions: resolutionStepsPerTurn),
          events: const [],
        );
    }
  }

  @override
  Transition<FakeState>? resolveStep(FakeState state) {
    if (throwInResolve) {
      throw StateError('Simulated failure in resolveStep');
    }
    if (!infiniteResolution && state.pendingResolutions <= 0) {
      return null;
    }
    resolutionStepsExecuted++;
    onResolveStep?.call(resolutionStepsExecuted);
    return Transition(
      state: state.copyWith(
        pendingResolutions: infiniteResolution ? 1 : state.pendingResolutions - 1,
        resolvedCount: state.resolvedCount + 1,
      ),
      events: [FakeStepEvent('resolve:$resolutionStepsExecuted')],
    );
  }

  @override
  GameStatus evaluate(FakeState state) {
    if (throwInEvaluate) {
      throw StateError('Simulated failure in evaluate');
    }
    if (state.won) return GameStatus.won;
    if (state.lost) return GameStatus.lost;
    return GameStatus.playing;
  }
}

/// Variant-agnostic continuable stub rules implementing [IContinuableRules]
/// to prove the generic engine supports post-victory continuation independently
/// of concrete variants.
final class ContinuableStubRules extends StubRules
    implements IContinuableRules<FakeState> {
  final bool allowContinuation;

  ContinuableStubRules({
    this.allowContinuation = true,
    super.resolutionStepsPerTurn,
    super.infiniteResolution,
    super.throwInResolve,
    super.throwInEvaluate,
    super.onResolveStep,
    super.rng,
  });

  @override
  GameStatus evaluate(FakeState state) {
    if (throwInEvaluate) {
      throw StateError('Simulated failure in evaluate');
    }
    if (state.won && !state.continued) return GameStatus.won;
    if (state.lost) return GameStatus.lost;
    return GameStatus.playing;
  }

  @override
  bool canContinue(FakeState state) => allowContinuation && !state.continued;

  @override
  FakeState continueAfterVictory(FakeState state) =>
      state.copyWith(continued: true);
}

/// Simple constant-delta scoring policy for engine tests.
final class FixedScoringPolicy implements IScoringPolicy<FakeState> {
  final int pointsPerTurn;

  const FixedScoringPolicy(this.pointsPerTurn);

  @override
  Score score(FakeState after, List<IDomainEvent> events) =>
      Score(pointsPerTurn);
}

/// Scoring policy that awards points per [FakeStepEvent] produced in the turn.
final class EventCountScoringPolicy implements IScoringPolicy<FakeState> {
  final int pointsPerEvent;

  const EventCountScoringPolicy(this.pointsPerEvent);

  @override
  Score score(FakeState after, List<IDomainEvent> events) {
    final stepEvents = events.whereType<FakeStepEvent>().length;
    return Score(stepEvents * pointsPerEvent);
  }
}

/// Scoring policy that always throws (for atomic rollback testing).
final class ThrowingScoringPolicy implements IScoringPolicy<FakeState> {
  const ThrowingScoringPolicy();

  @override
  Score score(FakeState after, List<IDomainEvent> events) =>
      throw StateError('Simulated failure in scoring');
}
