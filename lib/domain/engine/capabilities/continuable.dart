/// Optional engine capability allowing a won [GameSession] to transition from
/// [VictoryPhase] back into active play (`ADR-0006`, `ADR-0014`).
abstract interface class IContinuable {
  /// Whether the engine is currently in victory and its rules permit continuing.
  bool get canContinue;

  /// Transitions the engine from [VictoryPhase] back to [PlayingPhase] using
  /// the rules' continued state; returns `false` when continuation is not
  /// permitted.
  bool continuePlay();
}
