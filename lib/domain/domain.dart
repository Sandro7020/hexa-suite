// Barrel export for the pure-Dart generic HexaBlock domain engine.

// Topology & Board
export 'topology/board.dart';
export 'topology/board_shape.dart';
export 'topology/board_topology.dart';
export 'topology/coord.dart';
export 'topology/custom_shape.dart';
export 'topology/hex_board.dart';
export 'topology/hex_direction.dart';
export 'topology/hex_topology.dart';
export 'topology/hexagon_shape.dart';
export 'topology/line.dart';
export 'topology/piece.dart';
export 'topology/prototype.dart';

// Engine Core
export 'engine/core/domain_event.dart';
export 'engine/core/game_engine.dart';
export 'engine/core/game_engine_port.dart';
export 'engine/core/game_session.dart';
export 'engine/core/game_snapshot.dart';
export 'engine/core/game_state.dart';
export 'engine/core/game_status.dart';
export 'engine/core/mergeable.dart';
export 'engine/core/move.dart';
export 'engine/core/rejection.dart';
export 'engine/core/score.dart';
export 'engine/core/transition.dart';
export 'engine/core/turn_result.dart';
export 'engine/core/validation_result.dart';

// Rules & Scoring
export 'engine/rules/bonus_multiplier_decorator.dart';
export 'engine/rules/continuable_rules.dart';
export 'engine/rules/game_rules.dart';
export 'engine/rules/move_applier.dart';
export 'engine/rules/move_validator.dart';
export 'engine/rules/outcome_evaluator.dart';
export 'engine/rules/resolver.dart';
export 'engine/rules/rules_decorator.dart';
export 'engine/rules/scoring_policy.dart';
export 'engine/rules/timed_rules_decorator.dart';

// Randomness & Piece Sources
export 'engine/random/fixed_piece_source.dart';
export 'engine/random/piece_source.dart';
export 'engine/random/random_piece_source.dart';
export 'engine/random/random_snapshot.dart';
export 'engine/random/random_source.dart';
export 'engine/random/seeded_random.dart';

// Events & Lifecycle Phases
export 'engine/events/engine_events.dart';
export 'engine/events/event_publisher.dart';
export 'engine/events/game_observer.dart';
export 'engine/phases/game_phase.dart';

// Optional Capabilities
export 'engine/capabilities/clock.dart';
export 'engine/capabilities/continuable.dart';
export 'engine/capabilities/move_command.dart';
export 'engine/capabilities/random_seeded.dart';
export 'engine/capabilities/timed.dart';
export 'engine/capabilities/timed_engine.dart';
export 'engine/capabilities/undo_history.dart';
export 'engine/capabilities/undoable.dart';
export 'engine/capabilities/undoable_engine.dart';

// Progress
export 'engine/progress/game_result.dart';
export 'engine/progress/high_score_progress.dart';
export 'engine/progress/level_record.dart';
export 'engine/progress/level_stars_progress.dart';
export 'engine/progress/par_goals.dart';
export 'engine/progress/progress.dart';
export 'engine/progress/progress_model.dart';
export 'engine/progress/star_rule.dart';

// Variant Factory, Assembler & Registry
export 'engine/factory/assembled_game.dart';
export 'engine/factory/game_config.dart';
export 'engine/factory/game_engine_assembler.dart';
export 'engine/factory/game_variant.dart';
export 'engine/factory/game_variant_registry.dart';
