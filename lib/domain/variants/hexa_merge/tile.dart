import '../../engine/core/mergeable.dart';

/// Immutable numeric Hexa Merge cell whose [value] is always a power of two
/// within `[2, maxValue]` (`2^20 = 1,048,576`, `ADR-0014`).
final class Tile implements IMergeable<Tile>, Comparable<Tile> {
  /// Maximum representable Hexa Merge tile value (`2^20 = 1,048,576`).
  ///
  /// Matches the mathematical upper bound of a 19-cell radius-2 hexagonal board
  /// and stays within 32-bit JS bitwise bounds on Flutter Web (`ADR-0001`).
  static const int maxValue = 1048576;

  final int value;

  Tile(this.value) {
    if (value < 2 || value > maxValue || (value & (value - 1)) != 0) {
      throw ArgumentError.value(
        value,
        'value',
        'Tile value must be a power of two between 2 and $maxValue.',
      );
    }
  }

  @override
  bool canMerge(Tile other) => value == other.value && value < maxValue;

  @override
  Tile merge(Tile other) {
    if (!canMerge(other)) {
      throw ArgumentError(
        value == other.value && value >= maxValue
            ? 'Cannot merge tiles already at maximum value ($maxValue).'
            : 'Cannot merge tiles with different values ($value and ${other.value}).',
      );
    }
    return Tile(value * 2);
  }

  @override
  int compareTo(Tile other) => value.compareTo(other.value);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Tile && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'Tile($value)';
}
