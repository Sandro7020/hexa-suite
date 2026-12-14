import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/animated_score_metric.dart';
import 'package:hexa/infrastructure/ui/widgets/hud_metric_column.dart';
import 'package:hexa/infrastructure/ui/widgets/score_carousel_frame.dart';
import 'package:material_ui/material_ui.dart';

/// Animated HUD streak counter displaying a per-digit rolling odometer
/// (upward when the streak climbs, downward in reverse when the streak resets)
/// with a synchronized muted-to-orange color and flame icon transition when
/// crossing [hotThreshold].
///
/// Session loads/resumes ([isLoading] transitions), pause/resume transitions
/// ([isPaused]), and reduced-motion accessibility settings snap immediately
/// without playing motion or color fades.
final class AnimatedStreakMetric extends StatefulWidget {
  static const Duration defaultDuration =
      AnimatedScoreMetric.defaultCarouselDuration;
  static const int defaultHotThreshold = 2;
  static const Key defaultCarouselKey = Key('hexa_lines_streak_carousel');

  final String label;
  final int streak;
  final String formattedValue;
  final String? semanticsLabel;
  final bool isLoading;
  final bool isPaused;
  final int hotThreshold;
  final IconData? activeIcon;
  final Color? inactiveColor;
  final Color? activeColor;
  final Duration duration;
  final CrossAxisAlignment crossAxisAlignment;
  final Key carouselKey;

  const AnimatedStreakMetric({
    super.key,
    required this.label,
    required this.streak,
    required this.formattedValue,
    this.semanticsLabel,
    this.isLoading = false,
    this.isPaused = false,
    this.hotThreshold = defaultHotThreshold,
    this.activeIcon = Icons.local_fire_department_outlined,
    this.inactiveColor,
    this.activeColor,
    this.duration = defaultDuration,
    this.crossAxisAlignment = CrossAxisAlignment.end,
    this.carouselKey = defaultCarouselKey,
  });

  @override
  State<AnimatedStreakMetric> createState() => _AnimatedStreakMetricState();
}

