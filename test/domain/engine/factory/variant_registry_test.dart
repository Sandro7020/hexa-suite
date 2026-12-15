import 'package:hexa/domain/engine/factory/game_config.dart';
import 'package:hexa/domain/engine/factory/game_engine_assembler.dart';
import 'package:hexa/domain/engine/factory/game_variant.dart';
import 'package:hexa/domain/engine/factory/game_variant_registry.dart';
import 'package:hexa/domain/engine/progress/progress.dart';
import 'package:hexa/domain/engine/random/fixed_piece_source.dart';
import 'package:hexa/domain/engine/random/piece_source.dart';
import 'package:hexa/domain/engine/random/random_source.dart';
import 'package:hexa/domain/engine/random/seeded_random.dart';
import 'package:hexa/domain/topology/piece.dart';
import 'package:test/test.dart';

import '../../../_support/builders/board_builder.dart';
import '../../../_support/builders/level_config_builder.dart';
import '../../../_support/builders/piece_builder.dart';
import '../../../_support/fakes/fake_cell.dart';
import '../../../_support/fakes/fake_move.dart';
import '../../../_support/fakes/fake_state.dart';
import '../../../_support/fakes/stub_rules.dart';
import '../../../_support/scenarios/engine_scenario.dart';

final class _FakeGoals implements ILevelGoals {
  final int targetMoves;
  const _FakeGoals(this.targetMoves);
}

