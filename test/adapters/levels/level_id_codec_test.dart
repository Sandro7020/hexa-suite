import 'package:hexa/adapters/levels/level_id_codec.dart';
import 'package:test/test.dart';

void main() {
  group('LevelIdCodec.formatLevelId', () {
    test('should_pad_to_two_digits_when_level_number_is_single_digit', () {
      // Given / When
      final levelId = LevelIdCodec.formatLevelId('hexa_fit', 1);

      // Then
      expect(levelId, 'hexa_fit_01');
    });

    test('should_keep_digits_when_level_number_has_two_or_more_digits', () {
      // Given / When
      final ten = LevelIdCodec.formatLevelId('hexa_fit', 10);
      final hundred = LevelIdCodec.formatLevelId('hexa_fit', 100);

      // Then
      expect(ten, 'hexa_fit_10');
      expect(hundred, 'hexa_fit_100');
    });
  });

  group('LevelIdCodec.parseLevelNumber', () {
    test('should_return_level_number_when_level_id_is_padded', () {
      // Given / When / Then
      expect(LevelIdCodec.parseLevelNumber('hexa_fit_01'), 1);
      expect(LevelIdCodec.parseLevelNumber('hexa_fit_15'), 15);
    });

    test('should_return_level_number_when_level_id_is_unpadded', () {
      // Given / When / Then
      expect(LevelIdCodec.parseLevelNumber('hexa_fit_1'), 1);
      expect(LevelIdCodec.parseLevelNumber('12'), 12);
    });

    test('should_ignore_surrounding_whitespace_when_parsing', () {
      // Given / When / Then
      expect(LevelIdCodec.parseLevelNumber('  hexa_fit_07 '), 7);
    });

    test(
      'should_throw_format_exception_when_level_id_has_no_trailing_digits',
      () {
        // Given
        const invalid = ['hexa_fit', '', 'hexa_fit_01a', 'level_x'];

        // When / Then
        for (final levelId in invalid) {
          expect(
            () => LevelIdCodec.parseLevelNumber(levelId),
            throwsFormatException,
            reason: levelId,
          );
        }
      },
    );

    test('should_throw_format_exception_when_level_number_is_below_one', () {
      // Given / When / Then
      expect(
        () => LevelIdCodec.parseLevelNumber('hexa_fit_00'),
        throwsFormatException,
      );
      expect(
        () => LevelIdCodec.parseLevelNumber('hexa_fit_0'),
        throwsFormatException,
      );
    });
  });

  group('LevelIdCodec round-trip', () {
    test('should_recover_level_number_when_formatted_id_is_parsed', () {
      // Given
      const numbers = [1, 2, 9, 10, 15, 99, 100, 1234];

      // When / Then
      for (final n in numbers) {
        final levelId = LevelIdCodec.formatLevelId('hexa_fit', n);
        expect(LevelIdCodec.parseLevelNumber(levelId), n, reason: levelId);
      }
    });
  });
}
