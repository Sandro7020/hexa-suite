import 'package:hexa/adapters/persistence/persistence_schema.dart';
import 'package:hexa/adapters/persistence/progress_row_mapper.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../../_support/mothers/progress_mother.dart';

void main() {
  group('ProgressRowMapper', () {
    const mapper = ProgressRowMapper();
    const timestampMs = 1764500000000;

    test('should_round_trip_empty_progress_when_mapped_to_sqlite_rows', () {
      // Given
      final progress = ProgressMother.empty(gameId: 'hexa_lines');

      // When
      final progressRow = mapper.toProgressRow(
        progress,
        updatedAtMs: timestampMs,
      );
      final levelRows = mapper.toLevelRecordRows(progress);
      final restored = mapper.fromRows(progressRow, levelRows);

      // Then
      expect(progressRow, <String, Object?>{
        ProgressTable.colProfileId: PersistenceSchema.defaultProfileId,
        ProgressTable.colGameId: 'hexa_lines',
        ProgressTable.colBestScore: 0,
        ProgressTable.colUpdatedAt: timestampMs,
        ProgressTable.colPendingSync: 0,
      });
      expect(mapper.isPendingSync(progressRow), isFalse);
      expect(levelRows, isEmpty);
      expect(restored, equals(progress));
    });

    test(
      'should_round_trip_endless_high_score_when_mapped_to_sqlite_rows',
      () {
        // Given
        final progress = ProgressMother.highScore(
          gameId: 'hexa_merge',
          bestScore: 16384,
        );

        // When
        final progressRow = mapper.toProgressRow(
          progress,
          updatedAtMs: timestampMs,
        );
        final levelRows = mapper.toLevelRecordRows(progress);
        final restored = mapper.fromRows(progressRow, levelRows);

        // Then
        expect(progressRow[ProgressTable.colBestScore], equals(16384));
        expect(levelRows, isEmpty);
        expect(restored, equals(progress));
      },
    );

    test(
      'should_round_trip_multi_level_progress_when_mapped_to_relational_rows',
      () {
        // Given
        final progress = ProgressMother.withLevels(
          gameId: 'hexa_fit',
          bestScore: 1450,
          levelRecords: {
            'level_01': ProgressMother.levelRecord(
              stars: 3,
              bestScore: 500,
              bestMoves: 5,
              bestElapsed: const Duration(seconds: 18, milliseconds: 250),
            ),
            'level_02': ProgressMother.levelRecord(
              stars: 2,
              bestScore: 950,
              bestMoves: 8,
              bestElapsed: const Duration(minutes: 1, seconds: 12),
            ),
          },
        );

        // When
        final progressRow = mapper.toProgressRow(
          progress,
          updatedAtMs: timestampMs,
        );
        final levelRows = mapper.toLevelRecordRows(progress);
        final restored = mapper.fromRows(progressRow, levelRows);

        // Then
        expect(levelRows, hasLength(2));
        expect(levelRows.first, <String, Object?>{
          LevelRecordsTable.colProfileId: 'guest',
          LevelRecordsTable.colGameId: 'hexa_fit',
          LevelRecordsTable.colLevelId: 'level_01',
          LevelRecordsTable.colStars: 3,
          LevelRecordsTable.colBestScore: 500,
          LevelRecordsTable.colBestMoves: 5,
          LevelRecordsTable.colBestElapsedMs: 18250,
        });
        expect(restored, equals(progress));
        expect(
          restored.levelRecords['level_01']?.bestElapsed,
          equals(const Duration(seconds: 18, milliseconds: 250)),
        );
        expect(restored.levelRecords['level_02']?.bestMoves, equals(8));
      },
    );

    test(
      'should_group_multiple_variants_and_level_rows_when_mapping_get_all_rows',
      () {
        // Given
        final lines = ProgressMother.highScore(
          gameId: 'hexa_lines',
          bestScore: 2400,
        );
        final merge = ProgressMother.highScore(
          gameId: 'hexa_merge',
          bestScore: 8192,
        );
        final fit = ProgressMother.withLevels(
          gameId: 'hexa_fit',
          bestScore: 700,
          levelRecords: {
            'level_03': ProgressMother.levelRecord(
              stars: 1,
              bestScore: 700,
              bestMoves: 11,
              bestElapsed: const Duration(seconds: 45),
            ),
          },
        );
        final progressRows = <Map<String, Object?>>[
          mapper.toProgressRow(lines, updatedAtMs: timestampMs),
          mapper.toProgressRow(merge, updatedAtMs: timestampMs),
          mapper.toProgressRow(fit, updatedAtMs: timestampMs),
        ];
        final levelRows = <Map<String, Object?>>[
          ...mapper.toLevelRecordRows(lines),
          ...mapper.toLevelRecordRows(merge),
          ...mapper.toLevelRecordRows(fit),
        ];

        // When
        final restored = mapper.fromAllRows(progressRows, levelRows);

        // Then
        expect(restored.keys, unorderedEquals(['hexa_lines', 'hexa_merge', 'hexa_fit']));
        expect(restored['hexa_lines'], equals(lines));
        expect(restored['hexa_merge'], equals(merge));
        expect(restored['hexa_fit'], equals(fit));
      },
    );

    test(
      'should_scope_rows_by_profile_id_when_custom_profile_is_used',
      () {
        // Given
        final guestLines = ProgressMother.highScore(
          gameId: 'hexa_lines',
          bestScore: 300,
        );
        final userLines = ProgressMother.highScore(
          gameId: 'hexa_lines',
          bestScore: 9900,
        );
        final userFit = ProgressMother.withLevels(
          gameId: 'hexa_fit',
          bestScore: 500,
          levelRecords: {
            'level_01': ProgressMother.levelRecord(
              stars: 3,
              bestScore: 500,
              bestMoves: 4,
              bestElapsed: const Duration(seconds: 12),
            ),
          },
        );
        final guestFit = ProgressMother.withLevels(
          gameId: 'hexa_fit',
          bestScore: 100,
          levelRecords: {
            'level_01': ProgressMother.levelRecord(
              stars: 1,
              bestScore: 100,
              bestMoves: 9,
              bestElapsed: const Duration(seconds: 40),
            ),
          },
        );

        final progressRows = <Map<String, Object?>>[
          mapper.toProgressRow(guestLines, updatedAtMs: timestampMs),
          mapper.toProgressRow(guestFit, updatedAtMs: timestampMs),
          mapper.toProgressRow(
            userLines,
            profileId: 'user_42',
            updatedAtMs: timestampMs,
          ),
          mapper.toProgressRow(
            userFit,
            profileId: 'user_42',
            updatedAtMs: timestampMs,
          ),
        ];
        final levelRows = <Map<String, Object?>>[
          ...mapper.toLevelRecordRows(guestFit),
          ...mapper.toLevelRecordRows(userFit, profileId: 'user_42'),
        ];

        // When
        final guestRestored = mapper.fromAllRows(
          progressRows,
          levelRows,
          profileId: PersistenceSchema.defaultProfileId,
        );
        final userRestored = mapper.fromAllRows(
          progressRows,
          levelRows,
          profileId: 'user_42',
        );

        // Then
        expect(guestRestored['hexa_lines'], equals(guestLines));
        expect(guestRestored['hexa_fit'], equals(guestFit));
        expect(userRestored['hexa_lines'], equals(userLines));
        expect(userRestored['hexa_fit'], equals(userFit));
      },
    );

    test(
      'should_encode_and_decode_pending_sync_flag_when_mapping_progress_rows',
      () {
        // Given
        final progress = ProgressMother.highScore(
          gameId: 'hexa_lines',
          bestScore: 1500,
        );

        // When
        final dirtyRow = mapper.toProgressRow(
          progress,
          profileId: 'acc_7',
          updatedAtMs: timestampMs,
          pendingSync: true,
        );
        final cleanRow = mapper.toProgressRow(
          progress,
          profileId: 'acc_7',
          updatedAtMs: timestampMs,
          pendingSync: false,
        );

        // Then
        expect(PersistenceSchema.databaseVersion, greaterThanOrEqualTo(3));
        expect(dirtyRow[ProgressTable.colPendingSync], equals(1));
        expect(cleanRow[ProgressTable.colPendingSync], equals(0));
        expect(mapper.isPendingSync(dirtyRow), isTrue);
        expect(mapper.isPendingSync(cleanRow), isFalse);
      },
    );

    test(
      'should_declare_schema_v6_and_round_trip_profile_scoped_metrics_when_mapped_to_sqlite_rows',
      () {
        // Given
        final guestMerge = Progress(
          gameId: 'hexa_merge',
          bestScore: 12000,
          metrics: const <String, int>{'highest_tile': 4096, 'bonus': 2},
        );
        final userMerge = Progress(
          gameId: 'hexa_merge',
          bestScore: 55000,
          metrics: const <String, int>{'highest_tile': 16384},
        );
        final userLines = ProgressMother.highScore(
          gameId: 'hexa_lines',
          bestScore: 3000,
        );

        // When
        final guestRow = mapper.toProgressRow(
          guestMerge,
          updatedAtMs: timestampMs,
        );
        final guestMetricRows = mapper.toMetricRows(guestMerge);
        final userRow = mapper.toProgressRow(
          userMerge,
          profileId: 'acc_42',
          updatedAtMs: timestampMs,
        );
        final userMetricRows = mapper.toMetricRows(
          userMerge,
          profileId: 'acc_42',
        );
        final userLinesRow = mapper.toProgressRow(
          userLines,
          profileId: 'acc_42',
          updatedAtMs: timestampMs,
        );

        final singleRestored = mapper.fromRows(
          guestRow,
          const <Map<String, Object?>>[],
          metricRows: guestMetricRows,
        );
        final guestAll = mapper.fromAllRows(
          <Map<String, Object?>>[guestRow, userRow, userLinesRow],
          const <Map<String, Object?>>[],
          metricRows: <Map<String, Object?>>[
            ...guestMetricRows,
            ...userMetricRows,
          ],
          profileId: PersistenceSchema.defaultProfileId,
        );
        final userAll = mapper.fromAllRows(
          <Map<String, Object?>>[guestRow, userRow, userLinesRow],
          const <Map<String, Object?>>[],
          metricRows: <Map<String, Object?>>[
            ...guestMetricRows,
            ...userMetricRows,
          ],
          profileId: 'acc_42',
        );

        // Then
        expect(PersistenceSchema.databaseVersion, equals(6));
        expect(ProgressMetricsTable.tableName, equals('progress_metrics'));
        expect(
          guestMetricRows,
          equals(const <Map<String, Object?>>[
            <String, Object?>{
              ProgressMetricsTable.colProfileId: 'guest',
              ProgressMetricsTable.colGameId: 'hexa_merge',
              ProgressMetricsTable.colMetricKey: 'bonus',
              ProgressMetricsTable.colMetricValue: 2,
            },
            <String, Object?>{
              ProgressMetricsTable.colProfileId: 'guest',
              ProgressMetricsTable.colGameId: 'hexa_merge',
              ProgressMetricsTable.colMetricKey: 'highest_tile',
              ProgressMetricsTable.colMetricValue: 4096,
            },
          ]),
        );
        expect(singleRestored, equals(guestMerge));
        expect(guestAll['hexa_merge'], equals(guestMerge));
        expect(userAll['hexa_merge'], equals(userMerge));
        expect(userAll['hexa_lines'], equals(userLines));
        expect(userAll['hexa_lines']!.metrics, isEmpty);
      },
    );
  });
}
