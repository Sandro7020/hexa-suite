import 'package:material_ui/material_ui.dart';

/// Shared two-button 60° piece rotation bar (counter-clockwise / clockwise)
/// reused by variants whose pieces can be rotated before placement.
final class PieceRotateBar extends StatelessWidget {
  final Key? rotateLeftKey;
  final Key? rotateRightKey;
  final String rotateLeftLabel;
  final String rotateRightLabel;
  final String rotateLeftTooltip;
  final String rotateRightTooltip;
  final VoidCallback? onRotateLeft;
  final VoidCallback? onRotateRight;

  const PieceRotateBar({
    super.key,
    this.rotateLeftKey,
    this.rotateRightKey,
    required this.rotateLeftLabel,
    required this.rotateRightLabel,
    required this.rotateLeftTooltip,
    required this.rotateRightTooltip,
    required this.onRotateLeft,
    required this.onRotateRight,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final buttonStyle = FilledButton.styleFrom(
      backgroundColor: colors.surfaceContainerHigh,
      foregroundColor: colors.onSurface,
      disabledBackgroundColor: colors.surfaceContainer.withValues(alpha: 0.5),
      disabledForegroundColor: colors.onSurfaceVariant.withValues(alpha: 0.38),
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: onRotateLeft != null || onRotateRight != null
              ? colors.outline
              : colors.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
    );

    return Row(
      children: [
        Expanded(
          child: Tooltip(
            message: rotateLeftTooltip,
            child: FilledButton.tonalIcon(
              key: rotateLeftKey,
              onPressed: onRotateLeft,
              icon: const Icon(Icons.rotate_left_rounded, size: 20),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  rotateLeftLabel,
                  maxLines: 1,
                ),
              ),
              style: buttonStyle,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Tooltip(
            message: rotateRightTooltip,
            child: FilledButton.tonalIcon(
              key: rotateRightKey,
              onPressed: onRotateRight,
              icon: const Icon(Icons.rotate_right_rounded, size: 20),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  rotateRightLabel,
                  maxLines: 1,
                ),
              ),
              style: buttonStyle,
            ),
          ),
        ),
      ],
    );
  }
}
