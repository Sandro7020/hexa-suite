import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';

import 'level_goals_lookup.dart';

/// Production [IFitLevelCatalog] answering Hexa Fit **Par** from the
/// loaded **Level Catalog** (ADR-0011, ADR-0013).
final class CatalogFitLevelCatalog implements IFitLevelCatalog {
  final ILevelGoalsLookup repository;

  const CatalogFitLevelCatalog({required this.repository});

  @override
  FitLevelGoals? goalsFor(String levelId) {
    final goals = repository.cachedGoals(HexaFitFactory.defaultGameId, levelId);
    return goals is FitLevelGoals ? goals : null;
  }
}
