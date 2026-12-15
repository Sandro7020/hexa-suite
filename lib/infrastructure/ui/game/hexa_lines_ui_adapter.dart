import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/animated_streak_metric.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_board.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_geometry.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_piece_preview.dart';
import 'package:hexa/infrastructure/ui/widgets/piece_rotate_bar.dart';
import 'package:hexa/infrastructure/ui/widgets/variant_hex_emblem.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'variant_ui_adapter.dart';

/// Strongly-typed session controller bridging the generic [GameViewModel] for
/// `hexa_lines` to the shared [GameScreen] shell (`ADR-0008`).
final class HexaLinesSessionController implements IGameSessionController {
  final GameViewModel<HexColor, LinesMove, LinesState, HexaLinesBoardView>
  viewModel;
  final IAudioService? audioService;
  final Map<GameSessionStateListener, GameStateListener<HexaLinesBoardView>>
  _listenerMap =
      <GameSessionStateListener, GameStateListener<HexaLinesBoardView>>{};

  HexaLinesSessionController({required this.viewModel, this.audioService});

  @override
  GameViewState<Object?> get state => viewModel.state;

  @override
  void addListener(GameSessionStateListener listener) {
    void wrapped(GameViewState<HexaLinesBoardView> next) => listener(next);
    _listenerMap[listener] = wrapped;
    viewModel.addListener(wrapped);
  }

  @override
  void removeListener(GameSessionStateListener listener) {
    final wrapped = _listenerMap.remove(listener);
    if (wrapped != null) {
      viewModel.removeListener(wrapped);
    }
  }

  @override
  Future<void> start({bool resume = false, IGameConfig? config}) async {
    await viewModel.start(resume: resume, config: config);
  }

  @override
  Future<void> playAgain() async {
    await viewModel.playAgain();
  }

  @override
  Future<void> undo() async {
    await viewModel.undo();
  }

  @override
  Future<void> redo() async {
    await viewModel.redo();
  }

  @override
  Future<void> continuePlay() async {
    await viewModel.continuePlay();
  }

  @override
  Future<void> discardSavedSession() => viewModel.discardSavedSession();

  @override
  Future<bool> startNextLevel() => viewModel.startNextLevel();

  @override
  void refreshElapsed() {
    viewModel.refreshElapsed();
  }

  @override
  void pause() {
    viewModel.pause();
  }

  @override
  void resume() {
    viewModel.resume();
  }

  /// Submits a [PlacePiece] move for [slotIndex] anchored at axial [origin].
  Future<void> submitPlacePiece(int slotIndex, Coord origin) async {
    await viewModel.submitMove(
      PlacePiece(slotIndex: slotIndex, origin: origin),
    );
  }

  /// Submits a [RotatePiece] move for [slotIndex] by [steps] × 60° (positive =
  /// clockwise).
  Future<void> rotatePiece(int slotIndex, int steps) async {
    await viewModel.submitMove(RotatePiece(slotIndex: slotIndex, steps: steps));
  }

  /// Computes a live placement preview for [slotIndex] anchored at [origin]
  /// from the immutable [HexaLinesBoardView] snapshot (`ADR-0003`).
  HexaLinesPlacementPreview previewPlacement(int slotIndex, Coord origin) {
    final boardView = viewModel.state.boardView;
    if (boardView == null) {
      return const HexaLinesPlacementPreview.empty();
    }
    return boardView.previewPlacement(slotIndex, origin);
  }

  @override
  void completeResolution() {
    viewModel.completeResolution();
  }

  @override
  void dispose() {
    _listenerMap.clear();
    viewModel.dispose();
  }
}

/// Registered [IVariantUiAdapter] for `hexa_lines` (`ADR-0008`).
///
/// Renders the shared pointy-top [HexBoardWidget], interactive 3-slot [Tray]
/// with tactile drag-and-drop (upward touch offset + live translucent ghost
/// snap preview) and tap-to-place controls, line-clear highlight window
/// coordinated with `isResolving` (`UC-004 A2`), and active [Streak] badge
/// across responsive mobile and desktop/web viewports.
final class HexaLinesUiAdapter extends IVariantUiAdapter {
  static const double _wideBreakpoint = 680.0;

  /// Upward touch offset applied to dragged pieces so the player's finger
  /// never obscures the piece or snapped target cells (`UC-004`).
  static const Offset dragTouchOffset = Offset(0.0, -80.0);

  /// Default duration of the cleared-line visual highlight window (~250–300ms).
  static const Duration defaultHighlightDuration = Duration(milliseconds: 280);

