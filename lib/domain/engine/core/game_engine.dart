import '../capabilities/continuable.dart';
import '../events/engine_events.dart';
import '../events/event_publisher.dart';
import '../events/game_observer.dart';
import '../phases/game_phase.dart';
import '../rules/continuable_rules.dart';
import '../rules/game_rules.dart';
import '../rules/scoring_policy.dart';
import 'domain_event.dart';
import 'game_engine_port.dart';
import 'game_session.dart';
import 'game_state.dart';
import 'game_status.dart';
import 'move.dart';
import 'rejection.dart';
import 'score.dart';
import 'turn_result.dart';

/// Generic turn-orchestrating engine parameterized by cell, move, and state.
///
/// Uses composition over [IGameRules], [IScoringPolicy], [IGamePhase], and
/// [IEventPublisher] so new variants never modify this class.
class GameEngine<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
>
    implements IGameEngine<TCell, TMove, TState>, IContinuable {
  static const int maxResolutionSteps = 100;

  final IGameRules<TCell, TMove, TState> rules;
  final IScoringPolicy<TState> scoring;
  final IEventPublisher _publisher;

  GameSession<TState>? _session;
  IGamePhase _phase = const PlayingPhase();
  bool _pauseDeferred = false;

  GameEngine({
    required this.rules,
    required this.scoring,
    IEventPublisher? publisher,
  }) : _publisher = publisher ?? EventPublisher();

  @override
  GameSession<TState> start(TState initial) {
    final started = GameSession<TState>(
      state: initial,
      score: Score.zero,
      status: GameStatus.playing,
      moveCount: 0,
    );
    _session = started;
    _phase = const PlayingPhase();
    _pauseDeferred = false;
    return started;
  }

  @override
  GameSession<TState> get session {
    _requireStarted();
    return _session!;
  }

  @override
  IGamePhase get phase => _phase;

  @override
  TurnResult<TState> submit(TMove move) {
    _requireStarted();
    return _phase.submit(this, move);
  }

  @override
  void pause() {
    _requireStarted();
    _phase.pause(this);
  }

  @override
  void resume() {
    _requireStarted();
    _phase.resume(this);
  }

  @override
  void restore(GameSession<TState> session) {
    _session = session;
    _pauseDeferred = false;
    _phase = _phaseForStatus(session.status);
  }

  @override
  void subscribe(IGameObserver observer) => _publisher.subscribe(observer);

  @override
  void unsubscribe(IGameObserver observer) => _publisher.unsubscribe(observer);

  @override
  bool get canContinue => _session != null && _phase.canContinue(this);

  @override
  bool continuePlay() {
    _requireStarted();
    return _phase.continuePlay(this);
  }

  /// Executes the full Template Method turn pipeline when invoked by [PlayingPhase].
  TurnResult<TState> runTurn(TMove move) {
    final current = _session!;
    final validation = rules.validate(current.state, move);
    if (!validation.ok) {
      return TurnResult<TState>.rejected(
        current,
        validation.reason ?? Rejection.invalidMove,
      );
    }

    _phase = const ResolvingPhase();
    _pauseDeferred = false;

    late final GameSession<TState> nextSession;
    late final List<IDomainEvent> frozenEvents;

    try {
      final applied = rules.apply(current.state, move);
      var state = applied.state;
      final events = <IDomainEvent>[...applied.events];

      for (var step = 0; step < maxResolutionSteps; step++) {
        final next = rules.resolveStep(state);
        if (next == null) {
          break;
        }
        state = next.state;
        events.addAll(next.events);
      }

      events.add(MovePlayed<TMove>(move));
      final turnDelta = scoring.score(
        state,
        List<IDomainEvent>.unmodifiable(events),
      );
      final totalScore = current.score + turnDelta;
      final status = rules.evaluate(state);

      if (status == GameStatus.won) {
        events.add(const Victory());
      } else if (status == GameStatus.lost) {
        events.add(const GameOver());
      }

      nextSession = GameSession<TState>(
        state: state,
        score: totalScore,
        status: status,
        moveCount: current.moveCount + 1,
      );

      final nextPhase = switch (status) {
        GameStatus.won => const VictoryPhase(),
        GameStatus.lost => const GameOverPhase(),
        GameStatus.playing =>
          _pauseDeferred ? const PausedPhase() : const PlayingPhase(),
      };

      frozenEvents = List<IDomainEvent>.unmodifiable(events);
      _session = nextSession;
      _phase = nextPhase;
      _pauseDeferred = false;
    } catch (_) {
      _phase = const PlayingPhase();
      _pauseDeferred = false;
      rethrow;
    }

    _publisher.publish(frozenEvents);
    return TurnResult<TState>.accepted(nextSession, frozenEvents);
  }

  /// Transitions the engine to [PausedPhase] (called by [PlayingPhase]).
  void enterPaused() {
    _phase = const PausedPhase();
  }

  /// Transitions the engine back to [PlayingPhase] (called by [PausedPhase]).
  void enterPlaying() {
    _phase = const PlayingPhase();
  }

  /// Records a pause request that arrived during [ResolvingPhase] (UC-007 A1).
  void deferPause() {
    _pauseDeferred = true;
  }

  /// Cancels a deferred pause request during [ResolvingPhase].
  void cancelDeferredPause() {
    _pauseDeferred = false;
  }

  /// Reports whether the current [VictoryPhase] session can enter continued
  /// play according to [IContinuableRules].
  bool canContinueFromVictory() {
    final current = _session;
    final currentRules = rules;
    if (current == null || currentRules is! IContinuableRules<TState>) {
      return false;
    }
    return (currentRules as IContinuableRules<TState>).canContinue(
      current.state,
    );
  }

  /// Transitions from [VictoryPhase] back to [PlayingPhase] using
  /// [IContinuableRules.continueAfterVictory], preserving score and move count.
  bool enterContinuedPlay() {
    final current = _session;
    final currentRules = rules;
    if (current == null || currentRules is! IContinuableRules<TState>) {
      return false;
    }
    final continuableRules = currentRules as IContinuableRules<TState>;
    if (!continuableRules.canContinue(current.state)) {
      return false;
    }
    final nextState = continuableRules.continueAfterVictory(current.state);
    _session = current.copyWith(state: nextState, status: GameStatus.playing);
    _phase = const PlayingPhase();
    _pauseDeferred = false;
    return true;
  }

  void _requireStarted() {
    if (_session == null) {
      throw StateError('GameEngine has not been started. Call start() first.');
    }
  }

  static IGamePhase _phaseForStatus(GameStatus status) => switch (status) {
    GameStatus.playing => const PlayingPhase(),
    GameStatus.won => const VictoryPhase(),
    GameStatus.lost => const GameOverPhase(),
  };
}
