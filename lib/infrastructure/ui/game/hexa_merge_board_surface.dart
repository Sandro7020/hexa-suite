import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_board.dart';
import 'package:material_ui/material_ui.dart';

/// Formats a Hexa Merge tile [value] for hexagonal board cells (`ADR-0014`).
///
/// Values up to `65536` render as exact digits, while 6- and 7-digit values
/// (`131072`, `262144`, `524288`, `1048576`) render with compact notation
/// (`131K`, `262K`, `524K`, `1M`) so cells remain legible on mobile screens.
String formatHexaMergeTileLabel(int value) {
  if (value >= 1000000) {
    return '${value ~/ 1000000}M';
  }
  if (value > 65536) {
    return '${value ~/ 1000}K';
  }
  return '$value';
}

/// Modular board surface rendering the Hexa Merge [HexaMergeBoardView] on top
/// of the shared pointy-top [HexBoardWidget] (`ADR-0008`).
final class HexaMergeBoardSurface extends StatelessWidget {
  final HexaMergeBoardView boardView;
  final double padding;
  final Set<Coord> hiddenCoords;

  const HexaMergeBoardSurface({
    super.key,
    required this.boardView,
    this.padding = 8.0,
    this.hiddenCoords = const <Coord>{},
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette =
        theme.extension<HexaMergePalette>() ??
        (theme.brightness == Brightness.dark
            ? HexaMergePalette.dark
            : HexaMergePalette.light);

    final cellColors = <Coord, Color>{};
    final cellLabels = <Coord, String>{};
    final cellLabelColors = <Coord, Color>{};

    for (final entry in boardView.tiles.entries) {
      if (hiddenCoords.contains(entry.key)) {
        continue;
      }
      final style = palette.styleFor(entry.value);
      cellColors[entry.key] = style.background;
      cellLabels[entry.key] = formatHexaMergeTileLabel(entry.value);
      cellLabelColors[entry.key] = style.foreground;
    }

    return HexBoardWidget(
      radius: boardView.boardRadius,
      coords: boardView.boardCoords,
      cellColors: cellColors,
      cellLabels: cellLabels,
      cellLabelColors: cellLabelColors,
      padding: padding,
    );
  }
}
