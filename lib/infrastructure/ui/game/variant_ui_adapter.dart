import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/variant_hex_emblem.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Listener callback invoked whenever a running session's [GameViewState]
/// changes.
typedef GameSessionStateListener = void Function(GameViewState<Object?> state);

/// Variant-agnostic session controller contract consumed by the shared
/// [GameScreen] shell (`ADR-0008`).
abstract interface class IGameSessionController {
  GameViewState<Object?> get state;

  void addListener(GameSessionStateListener listener);

  void removeListener(GameSessionStateListener listener);

  /// Starts a fresh [GameSession] or resumes a [SavedSession] when [resume] is
  /// `true` (`UC-003`, `UC-003 A1`). [config] selects what to play, e.g. the
  /// **Level** picked in a level list; `null` lets the variant choose.
  Future<void> start({bool resume = false, IGameConfig? config});

  /// Restarts a fresh clean [GameSession] with refreshed [Progress] (`UC-004`).
  Future<void> playAgain();

  /// Reverts the most recent accepted move when supported by the active
  /// variant (`UC-005`).
  Future<void> undo();

  /// Replays the most recently undone move when supported by the active
  /// variant (`UC-006`).
  Future<void> redo();

  /// Enters **Continued Play** from a continuable victory when supported by
  /// the active variant (`ADR-0014`).
  Future<void> continuePlay();

  /// Explicitly discards any persisted [SavedSession] for this session's
  /// variant (e.g. leaving a continuable victory prompt via Home) (`ADR-0014`).
  Future<void> discardSavedSession();

  /// Starts the **Level** after the current one (`UC-011`); `false` when
  /// there is none or it cannot be loaded (`UC-011 A1`, `UC-011 E1`).
  Future<bool> startNextLevel();

  /// Re-reads elapsed play time so a HUD clock can advance between moves.
  void refreshElapsed();

  /// Pauses active play (`UC-007`, `UC-018`): elapsed time freezes and moves
  /// are refused until [resume]. A no-op when already paused or not playing.
  void pause();

  /// Resumes paused play (`UC-007`, `UC-018`).
  void resume();

  /// Releases the transient resolution lock (`isResolving`) after a variant UI
  /// completes its post-turn feedback window (`UC-004 A2`).
  void completeResolution();

  void dispose();
}

/// Infrastructure UI adapter binding a concrete variant's typed
/// [GameViewModel], localized copy, optional HUD accessory, and board/control
/// widgets to the shared [HomeScreen] and [GameScreen] shells (`ADR-0008`).
abstract class IVariantUiAdapter {
  const IVariantUiAdapter();

  /// Canonical `gameId` matching the registered domain [IGameVariant].
  String get gameId;

  /// Localized display title for this variant (`BR-G2`).
  String localizedTitle(AppLocalizations l10n);

  /// Localized short description for this variant (`BR-G2`).
  String localizedDescription(AppLocalizations l10n);

  /// Cold accent role used for this variant's icon container and mode pill on
  /// the Home menu. Defaults to [VariantAccentRole.neutral] so future variants
  /// render cleanly without modifying [HomeScreen].
  VariantAccentRole get menuAccentRole => VariantAccentRole.neutral;

  /// Builds the hexagonal emblem rendered inside this variant's Home card icon
  /// container. Defaults to a neutral outlined hexagon.
  Widget buildMenuEmblem(BuildContext context, Color color) => VariantHexEmblem(
    key: Key('variant_emblem_$gameId'),
    color: color,
    glyph: VariantHexEmblemGlyph.outline,
  );

  /// Creates a fresh variant-typed [IGameSessionController] wired from root
  /// Riverpod providers.
  IGameSessionController createController(WidgetRef ref);

  /// Builds a variant-typed [StartGameUseCase] wired with shared persistence
  /// ports and an [AudioGameObserver] (`ADR-0008`, `ADR-0010`).
  ///
  /// Set [persistSession] to `false` for level-based variants (`GameMode.levels`)
  /// that discard mid-play attempts instead of saving a [SavedSession]
  /// (`ADR-0011`).
  @protected
  StartGameUseCase<TCell, TMove, TState> createStartGameUseCase<
    TCell,
    TMove extends IMove,
    TState extends IGameState<TCell>
  >(WidgetRef ref, {bool persistSession = true}) {
    final audioService = ref.read(audioServiceProvider);
    final mapperRegistry = ref.read(soundEventMapperRegistryProvider);
    return StartGameUseCase<TCell, TMove, TState>(
      progressRepository: ref.read(progressRepositoryProvider),
      seedGenerator: ref.read(seedGeneratorProvider),
      savedSessionRepository: persistSession
          ? ref.read(savedSessionRepositoryProvider)
          : null,
      persistSessionUseCase: persistSession
          ? ref.read(persistSessionUseCaseProvider)
          : null,
      observerFactory: (gameId) => AudioGameObserver(
        gameId: gameId,
        audioService: audioService,
        mapperRegistry: mapperRegistry,
      ),
    );
  }

  /// Optional variant-specific localization for domain [Rejection]s.
  ///
  /// Returning `null` falls back to the variant-neutral copy in [GameScreen].
  String? localizeRejection(AppLocalizations l10n, Rejection rejection) => null;

  /// Optional variant-specific HUD accessory widget rendered inside the shared
  /// [GameScreen] HUD bar (e.g., active streak badge for Hexa Lines).
  Widget? buildHudAccessory(
    BuildContext context,
    IGameSessionController controller,
  ) => null;

  /// Builds the variant's interactive play area (board canvas + controls) for
  /// the current [state].
  ///
  /// When [actionBar] is provided by the shared [GameScreen] shell (containing
  /// Undo/Redo and Pause controls), the adapter renders it between the board
  /// and variant controls in portrait or above the controls in wide layouts.
  Widget buildPlayArea(
    BuildContext context,
    IGameSessionController controller,
    GameViewState<Object?> state, {
    Widget? actionBar,
  });
}
