import 'dart:async';
import 'dart:math' as math;

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_geometry.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_paint_helpers.dart';
import 'package:material_ui/material_ui.dart';

import 'hexa_merge_board_surface.dart';
import 'hexa_merge_motion_frame.dart';

export 'hexa_merge_motion_frame.dart';

/// Modular board motion wrapper composing [HexaMergeBoardSurface] with:
/// - Smooth `from -> to` slide interpolation, merge-pop, and spawn appear
///   animations coordinated with `isResolving` and [onResolutionComplete]
///   (`UC-004 A2`).
/// - Instantaneous cancellation on Undo, Play Again, or reset (`UC-005`).
/// - Brief directional nudge/shake along [rejectedDirection] on blocked slides
///   (`UC-004 A1`).
final class HexaMergeAnimatedBoard extends StatefulWidget {
  final HexaMergeBoardView boardView;
  final bool isResolving;
  final int moveCount;
  final bool hasTurnFeedback;
  final HexDirection? rejectedDirection;
  final int rejectionVersion;
  final Duration slideAnimationDuration;
  final Duration shakeDuration;
  final double padding;
  final VoidCallback onResolutionComplete;

  const HexaMergeAnimatedBoard({
    super.key,
    required this.boardView,
    required this.isResolving,
    required this.moveCount,
    required this.hasTurnFeedback,
    required this.rejectedDirection,
    required this.rejectionVersion,
    required this.slideAnimationDuration,
    required this.shakeDuration,
    required this.onResolutionComplete,
    this.padding = 8.0,
  });

  @override
  State<HexaMergeAnimatedBoard> createState() => _HexaMergeAnimatedBoardState();
}

