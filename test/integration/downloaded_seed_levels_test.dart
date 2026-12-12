import 'dart:io';

import 'package:hexa/adapters/levels/catalog_level_repository.dart';
import 'package:hexa/adapters/levels/hexa_fit_downloaded_level_mapper.dart';
import 'package:hexa/adapters/levels/hexa_fit_level_mapper.dart';
import 'package:hexa/adapters/network/level_catalog_response_mapper.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../_support/fakes/in_memory_level_document_source.dart';
import '../_support/fixtures/downloaded_fit_levels.dart';

void main() {
  test('should_map_every_backend_seed_level_to_the_bundled_level_with_the_same_number_when_downloaded', () async {
    // Given — the 15 Bundled Levels and the backend's 15 seed levels
    final bundled = CatalogLevelRepository(
      source: InMemoryLevelDocumentSource(
        File('assets/levels/levels.json').readAsStringSync(),
      ),
      mappers: const [HexaFitLevelMapper()],
    );
    final downloaded = LevelCatalogResponseMapper.decode(
      seedLevelsResponseBody(),
      gameId: 'hexa_fit',
    ).levels;
    const mapper = HexaFitDownloadedLevelMapper();

    // When
    final summaries = await bundled.listLevels('hexa_fit');
    final mapped = [for (final level in downloaded) mapper.map(level)];

    // Then — same Level Numbers, levelIds, Shapes, pieces and Par
    expect(mapped, hasLength(15));
    expect(summaries.map((s) => s.order), downloaded.map((d) => d.levelNumber));
    for (var i = 0; i < summaries.length; i++) {
      final expected =
          (await bundled.findLevel('hexa_fit', summaries[i].levelId))!
              as LevelConfig<Object?>;
      final actual = mapped[i];
      expect(actual.levelId, expected.levelId);
      expect(actual.shape, expected.shape, reason: actual.levelId);
      expect(actual.pieces, expected.pieces, reason: actual.levelId);
      expect(actual.goals, expected.goals, reason: actual.levelId);
    }
  });
}
