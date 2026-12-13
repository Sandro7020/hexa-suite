import '../ports/level_catalog_repository.dart';
import 'use_case.dart';

/// Lists the **Level Number**s offered by a variant's **Level Catalog**, in the
/// ascending order the catalog port guarantees (`UC-017` step 2, `BR-017-2`).
/// The catalog only offers the unbroken run starting at 1 (`ADR-0013`), so the
/// first number is level 1 whenever any level is offered.
///
/// A catalog that cannot be read yields no levels rather than an error, so
/// callers simply have nothing to offer.
final class ListLevelNumbersUseCase implements IUseCase<String, List<int>> {
  final ILevelCatalogRepository _catalog;

  const ListLevelNumbersUseCase({required this._catalog});

  @override
  Future<List<int>> call(String gameId) async {
    try {
      final levels = await _catalog.listLevels(gameId);
      return List<int>.unmodifiable(levels.map((level) => level.order));
    } on Object {
      return const <int>[];
    }
  }
}