  /// Default duration of the smooth snap-back animation when a drag is
  /// cancelled or dropped on an invalid target (`UC-004`).
  static const Duration defaultSnapBackDuration = Duration(milliseconds: 180);

  /// Default duration of the stage-elevator slide-up animation when the tray
  /// replenishes with newly dealt pieces.
  static const Duration defaultTrayRefillDuration = Duration(milliseconds: 280);

  final HexaLinesFactory _factory;
  final HexaLinesPresenter _presenter;
  final Duration highlightDuration;
  final Duration snapBackDuration;
  final Duration trayRefillDuration;

  HexaLinesUiAdapter({
    HexaLinesFactory? factory,
    this._presenter = const HexaLinesPresenter(),
    this.highlightDuration = defaultHighlightDuration,
    this.snapBackDuration = defaultSnapBackDuration,
    this.trayRefillDuration = defaultTrayRefillDuration,
  }) : _factory = factory ?? HexaLinesFactory();

  @override
  String get gameId => _factory.gameId;

  @override
  String localizedTitle(AppLocalizations l10n) => l10n.variantHexaLinesTitle;

  @override
  String localizedDescription(AppLocalizations l10n) =>
      l10n.variantHexaLinesDescription;

  @override
  VariantAccentRole get menuAccentRole => VariantAccentRole.green;

  @override
  Widget buildMenuEmblem(BuildContext context, Color color) => VariantHexEmblem(
    key: Key('variant_emblem_$gameId'),
    color: color,
    glyph: VariantHexEmblemGlyph.horizontalBar,
  );

  @override
  String? localizeRejection(AppLocalizations l10n, Rejection rejection) {
    if (rejection.code == Rejection.invalidMove.code) {
      return l10n.rejectionHexaLinesInvalidMove;
    }
    return null;
  }

  @override
  Widget? buildHudAccessory(
    BuildContext context,
    IGameSessionController controller,
  ) {
    final state = controller.state;
    final boardView = state.boardView;
    if (boardView is! HexaLinesBoardView) {
      return null;
    }
    final displayStreak = boardView.streak < 1 ? 1 : boardView.streak;
    return _StreakHudMetric(
      streak: displayStreak,
      isLoading: state.isLoading,
      isPaused: state.isPaused,
    );
  }

  @override
  IGameSessionController createController(WidgetRef ref) {
    final persistSessionUseCase = ref.read(persistSessionUseCaseProvider);
    final audioService = ref.read(audioServiceProvider);
    final startGameUseCase =
        createStartGameUseCase<HexColor, LinesMove, LinesState>(ref);
    final submitMoveUseCase =
        SubmitMoveUseCase<HexColor, LinesMove, LinesState>(
          recordGameResultUseCase: ref.read(recordGameResultUseCaseProvider),
          persistSessionUseCase: persistSessionUseCase,
        );
    final viewModel =
        GameViewModel<HexColor, LinesMove, LinesState, HexaLinesBoardView>(
          gameId: _factory.gameId,
          factory: _factory,
          startGameUseCase: startGameUseCase,
          submitMoveUseCase: submitMoveUseCase,
          persistSessionUseCase: persistSessionUseCase,
          presenter: _presenter,
          audioService: audioService,
        );
    return HexaLinesSessionController(
      viewModel: viewModel,
      audioService: audioService,
    );
  }

  @override
  Widget buildPlayArea(
    BuildContext context,
    IGameSessionController controller,
    GameViewState<Object?> state, {
    Widget? actionBar,
  }) {
    final boardView = state.boardView;
    if (boardView is! HexaLinesBoardView ||
        controller is! HexaLinesSessionController) {
      return const SizedBox.shrink();
    }

    return _HexaLinesPlayArea(
      controller: controller,
      state: state,
      boardView: boardView,
      audioService: controller.audioService,
      highlightDuration: highlightDuration,
      snapBackDuration: snapBackDuration,
      trayRefillDuration: trayRefillDuration,
      wideBreakpoint: _wideBreakpoint,
      actionBar: actionBar,
    );
  }
}

final class _HexaLinesPlayArea extends StatefulWidget {
  final HexaLinesSessionController controller;
  final GameViewState<Object?> state;
  final HexaLinesBoardView boardView;
  final IAudioService? audioService;
  final Duration highlightDuration;
  final Duration snapBackDuration;
  final Duration trayRefillDuration;
  final double wideBreakpoint;
  final Widget? actionBar;

  const _HexaLinesPlayArea({
    required this.controller,
    required this.state,
    required this.boardView,
    required this.audioService,
    required this.highlightDuration,
    required this.snapBackDuration,
    required this.trayRefillDuration,
    required this.wideBreakpoint,
    this.actionBar,
  });

