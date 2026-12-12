import 'package:hexa/application/application.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

/// Logging is the observable behaviour of this AOP decorator, so the logger
/// is a `mocktail` mock (CLAUDE.md §4).
final class _MockLogger extends Mock implements ILogger {}

/// Stand-in sync returning a fixed result.
final class _StubSync implements ISyncLevelCatalog {
  final LevelCatalogSyncResult result;

  _StubSync(this.result);

  @override
  Iterable<String> get gameIds => const ['hexa_fit'];

  @override
  Future<LevelCatalogSyncResult> call(String gameId) async => result;
}

LevelCatalogSyncResult _result(
  LevelCatalogSyncStatus status, {
  List<SkippedLevel> skipped = const [],
}) => LevelCatalogSyncResult(
  gameId: 'hexa_fit',
  status: status,
  skipped: skipped,
);

void main() {
  group('LevelCatalogSyncLoggingDecorator', () {
    late _MockLogger logger;

    setUp(() => logger = _MockLogger());

    LevelCatalogSyncLoggingDecorator decorate(LevelCatalogSyncResult result) =>
        LevelCatalogSyncLoggingDecorator(
          inner: _StubSync(result),
          logger: logger,
        );

    for (final status in [
      LevelCatalogSyncStatus.updated,
      LevelCatalogSyncStatus.unchanged,
      LevelCatalogSyncStatus.unsupported,
    ]) {
      group(status.name, () {
        test('should_not_log_when_sync_is_clean', () async {
          // Given
          final result = _result(status);

          // When
          final returned = await decorate(result)('hexa_fit');

          // Then
          expect(returned, same(result));
          verifyZeroInteractions(logger);
        });
      });
    }

    test('should_log_each_skipped_level_with_number_and_reason_when_levels_were_skipped', () async {
      // Given
      final result = _result(
        LevelCatalogSyncStatus.updated,
        skipped: const [
          SkippedLevel(levelNumber: 4, reason: 'piece areas != figure area'),
          SkippedLevel(levelNumber: 7, reason: 'no pieces'),
        ],
      );

      // When
      final returned = await decorate(result)('hexa_fit');

      // Then
      expect(returned, same(result));
      final messages = verify(() => logger.warning(captureAny())).captured
          .cast<String>();
      expect(messages, hasLength(2));
      expect(messages[0], allOf(contains('level 4'), contains('piece areas')));
      expect(messages[1], allOf(contains('level 7'), contains('no pieces')));
      verifyNever(() => logger.error(any()));
    });

    test(
      'should_log_the_skipped_entry_without_a_number_when_its_level_number_is_unreadable',
      () async {
        // Given
        final result = _result(
          LevelCatalogSyncStatus.updated,
          skipped: const [
            SkippedLevel(
              levelNumber: null,
              reason: 'Missing or invalid "levelNumber"',
            ),
          ],
        );

        // When
        await decorate(result)('hexa_fit');

        // Then
        final message =
            verify(() => logger.warning(captureAny())).captured.single as String;
        expect(
          message,
          allOf(
            contains('hexa_fit'),
            contains('without a readable Level Number'),
            contains('levelNumber'),
          ),
        );
        expect(message, isNot(contains('null')));
      },
    );

    test('should_log_warning_with_game_id_when_sync_is_offline', () async {
      // Given
      final result = _result(LevelCatalogSyncStatus.offline);

      // When
      final returned = await decorate(result)('hexa_fit');

      // Then
      expect(returned, same(result));
      final message =
          verify(() => logger.warning(captureAny())).captured.single as String;
      expect(message, allOf(contains('hexa_fit'), contains('offline')));
      verifyNever(() => logger.error(any()));
    });

    test('should_log_error_with_game_id_when_sync_failed', () async {
      // Given
      final result = _result(LevelCatalogSyncStatus.failed);

      // When
      final returned = await decorate(result)('hexa_fit');

      // Then
      expect(returned, same(result));
      final message =
          verify(() => logger.error(captureAny())).captured.single as String;
      expect(message, allOf(contains('hexa_fit'), contains('failed')));
      verifyNever(() => logger.warning(any()));
    });

    test('should_return_inner_result_when_logger_throws', () async {
      // Given
      final result = _result(LevelCatalogSyncStatus.failed);
      when(() => logger.error(any())).thenThrow(StateError('log sink down'));

      // When
      final returned = await decorate(result)('hexa_fit');

      // Then
      expect(returned, same(result));
    });

    test('should_expose_inner_game_ids_when_decorating', () {
      // Given
      final decorator = decorate(_result(LevelCatalogSyncStatus.updated));

      // When
      final gameIds = decorator.gameIds;

      // Then
      expect(gameIds, ['hexa_fit']);
    });
  });
}
