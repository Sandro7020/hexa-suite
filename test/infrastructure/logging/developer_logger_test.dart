import 'package:hexa/infrastructure/logging/developer_logger.dart';
import 'package:test/test.dart';

/// One call to the developer log sink.
typedef _Entry = ({String message, int level, String name});

void main() {
  group('DeveloperLogger', () {
    late List<_Entry> entries;
    late DeveloperLogger logger;

    setUp(() {
      entries = <_Entry>[];
      logger = DeveloperLogger(
        sink: (message, {required level, required name}) =>
            entries.add((message: message, level: level, name: name)),
      );
    });

    test('should_write_warning_level_entry_when_logging_a_warning', () {
      // Given
      const message = 'skipped level 4';

      // When
      logger.warning(message);

      // Then
      expect(entries, [(message: message, level: 900, name: 'hexa')]);
    });

    test('should_write_severe_level_entry_when_logging_an_error', () {
      // Given
      const message = 'sync failed';

      // When
      logger.error(message);

      // Then
      expect(entries, [(message: message, level: 1000, name: 'hexa')]);
    });
  });
}
