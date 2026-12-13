/// Translates between a local `levelId` (for example `hexa_fit_01`) and its
/// **Level Number**, the stable positive ordinal the backend uses as level
/// identity (ADR-0013, *Identity*).
///
/// Shared by progress sync and level catalog sync so both use one rule.
abstract final class LevelIdCodec {
  static final RegExp _trailingDigits = RegExp(r'(\d+)$');

  /// Extracts a positive 1-based Level Number from [levelId]
  /// (for example `"hexa_fit_01"` -> `1` or `"12"` -> `12`).
  ///
  /// Throws [FormatException] when [levelId] has no trailing digits or the
  /// number is below 1.
  static int parseLevelNumber(String levelId) {
    final match = _trailingDigits.firstMatch(levelId.trim());
    if (match == null) {
      throw FormatException(
        'Cannot derive positive levelNumber from levelId "$levelId"',
      );
    }
    final parsed = int.tryParse(match.group(1)!);
    if (parsed == null || parsed < 1) {
      throw FormatException('levelNumber must be >= 1 for levelId "$levelId"');
    }
    return parsed;
  }

  /// Formats a canonical `levelId` from [gameId] and 1-based [levelNumber],
  /// zero-padded to two digits (for example `('hexa_fit', 1)` ->
  /// `'hexa_fit_01'`).
  static String formatLevelId(String gameId, int levelNumber) =>
      '${gameId}_${levelNumber.toString().padLeft(2, '0')}';
}
