import 'package:hexa/application/ports/downloaded_level_mapper.dart';
import 'package:hexa/application/ports/level_catalog_api_client.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';

import 'hexa_fit_level_mapper.dart';
import 'level_id_codec.dart';

/// Maps a Hexa Fit **Downloaded Level** (ADR-0013) into a [LevelConfig]:
///
/// `{ figure: { cells: [{q,r},…] }, pieces: [{ pieceId, cells: [{q,r},…] },…],
///    parMoves, parSeconds, levelId?, solution? }`
///
/// The `levelId` is derived from the **Level Number** through
/// [LevelIdCodec]; `config.levelId` is ignored and the `solution` is never
/// replayed. The config is translated into the bundled entry shape and
/// validated by [HexaFitLevelMapper], so area, duplicate-cell and **Par**
/// rules are the same for **Bundled Level**s and **Downloaded Level**s.
/// Missing or invalid Par is rejected.
final class HexaFitDownloadedLevelMapper implements IDownloadedLevelMapper {
  final HexaFitLevelMapper _entryMapper;

  const HexaFitDownloadedLevelMapper([
    this._entryMapper = const HexaFitLevelMapper(),
  ]);

  @override
  String get gameId => HexaFitFactory.defaultGameId;

  @override
  LevelConfig<PieceId> map(DownloadedLevel level) {
    final config = level.config;
    final figure = config['figure'];
    if (figure is! Map) {
      throw const FormatException('Config must define a "figure" object.');
    }
    final rawPieces = config['pieces'];
    if (rawPieces is! List) {
      throw const FormatException('Config must define a "pieces" list.');
    }
    return _entryMapper.map({
      'levelId': LevelIdCodec.formatLevelId(gameId, level.levelNumber),
      'order': level.levelNumber,
      'shape': _cells(figure['cells'], 'figure.cells'),
      'pieces': [
        for (var i = 0; i < rawPieces.length; i++)
          _cells(_pieceCells(rawPieces[i], i), 'pieces[$i].cells'),
      ],
      'par': {'moves': config['parMoves'], 'seconds': config['parSeconds']},
    });
  }

  static Object? _pieceCells(Object? piece, int index) {
    if (piece is! Map) {
      throw FormatException('"pieces[$index]" must be an object.');
    }
    return piece['cells'];
  }

  /// Translates `[{q, r}, …]` into `[[q, r], …]`, leaving the list checks
  /// (non-empty, no duplicates) to [HexaFitLevelMapper].
  static List<Object?> _cells(Object? raw, String field) {
    if (raw is! List) {
      throw FormatException('"$field" must be a list of {q, r} cells.');
    }
    return [
      for (final cell in raw)
        if (cell is Map && cell['q'] is int && cell['r'] is int)
          [cell['q'], cell['r']]
        else
          throw FormatException('"$field" cells must be integer {q, r}.'),
    ];
  }
}
