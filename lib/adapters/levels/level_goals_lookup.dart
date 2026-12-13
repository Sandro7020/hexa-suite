import 'package:hexa/domain/domain.dart';

/// Synchronous **Par** lookup of an already loaded **Level Catalog**, used by
/// variant catalogs that must answer goals without awaiting (ADR-0011).
abstract interface class ILevelGoalsLookup {
  /// Goals of [levelId] of [gameId]; `null` before the catalog is loaded or
  /// when the level is unknown.
  ILevelGoals? cachedGoals(String gameId, String levelId);
}
