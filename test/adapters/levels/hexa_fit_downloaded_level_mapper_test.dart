import 'package:hexa/adapters/levels/hexa_fit_downloaded_level_mapper.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:test/test.dart';

import '../../_support/fixtures/downloaded_fit_levels.dart';

void main() {
  const mapper = HexaFitDownloadedLevelMapper();

  DownloadedLevel level(Map<String, Object?> config, {int number = 3}) =>
      DownloadedLevel(levelNumber: number, version: 1, config: config);

  group('HexaFitDownloadedLevelMapper', () {
    test('should_map_server_config_into_level_config_when_config_is_valid', () {
      // Given
      final downloaded = level(downloadedFitConfig(), number: 3);

      // When
      final config = mapper.map(downloaded);

      // Then
      expect(mapper.gameId, HexaFitFactory.defaultGameId);
      expect(config.levelId, 'hexa_fit_03');
      expect(
        config.shape,
        CustomShape(const [Coord(0, 0), Coord(1, 0), Coord(0, 1)]),
      );
      expect(config.pieces, [
        Piece<PieceId>({
          const Coord(0, 0): PieceId(0),
          const Coord(1, 0): PieceId(0),
        }),
        Piece<PieceId>({const Coord(0, 0): PieceId(1)}),
      ]);
      expect(
        config.goals,
        FitLevelGoals(parMoves: 3, parTime: Duration(seconds: 30)),
      );
    });

    test(
      'should_derive_level_id_from_level_number_when_config_has_level_id',
      () {
        // Given
        final downloaded = level(
          downloadedFitConfig(levelId: 'something_else_99'),
          number: 16,
        );

        // When
        final config = mapper.map(downloaded);

        // Then
        expect(config.levelId, 'hexa_fit_16');
      },
    );

    test(
      'should_map_level_without_replaying_solution_when_solution_is_wrong',
      () {
        // Given
        final downloaded = level(
          downloadedFitConfig(
            solution: [
              {
                'pieceId': 'p9',
                'rotation': 7,
                'origin': {'q': 40, 'r': 40},
              },
            ],
          ),
        );

        // When / Then
        expect(mapper.map(downloaded).levelId, 'hexa_fit_03');
      },
    );

    final invalidConfigs = <String, Map<String, Object?>>{
      'piece_area_differs_from_figure_area': downloadedFitConfig(
        figureCells: [
          {'q': 0, 'r': 0},
          {'q': 1, 'r': 0},
          {'q': 0, 'r': 1},
          {'q': 1, 'r': 1},
        ],
      ),
      'figure_cell_is_not_a_q_r_object': downloadedFitConfig(
        figureCells: [
          [0, 0],
          {'q': 1, 'r': 0},
          {'q': 0, 'r': 1},
        ],
      ),
      'figure_cell_coordinate_is_not_an_integer': downloadedFitConfig(
        figureCells: [
          {'q': 0, 'r': 0},
          {'q': 1.5, 'r': 0},
          {'q': 0, 'r': 1},
        ],
      ),
      'figure_repeats_a_cell': downloadedFitConfig(
        figureCells: [
          {'q': 0, 'r': 0},
          {'q': 0, 'r': 0},
          {'q': 0, 'r': 1},
        ],
      ),
      'figure_is_missing': downloadedFitConfig()..remove('figure'),
      'pieces_are_empty': downloadedFitConfig(pieces: const []),
      'piece_has_no_cells': downloadedFitConfig(
        pieces: [
          {'pieceId': 'p1', 'cells': <Object?>[]},
        ],
      ),
      'par_moves_is_missing': downloadedFitConfig()..remove('parMoves'),
      'par_seconds_is_missing': downloadedFitConfig()..remove('parSeconds'),
      'par_moves_is_below_one': downloadedFitConfig(parMoves: 0),
      'par_seconds_is_not_an_integer': downloadedFitConfig(parSeconds: '30'),
    };

    for (final MapEntry(key: reason, value: config) in invalidConfigs.entries) {
      group(reason, () {
        test('should_throw_format_exception_when_config_is_invalid', () {
          // Given
          final downloaded = level(config);

          // When / Then
          expect(() => mapper.map(downloaded), throwsFormatException);
        });
      });
    }
  });
}