final class _HexaMergeAnimatedBoardState extends State<HexaMergeAnimatedBoard>
    with TickerProviderStateMixin {
  late final AnimationController _resolutionController;
  late final AnimationController _shakeController;
  late final Listenable _motionListenable;

  int? _resolvingMoveCount;
  bool _isSyncingResolution = false;
  bool _isSyncingShake = false;
  HexDirection? _activeShakeDirection;
  int _lastHandledRejectionVersion = 0;

  @override
  void initState() {
    super.initState();
    _resolutionController = AnimationController(
      vsync: this,
      duration: widget.slideAnimationDuration,
    )..addStatusListener(_onResolutionStatusChanged);
    _shakeController = AnimationController(
      vsync: this,
      duration: widget.shakeDuration,
    )..addStatusListener(_onShakeStatusChanged);
    _motionListenable = Listenable.merge(<Listenable>[
      _resolutionController,
      _shakeController,
    ]);
    _lastHandledRejectionVersion = widget.rejectionVersion;
    _syncResolutionAnimation();
  }

  @override
  void didUpdateWidget(covariant HexaMergeAnimatedBoard oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.slideAnimationDuration != oldWidget.slideAnimationDuration) {
      _resolutionController.duration = widget.slideAnimationDuration;
    }
    if (widget.shakeDuration != oldWidget.shakeDuration) {
      _shakeController.duration = widget.shakeDuration;
    }

    // Undo, Play Again, or resolution cancellation restores immediately without
    // reverse animation (UC-005).
    if (widget.moveCount < oldWidget.moveCount ||
        (!widget.isResolving && oldWidget.isResolving)) {
      _cancelResolutionAnimation();
    }

    if (widget.moveCount != oldWidget.moveCount ||
        widget.rejectedDirection == null) {
      _cancelShakeAnimation();
    }

    if (widget.rejectionVersion != _lastHandledRejectionVersion) {
      _lastHandledRejectionVersion = widget.rejectionVersion;
      if (widget.rejectedDirection != null) {
        _startShakeAnimation(widget.rejectedDirection!);
      }
    }

    _syncResolutionAnimation();
  }

  @override
  void dispose() {
    _resolutionController.removeStatusListener(_onResolutionStatusChanged);
    _resolutionController.dispose();
    _shakeController.removeStatusListener(_onShakeStatusChanged);
    _shakeController.dispose();
    super.dispose();
  }

  void _syncResolutionAnimation() {
    if (!widget.isResolving) {
      _resolvingMoveCount = null;
      return;
    }
    if (!widget.hasTurnFeedback) {
      return;
    }
    if (_resolvingMoveCount == widget.moveCount) {
      return;
    }

    _cancelShakeAnimation();
    _resolvingMoveCount = widget.moveCount;
    _isSyncingResolution = true;
    try {
      _resolutionController.forward(from: 0.0);
    } finally {
      _isSyncingResolution = false;
    }
  }

  void _cancelResolutionAnimation() {
    _resolvingMoveCount = null;
    if (_resolutionController.isAnimating ||
        _resolutionController.value != 0.0) {
      _resolutionController.stop();
      _resolutionController.reset();
    }
  }

  void _onResolutionStatusChanged(AnimationStatus status) {
    if (status != AnimationStatus.completed) {
      return;
    }
    if (_isSyncingResolution) {
      scheduleMicrotask(_completeResolution);
    } else {
      _completeResolution();
    }
  }

  void _completeResolution() {
    if (!mounted) {
      return;
    }
    _resolutionController.reset();
    _resolvingMoveCount = null;
    widget.onResolutionComplete();
  }

  void _startShakeAnimation(HexDirection direction) {
    _activeShakeDirection = direction;
    _isSyncingShake = true;
    try {
      _shakeController.forward(from: 0.0);
    } finally {
      _isSyncingShake = false;
    }
  }

  void _cancelShakeAnimation() {
    _activeShakeDirection = null;
    if (_shakeController.isAnimating || _shakeController.value != 0.0) {
      _shakeController.stop();
      _shakeController.reset();
    }
  }

  void _onShakeStatusChanged(AnimationStatus status) {
    if (status != AnimationStatus.completed) {
      return;
    }
    if (!mounted) {
      return;
    }
    if (_isSyncingShake) {
      _activeShakeDirection = null;
      _shakeController.reset();
      return;
    }
    setState(() {
      _activeShakeDirection = null;
      _shakeController.reset();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hexaPalette =
        theme.extension<HexaPalette>() ??
        (theme.brightness == Brightness.dark
            ? HexaPalette.dark
            : HexaPalette.light);
    final mergePalette =
        theme.extension<HexaMergePalette>() ??
        (theme.brightness == Brightness.dark
            ? HexaMergePalette.dark
            : HexaMergePalette.light);
    final textDirection = Directionality.of(context);

    return AnimatedBuilder(
      animation: _motionListenable,
      builder: (context, _) {
        final isAnimatingResolution =
            widget.isResolving &&
            _resolvingMoveCount == widget.moveCount &&
            _resolutionController.isAnimating;
        final frame = isAnimatingResolution
            ? HexaMergeMotionFrame.compute(
                boardView: widget.boardView,
                progress: _resolutionController.value,
              )
            : HexaMergeMotionFrame.idle;

        final shakeDirection = _activeShakeDirection;
        final shakeOffset =
            shakeDirection != null && _shakeController.isAnimating
            ? hexaMergeShakeOffset(shakeDirection, _shakeController.value)
            : Offset.zero;

        return Transform.translate(
          key: const Key('hexa_merge_board_shake'),
          offset: shakeOffset,
          child: Stack(
            fit: StackFit.expand,
            children: [
              HexaMergeBoardSurface(
                boardView: widget.boardView,
                padding: widget.padding,
                hiddenCoords: frame.hiddenStaticCoords,
              ),
              if (!frame.isIdle)
                Positioned.fill(
                  child: IgnorePointer(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final size = Size(
                          constraints.maxWidth,
                          constraints.maxHeight,
                        );
                        final geometry = HexGeometry.fitRadius(
                          radius: widget.boardView.boardRadius,
                          viewportSize: size,
                          padding: widget.padding,
                        );
                        return CustomPaint(
                          key: const Key('hexa_merge_motion_overlay'),
                          size: size,
                          painter: HexaMergeMotionPainter(
                            geometry: geometry,
                            frame: frame,
                            palette: mergePalette,
                            hexOutline: hexaPalette.hexOutline,
                            textDirection: textDirection,
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Transient [CustomPainter] rendering sliding, merge-popping, and spawning
/// Hexa Merge tiles aligned via shared [HexGeometry] and hex painting helpers.
final class HexaMergeMotionPainter extends CustomPainter {
  final HexGeometry geometry;
  final HexaMergeMotionFrame frame;
  final HexaMergePalette palette;
  final Color hexOutline;
  final TextDirection textDirection;

  const HexaMergeMotionPainter({
    required this.geometry,
    required this.frame,
    required this.palette,
    required this.hexOutline,
    required this.textDirection,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (geometry.hexSize <= 0.0 || frame.isIdle) {
      return;
    }

    for (final anchor in frame.anchorTiles) {
      _paintTile(
        canvas: canvas,
        center: geometry.axialToPixel(anchor.coord),
        value: anchor.value,
        label: anchor.label,
        scale: anchor.scale,
        opacity: anchor.opacity,
      );
    }

    for (final sliding in frame.slidingTiles) {
      final fromCenter = geometry.axialToPixel(sliding.from);
      final toCenter = geometry.axialToPixel(sliding.to);
      final center = Offset.lerp(fromCenter, toCenter, sliding.t)!;
      _paintTile(
        canvas: canvas,
        center: center,
        value: sliding.value,
        label: sliding.label,
        scale: 1.0,
        opacity: 1.0,
      );
    }

    for (final popping in frame.poppingTiles) {
      _paintTile(
        canvas: canvas,
        center: geometry.axialToPixel(popping.coord),
        value: popping.value,
        label: popping.label,
        scale: popping.scale,
        opacity: popping.opacity,
      );
    }

    final spawning = frame.spawningTile;
    if (spawning != null) {
      _paintTile(
        canvas: canvas,
        center: geometry.axialToPixel(spawning.coord),
        value: spawning.value,
        label: spawning.label,
        scale: spawning.scale,
        opacity: spawning.opacity,
      );
    }
  }

  void _paintTile({
    required Canvas canvas,
    required Offset center,
    required int value,
    required String label,
    required double scale,
    required double opacity,
  }) {
    if (scale <= 0.0 || opacity <= 0.0) {
      return;
    }

    final inset = hexCellInset(geometry.hexSize);
    final radius = math.max(0.0, (geometry.hexSize - inset) * scale);
    final strokeWidth = hexCellStrokeWidth(geometry.hexSize);
    final style = palette.styleFor(value);
    final clampedOpacity = opacity.clamp(0.0, 1.0);

    final path = HexGeometry.hexPathAt(center, radius);
    final fillPaint = Paint()
      ..color = style.background.withValues(
        alpha: style.background.a * clampedOpacity,
      )
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = hexOutline.withValues(alpha: hexOutline.a * clampedOpacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, strokePaint);

    paintHexCellLabel(
      canvas: canvas,
      center: center,
      hexSize: geometry.hexSize,
      label: label,
      color: style.foreground.withValues(
        alpha: style.foreground.a * clampedOpacity,
      ),
      textDirection: textDirection,
      scale: scale,
      minFontSize: 4.0,
      maxFontSize: 56.0,
    );
  }

  @override
  bool shouldRepaint(covariant HexaMergeMotionPainter oldDelegate) =>
      oldDelegate.geometry != geometry ||
      oldDelegate.frame != frame ||
      oldDelegate.palette != palette ||
      oldDelegate.hexOutline != hexOutline ||
      oldDelegate.textDirection != textDirection;
}
