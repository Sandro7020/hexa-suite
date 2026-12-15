import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:test/test.dart';

import '../../_support/builders/board_builder.dart';
import '../../_support/mothers/hexa_merge_mother.dart';

void main() {
  group('HexaMergePresenter', () {
    const presenter = HexaMergePresenter();

    test('should_project_board_radius_coords_tiles_and_target_value_when_presenting_merge_state', () {
      // Given
      final state = HexaMergeMother.state(
        cells: <Coord, Tile>{
          const Coord(0, 0): Tile(2),
          const Coord(1, -1): Tile(4),
          const Coord(-2, 1): Tile(2048),
        },
      );
      final board = state.board;

      // When
      final view = presenter.present(state);

      // Then
      expect(view.boardRadius, 2);
      expect(view.boardCoords, hasLength(19));
      expect(view.boardCoords, containsAll(board.shape.cells()));
      expect(view.tiles, <Coord, int>{
        const Coord(0, 0): 2,
        const Coord(1, -1): 4,
        const Coord(-2, 1): 2048,
      });
      expect(view.targetValue, 2048);
      expect(view.lastMovements, isEmpty);
      expect(view.lastMergedCoords, isEmpty);
      expect(view.lastSpawnedCoord, isNull);
    });

    test('should_project_last_movements_merged_coords_and_spawned_coord_when_turn_events_provided', () {
      // Given
      final state = HexaMergeMother.state(
        cells: <Coord, Tile>{
          const Coord(2, 0): Tile(8),
          const Coord(-1, 0): Tile(2),
        },
        target: Tile(1024),
      );
      final firstMove = TileMovement<Tile>(
        from: const Coord(0, 0),
        to: const Coord(2, 0),
        tile: Tile(4),
      );
      final secondMove = TileMovement<Tile>(
        from: const Coord(1, 0),
        to: const Coord(2, 0),
        tile: Tile(4),
      );
      final events = <IDomainEvent>[
        TilesSlid<Tile>(
          direction: HexDirection.e,
          movements: <TileMovement<Tile>>[firstMove, secondMove],
        ),
        TileMerged<Tile>(
          at: const Coord(2, 0),
          result: Tile(8),
          firstSource: const Coord(1, 0),
          secondSource: const Coord(0, 0),
        ),
        TileSpawned<Tile>(at: const Coord(-1, 0), tile: Tile(2)),
      ];

      // When
      final view = presenter.present(state, lastEvents: events);

      // Then
      expect(view.targetValue, 1024);
      expect(view.lastMovements, <TileMovement<Tile>>[firstMove, secondMove]);
      expect(view.lastMergedCoords, <Coord>{const Coord(2, 0)});
      expect(view.lastSpawnedCoord, const Coord(-1, 0));
    });

    test('should_preserve_custom_hexagon_radius_and_fallback_to_default_radius_when_shape_is_custom', () {
      // Given
      final radiusOneBoard = HexaMergeMother.boardWithCells(
        <Coord, Tile>{const Coord(0, 0): Tile(2)},
        radius: 1,
      );
      final customBoard = BoardBuilder.custom<Tile>(const <Coord>[
        Coord(0, 0),
        Coord(1, 0),
      ]).withCell(const Coord(0, 0), Tile(4)).buildHex();

      // When
      final radiusOneView = presenter.present(
        HexaMergeMother.state(board: radiusOneBoard, target: Tile(64)),
      );
      final customView = presenter.present(
        HexaMergeMother.state(board: customBoard, target: Tile(64)),
      );

      // Then
      expect(radiusOneView.boardRadius, 1);
      expect(radiusOneView.boardCoords, hasLength(7));
      expect(customView.boardRadius, HexaMergeFactory.defaultBoardRadius);
      expect(
        customView.boardCoords,
        unorderedEquals(const <Coord>[Coord(0, 0), Coord(1, 0)]),
      );
    });

    test('should_expose_unmodifiable_collections_and_value_equality_when_comparing_board_views', () {
      // Given
      final state = HexaMergeMother.state(
        cells: <Coord, Tile>{const Coord(0, 0): Tile(16)},
      );
      final events = <IDomainEvent>[
        TilesSlid<Tile>(
          direction: HexDirection.w,
          movements: <TileMovement<Tile>>[
            TileMovement<Tile>(
              from: const Coord(1, 0),
              to: const Coord(0, 0),
              tile: Tile(8),
            ),
          ],
        ),
        TileMerged<Tile>(
          at: const Coord(0, 0),
          result: Tile(16),
          firstSource: const Coord(0, 0),
          secondSource: const Coord(1, 0),
        ),
        TileSpawned<Tile>(at: const Coord(2, -1), tile: Tile(2)),
      ];

      // When
      final first = presenter.present(state, lastEvents: events);
      final second = presenter.present(state, lastEvents: events);
      final withoutEvents = presenter.present(state);

      // Then — Value equality and hashCode
      expect(first, equals(second));
      expect(first.hashCode, equals(second.hashCode));
      expect(first == withoutEvents, isFalse);

      // Then — Immutability of projected collections
      expect(
        () => first.boardCoords.add(const Coord(9, 9)),
        throwsUnsupportedError,
      );
      expect(() => first.tiles[const Coord(9, 9)] = 2, throwsUnsupportedError);
      expect(
        () => first.lastMovements.add(
          TileMovement<Tile>(
            from: const Coord(0, 0),
            to: const Coord(1, 0),
            tile: Tile(2),
          ),
        ),
        throwsUnsupportedError,
      );
      expect(
        () => first.lastMergedCoords.add(const Coord(9, 9)),
        throwsUnsupportedError,
      );
    });

    test(
      'should_report_resolution_feedback_true_when_events_contain_slide_merge_or_spawn',
      () {
        // Given
        final slideOnly = <IDomainEvent>[
          TilesSlid<Tile>(
            direction: HexDirection.e,
            movements: <TileMovement<Tile>>[
              TileMovement<Tile>(
                from: const Coord(0, 0),
                to: const Coord(2, 0),
                tile: Tile(2),
              ),
            ],
          ),
        ];
        final mergeOnly = <IDomainEvent>[
          TileMerged<Tile>(
            at: const Coord(2, 0),
            result: Tile(4),
            firstSource: const Coord(2, 0),
            secondSource: const Coord(1, 0),
          ),
        ];
        final spawnOnly = <IDomainEvent>[
          TileSpawned<Tile>(at: const Coord(-1, 0), tile: Tile(2)),
        ];

        // When / Then
        expect(presenter.hasResolutionFeedback(slideOnly), isTrue);
        expect(presenter.hasResolutionFeedback(mergeOnly), isTrue);
        expect(presenter.hasResolutionFeedback(spawnOnly), isTrue);
      },
    );

    test(
      'should_report_resolution_feedback_false_when_events_are_empty_or_unrelated',
      () {
        // Given
        const emptyEvents = <IDomainEvent>[];
        const unrelatedEvents = <IDomainEvent>[MoveUndone()];

        // When / Then
        expect(presenter.hasResolutionFeedback(emptyEvents), isFalse);
        expect(presenter.hasResolutionFeedback(unrelatedEvents), isFalse);
      },
    );

    test(
      'should_project_live_highest_tile_and_is_continued_flag_when_presenting_merge_state',
      () {
        // Given
        final activeState = HexaMergeMother.state(
          cells: <Coord, Tile>{
            const Coord(0, 0): Tile(4),
            const Coord(1, 0): Tile(512),
            const Coord(-1, 0): Tile(64),
          },
          target: Tile(2048),
        );
        final continuedState = activeState.copyWith(isContinued: true);
        final emptyState = HexaMergeMother.state(
          board: HexaMergeMother.emptyBoard(),
        );

        // When
        final activeView = presenter.present(activeState);
        final continuedView = presenter.present(continuedState);
        final emptyView = presenter.present(emptyState);

        // Then
        expect(activeView.highestTile, 512);
        expect(activeView.isContinued, isFalse);
        expect(continuedView.highestTile, 512);
        expect(continuedView.isContinued, isTrue);
        expect(continuedView, isNot(equals(activeView)));
        expect(emptyView.highestTile, 0);
        expect(emptyView.isContinued, isFalse);
      },
    );
  });
}
