import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_board.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_geometry.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_piece_preview.dart';
import 'package:hexa/infrastructure/ui/widgets/piece_rotate_bar.dart';
import 'package:hexa/infrastructure/ui/widgets/variant_hex_emblem.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'variant_ui_adapter.dart';

/// Fixed per-piece palette indexed by [FitPoolPieceView.colorIndex] /
/// [FitPlacedPieceView.colorIndex] (one entry per [FitBoardView.paletteSize]),
/// so a piece keeps its color in the pool and on the board.
const List<Color> hexaFitPieceColors = <Color>[
  Color(0xFFE53935),
  Color(0xFF1E88E5),
  Color(0xFF43A047),
  Color(0xFFFDD835),
  Color(0xFF8E24AA),
  Color(0xFFFB8C00),
  Color(0xFF00ACC1),
  Color(0xFFD81B60),
  Color(0xFF6D4C41),
  Color(0xFF7CB342),
];

Color _pieceColor(int colorIndex) {
  assert(hexaFitPieceColors.length == FitBoardView.paletteSize);
  return hexaFitPieceColors[colorIndex];
}

/// Strongly-typed session controller bridging the generic [GameViewModel] for
/// `hexa_fit` to the shared [GameScreen] shell (`ADR-0008`).
final class HexaFitSessionController implements IGameSessionController {
  final GameViewModel<PieceId, FitMove, FitState, FitBoardView> viewModel;
  final IClock clock;
  final IAudioService? audioService;
  final Map<GameSessionStateListener, GameStateListener<FitBoardView>>
  _listenerMap = <GameSessionStateListener, GameStateListener<FitBoardView>>{};

  HexaFitSessionController({
    required this.viewModel,
    required this.clock,
    this.audioService,
  });

  @override
  GameViewState<Object?> get state => viewModel.state;

