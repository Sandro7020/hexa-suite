import 'package:hexa/application/ports/level_catalog_api_client.dart';
import 'package:test/test.dart';

void main() {
  group('DownloadedLevel value equality', () {
    test(
      'should_be_equal_and_share_hash_code_when_nested_config_matches_in_any_key_order',
      () {
        // Given
        final first = DownloadedLevel(
          levelNumber: 4,
          version: 2,
          config: {
            'par': {'moves': 5, 'timeSec': 30},
            'cells': [
              {'q': 0, 'r': 0},
              {'q': 1, 'r': 0},
            ],
          },
        );
        final second = DownloadedLevel(
          levelNumber: 4,
          version: 2,
          config: {
            'cells': [
              {'r': 0, 'q': 0},
              {'r': 0, 'q': 1},
            ],
            'par': {'timeSec': 30, 'moves': 5},
          },
        );

        // When
        final equal = first == second;

        // Then
        expect(equal, isTrue);
        expect(first.hashCode, equals(second.hashCode));
      },
    );

    test(
      'should_not_be_equal_when_version_or_nested_config_value_differs',
      () {
        // Given
        final base = DownloadedLevel(
          levelNumber: 4,
          version: 1,
          config: {
            'par': {'moves': 5},
            'cells': [1, 2],
          },
        );
        final differentVersion = DownloadedLevel(
          levelNumber: 4,
          version: 2,
          config: {
            'par': {'moves': 5},
            'cells': [1, 2],
          },
        );
        final differentConfig = DownloadedLevel(
          levelNumber: 4,
          version: 1,
          config: {
            'par': {'moves': 6},
            'cells': [1, 2],
          },
        );
        final differentOrder = DownloadedLevel(
          levelNumber: 4,
          version: 1,
          config: {
            'par': {'moves': 5},
            'cells': [2, 1],
          },
        );

        // When / Then
        expect(base == differentVersion, isFalse);
        expect(base == differentConfig, isFalse);
        expect(base == differentOrder, isFalse);
      },
    );
  });
}
