import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:test/test.dart';

import '../../../_support/mothers/hexa_merge_mother.dart';
import '../../../_support/scenarios/engine_scenario.dart';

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

    test(
      'should_derive_progressive_target_tile_from_highest_tile_metric_when_creating_initial_state',
      () {
        // Given
        final factory = HexaMergeFactory();
        const cases = <(int?, int)>[
          (null, 2048),
          (0, 2048),
          (1024, 2048),
          (2048, 4096),
          (8192, 16384),
          (524288, 1048576),
          (1048576, 1048576),
        ];

        // When / Then
        for (final (highestTile, expectedTarget) in cases) {
          final progress = highestTile == null
              ? null
              : Progress(
                  gameId: HexaMergeFactory.defaultGameId,
                  bestScore: 0,
                  metrics: highestTile == 0
                      ? const <String, int>{}
                      : <String, int>{
                          HexaMergeFactory.highestTileMetricKey: highestTile,
                        },
                );
          final state = factory.createInitialState(
            const EndlessConfig(seed: 11),
            progress: progress,
          );
          expect(
            state.target,
            equals(Tile(expectedTarget)),
            reason: 'highestTile=$highestTile should derive target=$expectedTarget',
          );
        }
      },
    );

    test(
      'should_respect_explicit_target_tile_override_even_when_progress_has_higher_tile',
      () {
        // Given
        final factory = HexaMergeFactory(targetTile: Tile(8));
        final progress = Progress(
          gameId: HexaMergeFactory.defaultGameId,
          bestScore: 50000,
          metrics: const <String, int>{
            HexaMergeFactory.highestTileMetricKey: 8192,
          },
        );

        // When
        final state = factory.createInitialState(
          const EndlessConfig(seed: 3),
          progress: progress,
        );

        // Then
        expect(state.target, equals(Tile(8)));
      },
    );

    test(
      'should_extract_highest_tile_metric_from_merge_state_when_board_has_tiles',
      () {
        // Given
        final factory = HexaMergeFactory();
        final populated = MergeState<Tile>(
          board: HexBoard<Tile>(
            shape: HexagonShape(1),
            cells: <Coord, Tile>{
              const Coord(0, 0): Tile(64),
              const Coord(1, 0): Tile(4096),
              const Coord(-1, 0): Tile(512),
            },
          ),
          target: Tile(2048),
        );
        final empty = MergeState<Tile>(
          board: HexBoard<Tile>.hexagon(radius: 1),
          target: Tile(2048),
        );

        // When / Then
        expect(
          factory.extractMetrics(populated),
          equals(const <String, int>{
            HexaMergeFactory.highestTileMetricKey: 4096,
          }),
        );
        expect(factory.extractMetrics(empty), isEmpty);
      },
    );

    test(
      'should_trigger_victory_with_continued_play_when_repeat_max_tile_run_reaches_cap',
      () {
        // Given — Player already holds all-time highest_tile == 1,048,576
        final factory = HexaMergeFactory(boardRadius: 1, fourSpawnPercent: 0);
        final maxedProgress = Progress(
          gameId: HexaMergeFactory.defaultGameId,
          bestScore: 999999,
          metrics: const <String, int>{
            HexaMergeFactory.highestTileMetricKey: Tile.maxValue,
          },
        );
        final assembled = const GameEngineAssembler().assemble(
          factory,
          const EndlessConfig(seed: 9),
          progress: maxedProgress,
        );
        expect(assembled.engine.session.state.target, equals(Tile(Tile.maxValue)));

        // Stage two 524,288 tiles one slide from merging into 1,048,576
        final scenario = EngineScenario.staged(
          factory: factory,
          state: MergeState<Tile>(
            board: HexaMergeMother.mergeablePairBoard(radius: 1, value: 524288),
            target: assembled.engine.session.state.target,
          ),
        );

        // When — Slide East to merge 524,288 + 524,288 -> 1,048,576
        final won = scenario.play(const Slide(HexDirection.e));

        // Then — Victory triggered and Continued Play is available
        expect(won.accepted, isTrue);
        expect(won.session.status, equals(GameStatus.won));
        expect(won.events.whereType<Victory>(), hasLength(1));
        expect(scenario.continuable, isNotNull);
        expect(scenario.continuable!.canContinue, isTrue);

        // When — Enter Continued Play
        final continued = scenario.continuePlay();

        // Then
        expect(continued, isTrue);
        expect(scenario.session.status, equals(GameStatus.playing));
        expect(scenario.session.state.isContinued, isTrue);
      },
    );
  });
}