  @override
  State<_HexaLinesPlayArea> createState() => _HexaLinesPlayAreaState();
}

final class _HexaLinesPlayAreaState extends State<_HexaLinesPlayArea>
    with TickerProviderStateMixin {
  static const double _boardPadding = 8.0;
  static const double _dragOverlayPadding = 4.0;

  final GlobalKey _playAreaKey = GlobalKey();
  final GlobalKey _boardKey = GlobalKey();
  final List<GlobalKey> _traySlotKeys = <GlobalKey>[];

  late final AnimationController _snapBackController;
  late final Animation<double> _snapBackAnimation;
  late final AnimationController _refillController;
  late final Animation<Offset> _refillSlideAnimation;

  final Set<int> _snappedRefillSlots = <int>{};
  int? _refillAnimatedMoveCount;
  bool _disableAnimations = false;
  bool _isSyncingRefill = false;

  HexGeometry? _boardGeometry;
  int? _selectedSlot;
  int? _draggingSlot;
  Offset? _dragPointerGlobal;
  Coord? _dragTargetOrigin;
  HexaLinesPlacementPreview? _dragPreview;
  bool _isDragOverBoard = false;

  int? _snapBackSlot;
  Piece<HexColor>? _snapBackPiece;
  Offset? _snapBackFromAnchorLocal;
  Offset? _snapBackToSlotCenterLocal;

  Set<Coord> _highlightedCoords = const <Coord>{};
  int? _highlightedMoveCount;
  Timer? _highlightTimer;

  @override
  void initState() {
    super.initState();
    _ensureSlotKeys(widget.boardView.tray.length);
    _snapBackController =
        AnimationController(vsync: this, duration: widget.snapBackDuration)
          ..addListener(_onSnapBackTick)
          ..addStatusListener(_onSnapBackStatusChanged);
    _snapBackAnimation = CurvedAnimation(
      parent: _snapBackController,
      curve: Curves.easeOutCubic,
    );
    _refillController = AnimationController(
      vsync: this,
      duration: widget.trayRefillDuration,
    )..addStatusListener(_onRefillStatusChanged);
    _refillSlideAnimation =
        Tween<Offset>(begin: const Offset(0.0, 1.0), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _refillController,
            curve: Curves.easeOutCubic,
          ),
        );
    _syncResolutionHighlight();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations != _disableAnimations) {
      _disableAnimations = disableAnimations;
      if (disableAnimations) {
        _cancelRefillAnimation();
      }
    }
  }

  @override
  void didUpdateWidget(covariant _HexaLinesPlayArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ensureSlotKeys(widget.boardView.tray.length);
    if (widget.trayRefillDuration != oldWidget.trayRefillDuration) {
      _refillController.duration = widget.trayRefillDuration;
    }
    if (widget.state.moveCount == 0 && oldWidget.state.moveCount != 0) {
      _cancelHighlight();
      _selectedSlot = null;
      _highlightedMoveCount = null;
      _resetDragFields();
      _cancelSnapBack();
      _cancelRefillAnimation();
      _refillAnimatedMoveCount = null;
    }

    if (widget.state.isLoading) {
      _cancelRefillAnimation();
      _refillAnimatedMoveCount = null;
    }

    if (widget.state.isPaused || widget.state.status != GameStatus.playing) {
      _cancelRefillAnimation();
    }

    if (widget.state.isResolving) {
      _resetDragFields();
      _cancelSnapBack();
    }

    final selected = _selectedSlot;
    if (selected != null &&
        (selected < 0 ||
            selected >= widget.boardView.tray.length ||
            widget.boardView.tray[selected] == null)) {
      _selectedSlot = null;
    }

    final dragging = _draggingSlot;
    if (dragging != null &&
        (dragging < 0 ||
            dragging >= widget.boardView.tray.length ||
            widget.boardView.tray[dragging] == null)) {
      _resetDragFields();
    }

    final snapping = _snapBackSlot;
    if (snapping != null &&
        (snapping < 0 ||
            snapping >= widget.boardView.tray.length ||
            widget.boardView.tray[snapping] == null)) {
      _cancelSnapBack();
    }

    _syncResolutionHighlight();
    _syncTrayRefillAnimation();
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _highlightTimer = null;
    _snapBackController.removeListener(_onSnapBackTick);
    _snapBackController.removeStatusListener(_onSnapBackStatusChanged);
    _snapBackController.dispose();
    _refillController.removeStatusListener(_onRefillStatusChanged);
    _refillController.dispose();
    super.dispose();
  }

  void _ensureSlotKeys(int count) {
    while (_traySlotKeys.length < count) {
      _traySlotKeys.add(GlobalKey());
    }
  }

  void _onSnapBackTick() {
    if (!mounted) return;
    setState(() {});
  }

  void _onSnapBackStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      if (!mounted) return;
      setState(_clearSnapBackFields);
    }
  }

  void _clearSnapBackFields() {
    _snapBackSlot = null;
    _snapBackPiece = null;
    _snapBackFromAnchorLocal = null;
    _snapBackToSlotCenterLocal = null;
  }

  void _cancelSnapBack() {
    if (_snapBackController.isAnimating || _snapBackController.value != 0.0) {
      _snapBackController.stop();
      _snapBackController.reset();
    }
    _clearSnapBackFields();
  }

  void _onRefillStatusChanged(AnimationStatus status) {
    if (status != AnimationStatus.completed) {
      return;
    }
    if (_isSyncingRefill) {
      _snappedRefillSlots.clear();
      _refillController.reset();
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _snappedRefillSlots.clear();
      _refillController.reset();
    });
  }

  void _cancelRefillAnimation() {
    if (_refillController.isAnimating || _refillController.value != 0.0) {
      _refillController.stop();
      _refillController.reset();
    }
    _snappedRefillSlots.clear();
  }

  void _syncTrayRefillAnimation() {
    final hasTrayRefill = widget.state.lastEvents.any(
      (event) => event is TrayRefilled,
    );
    if (!hasTrayRefill) {
      return;
    }
    if (_refillAnimatedMoveCount == widget.state.moveCount) {
      return;
    }
    _refillAnimatedMoveCount = widget.state.moveCount;

    if (_disableAnimations ||
        widget.state.isPaused ||
        widget.state.isLoading ||
        widget.state.status != GameStatus.playing ||
        widget.trayRefillDuration <= Duration.zero) {
      _cancelRefillAnimation();
      return;
    }

    _snappedRefillSlots.clear();
    _isSyncingRefill = true;
    try {
      _refillController.forward(from: 0.0);
    } finally {
      _isSyncingRefill = false;
    }
  }

  void _snapRefillSlot(int index) {
    if (!_refillController.isAnimating) {
      return;
    }
    _snappedRefillSlots.add(index);
    final allNonNullSnapped = <int>[
      for (var i = 0; i < widget.boardView.tray.length; i++)
        if (widget.boardView.tray[i] != null) i,
    ].every(_snappedRefillSlots.contains);
    if (allNonNullSnapped) {
      _cancelRefillAnimation();
    }
  }

  Offset? _slotCenterInPlayArea(int slotIndex, RenderBox playAreaBox) {
    if (slotIndex < 0 || slotIndex >= _traySlotKeys.length) {
      return null;
    }
    final slotObject = _traySlotKeys[slotIndex].currentContext
        ?.findRenderObject();
    if (slotObject is! RenderBox || !slotObject.hasSize) {
      return null;
    }
    final slotCenterGlobal = slotObject.localToGlobal(
      slotObject.size.center(Offset.zero),
    );
    return playAreaBox.globalToLocal(slotCenterGlobal);
  }

  bool _startSnapBack(int slotIndex, Offset pointerGlobal) {
    if (slotIndex < 0 || slotIndex >= widget.boardView.tray.length) {
      return false;
    }
    final piece = widget.boardView.tray[slotIndex];
    if (piece == null) {
      return false;
    }
    final playAreaObject = _playAreaKey.currentContext?.findRenderObject();
    if (playAreaObject is! RenderBox || !playAreaObject.hasSize) {
      return false;
    }
    final toSlotCenterLocal = _slotCenterInPlayArea(slotIndex, playAreaObject);
    if (toSlotCenterLocal == null) {
      return false;
    }
    final fromAnchorLocal = playAreaObject.globalToLocal(
      pointerGlobal + HexaLinesUiAdapter.dragTouchOffset,
    );

    _snapBackSlot = slotIndex;
    _snapBackPiece = piece;
    _snapBackFromAnchorLocal = fromAnchorLocal;
    _snapBackToSlotCenterLocal = toSlotCenterLocal;
    _snapBackController.forward(from: 0.0);
    return true;
  }

  void _resetDragFields() {
    _draggingSlot = null;
    _dragPointerGlobal = null;
    _dragTargetOrigin = null;
    _dragPreview = null;
    _isDragOverBoard = false;
  }

  void _cancelHighlight() {
    _highlightTimer?.cancel();
    _highlightTimer = null;
    _highlightedCoords = const <Coord>{};
  }

  void _syncResolutionHighlight() {
    if (!widget.state.isResolving) {
      return;
    }
    if (_highlightedMoveCount == widget.state.moveCount) {
      return;
    }
    final cleared = widget.boardView.lastClearedCoords;
    if (cleared.isEmpty) {
      return;
    }

    _highlightTimer?.cancel();
    _highlightedMoveCount = widget.state.moveCount;
    _highlightedCoords = cleared;
    _highlightTimer = Timer(widget.highlightDuration, _completeHighlight);
  }

  void _completeHighlight() {
    _highlightTimer = null;
    if (!mounted) return;
    setState(() {
      _highlightedCoords = const <Coord>{};
    });
    widget.controller.completeResolution();
  }

  bool get _isInputLocked =>
      widget.state.isResolving ||
      widget.state.isPaused ||
      widget.state.isLoading ||
      widget.state.status != GameStatus.playing;

  void _playCue(SoundCue cue) {
    unawaited(widget.audioService?.playSafely(cue));
  }

  void _onTraySlotTap(int index) {
    if (_isInputLocked) {
      return;
    }
    if (index < 0 || index >= widget.boardView.tray.length) {
      return;
    }
    if (widget.boardView.tray[index] == null) {
      return;
    }
    if (_selectedSlot != index) {
      setState(() {
        _snapRefillSlot(index);
        _selectedSlot = index;
      });
      _playCue(HexaLinesSoundCues.piecePickup);
      return;
    }
    if (_refillController.isAnimating && !_snappedRefillSlots.contains(index)) {
      setState(() {
        _snapRefillSlot(index);
      });
    }
    unawaited(widget.controller.rotatePiece(index, 1));
  }

  void _rotateSelected(int steps) {
    final selected = _selectedSlot;
    if (_isInputLocked || selected == null) {
      return;
    }
    unawaited(widget.controller.rotatePiece(selected, steps));
  }

  void _onTrayPanStart(int index, DragStartDetails details) {
    if (_isInputLocked) {
      return;
    }
    if (index < 0 || index >= widget.boardView.tray.length) {
      return;
    }
    if (widget.boardView.tray[index] == null) {
      return;
    }
    setState(() {
      _cancelSnapBack();
      _snapRefillSlot(index);
      _selectedSlot = index;
      _updateDragState(index, details.globalPosition);
    });
    _playCue(HexaLinesSoundCues.piecePickup);
  }

  void _onTrayPanUpdate(int index, DragUpdateDetails details) {
    if (_isInputLocked) {
      if (_draggingSlot != null) {
        setState(_resetDragFields);
      }
      return;
    }
    if (_draggingSlot != index) {
      return;
    }
    setState(() {
      _updateDragState(index, details.globalPosition);
    });
  }

  void _onTrayPanEnd(int index, DragEndDetails details) {
    if (_draggingSlot != index) {
      return;
    }
    final targetOrigin = _dragTargetOrigin;
    final wasOverBoard = _isDragOverBoard;
    final wasValid = _dragPreview?.isValid ?? false;
    final releasePointerGlobal = _dragPointerGlobal;
    final shouldPlace =
        !widget.state.isResolving &&
        wasOverBoard &&
        targetOrigin != null &&
        wasValid;

    var snappedBack = false;
    setState(() {
      _resetDragFields();
      if (shouldPlace) {
        _cancelSnapBack();
      } else if (releasePointerGlobal != null) {
        snappedBack = _startSnapBack(index, releasePointerGlobal);
      }
    });
    if (snappedBack) {
      _playCue(HexaLinesSoundCues.pieceSnapBack);
    }

    if (!widget.state.isResolving && wasOverBoard && targetOrigin != null) {
      unawaited(_submitSlotPlacement(index, targetOrigin));
    }
  }

  void _onTrayPanCancel(int index) {
    if (_draggingSlot != index) {
      return;
    }
    final releasePointerGlobal = _dragPointerGlobal;
    var snappedBack = false;
    setState(() {
      _resetDragFields();
      if (releasePointerGlobal != null) {
        snappedBack = _startSnapBack(index, releasePointerGlobal);
      }
    });
    if (snappedBack) {
      _playCue(HexaLinesSoundCues.pieceSnapBack);
    }
  }

  void _updateDragState(int slotIndex, Offset pointerGlobal) {
    _draggingSlot = slotIndex;
    _dragPointerGlobal = pointerGlobal;
    _dragTargetOrigin = null;
    _dragPreview = null;
    _isDragOverBoard = false;

    final boardRenderObject = _boardKey.currentContext?.findRenderObject();
    if (boardRenderObject is! RenderBox || !boardRenderObject.hasSize) {
      return;
    }

    final geometry =
        _boardGeometry ??
        HexGeometry.fitRadius(
          radius: widget.boardView.boardRadius,
          viewportSize: boardRenderObject.size,
          padding: _boardPadding,
        );
    final anchorGlobal = pointerGlobal + HexaLinesUiAdapter.dragTouchOffset;
    final boardLocal = boardRenderObject.globalToLocal(anchorGlobal);
    final origin = geometry.pixelToAxial(boardLocal);

    final preview = widget.controller.previewPlacement(slotIndex, origin);
    if (preview.isEmpty) {
      return;
    }

    final boardCoordSet = widget.boardView.boardCoords.toSet();
    final isOverBoard = preview.cells.keys.any(boardCoordSet.contains);
    if (!isOverBoard) {
      return;
    }

    _dragTargetOrigin = origin;
    _dragPreview = preview;
    _isDragOverBoard = true;
  }

  void _onBoardCellTap(Coord coord) {
    if (_isInputLocked) {
      return;
    }
    final slotIndex = _selectedSlot;
    if (slotIndex == null) {
      return;
    }
    unawaited(_submitSlotPlacement(slotIndex, coord));
  }

  Future<void> _submitSlotPlacement(int slotIndex, Coord origin) async {
    await widget.controller.submitPlacePiece(slotIndex, origin);
    if (!mounted) return;
    final latest = widget.controller.state;
    if (latest.lastRejection == null && latest.errorCode == null) {
      setState(() {
        _selectedSlot = null;
      });
    }
  }

  Widget? _buildDraggedPieceOverlay(HexaPalette palette) {
    final playAreaObject = _playAreaKey.currentContext?.findRenderObject();
    if (playAreaObject is! RenderBox || !playAreaObject.hasSize) {
      return null;
    }

    Piece<HexColor>? piece;
    Offset? topLeft;
    double effectiveHexSize = (_boardGeometry?.hexSize ?? 22.0).clamp(
      14.0,
      42.0,
    );
    Size? overlaySize;

    final slotIndex = _draggingSlot;
    final pointerGlobal = _dragPointerGlobal;
    if (slotIndex != null &&
        pointerGlobal != null &&
        slotIndex >= 0 &&
        slotIndex < widget.boardView.tray.length) {
      piece = widget.boardView.tray[slotIndex];
      if (piece != null) {
        overlaySize = HexGeometry.coordsBoundingSize(
          piece.cells.keys,
          hexSize: effectiveHexSize,
          padding: _dragOverlayPadding,
        );
        final previewGeometry = HexGeometry.fitCoords(
          coords: piece.cells.keys,
          viewportSize: overlaySize,
          padding: _dragOverlayPadding,
          maxHexSize: effectiveHexSize,
        );
        final anchorInOverlay = previewGeometry.axialToPixel(const Coord(0, 0));
        final anchorGlobal = pointerGlobal + HexaLinesUiAdapter.dragTouchOffset;
        final anchorLocal = playAreaObject.globalToLocal(anchorGlobal);
        topLeft = Offset(
          anchorLocal.dx - anchorInOverlay.dx,
          anchorLocal.dy - anchorInOverlay.dy,
        );
      }
    } else if (_snapBackSlot != null &&
        _snapBackPiece != null &&
        _snapBackFromAnchorLocal != null &&
        _snapBackToSlotCenterLocal != null) {
      piece = _snapBackPiece;
      overlaySize = HexGeometry.coordsBoundingSize(
        piece!.cells.keys,
        hexSize: effectiveHexSize,
        padding: _dragOverlayPadding,
      );
      final previewGeometry = HexGeometry.fitCoords(
        coords: piece.cells.keys,
        viewportSize: overlaySize,
        padding: _dragOverlayPadding,
        maxHexSize: effectiveHexSize,
      );
      final anchorInOverlay = previewGeometry.axialToPixel(const Coord(0, 0));
      final startTopLeft = Offset(
        _snapBackFromAnchorLocal!.dx - anchorInOverlay.dx,
        _snapBackFromAnchorLocal!.dy - anchorInOverlay.dy,
      );
      final targetTopLeft = Offset(
        _snapBackToSlotCenterLocal!.dx - overlaySize.width / 2.0,
        _snapBackToSlotCenterLocal!.dy - overlaySize.height / 2.0,
      );
      topLeft = Offset.lerp(
        startTopLeft,
        targetTopLeft,
        _snapBackAnimation.value,
      );
    }

    if (piece == null || overlaySize == null || topLeft == null) {
      return null;
    }

    return Positioned(
      left: topLeft.dx,
      top: topLeft.dy,
      child: IgnorePointer(
        child: Opacity(
          opacity: 0.9,
          child: SizedBox(
            key: const Key('dragged_piece_overlay'),
            width: overlaySize.width,
            height: overlaySize.height,
            child: HexPiecePreview(
              cells: <Coord, Color>{
                for (final entry in piece.cells.entries)
                  entry.key: palette.colorFor(entry.value),
              },
              maxHexSize: effectiveHexSize,
              padding: _dragOverlayPadding,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette =
        theme.extension<HexaPalette>() ??
        (theme.brightness == Brightness.dark
            ? HexaPalette.dark
            : HexaPalette.light);
    final l10n = AppLocalizations.of(context)!;
    final boardView = widget.boardView;
    final boardCoordSet = boardView.boardCoords.toSet();

    final cellColors = <Coord, Color>{
      for (final entry in boardView.occupiedCells.entries)
        entry.key: palette.colorFor(entry.value),
    };

    final activePreview = _isDragOverBoard ? _dragPreview : null;
    final previewIsValid = activePreview?.isValid;
    final previewCellColors = activePreview == null
        ? const <Coord, Color>{}
        : <Coord, Color>{
            for (final entry in activePreview.cells.entries)
              if (boardCoordSet.contains(entry.key))
                entry.key: activePreview.isValid
                    ? palette.colorFor(entry.value).withValues(alpha: 0.42)
                    : theme.colorScheme.error.withValues(alpha: 0.45),
          };

    final draggedOverlay = _buildDraggedPieceOverlay(palette);

    return Stack(
      key: _playAreaKey,
      clipBehavior: Clip.none,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide =
                constraints.maxWidth > widget.wideBreakpoint &&
                constraints.maxWidth > constraints.maxHeight;

            final boardWidget = SizedBox(
              key: _boardKey,
              child: HexBoardWidget(
                radius: boardView.boardRadius,
                coords: boardView.boardCoords,
                cellColors: cellColors,
                previewCellColors: previewCellColors,
                previewIsValid: previewIsValid,
                highlightedCoords: _highlightedCoords,
                padding: _boardPadding,
                onCellTap: _onBoardCellTap,
                onGeometryChanged: (geometry) {
                  _boardGeometry = geometry;
                },
              ),
            );

            final canRotate =
                !_isInputLocked &&
                _selectedSlot != null &&
                _selectedSlot! >= 0 &&
                _selectedSlot! < boardView.tray.length &&
                boardView.tray[_selectedSlot!] != null;

            final trayPanel = _HexaLinesTray(
              label: l10n.trayLabel,
              tray: boardView.tray,
              slotKeys: _traySlotKeys,
              selectedSlot: _selectedSlot,
              draggingSlot: _draggingSlot ?? _snapBackSlot,
              isInputLocked: _isInputLocked,
              refillSlideAnimation: _refillController.isAnimating
                  ? _refillSlideAnimation
                  : null,
              snappedRefillSlots: _refillController.isAnimating
                  ? Set<int>.unmodifiable(_snappedRefillSlots)
                  : const <int>{},
              onSlotTap: _onTraySlotTap,
              onSlotPanStart: _onTrayPanStart,
              onSlotPanUpdate: _onTrayPanUpdate,
              onSlotPanEnd: _onTrayPanEnd,
              onSlotPanCancel: _onTrayPanCancel,
              palette: palette,
              vertical: isWide,
            );

            final rotateBar = PieceRotateBar(
              rotateLeftKey: const Key('hexa_lines_rotate_ccw_button'),
              rotateRightKey: const Key('hexa_lines_rotate_cw_button'),
              rotateLeftLabel: l10n.rotateLeftAction,
              rotateRightLabel: l10n.rotateRightAction,
              rotateLeftTooltip: l10n.rotateCounterClockwiseTooltip,
              rotateRightTooltip: l10n.rotateClockwiseTooltip,
              onRotateLeft: canRotate ? () => _rotateSelected(-1) : null,
              onRotateRight: canRotate ? () => _rotateSelected(1) : null,
            );

            if (isWide) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(flex: 3, child: boardWidget),
                    const SizedBox(width: 20),
                    SizedBox(
                      width: 280,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (widget.actionBar != null) ...[
                            widget.actionBar!,
                            const SizedBox(height: 12),
                          ],
                          Expanded(child: trayPanel),
                          const SizedBox(height: 12),
                          rotateBar,
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }

            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: boardWidget),
                  if (widget.actionBar != null) ...[
                    const SizedBox(height: 8),
                    widget.actionBar!,
                  ],
                  const SizedBox(height: 10),
                  SizedBox(height: 112, child: trayPanel),
                  const SizedBox(height: 10),
                  rotateBar,
                ],
              ),
            );
          },
        ),
        ?draggedOverlay,
      ],
    );
  }
}

