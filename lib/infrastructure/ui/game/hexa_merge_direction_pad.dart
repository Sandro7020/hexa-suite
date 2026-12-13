import 'dart:math' as math;

import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/ui/widgets/variant_hex_emblem.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Compact, accessible hexagonal 6-direction control pad aligned with the
/// pointy-top axial directions in `ADR-0005` (`E`, `SE`, `SW`, `W`, `NW`, `NE`).
///
/// All six directional buttons remain clickable whenever [enabled] is `true` so
/// blocked directions exercise the engine's rejection flow uniformly (`UC-004 A1`).
final class HexaMergeDirectionPad extends StatelessWidget {
  static const double _buttonSize = 48.0;
  static const double _ringRadius = 56.0;
  static const double _ringWidth = _ringRadius * 2.0 + _buttonSize;
  static final double _ringHeight =
      _ringRadius * math.sqrt(3.0) + _buttonSize;

  final bool enabled;
  final ValueChanged<HexDirection> onDirectionSelected;

  const HexaMergeDirectionPad({
    super.key = const Key('hexa_merge_direction_pad'),
    required this.enabled,
    required this.onDirectionSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;

    final centerX = _ringWidth / 2.0;
    final centerY = _ringHeight / 2.0;

    return Semantics(
      container: true,
      label: l10n.slidePadLabel,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.slidePadLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: _ringWidth,
                  height: _ringHeight,
                  child: Stack(
                    children: [
                      Center(
                        child: VariantHexEmblem(
                          key: const Key('hexa_merge_pad_center_hex'),
                          color: colors.outlineVariant,
                          glyph: VariantHexEmblemGlyph.outline,
                          size: 24.0,
                        ),
                      ),
                      for (final direction in HexDirection.values)
                        _buildDirectionButton(
                          direction: direction,
                          tooltip: _localizedDirection(l10n, direction),
                          centerX: centerX,
                          centerY: centerY,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDirectionButton({
    required HexDirection direction,
    required String tooltip,
    required double centerX,
    required double centerY,
  }) {
    final angleRad = direction.index * (math.pi / 3.0);
    final dx = centerX + _ringRadius * math.cos(angleRad) - _buttonSize / 2.0;
    final dy = centerY + _ringRadius * math.sin(angleRad) - _buttonSize / 2.0;

    return Positioned(
      left: dx,
      top: dy,
      width: _buttonSize,
      height: _buttonSize,
      child: IconButton.filledTonal(
        key: ValueKey<String>('hexa-merge-dir-${direction.name}'),
        tooltip: tooltip,
        constraints: const BoxConstraints.tightFor(
          width: _buttonSize,
          height: _buttonSize,
        ),
        padding: EdgeInsets.zero,
        onPressed: enabled ? () => onDirectionSelected(direction) : null,
        icon: Transform.rotate(
          angle: angleRad,
          child: const Icon(Icons.arrow_forward_rounded, size: 22),
        ),
      ),
    );
  }

  static String _localizedDirection(
    AppLocalizations l10n,
    HexDirection direction,
  ) => switch (direction) {
    HexDirection.e => l10n.slideDirectionEast,
    HexDirection.se => l10n.slideDirectionSouthEast,
    HexDirection.sw => l10n.slideDirectionSouthWest,
    HexDirection.w => l10n.slideDirectionWest,
    HexDirection.nw => l10n.slideDirectionNorthWest,
    HexDirection.ne => l10n.slideDirectionNorthEast,
  };
}
