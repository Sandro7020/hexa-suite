# Extensibility Guide — Adding a New Game Variant

HexaBlock Suite is built around **one generic hexagonal engine** (`lib/domain/engine/`), **one set of generic use cases** (`lib/application/`), **one generic gameplay ViewModel** (`GameViewModel`), and **one shared screen shell** (`HomeScreen` / `GameScreen`).

Adding a new game variant (such as `hexa_fit` or a future fourth variant, alongside existing `hexa_lines` and `hexa_merge`) is strictly additive across layers (`ADR-0002`, `ADR-0003`, `ADR-0007`, `ADR-0008`). You **never edit**:

- `lib/domain/engine/**` (`GameEngine`, `Board`, `IGameRules`, `GameEngineAssembler`, `GameVariantRegistry`)
- `lib/application/**` (`LoadHomeUseCase`, `LoadLevelListUseCase`, `FindLevelUseCase`, `LocateLevelUseCase`, `ListLevelNumbersUseCase`, `StartGameUseCase`, `SubmitMoveUseCase`, `UndoMoveUseCase`, `RedoMoveUseCase`, `ContinueGameUseCase`, `PersistSessionUseCase`, `RecordGameResultUseCase`, `RegisterUseCase`, `LoginUseCase`, `LogoutUseCase`, `RestoreAuthSessionUseCase`, `SyncProgressUseCase`, `GetLeaderboardUseCase`, `AuthenticatedUseCaseDecorator`, `GuestFallbackUseCaseDecorator`, `PostResultSyncDecorator`, `SyncCoordinator`, `SyncLevelCatalogUseCase`, `LevelCatalogSyncLoggingDecorator`, `LevelCatalogSyncCoordinator`, `SoundCue`, `AudioGameObserver`, `EngineSoundMapper`, `SoundEventMapperRegistry`)
- `lib/adapters/presentation/home_view_model.dart`, `level_list_view_model.dart`, `game_view_model.dart`, `leaderboard_view_model.dart`, `auth_view_model.dart`, `login_view_model.dart`, or `register_view_model.dart`
- `lib/adapters/persistence/progress_row_mapper.dart`, `profile_scoped_progress_repository.dart`, `auth_session_row_mapper.dart`, `saved_session_mapper.dart`, `session_state_codec_registry.dart`, `downloaded_level_row_mapper.dart`, or `leaderboard_cache_row_mapper.dart`
- `lib/adapters/levels/catalog_level_repository.dart`, `merged_level_catalog_repository.dart`, or `level_id_codec.dart`
- `lib/infrastructure/persistence/app_database.dart`, `sqlite_progress_repository.dart`, `sqlite_saved_session_repository.dart`, `sqlite_auth_session_repository.dart`, `sqlite_downloaded_level_store.dart`, or `sqlite_leaderboard_cache_repository.dart`
- `lib/infrastructure/network/http_auth_api_client.dart`, `http_progress_sync_api_client.dart`, `http_level_catalog_api_client.dart`, `http_leaderboard_api_client.dart`, or `connectivity_plus_monitor.dart`
- `lib/infrastructure/ui/home/home_screen.dart`, `lib/infrastructure/ui/levels/level_list_screen.dart`, `lib/infrastructure/ui/game/game_screen.dart`, `lib/infrastructure/ui/leaderboard/leaderboard_screen.dart`, `lib/infrastructure/ui/auth/login_screen.dart`, `lib/infrastructure/ui/auth/register_screen.dart`, or `lib/infrastructure/ui/l10n/variant_l10n.dart`

---

## Extensibility Architecture Diagram

![HexaBlock Suite Extensibility Architecture](diagrams/extensibility/extensibility-diagram.svg)

> Editable source: [`docs/diagrams/extensibility/extensibility-diagram.drawio`](diagrams/extensibility/extensibility-diagram.drawio) · Concise README overview: [`docs/diagrams/extensibility/extensibility-overview.drawio`](diagrams/extensibility/extensibility-overview.drawio) · Full class reference: [`docs/diagrams/class/class-diagram.drawio`](diagrams/class/class-diagram.drawio).
>
> The downloaded-level extension point (`IDownloadedLevelMapper`, `ADR-0013`) and the generic level sync it plugs into are drawn in [`docs/diagrams/level-catalog-sync/level-catalog-sync-diagram.puml`](diagrams/level-catalog-sync/level-catalog-sync-diagram.puml).

---

## Step-by-Step Checklist

### 1. Domain Layer (`lib/domain/variants/<variant>/`) — Pure Dart only

