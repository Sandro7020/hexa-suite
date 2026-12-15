import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/hud_metric_column.dart';
import 'package:hexa/infrastructure/ui/widgets/variant_hex_emblem.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'hexa_merge_direction_pad.dart';
import 'hexa_merge_input.dart';
import 'hexa_merge_motion.dart';
import 'variant_ui_adapter.dart';

/// Strongly-typed session controller bridging the generic [GameViewModel] for
/// `hexa_merge` to the shared [GameScreen] shell (`ADR-0008`).
final class HexaMergeSessionController implements IGameSessionController {
  final GameViewModel<Tile, Slide, MergeState<Tile>, HexaMergeBoardView>
  viewModel;
  final List<GameSessionStateListener> _listeners =
      <GameSessionStateListener>[];

  HexDirection? _pendingSlideDirection;
  HexDirection? _lastRejectedDirection;
  int _rejectionVersion = 0;

  HexaMergeSessionController({required this.viewModel}) {
    viewModel.addListener(_onViewModelStateChanged);
  }

  /// Direction of the most recently rejected [Slide] attempt, cleared on
  /// accepted moves, undo, start, or play again (`UC-004 A1`).
  HexDirection? get lastRejectedDirection => _lastRejectedDirection;

  /// Monotonically increasing counter incremented on each rejected [Slide],
  /// ensuring repeated blocked slides in the same direction each replay the
  /// directional rejection shake.
  int get rejectionVersion => _rejectionVersion;

  @override
  GameViewState<Object?> get state => viewModel.state;

  @override
  void addListener(GameSessionStateListener listener) {
    _listeners.add(listener);
  }

  @override
  void removeListener(GameSessionStateListener listener) {
    _listeners.remove(listener);
  }

  void _onViewModelStateChanged(GameViewState<HexaMergeBoardView> next) {
    if (next.lastRejection != null && _pendingSlideDirection != null) {
      _lastRejectedDirection = _pendingSlideDirection;
      _rejectionVersion++;
    } else if (next.lastRejection == null) {
      _lastRejectedDirection = null;
    }
    for (final listener in List<GameSessionStateListener>.of(_listeners)) {
      listener(next);
    }
  }

  @override
  Future<void> start({bool resume = false, IGameConfig? config}) async {
    _pendingSlideDirection = null;
    _lastRejectedDirection = null;
    await viewModel.start(resume: resume, config: config);
  }

  @override
  Future<void> playAgain() async {
    _pendingSlideDirection = null;
    _lastRejectedDirection = null;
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
    _pendingSlideDirection = null;
    _lastRejectedDirection = null;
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

  /// Submits a directional [Slide] move along [direction], recording the
  /// attempted direction uniformly for pad, swipe, and keyboard inputs so
  /// rejected slides trigger a directional shake (`UC-004 A1`).
  Future<void> submitSlide(HexDirection direction) async {
    final current = viewModel.state;
    if (current.isLoading ||
        current.isResolving ||
        current.isPaused ||
        current.status != GameStatus.playing) {
      return;
    }
    _pendingSlideDirection = direction;
    try {
      await viewModel.submitMove(Slide(direction));
    } finally {
      _pendingSlideDirection = null;
    }
  }

  @override
  void completeResolution() {
    viewModel.completeResolution();
  }

  @override
  void dispose() {
    viewModel.removeListener(_onViewModelStateChanged);
    _listeners.clear();
    viewModel.dispose();
  }
}

/// Registered [IVariantUiAdapter] for `hexa_merge` (`ADR-0008`).
///
/// Renders the shared pointy-top [HexBoardWidget] with numbered power-of-two
/// tiles styled by [HexaMergePalette], slide/merge/spawn resolution animations
/// coordinated with `isResolving`, directional rejection shake, and a compact
/// localized target tile HUD badge.
final class HexaMergeUiAdapter extends IVariantUiAdapter {
  static const double _wideBreakpoint = 680.0;

  /// Default duration of the slide/merge-pop/spawn resolution animation
  /// window (~180–220 ms, `UC-004 A2`).
  static const Duration defaultSlideAnimationDuration = Duration(
    milliseconds: 200,
  );

