import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/hud_metric_column.dart';
import 'package:hexa/infrastructure/ui/widgets/score_carousel_frame.dart';
import 'package:material_ui/material_ui.dart';

/// Animated endless-HUD score metric displaying a per-digit upward-rolling
/// carousel and a bare glowing `+$delta` floating indicator whenever points are
/// gained during active play.
///
/// Session loads/resumes ([isLoading] transitions), score decreases (e.g. Undo
/// or Play Again), and reduced-motion accessibility settings snap immediately
/// without playing motion or flashing a gain indicator.
final class AnimatedScoreMetric extends StatefulWidget {
  static const Duration defaultCarouselDuration = Duration(milliseconds: 420);
  static const Duration defaultDeltaDuration = Duration(milliseconds: 850);

  final String label;
  final int score;
  final bool isLoading;
  final Color? valueColor;
  final Duration carouselDuration;
  final Duration deltaDuration;

  const AnimatedScoreMetric({
    super.key,
    required this.label,
    required this.score,
    this.isLoading = false,
    this.valueColor,
    this.carouselDuration = defaultCarouselDuration,
    this.deltaDuration = defaultDeltaDuration,
  });

  @override
  State<AnimatedScoreMetric> createState() => _AnimatedScoreMetricState();
}

final class _AnimatedScoreMetricState extends State<AnimatedScoreMetric>
    with TickerProviderStateMixin {
  late final AnimationController _carouselController;
  late final AnimationController _deltaController;
  late final Listenable _animationListenable;

  bool _disableAnimations = false;
  bool _isSyncingCarousel = false;
  bool _isSyncingDelta = false;

  late int _fromScore;
  late int _toScore;
  int? _activeDelta;

  @override
  void initState() {
    super.initState();
    _fromScore = widget.score;
    _toScore = widget.score;
    _carouselController = AnimationController(
      vsync: this,
      duration: widget.carouselDuration,
    )..addStatusListener(_onCarouselStatusChanged);
    _deltaController = AnimationController(
      vsync: this,
      duration: widget.deltaDuration,
    )..addStatusListener(_onDeltaStatusChanged);
    _animationListenable = Listenable.merge(<Listenable>[
      _carouselController,
      _deltaController,
    ]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations != _disableAnimations) {
      _disableAnimations = disableAnimations;
      if (disableAnimations) {
        _snapTo(widget.score);
      }
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedScoreMetric oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.carouselDuration != oldWidget.carouselDuration) {
      _carouselController.duration = widget.carouselDuration;
    }
    if (widget.deltaDuration != oldWidget.deltaDuration) {
      _deltaController.duration = widget.deltaDuration;
    }

    // Session load, resume, restart, or pending loading state snaps silently.
    if (widget.isLoading || oldWidget.isLoading) {
      _snapTo(widget.score);
      return;
    }

    if (widget.score == oldWidget.score) {
      return;
    }

    // Undo or reset drops score immediately without reverse roll or +delta.
    if (widget.score < oldWidget.score || _disableAnimations) {
      _snapTo(widget.score);
      return;
    }

    final delta = widget.score - oldWidget.score;
    final currentVisual = _carouselController.isAnimating
        ? ScoreCarouselFrame.estimatedScore(
            fromScore: _fromScore,
            toScore: _toScore,
            progress: _carouselController.value,
          )
        : oldWidget.score;

    _fromScore = currentVisual < widget.score ? currentVisual : oldWidget.score;
    _toScore = widget.score;
    _startCarousel();
    _startDelta(delta);
  }

  @override
  void dispose() {
    _carouselController.removeStatusListener(_onCarouselStatusChanged);
    _carouselController.dispose();
    _deltaController.removeStatusListener(_onDeltaStatusChanged);
    _deltaController.dispose();
    super.dispose();
  }

  void _snapTo(int score) {
    _fromScore = score;
    _toScore = score;
    _activeDelta = null;
    if (_carouselController.isAnimating || _carouselController.value != 0.0) {
      _carouselController.stop();
      _carouselController.reset();
    }
    if (_deltaController.isAnimating || _deltaController.value != 0.0) {
      _deltaController.stop();
      _deltaController.reset();
    }
  }

  void _startCarousel() {
    if (widget.carouselDuration <= Duration.zero) {
      _fromScore = _toScore;
      _carouselController.reset();
      return;
    }
    _isSyncingCarousel = true;
    try {
      _carouselController.forward(from: 0.0);
    } finally {
      _isSyncingCarousel = false;
    }
  }

  void _startDelta(int delta) {
    if (delta <= 0 || widget.deltaDuration <= Duration.zero) {
      _activeDelta = null;
      _deltaController.reset();
      return;
    }
    _activeDelta = delta;
    _isSyncingDelta = true;
    try {
      _deltaController.forward(from: 0.0);
    } finally {
      _isSyncingDelta = false;
    }
  }

  void _onCarouselStatusChanged(AnimationStatus status) {
    if (status != AnimationStatus.completed) {
      return;
    }
    if (_isSyncingCarousel) {
      _fromScore = _toScore;
      _carouselController.reset();
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _fromScore = _toScore;
      _carouselController.reset();
    });
  }

  void _onDeltaStatusChanged(AnimationStatus status) {
    if (status != AnimationStatus.completed) {
      return;
    }
    if (_isSyncingDelta) {
      _activeDelta = null;
      _deltaController.reset();
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _activeDelta = null;
      _deltaController.reset();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final uiTokens = HexaUiTokens.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final effectiveValueColor = widget.valueColor ?? colors.onSurface;
    final valueStyle = HudMetricColumn.valueTextStyle(
      context,
      color: effectiveValueColor,
    )!;
    final textDirection = Directionality.of(context);
    final textScaler = MediaQuery.textScalerOf(context);

    final highlight = uiTokens.scoreGainHighlight;
    final deltaStyle = theme.textTheme.titleSmall?.copyWith(
      color: highlight,
      fontWeight: FontWeight.w800,
      height: 1.0,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      shadows: <Shadow>[
        Shadow(
          color: highlight.withValues(alpha: isDark ? 0.65 : 0.35),
          blurRadius: isDark ? 10.0 : 8.0,
        ),
        Shadow(
          color: highlight.withValues(alpha: isDark ? 0.35 : 0.18),
          blurRadius: isDark ? 18.0 : 14.0,
        ),
      ],
    );

    return HudMetricColumn(
      label: widget.label,
      valueColor: effectiveValueColor,
      valueWidget: AnimatedBuilder(
        animation: _animationListenable,
        builder: (context, _) {
          final isRolling =
              _carouselController.isAnimating && _toScore > _fromScore;
          final activeDelta = _activeDelta;
          final showDelta =
              activeDelta != null &&
              activeDelta > 0 &&
              _deltaController.isAnimating;

          final baseScoreText = Text(
            '${widget.score}',
            maxLines: 1,
            softWrap: false,
            style: valueStyle,
          );

          final scoreLayer = isRolling
              ? Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Opacity(opacity: 0.0, child: baseScoreText),
                    Positioned.fill(
                      child: ExcludeSemantics(
                        child: ClipRect(
                          child: CustomPaint(
                            key: const Key('game_hud_score_carousel'),
                            painter: ScoreCarouselPainter(
                              frame: ScoreCarouselFrame.compute(
                                fromScore: _fromScore,
                                toScore: _toScore,
                                progress: _carouselController.value,
                              ),
                              style: valueStyle,
                              textDirection: textDirection,
                              textScaler: textScaler,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : baseScoreText;

          if (!showDelta) {
            return scoreLayer;
          }

          final popupFrame = ScoreDeltaPopupFrame.compute(
            _deltaController.value,
          );

          return Stack(
            clipBehavior: Clip.none,
            children: [
              scoreLayer,
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: FractionalTranslation(
                      translation: const Offset(1.0, 0.0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Transform.translate(
                            offset: Offset(0, popupFrame.dy),
                            child: Transform.scale(
                              scale: popupFrame.scale,
                              alignment: Alignment.centerLeft,
                              child: Opacity(
                                opacity: popupFrame.opacity,
                                child: Text(
                                  '+$activeDelta',
                                  key: const Key('game_hud_score_delta'),
                                  maxLines: 1,
                                  softWrap: false,
                                  style: deltaStyle,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Paints each per-digit rolling reel of [ScoreCarouselFrame] clipped to the
/// metric line height, using the exact [TextStyle] and [TextScaler] of the
/// static HUD text. Supports both upward (increasing) and downward (reverse)
/// rolls via [ScoreCarouselFrame.isReverse].
final class ScoreCarouselPainter extends CustomPainter {
  final ScoreCarouselFrame frame;
  final TextStyle style;
  final TextDirection textDirection;
  final TextScaler textScaler;

  const ScoreCarouselPainter({
    required this.frame,
    required this.style,
    required this.textDirection,
    required this.textScaler,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final reels = frame.reels;
    if (reels.isEmpty || size.width <= 0.0 || size.height <= 0.0) {
      return;
    }

    final columnWidth = size.width / reels.length;
    final baseColor = style.color ?? const Color(0xFF000000);

    for (var i = 0; i < reels.length; i++) {
      final reel = reels[i];
      final x = i * columnWidth;

      if (reel.isStationary || reel.fraction == 0.0) {
        final char = reel.outgoingChar;
        if (char != null) {
          _paintDigit(
            canvas: canvas,
            char: char,
            x: x,
            y: 0.0,
            columnWidth: columnWidth,
            lineHeight: size.height,
            color: baseColor,
          );
        }
        continue;
      }

      final f = reel.fraction;
      final direction = frame.isReverse ? -1.0 : 1.0;
      final outgoingChar = reel.outgoingChar;
      if (outgoingChar != null) {
        final outAlpha = (1.0 - f * 0.7).clamp(0.0, 1.0);
        _paintDigit(
          canvas: canvas,
          char: outgoingChar,
          x: x,
          y: -direction * f * size.height,
          columnWidth: columnWidth,
          lineHeight: size.height,
          color: baseColor.withValues(alpha: baseColor.a * outAlpha),
        );
      }

      final incomingChar = reel.incomingChar;
      if (incomingChar != null) {
        final inAlpha = (0.3 + f * 0.7).clamp(0.0, 1.0);
        _paintDigit(
          canvas: canvas,
          char: incomingChar,
          x: x,
          y: direction * (1.0 - f) * size.height,
          columnWidth: columnWidth,
          lineHeight: size.height,
          color: baseColor.withValues(alpha: baseColor.a * inAlpha),
        );
      }
    }
  }

  void _paintDigit({
    required Canvas canvas,
    required String char,
    required double x,
    required double y,
    required double columnWidth,
    required double lineHeight,
    required Color color,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: char,
        style: style.copyWith(color: color),
      ),
      textDirection: textDirection,
      textScaler: textScaler,
      maxLines: 1,
    );
    try {
      painter.layout();
      final dx = x + (columnWidth - painter.width) / 2.0;
      final dy = y + (lineHeight - painter.height) / 2.0;
      painter.paint(canvas, Offset(dx, dy));
    } finally {
      painter.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant ScoreCarouselPainter oldDelegate) =>
      oldDelegate.frame != frame ||
      oldDelegate.style != style ||
      oldDelegate.textDirection != textDirection ||
      oldDelegate.textScaler != textScaler;
}