Create a self-contained folder under `lib/domain/variants/<variant>/` with zero Flutter, DB, or third-party imports (`ADR-0002`):

1. **Cell & Move types:** Define your immutable cell payload `TCell` (implementing `IMergeable<TCell>` only if the variant needs merge semantics) and `TMove extends IMove`.
2. **State & Events:** Define an immutable `TState implements IGameState<TCell>` and variant-specific `IDomainEvent`s (for example `LineCleared`, `TrayRefilled` in `hexa_lines`).
3. **Strategies (`IGameRules`, `IScoringPolicy`, optional `IPieceSource`, optional `IContinuableRules`):**
   - Implement `IGameRules<TCell, TMove, TState>` (`validate`, `apply`, `resolveStep`, `evaluate`).
   - Optionally implement `IContinuableRules<TState>` (`canContinue`, `continueAfterVictory`) if players may continue past `Victory` into **Continued Play** (`ADR-0014`). `GameEngineAssembler` then exposes `AssembledGame.continuable` (`IContinuable`) automatically, and `UndoableEngine` clears undo/redo history upon `continuePlay()`. Variants whose rules do not implement `IContinuableRules` remain strictly terminal on `Victory`.
   - Implement `IScoringPolicy<TState>` (`score`).
   - Reuse `SeededRandom` (`IRandomSource`) and `IPieceSource` injected by the assembler (`ADR-0007`); never call `Random()` or `DateTime.now()`.
4. **Abstract Factory (`IGameVariantFactory<TCell, TMove, TState>`):**
   - Expose canonical `gameId` and `GameMode` (`endless` or `levels`).
   - Implement `createRules`, `createScoring`, `createInitialState(cfg, {rng, pieceSource, progress})`, `createProgressModel`, optional `createPieceSource`, optional `extractMetrics(state)` (defaulting to an empty map), and optional capability hooks (`isTimed`, `createHistory()` returning `IUndoHistory<TState>?`) (`ADR-0006`, `ADR-0007`, `ADR-0014`).
   - Fresh sessions receive the player's stored `Progress` in `createInitialState(..., progress: progress)` (loaded by `StartGameUseCase` before assembly), allowing variants like `hexa_merge` to derive progressive goals from `Progress.metrics` while resumed `SavedSession`s restore their exact saved state unchanged.
   - Override `extractMetrics(TState state)` to emit variant-specific monotonic `Map<String, int>` metrics (e.g. `highest_tile` in `hexa_merge`); `SubmitMoveUseCase` / `RecordGameResultUseCase` forward them automatically on `Victory` and `GameOver`, and `Progress.merge()` retains the per-key `max()`.
   - Add a barrel export file `lib/domain/variants/<variant>/<variant>.dart`.
   - If the variant uses levels (e.g., Hexa Fit), never hardcode level definitions in the engine: levels live in the shared catalog document (see step 2.4 and `ADR-0011`).

### 2. Presentation & Persistence Adapters (`lib/adapters/`) — Pure Dart only

Isolate variant-specific state projection and pure-Dart interaction helpers behind `IVariantPresenter<TState, TBoardView>` (`ADR-0003`, `ADR-0008`), and isolate mid-session state serialization behind `ISessionStateCodec<TState>` (`ADR-0009`):

1. **Immutable Board View (`<Variant>BoardView`):**
   - Expose immutable snapshots of everything the variant UI needs (board coordinates, cell payloads, trays/pools/targets, and any event-derived UI cues such as `lastClearedCoords` in `HexaLinesBoardView` or `lastMovements` / `lastMergedCoords` / `lastSpawnedCoord` in `HexaMergeBoardView`).
   - Put pure-Dart preview/hit validation helpers (delegating directly to domain `Board` / `Piece` contracts) on `<Variant>BoardView` so Flutter widgets never duplicate game rules.
2. **Presenter (`<Variant>Presenter extends IVariantPresenter<TState, <Variant>BoardView>`):**
   - Implement `present(TState state, {List<IDomainEvent> lastEvents = const []})` to map domain state and turn events into `<Variant>BoardView`.
   - Override `hasResolutionFeedback(List<IDomainEvent> events)` when a turn's visual feedback window must lock `GameViewState.isResolving` until `completeResolution()` is called (`UC-004 A2`).
   - `GameViewModel` automatically derives `supportsUndo` / `canUndo` / `canRedo` / `canContinue` from the assembled engine and executes `undo()` / `redo()` / `continuePlay()` generically via `UndoMoveUseCase` / `RedoMoveUseCase` / `ContinueGameUseCase` whenever the domain factory returns a history from `createHistory()` or rules implementing `IContinuableRules` (`UC-005`, `UC-006`, `ADR-0014`). The shared `GameScreen` shows undo and redo buttons only when `supportsUndo`, and shows a primary "Keep going" button on the Victory overlay only when `canContinue` is `true`; whether redo is ever enabled is the history's `allowRedo` policy.
   - Export the presenter and board view from `lib/adapters/adapters.dart`.