final class _AnimatedStreakMetricState extends State<AnimatedStreakMetric>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool _disableAnimations = false;
  bool _isSyncing = false;

  late int _fromStreak;
  late int _toStreak;
  late double _fromHotProgress;
  late double _toHotProgress;

  @override
  void initState() {
    super.initState();
    _fromStreak = widget.streak;
    _toStreak = widget.streak;
    _fromHotProgress = _targetHotProgress(widget.streak);
    _toHotProgress = _fromHotProgress;
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener(_onStatusChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations != _disableAnimations) {
      _disableAnimations = disableAnimations;
      if (disableAnimations) {
        _snapTo(widget.streak);
      }
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedStreakMetric oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.duration != oldWidget.duration) {
      _controller.duration = widget.duration;
    }

    // Session load, resume, Play Again, pause/resume, or reduced motion snaps silently.
    if (widget.isLoading ||
        oldWidget.isLoading ||
        widget.isPaused ||
        oldWidget.isPaused ||
        _disableAnimations) {
      _snapTo(widget.streak);
      return;
    }

    final nextHotProgress = _targetHotProgress(widget.streak);
    if (widget.streak == oldWidget.streak &&
        nextHotProgress == _toHotProgress) {
      return;
    }

    final currentVisual = _controller.isAnimating
        ? ScoreCarouselFrame.estimatedScore(
            fromScore: _fromStreak,
            toScore: _toStreak,
            progress: _controller.value,
            allowReverse: true,
          )
        : oldWidget.streak;
    final currentHot = _currentHotProgress();

    if (widget.streak > oldWidget.streak) {
      _fromStreak = currentVisual < widget.streak
          ? currentVisual
          : oldWidget.streak;
    } else if (widget.streak < oldWidget.streak) {
      _fromStreak = currentVisual > widget.streak
          ? currentVisual
          : oldWidget.streak;
    } else {
      _fromStreak = widget.streak;
    }

    _toStreak = widget.streak;
    _fromHotProgress = currentHot;
    _toHotProgress = nextHotProgress;
    _startAnimation();
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_onStatusChanged);
    _controller.dispose();
    super.dispose();
  }

  double _targetHotProgress(int streak) =>
      streak >= widget.hotThreshold ? 1.0 : 0.0;

  double _currentHotProgress() {
    if (!_controller.isAnimating) {
      return _toHotProgress;
    }
    final eased = Curves.easeOutCubic.transform(_controller.value);
    return lerpDouble(_fromHotProgress, _toHotProgress, eased)!.clamp(
      0.0,
      1.0,
    );
  }

  void _snapTo(int streak) {
    final hot = _targetHotProgress(streak);
    _fromStreak = streak;
    _toStreak = streak;
    _fromHotProgress = hot;
    _toHotProgress = hot;
    if (_controller.isAnimating || _controller.value != 0.0) {
      _controller.stop();
      _controller.reset();
    }
  }

  void _startAnimation() {
    if (widget.duration <= Duration.zero) {
      _fromStreak = _toStreak;
      _fromHotProgress = _toHotProgress;
      _controller.reset();
      return;
    }
    _isSyncing = true;
    try {
      _controller.forward(from: 0.0);
    } finally {
      _isSyncing = false;
    }
  }

  void _onStatusChanged(AnimationStatus status) {
    if (status != AnimationStatus.completed) {
      return;
    }
    if (_isSyncing) {
      _fromStreak = _toStreak;
      _fromHotProgress = _toHotProgress;
      _controller.reset();
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _fromStreak = _toStreak;
      _fromHotProgress = _toHotProgress;
      _controller.reset();
    });
  }

  @override
  Widget build(BuildContext context) {
    final uiTokens = HexaUiTokens.of(context);
    final effectiveInactiveColor =
        widget.inactiveColor ?? uiTokens.streakInactive;
    final effectiveActiveColor = widget.activeColor ?? uiTokens.streakActive;
    final textDirection = Directionality.of(context);
    final textScaler = MediaQuery.textScalerOf(context);

    final digitsStr = '${widget.streak}';
    final digitsIndex = widget.formattedValue.indexOf(digitsStr);
    final prefix = digitsIndex >= 0
        ? widget.formattedValue.substring(0, digitsIndex)
        : '';
    final suffix = digitsIndex >= 0
        ? widget.formattedValue.substring(digitsIndex + digitsStr.length)
        : '';

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final hotProgress = _currentHotProgress();
        final currentColor = Color.lerp(
          effectiveInactiveColor,
          effectiveActiveColor,
          hotProgress,
        )!;
        final valueStyle = HudMetricColumn.valueTextStyle(
          context,
          color: currentColor,
        )!;

        final Widget? leadingWidget;
        if (widget.activeIcon != null && hotProgress > 0.0) {
          final icon = Icon(widget.activeIcon, size: 18, color: currentColor);
          leadingWidget = hotProgress >= 1.0
              ? icon
              : Opacity(
                  opacity: hotProgress,
                  child: Transform.scale(
                    scale: 0.65 + 0.35 * hotProgress,
                    child: icon,
                  ),
                );
        } else {
          leadingWidget = null;
        }

        final baseValueText = Text(
          widget.formattedValue,
          maxLines: 1,
          softWrap: false,
          style: valueStyle,
        );

        final isRolling =
            _controller.isAnimating &&
            _toStreak != _fromStreak &&
            digitsIndex >= 0;

        final Widget valueWidget;
        if (!isRolling) {
          valueWidget = baseValueText;
        } else {
          final maxDigitsLen = math.max(
            '$_fromStreak'.length,
            '$_toStreak'.length,
          );
          final needsWiderSizing = maxDigitsLen > digitsStr.length;
          final sizingStr = needsWiderSizing
              ? '$prefix${'0' * maxDigitsLen}$suffix'
              : widget.formattedValue;

          valueWidget = Stack(
            clipBehavior: Clip.none,
            children: [
              if (needsWiderSizing) ...[
                Opacity(
                  opacity: 0.0,
                  child: ExcludeSemantics(
                    child: Text(
                      sizingStr,
                      maxLines: 1,
                      softWrap: false,
                      style: valueStyle,
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Opacity(opacity: 0.0, child: baseValueText),
                  ),
                ),
              ] else
                Opacity(opacity: 0.0, child: baseValueText),
              Positioned.fill(
                child: ExcludeSemantics(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (prefix.isNotEmpty)
                        Text(
                          prefix,
                          maxLines: 1,
                          softWrap: false,
                          style: valueStyle,
                        ),
                      Expanded(
                        child: ClipRect(
                          child: SizedBox.expand(
                            child: CustomPaint(
                              key: widget.carouselKey,
                              painter: ScoreCarouselPainter(
                                frame: ScoreCarouselFrame.compute(
                                  fromScore: _fromStreak,
                                  toScore: _toStreak,
                                  progress: _controller.value,
                                  allowReverse: true,
                                ),
                                style: valueStyle,
                                textDirection: textDirection,
                                textScaler: textScaler,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (suffix.isNotEmpty)
                        Text(
                          suffix,
                          maxLines: 1,
                          softWrap: false,
                          style: valueStyle,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }

        return HudMetricColumn(
          label: widget.label,
          leadingWidget: leadingWidget,
          labelColor: currentColor,
          valueColor: currentColor,
          crossAxisAlignment: widget.crossAxisAlignment,
          semanticsLabel: widget.semanticsLabel,
          valueWidget: valueWidget,
        );
      },
    );
  }
}
