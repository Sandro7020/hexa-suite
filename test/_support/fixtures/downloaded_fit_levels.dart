import 'dart:io';

import 'package:hexa/application/application.dart';

/// Backend-shaped Hexa Fit `config` (`GET /api/v1/levels`, ADR-0013) of a
/// valid 3-cell level: figure (0,0) (1,0) (0,1), a domino and a monomino,
/// Par 3 moves / 30 seconds. Every field can be overridden to build invalid
/// variants.
Map<String, Object?> downloadedFitConfig({
  List<Object?>? figureCells,
  List<Object?>? pieces,
  Object? parMoves = 3,
  Object? parSeconds = 30,
  String? levelId,
  List<Object?>? solution,
}) => <String, Object?>{
  'figure': <String, Object?>{
    'cells':
        figureCells ??
        <Object?>[
          {'q': 0, 'r': 0},
          {'q': 1, 'r': 0},
          {'q': 0, 'r': 1},
        ],
  },
  'pieces':
      pieces ??
      <Object?>[
        {
          'pieceId': 'p1',
          'cells': [
            {'q': 0, 'r': 0},
            {'q': 1, 'r': 0},
          ],
        },
        {
          'pieceId': 'p2',
          'cells': [
            {'q': 0, 'r': 0},
          ],
        },
      ],
  'parMoves': parMoves,
  'parSeconds': parSeconds,
  'levelId': ?levelId,
  'solution': ?solution,
};

/// Valid Hexa Fit [DownloadedLevel] with [levelNumber], built from
/// [downloadedFitConfig] with an optional distinct Par.
DownloadedLevel downloadedFitLevel(
  int levelNumber, {
  int parMoves = 3,
  int parSeconds = 30,
  int version = 1,
}) => DownloadedLevel(
  levelNumber: levelNumber,
  version: version,
  config: downloadedFitConfig(parMoves: parMoves, parSeconds: parSeconds),
);

/// Body of `GET /api/v1/levels?gameId=hexa_fit` as the backend serves its 15
/// seed levels (converted from `assets/levels/levels.json` the way the
/// backend seeder does).
String seedLevelsResponseBody() =>
    File('test/_support/fixtures/levels/get_levels_hexa_fit_seed_200.json')
        .readAsStringSync();