  /// Default duration of the directional nudge/shake feedback played when a
  /// blocked slide is rejected (`UC-004 A1`).
  static const Duration defaultShakeDuration = Duration(milliseconds: 180);

  final HexaMergeFactory _factory;
  final HexaMergePresenter _presenter;
  final Duration slideAnimationDuration;
  final Duration shakeDuration;

  HexaMergeUiAdapter({
    HexaMergeFactory? factory,
    this._presenter = const HexaMergePresenter(),
    this.slideAnimationDuration = defaultSlideAnimationDuration,
    this.shakeDuration = defaultShakeDuration,
  }) : _factory = factory ?? HexaMergeFactory();

  @override
  String get gameId => _factory.gameId;

  @override
  String localizedTitle(AppLocalizations l10n) => l10n.variantHexaMergeTitle;

  @override
  String localizedDescription(AppLocalizations l10n) =>
      l10n.variantHexaMergeDescription;

  @override
  VariantAccentRole get menuAccentRole => VariantAccentRole.blue;

  @override
  Widget buildMenuEmblem(BuildContext context, Color color) => VariantHexEmblem(
    key: Key('variant_emblem_$gameId'),
    color: color,
    glyph: VariantHexEmblemGlyph.numberTwo,
  );

  @override
  String? localizeRejection(AppLocalizations l10n, Rejection rejection) {
    if (rejection.code == Rejection.invalidMove.code) {
      return l10n.rejectionHexaMergeBlockedSlide;
    }
    return null;
  }

  @override
  Widget? buildHudAccessory(
    BuildContext context,
    IGameSessionController controller,
  ) {
    final boardView = controller.state.boardView;
    if (boardView is! HexaMergeBoardView) {
      return null;
    }
    return _TargetOrHighestHudMetric(
      targetValue: boardView.targetValue,
      isContinued: boardView.isContinued,
      highestTile: boardView.highestTile,
    );
  }

  @override
  IGameSessionController createController(WidgetRef ref) {
    final persistSessionUseCase = ref.read(persistSessionUseCaseProvider);
    final audioService = ref.read(audioServiceProvider);
    final startGameUseCase =
        createStartGameUseCase<Tile, Slide, MergeState<Tile>>(ref);
    final submitMoveUseCase = SubmitMoveUseCase<Tile, Slide, MergeState<Tile>>(
      recordGameResultUseCase: ref.read(recordGameResultUseCaseProvider),
      persistSessionUseCase: persistSessionUseCase,
    );
    final undoMoveUseCase = UndoMoveUseCase<Tile, Slide, MergeState<Tile>>(
      persistSessionUseCase: persistSessionUseCase,
    );
    final continueGameUseCase =
        ContinueGameUseCase<Tile, Slide, MergeState<Tile>>(
          persistSessionUseCase: persistSessionUseCase,
        );
    final viewModel =
        GameViewModel<Tile, Slide, MergeState<Tile>, HexaMergeBoardView>(
          gameId: _factory.gameId,
          factory: _factory,
          startGameUseCase: startGameUseCase,
          submitMoveUseCase: submitMoveUseCase,
          undoMoveUseCase: undoMoveUseCase,
          redoMoveUseCase: RedoMoveUseCase<Tile, Slide, MergeState<Tile>>(
            persistSessionUseCase: persistSessionUseCase,
          ),
          continueGameUseCase: continueGameUseCase,
          persistSessionUseCase: persistSessionUseCase,
          presenter: _presenter,
          audioService: audioService,
        );
    return HexaMergeSessionController(viewModel: viewModel);
  }

