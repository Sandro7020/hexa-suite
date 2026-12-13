import 'package:material_ui/material_ui.dart';

/// Compact borderless HUD metric column displaying an uppercase caption above
/// a bold tabular-digit value, with an optional leading icon.
///
/// Shared by [GameScreen] (`SCORE`, `BEST`) and endless variant HUD accessories
/// (`STREAK` in Hexa Lines, `TARGET` in Hexa Merge) so all metrics align along
/// one clean horizontal row.
final class HudMetricColumn extends StatelessWidget {
  final String label;
  final String value;
  final Widget? valueWidget;
  final Key? valueKey;
  final IconData? leadingIcon;
  final Widget? leadingWidget;
  final Color? labelColor;
  final Color? valueColor;
  final CrossAxisAlignment crossAxisAlignment;
  final String? semanticsLabel;

  const HudMetricColumn({
    super.key,
    required this.label,
    this.value = '',
    this.valueWidget,
    this.valueKey,
    this.leadingIcon,
    this.leadingWidget,
    this.labelColor,
    this.valueColor,
    this.crossAxisAlignment = CrossAxisAlignment.start,
    this.semanticsLabel,
  });

  /// Shared bold tabular-digit typography used for HUD metric values so custom
  /// animated metrics align pixel-for-pixel with static [HudMetricColumn]s.
  static TextStyle? valueTextStyle(BuildContext context, {Color? color}) {
    final theme = Theme.of(context);
    return theme.textTheme.headlineSmall?.copyWith(
      fontWeight: FontWeight.w700,
      height: 1.15,
      color: color ?? theme.colorScheme.onSurface,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final effectiveLabelColor = labelColor ?? colors.onSurfaceVariant;
    final effectiveValueColor = valueColor ?? colors.onSurface;

    final content = Column(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label.toUpperCase(),
          maxLines: 1,
          softWrap: false,
          style: theme.textTheme.labelSmall?.copyWith(
            color: effectiveLabelColor,
            letterSpacing: 1.0,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (leadingWidget != null) ...[
              leadingWidget!,
              const SizedBox(width: 4),
            ] else if (leadingIcon != null) ...[
              Icon(leadingIcon, size: 18, color: effectiveValueColor),
              const SizedBox(width: 4),
            ],
            valueWidget ??
                Text(
                  value,
                  key: valueKey,
                  maxLines: 1,
                  softWrap: false,
                  style: HudMetricColumn.valueTextStyle(
                    context,
                    color: effectiveValueColor,
                  ),
                ),
          ],
        ),
      ],
    );

    if (semanticsLabel == null) {
      return content;
    }
    return Semantics(
      label: semanticsLabel,
      excludeSemantics: true,
      child: content,
    );
  }
}