final class _HexaLinesTray extends StatelessWidget {
  final String label;
  final List<Piece<HexColor>?> tray;
  final List<GlobalKey> slotKeys;
  final int? selectedSlot;
  final int? draggingSlot;
  final bool isInputLocked;
  final Animation<Offset>? refillSlideAnimation;
  final Set<int> snappedRefillSlots;
  final ValueChanged<int> onSlotTap;
  final void Function(int index, DragStartDetails details) onSlotPanStart;
  final void Function(int index, DragUpdateDetails details) onSlotPanUpdate;
  final void Function(int index, DragEndDetails details) onSlotPanEnd;
  final ValueChanged<int> onSlotPanCancel;
  final HexaPalette palette;
  final bool vertical;

  const _HexaLinesTray({
    required this.label,
    required this.tray,
    required this.slotKeys,
    required this.selectedSlot,
    required this.draggingSlot,
    required this.isInputLocked,
    required this.refillSlideAnimation,
    required this.snappedRefillSlots,
    required this.onSlotTap,
    required this.onSlotPanStart,
    required this.onSlotPanUpdate,
    required this.onSlotPanEnd,
    required this.onSlotPanCancel,
    required this.palette,
    required this.vertical,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final slots = List<Widget>.generate(tray.length, (index) {
      final piece = tray[index];
      final isSelected = selectedSlot == index && piece != null;
      final isDragging = draggingSlot == index && piece != null;
      final isInteractive = piece != null && !isInputLocked;
      final borderWidth = (isSelected || isDragging) ? 2.5 : 1.0;
      final borderColor = (isSelected || isDragging)
          ? colors.primary
          : colors.outlineVariant;
      final fillColor = isSelected
          ? colors.primaryContainer.withValues(alpha: 0.45)
          : colors.surfaceContainerLow;
      final isSlotRising =
          refillSlideAnimation != null &&
          piece != null &&
          !snappedRefillSlots.contains(index);

      Widget slotContent = piece == null
          ? const SizedBox.expand()
          : Padding(
              padding: const EdgeInsets.all(8),
              child: Opacity(
                opacity: isDragging ? 0.25 : 1.0,
                child: HexPiecePreview(
                  cells: <Coord, Color>{
                    for (final entry in piece.cells.entries)
                      entry.key: palette.colorFor(entry.value),
                  },
                ),
              ),
            );

      if (isSlotRising) {
        slotContent = SlideTransition(
          key: Key('tray_slot_${index}_refill_slide'),
          position: refillSlideAnimation!,
          transformHitTests: false,
          child: slotContent,
        );
      }

      final slotCard = KeyedSubtree(
        key: index < slotKeys.length ? slotKeys[index] : null,
        child: Semantics(
          selected: isSelected,
          button: piece != null,
          child: GestureDetector(
            key: Key('tray_slot_$index'),
            behavior: HitTestBehavior.opaque,
            onPanStart: isInteractive
                ? (details) => onSlotPanStart(index, details)
                : null,
            onPanUpdate: isInteractive
                ? (details) => onSlotPanUpdate(index, details)
                : null,
            onPanEnd: isInteractive
                ? (details) => onSlotPanEnd(index, details)
                : null,
            onPanCancel: isInteractive ? () => onSlotPanCancel(index) : null,
            child: Material(
              color: fillColor,
              elevation: isSelected ? 4 : 0,
              shadowColor: colors.shadow,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: isInteractive ? () => onSlotTap(index) : null,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor, width: borderWidth),
                  ),
                  child: ClipRRect(
                    key: Key('tray_slot_${index}_clip'),
                    borderRadius: BorderRadius.circular(14.0 - borderWidth),
                    child: slotContent,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      return Expanded(
        child: Padding(
          padding: vertical
              ? EdgeInsets.only(bottom: index < tray.length - 1 ? 10 : 0)
              : EdgeInsets.only(right: index < tray.length - 1 ? 10 : 0),
          child: slotCard,
        ),
      );
    });

    return Column(
      key: const Key('hexa_lines_tray'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: vertical
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: slots,
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: slots,
                ),
        ),
      ],
    );
  }
}

final class _StreakHudMetric extends StatelessWidget {
  final int streak;
  final bool isLoading;
  final bool isPaused;

  const _StreakHudMetric({
    required this.streak,
    this.isLoading = false,
    this.isPaused = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return AnimatedStreakMetric(
      key: const Key('hexa_lines_streak_badge'),
      label: l10n.hudStreakLabel,
      streak: streak,
      formattedValue: l10n.hudStreakMultiplier(streak),
      semanticsLabel: l10n.streakLabel(streak),
      isLoading: isLoading,
      isPaused: isPaused,
    );
  }
}