void main() {
  StubVariantFactory<FakeCell, FakeMove, FakeState> makeVariant(
    String id,
    GameMode mode,
  ) => StubVariantFactory<FakeCell, FakeMove, FakeState>(
    gameId: id,
    mode: mode,
    rulesBuilder: (rng) => StubRules(rng: rng),
    scoring: const FixedScoringPolicy(1),
    initialStateBuilder: (_) => FakeState(
      board: BoardBuilder.hex<FakeCell>(radius: 1).build(),
    ),
  );

  group('GameVariantRegistry', () {
    test('should_register_and_retrieve_variants_by_game_id_when_registered', () {
      // Given
      final registry = GameVariantRegistry();
      final endless = makeVariant('fake_endless', GameMode.endless);
      final levels = makeVariant('fake_levels', GameMode.levels);

      // When
      registry.register(endless);
      registry.register(levels);

      // Then
      expect(registry.contains('fake_endless'), isTrue);
      expect(registry.contains('unknown'), isFalse);
      expect(registry.get('fake_endless'), same(endless));
      expect(registry.tryGet('fake_levels'), same(levels));
      expect(registry.tryGet('unknown'), isNull);
      expect(registry.all, equals([endless, levels]));
      expect(() => registry.all.add(endless), throwsUnsupportedError);
    });

    test('should_throw_argument_error_when_registering_duplicate_game_id', () {
      // Given
      final registry = GameVariantRegistry();
      registry.register(makeVariant('dup_id', GameMode.endless));

      // When / Then
      expect(
        () => registry.register(makeVariant('dup_id', GameMode.levels)),
        throwsArgumentError,
      );
    });

    test('should_throw_state_error_when_getting_unregistered_game_id', () {
      // Given
      final registry = GameVariantRegistry();

      // When / Then
      expect(() => registry.get('missing'), throwsStateError);
    });
  });

  group('LevelConfig', () {
    test('should_keep_pieces_unmodifiable_and_preserve_level_goals_when_built', () {
      // Given
      final piece = PieceBuilder<FakeCell>()
          .cell(0, 0, const FakeCell('A'))
          .build();

      // When
      final config = LevelConfigBuilder<FakeCell>()
          .withId('fit_01')
          .withPiece(piece)
          .withGoals(const _FakeGoals(5))
          .build();

      // Then
      expect(config.levelId, equals('fit_01'));
      expect(config.pieces, equals([piece]));
      expect(config.goals, isA<_FakeGoals>());
      expect(() => config.pieces.add(piece), throwsUnsupportedError);
    });
  });

  group('GameEngineAssembler (ADR-0007)', () {
    test(
      'should_share_single_rng_and_piece_source_across_initial_state_and_rules_when_assembled',
      () {
        // Given
        final firstPiece = PieceBuilder<FakeCell>()
            .cell(0, 0, const FakeCell('A'))
            .build();
        final secondPiece = PieceBuilder<FakeCell>()
            .cell(0, 0, const FakeCell('B'))
            .build();
        var pieceSourceCalls = 0;
        IRandomSource? pieceSourceRng;
        IRandomSource? rulesRng;
        IRandomSource? initialStateRng;
        IPieceSource<Piece<FakeCell>>? createdSource;
        IPieceSource<Piece<FakeCell>>? rulesSource;
        IPieceSource<Piece<FakeCell>>? initialStateSource;
        Piece<FakeCell>? initialDraw;

        final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
          gameId: 'shared_stream_variant',
          mode: GameMode.endless,
          pieceSourceBuilder: (_, rng) {
            pieceSourceCalls++;
            pieceSourceRng = rng;
            createdSource = FixedPieceSource<Piece<FakeCell>>([
              firstPiece,
              secondPiece,
            ]);
            return createdSource;
          },
          rulesWithSourceBuilder: (rng, pieceSource) {
            rulesRng = rng;
            rulesSource = pieceSource;
            return StubRules(rng: rng);
          },
          scoring: const FixedScoringPolicy(1),
          initialStateWithContextBuilder: (_, rng, pieceSource) {
            initialStateRng = rng;
            initialStateSource = pieceSource;
            initialDraw = pieceSource?.next();
            return FakeState(
              board: BoardBuilder.hex<FakeCell>(radius: 1).build(),
            );
          },
        );

        // When
        const GameEngineAssembler().assemble(
          factory,
          const EndlessConfig(seed: 42),
        );

        // Then
        expect(pieceSourceCalls, equals(1));
        expect(createdSource, isNotNull);
        expect(rulesSource, same(createdSource));
        expect(initialStateSource, same(createdSource));
        expect(pieceSourceRng, isNotNull);
        expect(rulesRng, same(pieceSourceRng));
        expect(initialStateRng, same(pieceSourceRng));
        expect(initialDraw, equals(firstPiece));
        expect(rulesSource!.next(), equals(secondPiece));
      },
    );

    test(
      'should_pass_injected_rng_override_to_piece_source_initial_state_and_rules_when_assembled',
      () {
        // Given
        final injectedRng = SeededRandom(999);
        IRandomSource? pieceSourceRng;
        IRandomSource? rulesRng;
        IRandomSource? initialStateRng;

        final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
          gameId: 'injected_rng_variant',
          mode: GameMode.endless,
          pieceSourceBuilder: (_, rng) {
            pieceSourceRng = rng;
            return null;
          },
          rulesWithSourceBuilder: (rng, _) {
            rulesRng = rng;
            return StubRules(rng: rng);
          },
          scoring: const FixedScoringPolicy(1),
          initialStateWithContextBuilder: (_, rng, _) {
            initialStateRng = rng;
            return FakeState(
              board: BoardBuilder.hex<FakeCell>(radius: 1).build(),
            );
          },
        );

        // When
        final assembled = const GameEngineAssembler().assemble(
          factory,
          const EndlessConfig(seed: 1),
          rng: injectedRng,
        );

        // Then
        expect(pieceSourceRng, same(injectedRng));
        expect(rulesRng, same(injectedRng));
        expect(initialStateRng, same(injectedRng));
        expect(assembled.seeded, same(injectedRng));
      },
    );

    test(
      'should_forward_optional_progress_to_create_initial_state_and_default_extract_metrics_to_empty_when_assembled',
      () {
        // Given
        Progress? receivedProgress;
        final storedProgress = Progress(
          gameId: 'progress_aware_variant',
          bestScore: 500,
          metrics: const <String, int>{'tier': 4},
        );
        final factory = StubVariantFactory<FakeCell, FakeMove, FakeState>(
          gameId: 'progress_aware_variant',
          mode: GameMode.endless,
          rulesBuilder: (rng) => StubRules(rng: rng),
          scoring: const FixedScoringPolicy(1),
          initialStateWithProgressBuilder: (_, _, _, progress) {
            receivedProgress = progress;
            return FakeState(
              board: BoardBuilder.hex<FakeCell>(radius: 1).build(),
            );
          },
        );

        // When
        final assembled = const GameEngineAssembler().assemble(
          factory,
          const EndlessConfig(seed: 1),
          progress: storedProgress,
        );

        // Then
        expect(receivedProgress, equals(storedProgress));
        expect(factory.extractMetrics(assembled.engine.session.state), isEmpty);
      },
    );
  });
}
