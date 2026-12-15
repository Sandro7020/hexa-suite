import 'dart:convert';

import 'package:hexa/adapters/persistence/hexa_lines_session_state_codec.dart';
import 'package:hexa/adapters/persistence/hexa_merge_session_state_codec.dart';
import 'package:hexa/adapters/persistence/saved_session_format_exception.dart';
import 'package:hexa/adapters/persistence/session_state_codec_registry.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:test/test.dart';

import '../../_support/builders/piece_builder.dart';
import '../../_support/mothers/hexa_lines_mother.dart';
import '../../_support/mothers/hexa_merge_mother.dart';

void main() {
  group('SessionStateCodecRegistry', () {
    test('should_resolve_registered_codec_when_type_and_game_id_match', () {
      // Given
      const linesCodec = HexaLinesSessionStateCodec();
      const mergeCodec = HexaMergeSessionStateCodec();
      final registry = SessionStateCodecRegistry()
        ..register(linesCodec)
        ..register(mergeCodec);

      // When / Then
      expect(registry.contains('hexa_lines'), isTrue);
      expect(registry.contains('hexa_merge'), isTrue);
      expect(registry.contains('hexa_fit'), isFalse);
      expect(registry.tryGet<LinesState>('hexa_lines'), same(linesCodec));
      expect(registry.get<MergeState<Tile>>('hexa_merge'), same(mergeCodec));
      expect(registry.all, hasLength(2));
    });

    test('should_throw_argument_error_when_registering_duplicate_game_id', () {
      // Given
      final registry = SessionStateCodecRegistry()
        ..register(const HexaLinesSessionStateCodec());

      // When / Then
      expect(
        () => registry.register(const HexaLinesSessionStateCodec()),
        throwsArgumentError,
      );
    });

    test(
      'should_return_null_or_throw_state_error_when_game_id_unregistered_or_type_mismatched',
      () {
        // Given
        final registry = SessionStateCodecRegistry()
          ..register(const HexaLinesSessionStateCodec());

        // When / Then
        expect(registry.tryGet<LinesState>('hexa_fit'), isNull);
        expect(() => registry.get<LinesState>('hexa_fit'), throwsStateError);
        expect(registry.tryGet<MergeState<Tile>>('hexa_lines'), isNull);
        expect(
          () => registry.get<MergeState<Tile>>('hexa_lines'),
          throwsStateError,
        );
      },
    );
  });

  group('HexaLinesSessionStateCodec', () {
    const codec = HexaLinesSessionStateCodec();

    test(
      'should_round_trip_board_tray_null_gaps_multi_cell_pieces_and_streak_when_encoded_and_decoded',
      () {
        // Given
        final multiCellPiece = PieceBuilder<HexColor>()
            .cell(0, 0, HexColor.yellow)
            .cell(1, 0, HexColor.yellow)
            .cell(0, 1, HexColor.orange)
            .build();
        final singlePiece = HexaLinesMother.monomino(HexColor.blue);
        final state = HexaLinesMother.state(
          boardRadius: 4,
          cells: <Coord, HexColor>{
            const Coord(0, 0): HexColor.red,
            const Coord(2, -1): HexColor.cyan,
            const Coord(-3, 2): HexColor.purple,
          },
          tray: <Piece<HexColor>?>[multiCellPiece, null, singlePiece],
          streak: 3,
        );

        // When
        final encoded = jsonEncode(codec.encode(state));
        final decodedMap = (jsonDecode(encoded) as Map<String, dynamic>)
            .cast<String, Object?>();
        final restored = codec.decode(decodedMap);

        // Then
        expect(codec.gameId, equals(HexaLinesFactory.defaultGameId));
        expect(restored, equals(state));
        expect(restored.tray, hasLength(3));
        expect(restored.tray[0], equals(multiCellPiece));
        expect(restored.tray[1], isNull);
        expect(restored.tray[2], equals(singlePiece));
        expect(restored.streak, equals(3));
      },
    );

    test(
      'should_round_trip_empty_board_and_all_null_tray_when_encoded_and_decoded',
      () {
        // Given
        final state = HexaLinesMother.state(
          boardRadius: 2,
          tray: const <Piece<HexColor>?>[null, null, null],
          streak: 0,
        );

        // When
        final restored = codec.decode(codec.encode(state));

        // Then
        expect(restored, equals(state));
        expect(restored.board.occupiedCount, equals(0));
        expect(restored.isTrayEmpty, isTrue);
      },
    );

    test(
      'should_throw_saved_session_format_exception_when_lines_payload_is_corrupt',
      () {
        // Given — unknown color, out-of-bounds cell, negative streak, empty piece, duplicate coord
        final unknownColor = <String, Object?>{
          'boardRadius': 2,
          'cells': [
            {'q': 0, 'r': 0, 'color': 'magenta'},
          ],
          'tray': <Object?>[null],
          'streak': 0,
        };
        final outOfBounds = <String, Object?>{
          'boardRadius': 1,
          'cells': [
            {'q': 5, 'r': 0, 'color': 'red'},
          ],
          'tray': <Object?>[null],
          'streak': 0,
        };
        final negativeStreak = <String, Object?>{
          'boardRadius': 2,
          'cells': <Object?>[],
          'tray': <Object?>[null],
          'streak': -1,
        };
        final emptyPiece = <String, Object?>{
          'boardRadius': 2,
          'cells': <Object?>[],
          'tray': [
            {'cells': <Object?>[]},
          ],
          'streak': 0,
        };
        final duplicateCell = <String, Object?>{
          'boardRadius': 2,
          'cells': [
            {'q': 0, 'r': 0, 'color': 'red'},
            {'q': 0, 'r': 0, 'color': 'blue'},
          ],
          'tray': <Object?>[],
          'streak': 0,
        };

        // When / Then
        for (final bad in [
          unknownColor,
          outOfBounds,
          negativeStreak,
          emptyPiece,
          duplicateCell,
        ]) {
          expect(
            () => codec.decode(bad),
            throwsA(isA<SavedSessionFormatException>()),
          );
        }
      },
    );

    test(
      'should_throw_saved_session_format_exception_when_encoding_non_hexagon_shape_or_wrong_state_type',
      () {
        // Given
        final customBoardState = LinesState(
          board: HexBoard<HexColor>(
            shape: CustomShape(<Coord>[const Coord(0, 0)]),
          ),
          tray: const <Piece<HexColor>?>[null],
        );

        // When / Then
        expect(
          () => codec.encode(customBoardState),
          throwsA(isA<SavedSessionFormatException>()),
        );
        expect(
          () => codec.encodeState('not_a_lines_state'),
          throwsA(isA<SavedSessionFormatException>()),
        );
      },
    );
  });

  group('HexaMergeSessionStateCodec', () {
    const codec = HexaMergeSessionStateCodec();

    test(
      'should_round_trip_board_tiles_and_target_tile_when_encoded_and_decoded',
      () {
        // Given
        final state = HexaMergeMother.state(
          boardRadius: 2,
          cells: <Coord, Tile>{
            const Coord(0, 0): Tile(2),
            const Coord(1, -1): Tile(64),
            const Coord(-2, 2): Tile(512),
          },
        );

        // When
        final encoded = jsonEncode(codec.encode(state));
        final decodedMap = (jsonDecode(encoded) as Map<String, dynamic>)
            .cast<String, Object?>();
        final restored = codec.decode(decodedMap);

        // Then
        expect(codec.gameId, equals(HexaMergeFactory.defaultGameId));
        expect(restored, equals(state));
        expect(restored.target, equals(Tile(2048)));
        expect(restored.isContinued, isFalse);
        expect(restored.board.get(const Coord(1, -1)), equals(Tile(64)));
        expect(restored.board.get(const Coord(0, 1)), isNull);
      },
    );

    test(
      'should_round_trip_is_continued_true_and_false_when_encoded_and_decoded',
      () {
        // Given
        final continuedState = HexaMergeMother.state(
          boardRadius: 2,
          cells: <Coord, Tile>{
            const Coord(0, 0): Tile(2048),
            const Coord(1, 0): Tile(4),
          },
          target: Tile(2048),
          isContinued: true,
        );
        final nonContinuedState = HexaMergeMother.state(
          boardRadius: 2,
          cells: <Coord, Tile>{const Coord(0, 0): Tile(2048)},
          target: Tile(2048),
          isContinued: false,
        );

        // When
        final encodedContinued = jsonEncode(codec.encode(continuedState));
        final restoredContinued = codec.decode(
          (jsonDecode(encodedContinued) as Map<String, dynamic>)
              .cast<String, Object?>(),
        );
        final encodedNonContinued = jsonEncode(codec.encode(nonContinuedState));
        final restoredNonContinued = codec.decode(
          (jsonDecode(encodedNonContinued) as Map<String, dynamic>)
              .cast<String, Object?>(),
        );

        // Then
        expect(restoredContinued, equals(continuedState));
        expect(restoredContinued.isContinued, isTrue);
        expect(restoredNonContinued, equals(nonContinuedState));
        expect(restoredNonContinued.isContinued, isFalse);
      },
    );

    test(
      'should_default_is_continued_to_false_when_decoding_legacy_v1_payload_without_field',
      () {
        // Given — Legacy v1 payload produced before Continued Play existed
        final legacyPayload = <String, Object?>{
          'boardRadius': 2,
          'targetValue': 2048,
          'cells': [
            {'q': 0, 'r': 0, 'value': 1024},
            {'q': 1, 'r': -1, 'value': 512},
          ],
        };

        // When
        final restored = codec.decode(legacyPayload);

        // Then
        expect(restored.isContinued, isFalse);
        expect(restored.target, equals(Tile(2048)));
        expect(restored.board.get(const Coord(0, 0)), equals(Tile(1024)));
        expect(restored.board.get(const Coord(1, -1)), equals(Tile(512)));
      },
    );

    test(
      'should_throw_saved_session_format_exception_when_is_continued_is_not_boolean',
      () {
        // Given
        final nonBoolContinued = <String, Object?>{
          'boardRadius': 2,
          'targetValue': 2048,
          'isContinued': 'true',
          'cells': <Object?>[],
        };
        final intContinued = <String, Object?>{
          'boardRadius': 2,
          'targetValue': 2048,
          'isContinued': 1,
          'cells': <Object?>[],
        };

        // When / Then
        for (final bad in [nonBoolContinued, intContinued]) {
          expect(
            () => codec.decode(bad),
            throwsA(isA<SavedSessionFormatException>()),
          );
        }
      },
    );

    test(
      'should_throw_saved_session_format_exception_when_merge_payload_is_corrupt',
      () {
        // Given — non-power-of-two tile, non-power-of-two target, out-of-bounds cell, duplicate cell, negative radius
        final badTileValue = <String, Object?>{
          'boardRadius': 2,
          'targetValue': 2048,
          'cells': [
            {'q': 0, 'r': 0, 'value': 3},
          ],
        };
        final badTarget = <String, Object?>{
          'boardRadius': 2,
          'targetValue': 1000,
          'cells': <Object?>[],
        };
        final outOfBounds = <String, Object?>{
          'boardRadius': 1,
          'targetValue': 2048,
          'cells': [
            {'q': 2, 'r': 0, 'value': 2},
          ],
        };
        final duplicateCoord = <String, Object?>{
          'boardRadius': 2,
          'targetValue': 2048,
          'cells': [
            {'q': 0, 'r': 0, 'value': 2},
            {'q': 0, 'r': 0, 'value': 4},
          ],
        };
        final negativeRadius = <String, Object?>{
          'boardRadius': -1,
          'targetValue': 2048,
          'cells': <Object?>[],
        };
        final aboveCapTileValue = <String, Object?>{
          'boardRadius': 2,
          'targetValue': 2048,
          'cells': [
            {'q': 0, 'r': 0, 'value': 2097152},
          ],
        };
        final aboveCapTarget = <String, Object?>{
          'boardRadius': 2,
          'targetValue': 2097152,
          'cells': <Object?>[],
        };

        // When / Then
        for (final bad in [
          badTileValue,
          badTarget,
          outOfBounds,
          duplicateCoord,
          negativeRadius,
          aboveCapTileValue,
          aboveCapTarget,
        ]) {
          expect(
            () => codec.decode(bad),
            throwsA(isA<SavedSessionFormatException>()),
          );
        }
      },
    );

    test(
      'should_throw_saved_session_format_exception_when_encoding_merge_state_with_non_hexagon_shape',
      () {
        // Given
        final customBoardState = MergeState<Tile>(
          board: HexBoard<Tile>(shape: CustomShape(<Coord>[const Coord(0, 0)])),
          target: Tile(2048),
        );

        // When / Then
        expect(
          () => codec.encode(customBoardState),
          throwsA(isA<SavedSessionFormatException>()),
        );
      },
    );
  });
}