3. **Optional Session State Codec (`lib/adapters/persistence/<variant>_session_state_codec.dart`):**
   - If the variant supports resuming mid-game `SavedSession`s, implement `ISessionStateCodec<TState>` (validating decoded fields and throwing `SavedSessionFormatException` on corrupt payloads) and export it from `lib/adapters/adapters.dart`.
   - `Progress`, per-level `LevelRecord`, and `Progress.metrics` (`progress_metrics`, SQLite schema v6, `ON DELETE CASCADE` to `progress`) persist automatically per **Profile** via `ProgressRowMapper` and migrate monotonically on guest-to-account sign-in even if no session state codec is registered yet (`SqliteSavedSessionRepository` safely no-ops for unregistered `gameId`s). `ProgressSyncMapper` omits `metrics` from REST sync payloads until the backend adds metric support (`ADR-0014`).
   - Level-based variants (`GameMode.levels`) have no `SavedSession` and need no codec: leaving a **Level** mid-play discards the attempt (`ADR-0011`).
4. **Level catalog section (level-based variants only, `ADR-0011`):**
   - Add a `"<gameId>": [ level, … ]` section to the single catalog document `assets/levels/levels.json` (`{ "schemaVersion": 1, "games": { … } }`). Every level has a unique `levelId` and `order`, plus the variant's own fields and a `solution` that only tests read.
   - Implement `ILevelMapper` in `lib/adapters/levels/<variant>_level_mapper.dart`, mapping one entry into the variant's `LevelConfig` (with its `ILevelGoals`) and throwing `FormatException` for invalid entries. `CatalogLevelRepository` (the generic `ILevelCatalogRepository`) then lists levels sorted by `order` and skips invalid or duplicate entries without blocking the rest (`UC-002 E1`).
   - If the variant's star rule needs per-level goals synchronously, expose them through a domain port backed by `CatalogLevelRepository.cachedGoals` (see `CatalogFitLevelCatalog`).
   - Add an integration test that loads the real document and replays every stored `solution` through the real engine until `won` (see `test/integration/bundled_fit_levels_test.dart`).
   - **Downloaded levels (`ADR-0013`):** to receive levels published on the backend (`GET /api/v1/levels?gameId=<gameId>`), implement `IDownloadedLevelMapper` in `lib/adapters/levels/<variant>_downloaded_level_mapper.dart` and register it (step 3.4). That is the only code a new level-based variant adds. Its `gameId` names the variant, and `map(DownloadedLevel)` turns the server `config` into the variant's `LevelConfig` (with its `ILevelGoals`), deriving `levelId` with `LevelIdCodec.formatLevelId(gameId, levelNumber)` and throwing `FormatException` for invalid configs, so the sync skips that level. See `HexaFitDownloadedLevelMapper`. Everything else is reused as is: `SyncLevelCatalogUseCase` (fetch, `ETag` / `304`, per-level validation, cache replacement), `LevelCatalogSyncLoggingDecorator`, `LevelCatalogSyncCoordinator` and its start / resume / reconnect triggers, the SQLite cache (`downloaded_levels`, `level_catalog_sync`), and `MergedLevelCatalogRepository`, which overlays the **Bundled Level**s by **Level Number** and offers only the contiguous run from 1. Add a mapper test next to `test/adapters/levels/hexa_fit_downloaded_level_mapper_test.dart`.
   - The level list is generic and needs no per-variant code: `HomeScreen` routes every `GameMode.levels` variant to `LevelListScreen` (never by `gameId`), `LoadLevelListUseCase` derives each **Level Status** (`Locked` / `Available` / `Completed`) and the stars from **Progress** and `order`, and `LoadHomeUseCase` puts a `LevelProgressSummary` ("Levels 4/15 · ★ 10/45") on the Home card instead of a best score and resume prompt. `LevelListViewModel.selectLevel` (via `FindLevelUseCase`, owned by `levelListControllerProvider(gameId)`) returns `PlayableLevel` (carrying the level's `IGameConfig`), `LockedLevel` or `UnavailableLevel`; levels are numbered by their catalog `order`, never renumbered (BR-002-3).
5. **Optional Sound Cues & Event Mapper (`lib/adapters/audio/`) — (`ADR-0010`):**
   - Declare variant-specific `SoundCue` constants (e.g., `static const SoundCue myCue = SoundCue('<variant>.my_cue')`) in `lib/adapters/audio/<variant>_sound_cues.dart` without modifying `SoundCue` in `lib/application/audio/sound_cue.dart`.
   - Implement `ISoundEventMapper` (`List<SoundCue> map(List<IDomainEvent> events)`) in `lib/adapters/audio/<variant>_sound_mapper.dart` and export it from `lib/adapters/adapters.dart`. `AudioGameObserver` automatically coalesces all domain events emitted synchronously in a single turn tick into one batch before invoking your mapper.
   - `EngineSoundMapper` already handles `MoveUndone` (`SoundCue.undo`), `MoveRedone` (`SoundCue.redo`), `Victory` (`SoundCue.victory`), and `GameOver` (`SoundCue.gameOver`) while keeping `MovePlayed` silent, and `GameViewModel` plays `SoundCue.invalidMove` on any domain `Rejection`. Variants without a registered `ISoundEventMapper` degrade silently.

### 3. Infrastructure UI, Localization & DI (`lib/infrastructure/` & `lib/l10n/`)

Bind the typed domain factory and pure-Dart presenter to the shared Flutter shell (`ADR-0008`):

1. **Localization (`lib/l10n/app_en.arb` & `lib/l10n/app_es.arb`):**
   - Add English and Spanish strings for the variant's title, description, rejection messages, and any variant-specific HUD/control labels.
   - Run `flutter gen-l10n` to regenerate `AppLocalizations`.
2. **UI Adapter (`lib/infrastructure/ui/game/<variant>_ui_adapter.dart`):**
   - Implement an `IGameSessionController` (including `start`, `playAgain`, `undo`, `redo`, `continuePlay`, `discardSavedSession`, `startNextLevel`, `refreshElapsed`, `pause`, `resume`, and `completeResolution`) wrapping `GameViewModel<TCell, TMove, TState, <Variant>BoardView>` (reading only immutable `viewModel.state`—never reaching into the underlying engine).
   - Extend `IVariantUiAdapter`:
     - `gameId` — matches the domain factory's canonical `gameId`.
     - `localizedTitle(AppLocalizations l10n)` and `localizedDescription(AppLocalizations l10n)` — consumed automatically by `HomeScreen`, `GameScreen`, and `localizedVariantCopy(...)` with zero `switch (gameId)` statements.
     - `createController(WidgetRef ref)` — wires `StartGameUseCase` (passing `observerFactory` with `AudioGameObserver` using `audioServiceProvider` and `soundEventMapperRegistryProvider`), `SubmitMoveUseCase`, `UndoMoveUseCase`, `RedoMoveUseCase`, optional `ContinueGameUseCase`, `GameViewModel` (with `audioService`), and `<Variant>Presenter` from root Riverpod providers.
     - `buildPlayArea(BuildContext context, IGameSessionController controller, GameViewState<Object?> state)` — mounts the shared `HexBoardWidget` (`ADR-0005`, supporting optional `cellLabels` / `cellLabelColors` for numeric/symbolic tile variants like Hexa Merge) and variant-specific controls/gestures.
     - Optional `localizeRejection(AppLocalizations l10n, Rejection rejection)` — returns variant-specific localized copy for domain `Rejection`s (e.g., Hexa Lines piece placement vs. Hexa Merge blocked slide); defaults to `null` so `GameScreen` falls back to variant-neutral copy.
     - Optional `buildHudAccessory(BuildContext context, IGameSessionController controller)` — returns an optional variant HUD badge (e.g., Hexa Lines `Streak` badge or Hexa Merge `Target` tile badge) rendered inside the shared `GameScreen` HUD bar; defaults to `null`.
   - `IGameSessionController.start({resume, config})` receives the `IGameConfig` to play: `null` for endless variants, the selected `PlayableLevel.config` for level-based ones (`HomeScreen` opens `GameScreen(gameId, config)` from `LevelListScreen`, never by `gameId`). `GameViewModel.playAgain()` replays the started config, so retrying a **Level** restarts that level.
   - Timed variants (`isTimed`) must pass an `IClock` to `GameViewModel.start`; read it from `clockProvider` (`StopwatchClock` in production, a manual clock in tests).
   - Level-based variants pass no `PersistSessionUseCase` / `ISavedSessionRepository`, so leaving a **Level** mid-play discards the attempt (see `HexaFitUiAdapter`).
   - Level HUD and victory screen (`UC-010`, `UC-011`) are generic. Pass `locateLevelUseCase` (`locateLevelUseCaseProvider`) and `findLevelUseCase` (`findLevelUseCaseProvider`) to `GameViewModel`, and it fills `GameViewState.level` (`GameLevelView`) when the started config is a `LevelConfig`: level number and next level come from the catalog via `LocateLevelUseCase`, and **Par** comes from the level's goals when they implement the domain capability `IParGoals` (`parMoves`, `parTime`). `GameScreen` then shows level / time / moves against **Par** (warning color once exceeded, clock refreshed every second through `refreshElapsed`) instead of score / best, and the result overlay shows stars, time and moves against **Par**, a new-record badge, and Next level / Retry / Levels. Stars and the badge come from `RecordGameResultOutput.levelRecord` / `isNewLevelRecord`, i.e. from the variant's own `IProgressModel` and star rule. Endless sessions keep `level == null` and the unchanged score HUD and overlay.
   - `GameScreen` automatically shows or hides the AppBar Undo control based on `GameViewState.supportsUndo` / `canUndo` and delegates taps to `IGameSessionController.undo()`.
   - Pause is generic (`UC-007`): `GameViewModel.pause()` / `resume()` delegate to the engine (which freezes `ITimed` elapsed time) and expose `GameViewState.isPaused`. `GameScreen` shows the AppBar Pause control only during active play, hides the play area behind a Resume / Exit menu while paused, and auto-pauses on app background. Variants need no pause code; the play area is kept mounted (hidden) so its widget state survives Resume.
3. **Offline Audio Assets (`assets/audio/` & `tool/generate_audio_assets.py`):**
   - Add deterministic `.wav` asset generators to `tool/generate_audio_assets.py` and run it to write bundled files under `assets/audio/`.
   - Register each new `SoundCue -> 'audio/<file>.wav'` mapping in `soundAssetRegistryProvider` (`SoundAssetRegistry`). Unregistered cues degrade silently without throwing.
4. **Composition-Root Registration (`lib/infrastructure/di/providers.dart`):**
   - Register `<Variant>Factory()` in `gameVariantRegistryProvider`.
   - For level-based variants, add `const <Variant>LevelMapper()` to the mappers of `catalogLevelRepositoryProvider`; the bundled document is read through `ILevelDocumentSource` (`BundledLevelDocumentSource`, overridable in tests via `levelDocumentSourceProvider`).
   - For level-based variants synced from the backend, add `const <Variant>DownloadedLevelMapper()` to `downloadedLevelMappersProvider`. The level sync and the merged catalog pick up its `gameId` automatically.
   - Register `<Variant>UiAdapter()` in `variantUiRegistryProvider`.
   - If the variant implements `ISessionStateCodec<TState>`, register `const <Variant>SessionStateCodec()` in `sessionStateCodecRegistryProvider`.
   - If the variant implements `ISoundEventMapper`, register `<Variant>SoundMapper()` by `gameId` in `soundEventMapperRegistryProvider` (`SoundEventMapperRegistry`).

Once registered in those providers, the variant automatically appears on `HomeScreen` and gets its own tab on `LeaderboardScreen` (plus a per-level selector when `GameMode.levels`, via `GetLeaderboardUseCase` and `ListLevelNumbersUseCase`), persists `Progress` / `LevelRecord`s and resumable `SavedSession`s in SQLite (`ADR-0009`), participates in progress/resume/undo flows (`LoadHomeUseCase`, `PersistSessionUseCase`, `RecordGameResultUseCase`, `UndoMoveUseCase`, `RedoMoveUseCase`), syncs its `Progress` monotonically by canonical `gameId` across every `UC-016` background trigger (`SyncProgressUseCase`, `PostResultSyncDecorator`, `SyncCoordinator`, `ADR-0012`), downloads its **Level Catalog** in the background for guests and signed-in players when it registers a downloaded-level mapper (`SyncLevelCatalogUseCase`, `LevelCatalogSyncCoordinator`, `ADR-0013`), and launches into the shared `GameScreen` shell.

---

## Verification Checklist

Before opening a PR for a new variant, verify:

1. `python3 tool/check_architecture.py` passes (pure `domain/`, `application/`, and `adapters/` import boundaries, determinism guards, and test naming conventions).
2. `git diff <base>...HEAD -- lib/domain/engine/ lib/application/` shows **zero edits** to the generic engine and use cases (including the level sync).
3. Domain tests (`test/domain/variants/<variant>/`), presenter/ViewModel tests (`test/adapters/presentation/`), and widget tests (`test/widget/`, using `GameRobot` and in-memory fakes) all pass under `dart test` and `flutter test`.
4. `flutter analyze --fatal-infos` reports zero issues.
