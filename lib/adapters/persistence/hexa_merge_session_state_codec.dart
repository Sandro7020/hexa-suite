import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';

import 'hex_board_json_codec.dart';
import 'saved_session_format_exception.dart';
import 'session_state_codec.dart';

/// Pure-Dart [ISessionStateCodec] for Hexa Merge (`hexa_merge`)
/// [MergeState<Tile>] serialization (`ADR-0009`).
final class HexaMergeSessionStateCodec
    extends ISessionStateCodec<MergeState<Tile>> {
  static const String _keyTargetValue = 'targetValue';
  static const String _keyIsContinued = 'isContinued';
  static const String _keyValue = 'value';

  const HexaMergeSessionStateCodec();

  @override
  String get gameId => HexaMergeFactory.defaultGameId;

  @override
  Map<String, Object?> encode(MergeState<Tile> state) {
    final radius = HexBoardJsonCodec.requireHexagonRadius(
      state.board,
      codecName: 'HexaMergeSessionStateCodec',
    );
    return <String, Object?>{
      HexBoardJsonCodec.keyBoardRadius: radius,
      _keyTargetValue: state.target.value,
      _keyIsContinued: state.isContinued,
      HexBoardJsonCodec.keyCells: HexBoardJsonCodec.encodeCells(
        state.board.cells,
        valueKey: _keyValue,
        encodeValue: (tile) => tile.value,
      ),
    };
  }

  @override
  MergeState<Tile> decode(Map<String, Object?> json) {
    final radius = HexBoardJsonCodec.readNonNegativeInt(
      json,
      HexBoardJsonCodec.keyBoardRadius,
      stateName: 'MergeState',
    );
    final rawTarget = json[_keyTargetValue];
    if (rawTarget is! int) {
      throw const SavedSessionFormatException(
        'MergeState field "targetValue" must be an integer.',
      );
    }
    final Tile target;
    try {
      target = Tile(rawTarget);
    } on ArgumentError catch (error) {
      throw SavedSessionFormatException(
        'Invalid target tile value $rawTarget: ${error.message}',
      );
    }

    final rawIsContinued = json[_keyIsContinued];
    final bool isContinued;
    if (rawIsContinued == null) {
      isContinued = false;
    } else if (rawIsContinued is bool) {
      isContinued = rawIsContinued;
    } else {
      throw const SavedSessionFormatException(
        'MergeState field "isContinued" must be a boolean.',
      );
    }

    final shape = HexagonShape(radius);
    final cells = HexBoardJsonCodec.decodeCells<Tile>(
      json[HexBoardJsonCodec.keyCells],
      valueKey: _keyValue,
      context: 'MergeState.board.cells',
      shape: shape,
      decodeValue: _decodeTile,
    );

    return MergeState<Tile>(
      board: HexBoard<Tile>(shape: shape, cells: cells),
      target: target,
      isContinued: isContinued,
    );
  }

  static Tile _decodeTile(Object? rawValue, Coord coord, int index) {
    if (rawValue is! int) {
      throw SavedSessionFormatException(
        'Tile at $coord (index $index) must contain integer "$_keyValue".',
      );
    }
    try {
      return Tile(rawValue);
    } on ArgumentError catch (error) {
      throw SavedSessionFormatException(
        'Invalid tile value $rawValue at $coord: ${error.message}',
      );
    }
  }
}