  @override
  void addListener(GameSessionStateListener listener) {
    void wrapped(GameViewState<FitBoardView> next) => listener(next);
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

  /// Starts the **Level** in [config]. [resume] is ignored: level-based play
  /// has no **SavedSession**, so every start is a clean attempt.
  @override
  Future<void> start({bool resume = false, IGameConfig? config}) async {
    await viewModel.start(config: config, clock: clock);
  }

  @override
  Future<void> playAgain() async {
    await viewModel.playAgain(clock: clock);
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

  /// Places pool piece [pieceId] with its `(0,0)` anchor at [origin].
  Future<void> placePiece(int pieceId, Coord origin) async {
    await viewModel.submitMove(
      FitPlacePiece(pieceId: PieceId(pieceId), origin: origin),
    );
  }

  /// Rotates pool piece [pieceId] by [steps] × 60° (positive = clockwise).
  Future<void> rotatePiece(int pieceId, int steps) async {
    await viewModel.submitMove(
      FitRotatePiece(pieceId: PieceId(pieceId), steps: steps),
    );
  }

  /// Returns placed piece [pieceId] to the **Piece Pool**.
  Future<void> removePiece(int pieceId) async {
    await viewModel.submitMove(FitRemovePiece(pieceId: PieceId(pieceId)));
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

/// Registered [IVariantUiAdapter] for `hexa_fit` (`ADR-0008`).
///
/// Renders the level **Shape** on a hex canvas, the **Piece Pool** with
/// reduced-size pieces in stable per-piece colors, drag-and-drop placement with
/// snap-to-hex and a valid/invalid preview, tap-to-rotate pool pieces with
/// ⟳/⟲ buttons on the selected one, and tap-to-remove placed pieces.
final class HexaFitUiAdapter extends IVariantUiAdapter {
  static const double _wideBreakpoint = 680.0;

  /// Upward touch offset applied to dragged pieces so the finger never hides
  /// the piece or its snapped target cells (same as Hexa Lines).
  static const Offset dragTouchOffset = Offset(0.0, -80.0);

  final HexaFitFactory? _factory;
  final HexaFitPresenter _presenter;

  /// Uses [factory] when given; otherwise the `hexa_fit` factory registered in
  /// [gameVariantRegistryProvider], so **Par** comes from the level catalog.
  /// A missing or mistyped registration fails loudly.
  const HexaFitUiAdapter({
    this._factory,
    this._presenter = const HexaFitPresenter(),
  });

  @override
  String get gameId => HexaFitFactory.defaultGameId;

  @override
  String localizedTitle(AppLocalizations l10n) => l10n.variantHexaFitTitle;

  @override
  String localizedDescription(AppLocalizations l10n) =>
      l10n.variantHexaFitDescription;

  @override
  VariantAccentRole get menuAccentRole => VariantAccentRole.purple;

  @override
  Widget buildMenuEmblem(BuildContext context, Color color) => VariantHexEmblem(
    key: Key('variant_emblem_$gameId'),
    color: color,
    glyph: VariantHexEmblemGlyph.checkmark,
  );

  @override
  String? localizeRejection(AppLocalizations l10n, Rejection rejection) =>
      switch (rejection.code) {
        HexaFitRules.outOfShapeCode => l10n.rejectionHexaFitOutOfShape,
        HexaFitRules.overlapCode => l10n.rejectionHexaFitOverlap,
        _ => null,
      };

  HexaFitFactory _resolveFactory(WidgetRef ref) =>
      _factory ??
      ref.read(gameVariantRegistryProvider).get(gameId) as HexaFitFactory;

  @override
  IGameSessionController createController(WidgetRef ref) {
    final factory = _resolveFactory(ref);
    final audioService = ref.read(audioServiceProvider);
    // Level-based play has no SavedSession: no session persistence, so
    // leaving a level mid-play discards the attempt.
    final startGameUseCase = createStartGameUseCase<PieceId, FitMove, FitState>(
      ref,
      persistSession: false,
    );
    final viewModel = GameViewModel<PieceId, FitMove, FitState, FitBoardView>(
      gameId: factory.gameId,
      factory: factory,
      startGameUseCase: startGameUseCase,
      submitMoveUseCase: SubmitMoveUseCase<PieceId, FitMove, FitState>(
        recordGameResultUseCase: ref.read(recordGameResultUseCaseProvider),
      ),
      locateLevelUseCase: ref.read(locateLevelUseCaseProvider),
      findLevelUseCase: ref.read(findLevelUseCaseProvider),
      presenter: _presenter,
      audioService: audioService,
    );
    return HexaFitSessionController(
      viewModel: viewModel,
      clock: ref.read(clockProvider),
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
    if (boardView is! FitBoardView || controller is! HexaFitSessionController) {
      return const SizedBox.shrink();
    }
    return _HexaFitPlayArea(
      controller: controller,
      state: state,
      boardView: boardView,
      audioService: controller.audioService,
      wideBreakpoint: _wideBreakpoint,
      actionBar: actionBar,
    );
  }
}

final class _HexaFitPlayArea extends StatefulWidget {
  final HexaFitSessionController controller;
  final GameViewState<Object?> state;
  final FitBoardView boardView;
  final IAudioService? audioService;
  final double wideBreakpoint;
  final Widget? actionBar;

  const _HexaFitPlayArea({
    required this.controller,
    required this.state,
    required this.boardView,
    required this.audioService,
    required this.wideBreakpoint,
    this.actionBar,
  });

  @override
  State<_HexaFitPlayArea> createState() => _HexaFitPlayAreaState();
}

final class _HexaFitPlayAreaState extends State<_HexaFitPlayArea> {
  static const double _boardPadding = 8.0;
  static const double _dragOverlayPadding = 4.0;

  final GlobalKey _playAreaKey = GlobalKey();
  final GlobalKey _boardKey = GlobalKey();

  HexGeometry? _boardGeometry;
  int? _selectedPiece;
  int? _draggingPiece;
  Offset? _dragPointerGlobal;
  Coord? _dragTargetOrigin;
  FitPlacementPreview? _dragPreview;

  bool get _isLocked =>
      widget.state.isResolving ||
      widget.state.isLoading ||
      widget.state.status != GameStatus.playing;

  FitPoolPieceView? _poolPiece(int? pieceId) =>
      pieceId == null ? null : widget.boardView.poolPiece(pieceId);

  @override
  void didUpdateWidget(covariant _HexaFitPlayArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    final levelChanged =
        widget.state.level?.levelId != oldWidget.state.level?.levelId;
    final restarted =
        (oldWidget.state.isLoading && !widget.state.isLoading) ||
        (oldWidget.state.status != GameStatus.playing &&
            widget.state.status == GameStatus.playing);
    if (levelChanged || restarted) {
      _selectedPiece = null;
      _resetDrag();
      return;
    }
    if (_poolPiece(_selectedPiece) == null) _selectedPiece = null;
    if (_poolPiece(_draggingPiece) == null) _resetDrag();
  }

  void _resetDrag() {
    _draggingPiece = null;
    _dragPointerGlobal = null;
    _dragTargetOrigin = null;
    _dragPreview = null;
  }

  void _playCue(SoundCue cue) {
    unawaited(widget.audioService?.playSafely(cue));
  }

  void _onPoolPieceTap(int pieceId) {
    if (_isLocked) return;
    if (_selectedPiece != pieceId) {
      setState(() => _selectedPiece = pieceId);
      return;
    }
    unawaited(widget.controller.rotatePiece(pieceId, 1));
  }

  void _rotateSelected(int steps) {
    final selected = _selectedPiece;
    if (_isLocked || selected == null) return;
    unawaited(widget.controller.rotatePiece(selected, steps));
  }

  void _onPanStart(int pieceId, DragStartDetails details) {
    if (_isLocked) return;
    setState(() {
      _selectedPiece = pieceId;
      _updateDrag(pieceId, details.globalPosition);
    });
    _playCue(HexaFitSoundCues.piecePickup);
  }

  void _onPanUpdate(int pieceId, DragUpdateDetails details) {
    if (_draggingPiece != pieceId) return;
    setState(() => _updateDrag(pieceId, details.globalPosition));
  }

  void _onPanEnd(int pieceId) {
    if (_draggingPiece != pieceId) return;
    final origin = _dragTargetOrigin;
    setState(_resetDrag);
    if (!_isLocked && origin != null) {
      // Invalid drops over the board are submitted too, so the player gets
      // the localized rejection while the piece stays in the pool. A drop
      // entirely off the board is a cancel and submits nothing.
      unawaited(widget.controller.placePiece(pieceId, origin));
    } else {
      _playCue(HexaFitSoundCues.pieceSnapBack);
    }
  }

  void _onPanCancel(int pieceId) {
    if (_draggingPiece != pieceId) return;
    setState(_resetDrag);
    _playCue(HexaFitSoundCues.pieceSnapBack);
  }

  void _updateDrag(int pieceId, Offset pointerGlobal) {
    _draggingPiece = pieceId;
    _dragPointerGlobal = pointerGlobal;
    _dragTargetOrigin = null;
    _dragPreview = null;

    final boardBox = _boardKey.currentContext?.findRenderObject();
    if (boardBox is! RenderBox || !boardBox.hasSize) return;
    final geometry =
        _boardGeometry ??
        HexGeometry.fitRadius(
          radius: widget.boardView.boardRadius,
          viewportSize: boardBox.size,
          padding: _boardPadding,
        );
    final anchorLocal = boardBox.globalToLocal(
      pointerGlobal + HexaFitUiAdapter.dragTouchOffset,
    );
    final origin = geometry.pixelToAxial(anchorLocal);
    final preview = widget.boardView.previewPlacement(pieceId, origin);
    final canvas = widget.boardView.canvasCoords.toSet();
    if (preview.isEmpty || !preview.coords.any(canvas.contains)) return;
    _dragTargetOrigin = origin;
    _dragPreview = preview;
  }

  void _onBoardCellTap(Coord coord) {
    if (_isLocked) return;
    final pieceId = widget.boardView.pieceAt(coord);
    if (pieceId == null) return;
    unawaited(widget.controller.removePiece(pieceId));
  }

  Widget? _buildDraggedOverlay() {
    final piece = _poolPiece(_draggingPiece);
    final pointerGlobal = _dragPointerGlobal;
    final playAreaBox = _playAreaKey.currentContext?.findRenderObject();
    if (piece == null ||
        pointerGlobal == null ||
        playAreaBox is! RenderBox ||
        !playAreaBox.hasSize) {
      return null;
    }
    final hexSize = (_boardGeometry?.hexSize ?? 22.0).clamp(10.0, 42.0);
    final size = HexGeometry.coordsBoundingSize(
      piece.offsets,
      hexSize: hexSize,
      padding: _dragOverlayPadding,
    );
    final geometry = HexGeometry.fitCoords(
      coords: piece.offsets,
      viewportSize: size,
      padding: _dragOverlayPadding,
      maxHexSize: hexSize,
    );
    final anchorInOverlay = geometry.axialToPixel(const Coord(0, 0));
    final anchorLocal = playAreaBox.globalToLocal(
      pointerGlobal + HexaFitUiAdapter.dragTouchOffset,
    );
    final color = _pieceColor(piece.colorIndex);
    return Positioned(
      left: anchorLocal.dx - anchorInOverlay.dx,
      top: anchorLocal.dy - anchorInOverlay.dy,
      child: IgnorePointer(
        child: Opacity(
          opacity: 0.9,
          child: SizedBox(
            key: const Key('hexa_fit_dragged_piece'),
            width: size.width,
            height: size.height,
            child: HexPiecePreview(
              cells: {for (final offset in piece.offsets) offset: color},
              maxHexSize: hexSize,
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
    final colors = theme.colorScheme;
    final uiTokens = HexaUiTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final boardView = widget.boardView;
    final shape = boardView.shapeCoords.toSet();
    final canvas = boardView.canvasCoords;
    final mutedOutlineCoords = <Coord>{
      for (final coord in canvas)
        if (!shape.contains(coord)) coord,
    };

    // Cells outside the Shape blend into the background with softened outlines,
    // while empty playable Shape cells use the high-contrast fitShapeEmptyFill.
    final cellColors = <Coord, Color>{
      for (final coord in mutedOutlineCoords) coord: colors.surface,
      for (final piece in boardView.placedPieces)
        for (final coord in piece.coords) coord: _pieceColor(piece.colorIndex),
    };

    final preview = _dragPreview;
    final draggingColor = _poolPiece(_draggingPiece)?.colorIndex;
    final previewCellColors = preview == null || draggingColor == null
        ? const <Coord, Color>{}
        : <Coord, Color>{
            for (final coord in preview.coords)
              coord: preview.isValid
                  ? _pieceColor(draggingColor).withValues(alpha: 0.45)
                  : colors.error.withValues(alpha: 0.45),
          };

    final overlay = _buildDraggedOverlay();
    final canRotate = !_isLocked && _selectedPiece != null;

    return Stack(
      key: _playAreaKey,
      clipBehavior: Clip.none,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide =
                constraints.maxWidth > widget.wideBreakpoint &&
                constraints.maxWidth > constraints.maxHeight;
            final board = SizedBox(
              key: _boardKey,
              child: HexBoardWidget(
                radius: boardView.boardRadius,
                coords: canvas,
                cellColors: cellColors,
                previewCellColors: previewCellColors,
                previewIsValid: preview?.isValid,
                emptyCellFillOverride: uiTokens.fitShapeEmptyFill,
                mutedOutlineCoords: mutedOutlineCoords,
                mutedOutlineColor: uiTokens.mutedHexOutline,
                padding: _boardPadding,
                onCellTap: _onBoardCellTap,
                onGeometryChanged: (geometry) => _boardGeometry = geometry,
              ),
            );
            final pool = _HexaFitPiecePool(
              pieces: boardView.poolPieces,
              selectedPiece: _selectedPiece,
              draggingPiece: _draggingPiece,
              isLocked: _isLocked,
              vertical: isWide,
              onTap: _onPoolPieceTap,
              onPanStart: _onPanStart,
              onPanUpdate: _onPanUpdate,
              onPanEnd: _onPanEnd,
              onPanCancel: _onPanCancel,
            );
            final rotateBar = PieceRotateBar(
              rotateLeftKey: const Key('hexa_fit_rotate_ccw_button'),
              rotateRightKey: const Key('hexa_fit_rotate_cw_button'),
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
                    Expanded(child: board),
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
                          Expanded(child: pool),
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
                  Expanded(child: board),
                  if (widget.actionBar != null) ...[
                    const SizedBox(height: 8),
                    widget.actionBar!,
                  ],
                  const SizedBox(height: 10),
                  pool,
                  const SizedBox(height: 10),
                  rotateBar,
                ],
              ),
            );
          },
        ),
        ?overlay,
      ],
    );
  }
}

enum _PieceDragMode { pan, verticalOnly, horizontalOnly }

final class _HexaFitPiecePool extends StatelessWidget {
  static const double _pieceExtent = 68.0;
  static const double _pieceSpacing = 10.0;

  final List<FitPoolPieceView> pieces;
  final int? selectedPiece;
  final int? draggingPiece;
  final bool isLocked;
  final bool vertical;
  final ValueChanged<int> onTap;
  final void Function(int pieceId, DragStartDetails details) onPanStart;
  final void Function(int pieceId, DragUpdateDetails details) onPanUpdate;
  final ValueChanged<int> onPanEnd;
  final ValueChanged<int> onPanCancel;

  const _HexaFitPiecePool({
    required this.pieces,
    required this.selectedPiece,
    required this.draggingPiece,
    required this.isLocked,
    required this.vertical,
    required this.onTap,
    required this.onPanStart,
    required this.onPanUpdate,
    required this.onPanEnd,
    required this.onPanCancel,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      key: const Key('hexa_fit_piece_pool'),
      builder: (context, constraints) {
        if (vertical) {
          final columns =
              ((constraints.maxWidth + _pieceSpacing) /
                      (_pieceExtent + _pieceSpacing))
                  .floor()
                  .clamp(1, 99);
          final rows = (pieces.length / columns).ceil();
          final totalHeight = rows == 0
              ? 0.0
              : rows * _pieceExtent + (rows - 1) * _pieceSpacing;
          final overflowsVertically =
              constraints.hasBoundedHeight &&
              totalHeight > constraints.maxHeight;
          final dragMode = overflowsVertically
              ? _PieceDragMode.horizontalOnly
              : _PieceDragMode.pan;
          final wrap = Wrap(
            spacing: _pieceSpacing,
            runSpacing: _pieceSpacing,
            children: [
              for (final piece in pieces)
                _buildPiece(context, piece, dragMode: dragMode),
            ],
          );
          if (!overflowsVertically) {
            return Align(alignment: Alignment.topLeft, child: wrap);
          }
          return SingleChildScrollView(
            key: const Key('hexa_fit_piece_pool_scroll'),
            scrollDirection: Axis.vertical,
            child: wrap,
          );
        }

        final totalWidth = pieces.isEmpty
            ? 0.0
            : pieces.length * _pieceExtent +
                  (pieces.length - 1) * _pieceSpacing;
        final overflowsHorizontally = totalWidth > constraints.maxWidth;
        final dragMode = overflowsHorizontally
            ? _PieceDragMode.verticalOnly
            : _PieceDragMode.pan;

        final row = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < pieces.length; i++) ...[
              if (i > 0) const SizedBox(width: _pieceSpacing),
              _buildPiece(context, pieces[i], dragMode: dragMode),
            ],
          ],
        );

        if (!overflowsHorizontally) {
          return SizedBox(
            height: _pieceExtent,
            child: Center(child: row),
          );
        }

        return SizedBox(
          height: _pieceExtent,
          child: SingleChildScrollView(
            key: const Key('hexa_fit_piece_pool_scroll'),
            scrollDirection: Axis.horizontal,
            child: row,
          ),
        );
      },
    );
  }

  Widget _buildPiece(
    BuildContext context,
    FitPoolPieceView piece, {
    required _PieceDragMode dragMode,
  }) {
    final colors = Theme.of(context).colorScheme;
    final id = piece.pieceId;
    final isSelected = selectedPiece == id;
    final isDragging = draggingPiece == id;
    final color = _pieceColor(piece.colorIndex);

    final usePan = !isLocked && dragMode == _PieceDragMode.pan;
    final useVertical = !isLocked && dragMode == _PieceDragMode.verticalOnly;
    final useHorizontal =
        !isLocked && dragMode == _PieceDragMode.horizontalOnly;

    void handleDragStart(DragStartDetails details) => onPanStart(id, details);
    void handleDragUpdate(DragUpdateDetails details) =>
        onPanUpdate(id, details);
    void handleDragEnd(DragEndDetails _) => onPanEnd(id);
    void handleDragCancel() => onPanCancel(id);

    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
        key: Key('hexa_fit_pool_piece_$id'),
        behavior: HitTestBehavior.opaque,
        onTap: isLocked ? null : () => onTap(id),
        onPanStart: usePan ? handleDragStart : null,
        onPanUpdate: usePan ? handleDragUpdate : null,
        onPanEnd: usePan ? handleDragEnd : null,
        onPanCancel: usePan ? handleDragCancel : null,
        onVerticalDragStart: useVertical ? handleDragStart : null,
        onVerticalDragUpdate: useVertical ? handleDragUpdate : null,
        onVerticalDragEnd: useVertical ? handleDragEnd : null,
        onVerticalDragCancel: useVertical ? handleDragCancel : null,
        onHorizontalDragStart: useHorizontal ? handleDragStart : null,
        onHorizontalDragUpdate: useHorizontal ? handleDragUpdate : null,
        onHorizontalDragEnd: useHorizontal ? handleDragEnd : null,
        onHorizontalDragCancel: useHorizontal ? handleDragCancel : null,
        child: Container(
          width: _pieceExtent,
          height: _pieceExtent,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: isSelected
                ? colors.primaryContainer.withValues(alpha: 0.5)
                : colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? colors.primary : colors.outlineVariant,
              width: isSelected ? 2.5 : 1.0,
            ),
          ),
          child: Opacity(
            opacity: isDragging ? 0.25 : 1.0,
            child: HexPiecePreview(
              cells: {for (final offset in piece.offsets) offset: color},
              maxHexSize: 12.0,
              padding: 2.0,
            ),
          ),
        ),
      ),
    );
  }
}