  @override
  Widget buildPlayArea(
    BuildContext context,
    IGameSessionController controller,
    GameViewState<Object?> state, {
    Widget? actionBar,
  }) {
    final boardView = state.boardView;
    if (boardView is! HexaMergeBoardView ||
        controller is! HexaMergeSessionController) {
      return const SizedBox.shrink();
    }

    return _HexaMergePlayArea(
      controller: controller,
      state: state,
      boardView: boardView,
      slideAnimationDuration: slideAnimationDuration,
      shakeDuration: shakeDuration,
      wideBreakpoint: _wideBreakpoint,
      actionBar: actionBar,
    );
  }
}

final class _HexaMergePlayArea extends ConsumerWidget {
  final HexaMergeSessionController controller;
  final GameViewState<Object?> state;
  final HexaMergeBoardView boardView;
  final Duration slideAnimationDuration;
  final Duration shakeDuration;
  final double wideBreakpoint;
  final Widget? actionBar;

  const _HexaMergePlayArea({
    required this.controller,
    required this.state,
    required this.boardView,
    required this.slideAnimationDuration,
    required this.shakeDuration,
    required this.wideBreakpoint,
    this.actionBar,
  });

  bool get _isInputLocked =>
      state.isResolving ||
      state.isLoading ||
      state.isPaused ||
      state.status != GameStatus.playing;

  bool get _canTriggerUndo =>
      state.supportsUndo && state.canUndo && !_isInputLocked;

  void _onDirectionSelected(HexDirection direction) {
    if (_isInputLocked) {
      return;
    }
    unawaited(controller.submitSlide(direction));
  }

  void _onUndoRequested() {
    if (!_canTriggerUndo) {
      return;
    }
    unawaited(controller.undo());
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return HexaMergeKeyboardHandler(
      slideEnabled: !_isInputLocked,
      undoEnabled: _canTriggerUndo,
      onSlide: _onDirectionSelected,
      onUndo: _onUndoRequested,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide =
              constraints.maxWidth > wideBreakpoint &&
              constraints.maxWidth > constraints.maxHeight;

          final boardSurface = HexaMergeSwipeDetector(
            enabled: !_isInputLocked,
            onSwipeDirection: _onDirectionSelected,
            child: HexaMergeAnimatedBoard(
              boardView: boardView,
              isResolving: state.isResolving,
              moveCount: state.moveCount,
              hasTurnFeedback: state.lastEvents.isNotEmpty,
              rejectedDirection: controller.lastRejectedDirection,
              rejectionVersion: controller.rejectionVersion,
              slideAnimationDuration: slideAnimationDuration,
              shakeDuration: shakeDuration,
              onResolutionComplete: controller.completeResolution,
            ),
          );
          final directionPad = HexaMergeDirectionPad(
            enabled: !_isInputLocked,
            onDirectionSelected: (direction) {
              unawaited(
                ref.read(audioServiceProvider).playSafely(SoundCue.uiTap),
              );
              _onDirectionSelected(direction);
            },
          );

          if (isWide) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 3, child: boardSurface),
                  const SizedBox(width: 20),
                  SizedBox(
                    width: 260,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (actionBar != null) ...[
                          actionBar!,
                          const SizedBox(height: 12),
                        ],
                        Expanded(child: Center(child: directionPad)),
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
                Expanded(child: boardSurface),
                if (actionBar != null) ...[
                  const SizedBox(height: 8),
                  actionBar!,
                ],
                const SizedBox(height: 10),
                SizedBox(height: 184, child: directionPad),
              ],
            ),
          );
        },
      ),
    );
  }
}

final class _TargetOrHighestHudMetric extends StatelessWidget {
  final int targetValue;
  final bool isContinued;
  final int highestTile;

  const _TargetOrHighestHudMetric({
    required this.targetValue,
    required this.isContinued,
    required this.highestTile,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final uiTokens = HexaUiTokens.of(context);
    final displayValue = isContinued ? highestTile : targetValue;

    return HudMetricColumn(
      key: const Key('hexa_merge_target_badge'),
      label: isContinued ? l10n.hudHighestTileLabel : l10n.hudTargetLabel,
      value: '$displayValue',
      valueColor: uiTokens.targetHighlight,
      crossAxisAlignment: CrossAxisAlignment.end,
      semanticsLabel: isContinued
          ? l10n.highestTileLabel(displayValue)
          : l10n.targetTileLabel(displayValue),
    );
  }
}
