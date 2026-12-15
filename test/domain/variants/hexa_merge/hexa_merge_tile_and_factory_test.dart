import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:test/test.dart';

void main() {
  group('Tile value object', () {
    test(
      'should_construct_valid_power_of_two_tiles_and_support_equality_and_ordering_when_value_is_valid',
      () {
        // Given / When
        final tile2 = Tile(2);
        final tile2Copy = Tile(2);
        final tile4 = Tile(4);
        final tile2048 = Tile(2048);

        // Then
        expect(tile2.value, equals(2));
        expect(tile2, equals(tile2Copy));
        expect(tile2.hashCode, equals(tile2Copy.hashCode));
        expect(tile2, isNot(equals(tile4)));
        expect(tile2.compareTo(tile4), isNegative);
        expect(tile4.compareTo(tile2), isPositive);
        expect(tile2.compareTo(tile2Copy), equals(0));
        expect(tile2048.value, equals(2048));
        expect(tile2, isA<IMergeable<Tile>>());
        expect(tile2, isA<Comparable<Tile>>());
      },
    );

    test(
      'should_throw_argument_error_when_tile_value_is_not_a_power_of_two_at_least_two',
      () {
        // Given / When / Then
        for (final invalid in [-4, -2, 0, 1, 3, 5, 6, 12, 100]) {
          expect(() => Tile(invalid), throwsArgumentError);
        }
      },
    );

    test(
      'should_merge_equal_tiles_into_double_value_and_reject_mismatched_tiles_when_merging',
      () {
        // Given
        final a = Tile(8);
        final b = Tile(8);
        final c = Tile(16);

        // When / Then
        expect(a.canMerge(b), isTrue);
        expect(a.canMerge(c), isFalse);
        expect(a.merge(b), equals(Tile(16)));
        expect(() => a.merge(c), throwsArgumentError);
      },
    );

    test(
      'should_accept_powers_of_two_up_to_max_value_and_reject_values_above_cap_when_constructing_tile',
      () {
        // Given
        const expectedCap = 1048576;

        // When
        final maxTile = Tile(Tile.maxValue);
        final halfMaxTile = Tile(524288);
        final sixtyFiveKTile = Tile(65536);

        // Then
        expect(Tile.maxValue, equals(expectedCap));
        expect(maxTile.value, equals(expectedCap));
        expect(halfMaxTile.value, equals(524288));
        expect(sixtyFiveKTile.value, equals(65536));
        for (final invalid in [1048577, 2097152, 4194304, 1 << 30]) {
          expect(() => Tile(invalid), throwsArgumentError);
        }
      },
    );

    test(
      'should_refuse_merging_capped_tiles_and_allow_merging_into_cap_when_checking_can_merge_and_merge',
      () {
        // Given
        final halfCapA = Tile(524288);
        final halfCapB = Tile(524288);
        final cappedA = Tile(Tile.maxValue);
        final cappedB = Tile(Tile.maxValue);

        // When / Then
        expect(halfCapA.canMerge(halfCapB), isTrue);
        expect(halfCapA.merge(halfCapB), equals(cappedA));
        expect(cappedA.canMerge(cappedB), isFalse);
        expect(() => cappedA.merge(cappedB), throwsArgumentError);
      },
    );
  });

  group('Slide move', () {
    test(
      'should_hold_hex_direction_with_value_equality_when_constructed',
      () {
        // Given / When
        const slideEast = Slide(HexDirection.e);
        const slideEastCopy = Slide(HexDirection.e);
        const slideWest = Slide(HexDirection.w);

        // Then
        expect(slideEast, isA<IMove>());
        expect(slideEast.direction, equals(HexDirection.e));
        expect(slideEast, equals(slideEastCopy));
        expect(slideEast.hashCode, equals(slideEastCopy.hashCode));
        expect(slideEast, isNot(equals(slideWest)));
      },
    );
  });

  group('HexaMergeFactory and domain guards', () {
    test(
      'should_register_and_expose_endless_capabilities_with_single_step_undo_and_no_redo_when_assembled',
      () {
        // Given
        final registry = GameVariantRegistry();
        final factory = HexaMergeFactory();

        // When
        registry.register(factory);
        final assembled = const GameEngineAssembler().assemble(
          factory,
          const EndlessConfig(seed: 7),
        );

        // Then
        expect(factory.gameId, equals('hexa_merge'));
        expect(factory.mode, equals(GameMode.endless));
        expect(factory.isTimed, isFalse);
        expect(
          factory.createPieceSource(
            const EndlessConfig(seed: 7),
            SeededRandom(7),
          ),
          isNull,
        );
        expect(factory.createProgressModel(), isA<HighScoreProgress>());
        expect(registry.get('hexa_merge'), same(factory));
        expect(assembled.undoable, isNotNull);
        expect(assembled.undoable!.canUndo, isFalse);
        expect(assembled.undoable!.canRedo, isFalse);
        expect(assembled.timed, isNull);
        expect(assembled.seeded, isNotNull);
      },
    );

    test(
      'should_construct_initial_state_and_rules_when_factory_methods_are_called_without_assembler',
      () {
        // Given
        final factory = HexaMergeFactory();

        // When
        final initialState = factory.createInitialState(
          const EndlessConfig(seed: 19),
        );
        final rules = factory.createRules(SeededRandom(19));

        // Then
        expect(initialState.board.shape.cells(), hasLength(19));
        expect(initialState.board.occupiedCount, equals(2));
        expect(initialState.target, equals(Tile(2048)));
        expect(rules, isA<HexaMergeRules<Tile>>());
      },
    );

    test(
      'should_throw_argument_error_when_factory_configured_with_invalid_parameters',
      () {
        // Given / When / Then
        expect(() => HexaMergeFactory(boardRadius: 0), throwsArgumentError);
        expect(
          () => HexaMergeFactory(initialTileCount: -1),
          throwsArgumentError,
        );
        expect(
          () => HexaMergeFactory(boardRadius: 1, initialTileCount: 8),
          throwsArgumentError,
        );
        expect(
          () => HexaMergeFactory(fourSpawnPercent: -1),
          throwsArgumentError,
        );
        expect(
          () => HexaMergeFactory(fourSpawnPercent: 101),
          throwsArgumentError,
        );
        expect(() => HexaMergeFactory(undoLimit: 0), throwsArgumentError);
      },
    );

    test(
      'should_throw_argument_error_when_initial_state_receives_non_endless_config',
      () {
        // Given
        final factory = HexaMergeFactory();
        final levelConfig = LevelConfig<Tile>(
          levelId: 'not_endless',
          shape: HexagonShape(2),
          pieces: const [],
        );

        // When / Then
        expect(
          () => factory.createInitialState(levelConfig),
          throwsArgumentError,
        );
      },
    );
  });
}
