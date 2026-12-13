import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:test/test.dart';

import '../../_support/fixtures/downloaded_fit_levels.dart';

void main() {
  group('DownloadedLevelRowMapper', () {
    const mapper = DownloadedLevelRowMapper();

    test('should_declare_schema_v4_tables_when_checked', () {
      // Given / When / Then — v4 adds the Downloaded Level cache (ADR-0013)
      expect(PersistenceSchema.databaseVersion, greaterThanOrEqualTo(4));
      expect(DownloadedLevelsTable.tableName, equals('downloaded_levels'));
      expect(LevelCatalogSyncTable.tableName, equals('level_catalog_sync'));
    });

    test('should_round_trip_level_number_version_and_raw_config_when_mapped_to_and_from_a_row', () {
      // Given
      final level = DownloadedLevel(
        levelNumber: 16,
        version: 3,
        config: downloadedFitConfig(levelId: 'ignored_16'),
      );

      // When
      final row = mapper.toRow('hexa_fit', level);
      final restored = mapper.fromRow(row);

      // Then — the server config is stored as received
      expect(row[DownloadedLevelsTable.colGameId], 'hexa_fit');
      expect(row[DownloadedLevelsTable.colLevelNumber], 16);
      expect(row[DownloadedLevelsTable.colVersion], 3);
      expect(row[DownloadedLevelsTable.colConfigJson], isA<String>());
      expect(restored.levelNumber, 16);
      expect(restored.version, 3);
      expect(restored.config, level.config);
    });

    test('should_throw_format_exception_when_row_is_corrupt', () {
      // Given
      final corruptRows = <Map<String, Object?>>[
        {
          DownloadedLevelsTable.colLevelNumber: 1,
          DownloadedLevelsTable.colVersion: 1,
          DownloadedLevelsTable.colConfigJson: '{not json',
        },
        {
          DownloadedLevelsTable.colLevelNumber: 1,
          DownloadedLevelsTable.colVersion: 1,
          DownloadedLevelsTable.colConfigJson: '[1, 2]',
        },
        {
          DownloadedLevelsTable.colLevelNumber: 'one',
          DownloadedLevelsTable.colVersion: 1,
          DownloadedLevelsTable.colConfigJson: '{}',
        },
        {
          DownloadedLevelsTable.colLevelNumber: 1,
          DownloadedLevelsTable.colConfigJson: '{}',
        },
      ];

      // When / Then
      for (final row in corruptRows) {
        expect(
          () => mapper.fromRow(row),
          throwsFormatException,
          reason: '$row',
        );
      }
    });

    test('should_round_trip_etag_when_mapped_to_and_from_a_sync_row', () {
      // Given
      const etag = 'W/"levels-hexa_fit-16-3"';

      // When
      final row = mapper.toSyncRow('hexa_fit', etag);

      // Then
      expect(row[LevelCatalogSyncTable.colGameId], 'hexa_fit');
      expect(mapper.etagFromSyncRow(row), etag);
    });

    test('should_return_no_etag_when_sync_row_is_missing_or_corrupt', () {
      // Given / When / Then
      expect(mapper.etagFromSyncRow(null), isNull);
      expect(
        mapper.etagFromSyncRow({LevelCatalogSyncTable.colEtag: 42}),
        isNull,
      );
    });
  });
}
