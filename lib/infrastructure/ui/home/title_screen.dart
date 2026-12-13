import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hex_color.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/infrastructure/ui/l10n/variant_l10n.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_geometry.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_paint_helpers.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Launch title screen shown once per app process before entering [HomeScreen].
///
/// Adapts to the active Material 3 light/dark theme and locale loaded from
/// local persistence, renders a programmatic radius-3 hex centerpiece with a
/// bottom-left to top-right cell pop-in entrance, and lists registered game
/// variants dynamically from [GameVariantRegistry].
final class TitleScreen extends ConsumerStatefulWidget {
  static const double _maxContentWidth = 440.0;
  static const Duration _entranceDuration = Duration(milliseconds: 850);

  final VoidCallback onPlay;

  const TitleScreen({super.key, required this.onPlay});

  @override
  ConsumerState<TitleScreen> createState() => _TitleScreenState();
}

final class _TitleScreenState extends ConsumerState<TitleScreen>
    with SingleTickerProviderStateMixin {
  static final RegExp _sharedPrefixPattern = RegExp(
    r'^hexa\s+',
    caseSensitive: false,
  );

  late final AnimationController _controller;
  late final Animation<double> _copyFade;
  bool _animationInitialized = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: TitleScreen._entranceDuration,
    );
    _copyFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.15, 0.78, curve: Curves.easeOut),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      _controller.value = 1.0;
      _animationInitialized = true;
    } else if (!_animationInitialized) {
      _animationInitialized = true;
      unawaited(_controller.forward());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final registry = ref.watch(gameVariantRegistryProvider);
    final uiRegistry = ref.watch(variantUiRegistryProvider);

    final variantStrip = _buildVariantStrip(l10n, registry, uiRegistry);
    final subheadlineColor = colors.primary;
    final buttonBackground = colors.primary;
    final buttonForeground = colors.onPrimary;

    return Scaffold(
      key: const Key('title_screen'),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final boardExtent = _resolveHeroExtent(constraints);
            return SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: TitleScreen._maxContentWidth,
                    minHeight: constraints.maxHeight,
                  ),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 28,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          FadeTransition(
                            opacity: _copyFade,
                            child: Text(
                              l10n.titleEyebrow.toUpperCase(),
                              key: const Key('title_eyebrow'),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant.withValues(
                                  alpha: 0.82,
                                ),
                                letterSpacing: 2.2,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          const Spacer(flex: 1),
                          SizedBox(
                            width: boardExtent,
                            height: boardExtent,
                            child: AnimatedBuilder(
                              animation: _controller,
                              builder: (context, _) {
                                return CustomPaint(
                                  key: const Key('title_hero_board'),
                                  painter: _TitleHexHeroPainter(
                                    palette: _resolvePalette(theme),
                                    surfaceColor: colors.surface,
                                    isDark: isDark,
                                    progress: _controller.value,
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 44),
                          const Spacer(flex: 2),
                          FadeTransition(
                            opacity: _copyFade,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  l10n.titleHeadline,
                                  key: const Key('title_headline'),
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.displaySmall?.copyWith(
                                    color: colors.onSurface,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: 7.0,
                                    height: 1.05,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  l10n.titleSubheadline,
                                  key: const Key('title_subheadline'),
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: subheadlineColor,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: 9.0,
                                    height: 1.1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 48),
                          const Spacer(flex: 3),
                          FadeTransition(
                            opacity: _copyFade,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (variantStrip.isNotEmpty) ...[
                                  Text(
                                    variantStrip,
                                    key: const Key('title_variant_strip'),
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colors.onSurfaceVariant.withValues(
                                        alpha: 0.85,
                                      ),
                                      letterSpacing: 2.0,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                ],
                                SizedBox(
                                  width: double.infinity,
                                  height: 58,
                                  child: FilledButton(
                                    key: const Key('title_play_button'),
                                    onPressed: _handlePlayPressed,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: buttonBackground,
                                      foregroundColor: buttonForeground,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      textStyle: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: 0.2,
                                          ),
                                    ),
                                    child: Text(l10n.titlePlayAction),
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Text(
                                  l10n.titleFooterTagline,
                                  key: const Key('title_footer_tagline'),
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant.withValues(
                                      alpha: 0.72,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _handlePlayPressed() {
    unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
    widget.onPlay();
  }

  double _resolveHeroExtent(BoxConstraints constraints) {
    final availableWidth = math.max(
      140.0,
      math.min(constraints.maxWidth, TitleScreen._maxContentWidth) - 48.0,
    );
    final heightCap = constraints.maxHeight.isFinite
        ? math.max(150.0, constraints.maxHeight * 0.38)
        : 290.0;
    return math.min(290.0, math.min(availableWidth, heightCap));
  }

  String _buildVariantStrip(
    AppLocalizations l10n,
    GameVariantRegistry registry,
    VariantUiRegistry uiRegistry,
  ) {
    final labels = <String>[];
    for (final variant in registry.all) {
      final title = localizedVariantCopy(
        l10n,
        variant.gameId,
        uiRegistry,
      ).title;
      final stripped = title.replaceFirst(_sharedPrefixPattern, '').trim();
      final effective = stripped.isEmpty ? title.trim() : stripped;
      if (effective.isNotEmpty) {
        labels.add(effective.toUpperCase());
      }
    }
    return labels.join('  ·  ');
  }

  HexaPalette _resolvePalette(ThemeData theme) {
    return theme.extension<HexaPalette>() ??
        (theme.brightness == Brightness.dark
            ? HexaPalette.dark
            : HexaPalette.light);
  }
}

final class _HeroCellEntry {
  final Coord coord;
  final HexColor? color;
  final double normalizedOrder;

  const _HeroCellEntry({
    required this.coord,
    required this.color,
    required this.normalizedOrder,
  });
}

final class _TitleHexHeroPainter extends CustomPainter {
  static const int _boardRadius = 3;
  static const double _cellAnimWindow = 0.42;
  static const double _maxStaggerStart = 1.0 - _cellAnimWindow;
  static final double _sqrt3 = math.sqrt(3.0);

  /// Colored inner-ring cluster layout matching the Hexa Suite launch graphic.
  static final Map<Coord, HexColor> _coloredCells = <Coord, HexColor>{
    // Orange cluster (top-left)
    const Coord(0, -2): HexColor.orange,
    // Yellow cluster (top)
    const Coord(1, -2): HexColor.yellow,
    const Coord(0, -1): HexColor.yellow,
    // Blue cluster (top-right & right)
    const Coord(2, -2): HexColor.blue,
    const Coord(1, -1): HexColor.blue,
    const Coord(2, -1): HexColor.blue,
    const Coord(2, 0): HexColor.blue,
    // Green cluster (bottom-right)
    const Coord(1, 0): HexColor.green,
    const Coord(0, 1): HexColor.green,
    const Coord(1, 1): HexColor.green,
    const Coord(0, 2): HexColor.green,
    // Purple cluster (bottom-left)
    const Coord(-1, 1): HexColor.purple,
    const Coord(-2, 2): HexColor.purple,
    const Coord(-1, 2): HexColor.purple,
    // Red cluster (left)
    const Coord(-1, -1): HexColor.red,
    const Coord(-2, 0): HexColor.red,
    const Coord(-1, 0): HexColor.red,
    const Coord(-2, 1): HexColor.red,
  };

  static final List<_HeroCellEntry> _entries = _buildOrderedEntries();

  final HexaPalette palette;
  final Color surfaceColor;
  final bool isDark;
  final double progress;

  const _TitleHexHeroPainter({
    required this.palette,
    required this.surfaceColor,
    required this.isDark,
    required this.progress,
  });

  static List<_HeroCellEntry> _buildOrderedEntries() {
    final shape = HexagonShape(_boardRadius);
    final coords = shape.cells().toList(growable: false);
    final projections = <Coord, double>{};
    var minProj = double.infinity;
    var maxProj = double.negativeInfinity;

    for (final coord in coords) {
      // Bottom-left has minimum (x - y) in screen coordinates (+x right, +y down);
      // top-right has maximum (x - y).
      final ux = _sqrt3 * (coord.q + coord.r / 2.0);
      final uy = 1.5 * coord.r;
      final proj = ux - uy;
      projections[coord] = proj;
      if (proj < minProj) minProj = proj;
      if (proj > maxProj) maxProj = proj;
    }

    final span = math.max(1e-6, maxProj - minProj);
    final entries = coords
        .map(
          (coord) => _HeroCellEntry(
            coord: coord,
            color: _coloredCells[coord],
            normalizedOrder: (projections[coord]! - minProj) / span,
          ),
        )
        .toList(growable: false);

    // Draw empty cells first so popping colored tiles overlap cleanly on top.
    entries.sort((a, b) {
      final aFilled = a.color != null ? 1 : 0;
      final bFilled = b.color != null ? 1 : 0;
      if (aFilled != bFilled) return aFilled.compareTo(bFilled);
      return a.normalizedOrder.compareTo(b.normalizedOrder);
    });
    return List<_HeroCellEntry>.unmodifiable(entries);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final geometry = HexGeometry.fitRadius(
      radius: _boardRadius,
      viewportSize: size,
      padding: 6.0,
    );
    if (geometry.hexSize <= 0.0) return;

    final inset = hexCellInset(geometry.hexSize) * 0.45;
    final emptyFillBase = Color.lerp(
      surfaceColor,
      palette.emptyCellFill,
      isDark ? 0.55 : 0.72,
    )!;
    final emptyStrokeBase = palette.hexOutline.withValues(
      alpha: isDark ? 0.28 : 0.34,
    );
    final emptyStrokeWidth = hexCellStrokeWidth(geometry.hexSize) * 0.65;
    final filledStrokeWidth = hexCellStrokeWidth(geometry.hexSize) * 0.95;

    for (final entry in _entries) {
      final start = entry.normalizedOrder * _maxStaggerStart;
      final localT = ((progress - start) / _cellAnimWindow).clamp(0.0, 1.0);
      if (localT <= 0.0) continue;

      final scale = Curves.easeOutBack.transform(localT);
      final opacity = Curves.easeOut.transform((localT * 1.75).clamp(0.0, 1.0));
      final radius = (geometry.hexSize - inset) * scale;
      if (radius <= 0.0) continue;

      final center = geometry.axialToPixel(entry.coord);
      final path = HexGeometry.hexPathAt(center, radius);

      final hexColor = entry.color;
      if (hexColor == null) {
        final fillPaint = Paint()
          ..color = emptyFillBase.withValues(
            alpha: emptyFillBase.a * opacity,
          )
          ..style = PaintingStyle.fill;
        final strokePaint = Paint()
          ..color = emptyStrokeBase.withValues(
            alpha: emptyStrokeBase.a * opacity,
          )
          ..style = PaintingStyle.stroke
          ..strokeWidth = emptyStrokeWidth;
        canvas.drawPath(path, fillPaint);
        canvas.drawPath(path, strokePaint);
      } else {
        final tileColor = palette.colorFor(hexColor);
        final fillPaint = Paint()
          ..color = tileColor.withValues(alpha: tileColor.a * opacity)
          ..style = PaintingStyle.fill;
        final seamPaint = Paint()
          ..color = surfaceColor.withValues(alpha: surfaceColor.a * opacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = filledStrokeWidth
          ..strokeJoin = StrokeJoin.round;
        canvas.drawPath(path, fillPaint);
        canvas.drawPath(path, seamPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TitleHexHeroPainter oldDelegate) =>
      oldDelegate.palette != palette ||
      oldDelegate.surfaceColor != surfaceColor ||
      oldDelegate.isDark != isDark ||
      oldDelegate.progress != progress;
}
