import 'dart:convert';

import 'package:hexa/adapters/persistence/progress_dto.dart';
import 'package:hexa/adapters/persistence/progress_mapper.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../../_support/mothers/progress_mother.dart';

void main() {
  group('ProgressMapper', () {
    const mapper = ProgressMapper();

    test('should_round_trip_empty_progress_when_serialized_to_json_map', () {
      // Given
      final progress = ProgressMother.empty(gameId: 'hexa_lines');

      // When
      final json = mapper.toJson(progress);
      final restored = mapper.fromJson(json);

      // Then
      expect(json, <String, Object?>{
        'gameId': 'hexa_lines',
        'bestScore': 0,
        'levelRecords': <String, Object?>{},
      });
      expect(restored, equals(progress));
    });

    test(
      'should_round_trip_endless_high_score_when_serialized_to_json_map',
      () {
        // Given
        final progress = ProgressMother.highScore(
          gameId: 'hexa_lines',
          bestScore: 4250,
        );

        // When
        final dto = mapper.toDto(progress);
        final json = dto.toJson();
        final restoredDto = ProgressDto.fromJson(json);
        final restored = mapper.toDomain(restoredDto);

        // Then
        expect(restoredDto, equals(dto));
        expect(restored, equals(progress));
        expect(restored.bestScore, 4250);
        expect(restored.levelRecords, isEmpty);
      },
    );

    test(
      'should_round_trip_multi_level_progress_when_serialized_through_json',
      () {
        // Given
        final progress = ProgressMother.withLevels(
          gameId: 'hexa_fit',
          bestScore: 980,
          levelRecords: {
            'level_01': ProgressMother.levelRecord(
              stars: 3,
              bestScore: 500,
              bestMoves: 6,
              bestElapsed: const Duration(seconds: 24, milliseconds: 350),
            ),
            'level_02': ProgressMother.levelRecord(
              stars: 2,
              bestScore: 480,
              bestMoves: 9,
              bestElapsed: const Duration(minutes: 1, seconds: 5),
            ),
          },
        );

        // When
        final encoded = jsonEncode(mapper.toJson(progress));
        final decoded = (jsonDecode(encoded) as Map<String, dynamic>)
            .cast<String, Object?>();
        final restored = mapper.fromJson(decoded);

        // Then
        expect(restored, equals(progress));
        expect(restored.levelRecords['level_01']?.stars, 3);
        expect(
          restored.levelRecords['level_01']?.bestElapsed,
          const Duration(seconds: 24, milliseconds: 350),
        );
        expect(restored.levelRecords['level_02']?.bestMoves, 9);
      },
    );

    test('should_default_level_records_to_empty_when_json_omits_field', () {
      // Given
      final rawJson = <String, Object?>{
        'gameId': 'hexa_lines',
        'bestScore': 120,
      };

      // When
      final restored = mapper.fromJson(rawJson);

      // Then
      expect(
        restored,
        equals(ProgressMother.highScore(gameId: 'hexa_lines', bestScore: 120)),
      );
    });

    test(
      'should_round_trip_progress_metrics_when_serialized_through_json',
      () {
        // Given
        final progress = Progress(
          gameId: 'hexa_merge',
          bestScore: 24500,
          metrics: const <String, int>{'highest_tile': 8192, 'streak': 4},
        );

        // When
        final dto = mapper.toDto(progress);
        final encoded = jsonEncode(dto.toJson());
        final decoded = (jsonDecode(encoded) as Map<String, dynamic>)
            .cast<String, Object?>();
        final restoredDto = ProgressDto.fromJson(decoded);
        final restored = mapper.toDomain(restoredDto);

        // Then
        expect(restoredDto, equals(dto));
        expect(restored, equals(progress));
        expect(
          restored.metrics,
          equals(const <String, int>{'highest_tile': 8192, 'streak': 4}),
        );
      },
    );
  });
}
