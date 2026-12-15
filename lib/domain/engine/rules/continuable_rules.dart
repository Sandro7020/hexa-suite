/// Optional rule-capability interface for variants supporting opt-in
/// **Continued Play** after reaching [GameStatus.won] (`ADR-0014`).
abstract interface class IContinuableRules<TState> {
  /// Whether a session in [state] may transition out of victory into active
  /// play.
  bool canContinue(TState state);

  /// Produces the updated immutable state used when resuming active play after
  /// victory (for example disabling further victory triggers for the run).
  TState continueAfterVictory(TState state);
}
