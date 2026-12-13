# HexaBlock Suite Architecture — Frontend (Flutter)

> Explains **how the client interacts with the backend**, **which class lives in which layer**, and **how components collaborate** across every real flow in the app (startup, authentication, gameplay & undo/pause, monotonic progress sync, background level catalog sync, and global leaderboard). Written by auditing the current codebase in `lib/` — every class and path listed here exists today.

---

## 1. Overview

Two independent repositories, one shared HTTP/JSON contract between them:

```text
hexablock-game (this repo, Flutter/Dart)  <──HTTP/JSON──>  hexablock-backend (NestJS/PostgreSQL)
```

- **The backend owns:** user accounts (`Account`), JWT authentication, authoritative cloud progress storage (`gameId`-scoped), global leaderboards (endless and per-level), and the remote catalog of published levels.
- **The frontend owns:** the entire variant-agnostic hexagonal puzzle engine (`HexBoard<TCell>`, `GameEngine<TCell, TMove, TState>`, rules, scoring, deterministic RNG, undo/redo, pause — the backend never simulates gameplay), 15 bundled validated Hexa Fit levels (`assets/levels/levels.json`), offline-first local SQLite v5 persistence with per-`Profile` isolation (plus volatile in-memory Web fallback), procedural offline SFX audio, and all sync/cache orchestration.
- **Level catalog contracts:**
  - **Bundled catalog** (`assets/levels/levels.json`, [`ADR-0011`](adr/0011-level-catalog-schema-and-generic-level-list.md)): single per-`gameId` JSON document `{ "schemaVersion": 1, "games": { "hexa_fit": [ ... ] } }`, parsed generically by `CatalogLevelRepository` via per-variant `ILevelMapper` strategies (`HexaFitLevelMapper`).
  - **Downloaded levels** (`GET /api/v1/levels?gameId={gameId}`, [`ADR-0013`](adr/0013-downloaded-levels-merge-and-offline-cache.md)): bare JSON array of `{ gameId, levelNumber, difficulty, version, config }` with weak `ETag` / `304 Not Modified` support. The backend treats `config` as structured level data; the client validates and maps it per variant through `IDownloadedLevelMapper` (`HexaFitDownloadedLevelMapper`) and merges it with bundled levels by `Level Number`.

The frontend follows **4-layer Clean Architecture** + **Flutter-free MVVM** ([`ADR-0003`](adr/0003-presentation-mvvm.md)), with **Riverpod 3** in `lib/infrastructure/di/providers.dart` as the single composition root.

---

## 2. The 4 Layers — Real Class Inventory

```text
infrastructure  ──►  adapters  ──►  application  ──►  domain
(Flutter, DI,        (Pure-Dart     (Generic Use       (Pure-Dart Engine,
 SQLite, HTTP,        ViewModels,    Cases, Ports,      Hex Topology &
 Audio)               Mappers)       AOP, Sync)         3 Variants)
```

Dependencies point strictly inward and are verified automatically on every PR by [`tool/check_architecture.py`](../tool/check_architecture.py):

- **`domain/`** imports only Dart core (`dart:core`, `dart:collection`, `dart:math`) and `lib/domain/`. Zero Flutter, DB, HTTP, `Random()`, or `DateTime.now()` ([`ADR-0002`](adr/0002-domain-purity.md)).
- **`application/`** imports only `domain/` and `application/`. Zero Flutter, Riverpod, SQLite, HTTP, or `adapters/`/`infrastructure/`.
- **`adapters/`** imports only `domain/`, `application/`, and `adapters/`. Zero `package:flutter`, `flutter_riverpod`, `dart:ui`, `sqflite`, `http`, or `infrastructure/`.
- **`infrastructure/`** implements the outbound ports, hosts Flutter screens/widgets, and wires all four layers together inside the composition root [`lib/infrastructure/di/providers.dart`](../lib/infrastructure/di/providers.dart).

![HexaBlock Suite Clean Architecture Layers](diagrams/clean-architecture/clean-architecture-diagram.svg)

> Editable source: [`docs/diagrams/clean-architecture/clean-architecture-diagram.drawio`](diagrams/clean-architecture/clean-architecture-diagram.drawio).

### 2.1 Domain (`lib/domain/`) — Generic Engine & 3 Variants (Pure Dart)

| Package | Key Classes | Role |
|---|---|---|
| `topology/` | `Coord`, `HexDirection`, `Line`, `IBoardTopology`, `HexTopology`, `IBoardShape`, `HexagonShape`, `CustomShape`, `IPrototype<T>`, `Board<TCell>`, `HexBoard<TCell>`, `Piece<TCell>` | Immutable pointy-top axial hexagonal grid (`+r` down, 60° CW rotation, neighbor & 3-axis line iteration) shared by every variant ([`ADR-0005`](adr/0005-hex-axial-coordinate-convention.md)). |
| `engine/core/` | `GameEngine<TCell, TMove, TState>`, `IGameEnginePort`, `IGameState<TCell>`, `GameSession<TState>`, `GameSnapshot<TState>`, `IMove`, `IMergeable<T>`, `IDomainEvent`, `Score`, `Rejection`, `ValidationResult`, `Transition<TState>`, `TurnResult<TState>`, `GameStatus` | Variant-agnostic turn pipeline (`validate → apply → resolveStep loop (≤100) → score → evaluate → publish`), atomic rollback, and snapshot restoration. |
| `engine/phases/` | `IGamePhase`, `PlayingPhase`, `ResolvingPhase`, `PausedPhase`, `VictoryPhase`, `GameOverPhase` | State pattern governing legal engine actions, deferred pause during resolution, and terminal locks. |
| `engine/rules/` | `IMoveValidator`, `IMoveApplier`, `IResolver`, `IOutcomeEvaluator`, `IGameRules`, `IScoringPolicy`, `RulesDecorator`, `TimedRulesDecorator`, `BonusMultiplierDecorator` | Segregated gameplay/scoring Strategy contracts and domain capability decorators. |
| `engine/capabilities/` | `IUndoable`, `ITimed`, `IRandomSeeded`, `IClock`, `IUndoHistory<TState>`, `BoundedUndoHistory<TState>`, `MoveCommand<TState>`, `UndoableEngine`, `TimedEngine` | ISP-segregated optional capabilities wired by `GameEngineAssembler` ([`ADR-0006`](adr/0006-engine-capability-decorators.md)). |
| `engine/random/` | `IRandomSource`, `SeededRandom`, `RandomSnapshot`, `IPieceSource<TPiece>`, `RandomPieceSource<TPiece>`, `FixedPieceSource<TPiece>` | Deterministic web-safe Mulberry32 PRNG and swappable piece sources ([`ADR-0007`](adr/0007-factory-rng-and-piece-source-wiring.md)). |
| `engine/events/` | `IEventPublisher`, `EventPublisher`, `IGameObserver`, `MovePlayed`, `MoveUndone`, `MoveRedone`, `Victory`, `GameOver` | Observer event bus decoupling turn execution from SFX and UI listeners. |
| `engine/progress/` | `Progress`, `LevelRecord`, `GameResult`, `IProgressModel`, `HighScoreProgress`, `LevelStarsProgress`, `IStarRule`, `IParGoals` | Monotonic progression (`Progress.merge` never degrades records) and star/par rating contracts. |
| `engine/factory/` | `IGameVariant`, `GameMode`, `IGameConfig`, `EndlessConfig`, `LevelConfig<TCell>`, `IGameVariantFactory`, `AssembledGame`, `GameEngineAssembler`, `GameVariantRegistry` | Abstract Factory + Builder assembly and Open/Closed variant registration. |
| `variants/hexa_lines/` | `HexColor`, `LinesMove` (`PlacePiece` \| `RotatePiece`), `LinesState`, `HexaLinesRules`, `HexaLinesScoringPolicy`, `HexaLinesFactory`, `defaultHexaLinesCatalog`, `PiecePlaced` / `PieceRotated` / `LineCleared` / `TrayRefilled` | Endless 3-axis line clearing on radius-4 hexagon (61 cells), 3-slot rotatable tray, no undo. |
| `variants/hexa_fit/` | `PieceId`, `FitMove` (`FitPlacePiece` \| `FitRemovePiece` \| `FitRotatePiece`), `FitState`, `HexaFitRules`, `HexaFitScoringPolicy`, `FitParStarRule`, `IFitLevelCatalog`, `HexaFitFactory`, `FitPiecePlaced` / `FitPieceRemoved` / `FitPieceRotated` | Exact-fit level puzzles on `CustomShape`, unlimited undo/redo, timed Par stars (1–3 ★). |
| `variants/hexa_merge/` | `Tile` (`implements IMergeable<Tile>`), `Slide`, `MergeState<TCell>`, `HexaMergeRules<TCell extends IMergeable<TCell>>`, `HexaMergeScoringPolicy`, `HexaMergeFactory`, `TilesSlid` / `TileMerged` / `TileSpawned` | Bounded-generic 6-direction slide & merge on radius-2 hexagon (19 cells), target `2048`, 1-step undo/redo. |

### 2.2 Application (`lib/application/`) — Generic Use Cases, Ports, Sync & AOP

| Subfolder | Contents |
|---|---|
| `use_cases/` | **Uniform contract:** `IUseCase<TInput, TOutput>`, `NoParams`. **Gameplay:** `StartGameUseCase`, `RunningGame`, `SubmitMoveUseCase`, `UndoMoveUseCase`, `RedoMoveUseCase`, `PersistSessionUseCase`, `RecordGameResultUseCase`. **Navigation & levels:** `LoadHomeUseCase`, `LoadLevelListUseCase`, `FindLevelUseCase`, `LocateLevelUseCase`, `ListLevelNumbersUseCase`. **Preferences:** `LoadPreferencesUseCase`, `UpdatePreferencesUseCase`. **Auth:** `RegisterUseCase`, `LoginUseCase`, `LogoutUseCase`, `RestoreAuthSessionUseCase`. **Cloud sync & leaderboard:** `SyncProgressUseCase`, `SyncLevelCatalogUseCase`, `GetLeaderboardUseCase`. **AOP decorators:** `AuthenticatedUseCaseDecorator`, `GuestFallbackUseCaseDecorator`. |
| `ports/` | 17 pure-Dart outbound interfaces: `IProgressRepository`, `IProfileProgressStore`, `ISavedSessionRepository`, `ILevelCatalogRepository`, `IDownloadedLevelStore`, `IDownloadedLevelMapper`, `IPreferencesRepository`, `IAuthSessionRepository`, `IAuthApiClient`, `IProgressSyncApiClient`, `ILevelCatalogApiClient`, `ILeaderboardApiClient`, `ILeaderboardCacheRepository`, `IConnectivityMonitor`, `IAudioService`, `ISeedGenerator`, `ILogger`. |
| `auth/` | `Account`, `AccountRole`, `AuthSession`, `ProfileIds` (`'guest'`), `CredentialValidator`, `GuestProgressMigrator`, and sealed `AuthSyncException` hierarchy (`InvalidCredentialsException`, `DuplicateAccountException`, `SessionExpiredException`, `NetworkUnavailableException`, `ApiValidationException`). |
| `sync/` | `SyncCoordinator` (single-flight progress sync + connectivity observer), `PostResultSyncDecorator` (AOP trigger after terminal result), `LevelCatalogSyncCoordinator` (guest-friendly background level catalog sync), `LevelCatalogSyncLoggingDecorator` (AOP logger). |
| `leaderboard/` | `Leaderboard`, `LeaderboardEntry`, `LeaderboardQuery` (`requireFetchedAt()`, `asGuestView()`, `asStale()`). |
| `audio/` | `SoundCue`, `AudioGameObserver` (microtask-coalesced `IGameObserver`), `EngineSoundMapper`, `ISoundEventMapper`, `SoundEventMapperRegistry`. |
| `preferences/` | `AppPreferences`, `ThemePreference`, `LocalePreference`. |

### 2.3 Adapters (`lib/adapters/`) — Pure-Dart ViewModels, Presenters, Mappers & Codecs

| Subfolder | Contents |
|---|---|
| `presentation/` | 8 Flutter-free ViewModels + immutable states: `GameViewModel`/`GameViewState`, `HomeViewModel`/`HomeViewState`, `LevelListViewModel`/`LevelListViewState`, `SettingsViewModel`/`SettingsViewState`, `AuthViewModel`/`AuthViewState`, `LoginViewModel`/`LoginViewState`, `RegisterViewModel`/`RegisterViewState`, `LeaderboardViewModel`/`LeaderboardViewState`. Plus `IVariantPresenter<TState, TBoardView>` and `HexaLinesPresenter`, `HexaFitPresenter`, `HexaMergePresenter`. |
| `persistence/` | `PersistenceSchema` (SQLite schema v5 constants & table names), `ProgressDto`, `LevelRecordDto`, `ProgressMapper`, `ProgressRowMapper`, `PreferencesRowMapper`, `AuthSessionRowMapper`, `DownloadedLevelRowMapper`, `LeaderboardCacheRowMapper`, `ProfileScopedProgressRepository`, `SavedSessionMapper`, `SavedSessionFormatException`, `HexBoardJsonCodec`, `ISessionStateCodec<TState>`, `SessionStateCodecRegistry`, `HexaLinesSessionStateCodec`, `HexaMergeSessionStateCodec`. |
| `levels/` | `ILevelDocumentSource`, `ILevelMapper`, `ILevelGoalsLookup`, `LevelIdCodec` (`hexa_fit_01` ↔ `levelNumber: 1`), `CatalogLevelRepository`, `MergedLevelCatalogRepository` (Composite merging bundled + downloaded levels by `Level Number`), `HexaFitLevelMapper`, `HexaFitDownloadedLevelMapper`, `CatalogFitLevelCatalog`, `InMemoryFitLevelCatalog`. |
| `network/` | `AccountDto`, `AuthResponseDto`, `LoginRequestDto`, `RegisterRequestDto`, `AuthApiErrorMapper` / `AuthSyncErrorMapper` / `ProgressSyncErrorMapper`, `ProgressListResponseDto`, `ProgressSyncMapper`, `LevelCatalogResponseMapper`, `LeaderboardMapper`, `LeaderboardErrorMapper`, `JsonObjectHelper`. |
| `audio/` | `HexaLinesSoundCues`/`HexaLinesSoundMapper`, `HexaFitSoundCues`/`HexaFitSoundMapper`, `HexaMergeSoundCues`/`HexaMergeSoundMapper`. |

### 2.4 Infrastructure (`lib/infrastructure/`) — Drivers, Flutter UI & Composition Root

| Port (`application/` / `domain/` / `adapters/`) | Concrete Implementation(s) |
|---|---|
| `IAuthApiClient` | `HttpAuthApiClient` (when `API_BASE_URL` is valid HTTP/S) · `UnconfiguredAuthApiClient` (offline stub) |
| `IProgressSyncApiClient` | `HttpProgressSyncApiClient` · `UnconfiguredProgressSyncApiClient` |
| `ILevelCatalogApiClient` | `HttpLevelCatalogApiClient` · `UnconfiguredLevelCatalogApiClient` |
| `ILeaderboardApiClient` | `HttpLeaderboardApiClient` · `UnconfiguredLeaderboardApiClient` |
| `IConnectivityMonitor` | `ConnectivityPlusMonitor` (Android & Web) · `ManualConnectivityMonitor` (other platforms/tests) |
| `IProfileProgressStore` / `IProgressRepository` | `SqliteProgressRepository` (via `AppDatabase` SQLite v5 WAL) · `InMemoryProgressRepository` (`kIsWeb`), wrapped in `ProfileScopedProgressRepository` |
| `ISavedSessionRepository` | `SqliteSavedSessionRepository` · `InMemorySavedSessionRepository` (`kIsWeb`) |
| `IAuthSessionRepository` | `SqliteAuthSessionRepository` · `InMemoryAuthSessionRepository` (`kIsWeb`) |
| `IPreferencesRepository` | `SqlitePreferencesRepository` · `InMemoryPreferencesRepository` (`kIsWeb`) |
| `IDownloadedLevelStore` | `SqliteDownloadedLevelStore` · `InMemoryDownloadedLevelStore` (`kIsWeb`) |
| `ILeaderboardCacheRepository` | `SqliteLeaderboardCacheRepository` · `InMemoryLeaderboardCacheRepository` (`kIsWeb`) |
| `ILevelDocumentSource` | `BundledLevelDocumentSource` (loads `assets/levels/levels.json`) |
| `IAudioService` | `AudioplayersAudioService` (asset-keyed LRU pool + `SoundAssetRegistry`) |
| `ILogger` | `DeveloperLogger` (`dart:developer`) |
| `ISeedGenerator` / `IClock` | `SystemSeedGenerator` · `StopwatchClock` |

**Flutter UI (`lib/infrastructure/ui/`)** — Thin views subscribing to Riverpod `Notifier`s (`AuthNotifier`, `LoginNotifier`, `RegisterNotifier`, `SettingsNotifier`, `HomeNotifier`, `LeaderboardNotifier`, `LevelListNotifier`):
- **Screens:** `TitleScreen` / `HomeEntryScreen`, `HomeScreen`, `LevelListScreen`, `GameScreen`, `LeaderboardScreen`, `SettingsScreen`, `LoginScreen`, `RegisterScreen`.
- **Variant UI Adapters (`ui/game/`):** `IVariantUiAdapter`, `IGameSessionController`, `VariantUiRegistry`, `HexaLinesUiAdapter`, `HexaFitUiAdapter`, `HexaMergeUiAdapter` (plus `HexaMergeBoardSurface`, `HexaMergeDirectionPad`, `HexaMergeInput`, `HexaMergeMotion`).
- **Shared Widgets (`ui/widgets/`):** `HexBoardWidget`, `HexPiecePreview`, `HexGeometry`, `HexPaintHelpers`, `HexaAppBar`, `GameModalCard`, `HudMetricColumn`, `AnimatedScoreMetric`, `AnimatedStreakMetric`, `ScoreCarouselFrame`, `PieceRotateBar`, `ConnectionStatusPill`, `SessionExpiredBanner`, `RoundedChromeIconButton`, `VariantHexEmblem`.
- **Theme & l10n:** `AppTheme` (`HexaPalette`, `HexaMergePalette`, `HexaUiTokens`), `lib/l10n/app_{en,es}.arb`, `MainApp` (`lib/infrastructure/app.dart`).

**Composition Root (`lib/infrastructure/di/providers.dart`)** — The sole file importing all four layers. Wires every port, registry (`gameVariantRegistryProvider`, `variantUiRegistryProvider`, `sessionStateCodecRegistryProvider`, `soundEventMapperRegistryProvider`, `soundAssetRegistryProvider`, `downloadedLevelMappersProvider`), AOP decorator stack, sync coordinator, and Riverpod notifier.

---

## 3. How the Frontend Interacts with the Backend

### 3.1 Outbound API Ports

Instead of one monolithic client, outbound network communication is segregated by responsibility across four pure-Dart ports in `lib/application/ports/` (ISP):

| Port & Method | HTTP Endpoint | Auth | Notes |
|---|---|---|---|
| `IAuthApiClient.register` | `POST /api/v1/auth/register` | Public | Creates account; returns JWT + `expiresInSeconds` + `user`. `409` → `DuplicateAccountException`. |
| `IAuthApiClient.login` | `POST /api/v1/auth/login` | Public | Authenticates by username/email + password. `401` → `InvalidCredentialsException`. |
| `IAuthApiClient.logout` | `POST /api/v1/auth/logout` | JWT | Best-effort stateless acknowledgement (`200`/`204`); failures never block local sign-out. |
| `IProgressSyncApiClient.fetchProgress` | `GET /api/v1/progress` | JWT | Returns `Map<String, Progress>` keyed by canonical `gameId`. |
| `IProgressSyncApiClient.upsertProgress` | `PUT /api/v1/progress/{gameId}` | JWT | Idempotent monotonic upsert (`gameId` in URL path, `levelRecords` array for level variants). |
| `ILevelCatalogApiClient.fetchCatalog` | `GET /api/v1/levels?gameId={gameId}` | Public | Bare JSON array; sends `If-None-Match: <ETag>`. `304` → `LevelCatalogNotModified`. Unreadable individual entries become `RejectedLevelEntry`s without failing valid siblings. |
| `ILeaderboardApiClient.fetchLeaderboard` | `GET /api/v1/leaderboard?gameId={id}&levelNumber={n}&limit=50` | Optional JWT | Top-50 entries + `currentPlayer` (`null` for Guests). `levelNumber` omitted for endless variants. |

### 3.2 HTTP Adapters & Offline-First Gating

Every HTTP adapter lives in `lib/infrastructure/network/` and is **pure Dart** (zero `package:flutter` imports) so contract tests in [`test/contracts/`](../test/contracts/) execute directly under `dart test`:

1. **Compile-time gating (`api_config.dart`):** `API_BASE_URL` is read via `String.fromEnvironment('API_BASE_URL')` and normalized by `parseApiBaseUrl`.
2. **Offline stubs (`_apiClientOrUnconfigured` in `providers.dart`):** When `API_BASE_URL` is empty or invalid, DI injects `Unconfigured{Auth,ProgressSync,LevelCatalog,Leaderboard}ApiClient` instead of `Http*ApiClient`, so offline/guest gameplay works with zero network calls.
3. **Shared transport (`HttpClientSupport`):** Resolves endpoints safely, enforces a 15-second timeout (`Duration(seconds: 15)`), rethrows typed `AuthSyncException`s, and normalizes transport/socket/timeout errors into `NetworkUnavailableException`.
4. **Pure-Dart mappers (`lib/adapters/network/`):** `AuthApiErrorMapper`, `ProgressSyncErrorMapper`, and `LeaderboardErrorMapper` map HTTP status codes and server error payloads into typed exceptions; `ProgressSyncMapper`, `LevelCatalogResponseMapper`, and `LeaderboardMapper` (sharing `JsonObjectHelper.coerceJsonObject`) decode payloads strictly and reject malformed JSON with `FormatException` → `NetworkUnavailableException`.

### 3.3 Library-Free AOP Decorators Wrapping Communication & Sync

Cross-cutting concerns are implemented using the SOLID **Decorator** pattern over `IUseCase<TInput, TOutput>` (and `ISyncLevelCatalog`) and composed exclusively in [`lib/infrastructure/di/providers.dart`](../lib/infrastructure/di/providers.dart) — business use cases remain unaware of auth expiry, post-result sync, or developer logging:

```dart
// lib/infrastructure/di/providers.dart — Progress Sync with Session Enforcement
final syncProgressUseCaseProvider =
    Provider<IUseCase<NoParams, SyncProgressOutput>>((ref) {
      final authSessionRepository = ref.watch(authSessionRepositoryProvider);
      final inner = SyncProgressUseCase(
        authSessionRepository: authSessionRepository,
        profileProgressStore: ref.watch(profileProgressStoreProvider),
        progressSyncApiClient: ref.watch(progressSyncApiClientProvider),
      );
      return AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
        inner: inner,
        authSessionRepository: authSessionRepository,
        onSessionExpired: () {
          ref
              .read(authControllerProvider.notifier)
              .clearSession(sessionExpired: true);
        },
      );
    });

// Global Leaderboard with Guest Fallback over the UNCHANGED AuthenticatedUseCaseDecorator
final getLeaderboardUseCaseProvider =
    Provider<IUseCase<LeaderboardQuery, Leaderboard>>((ref) {
      final authSessionRepository = ref.watch(authSessionRepositoryProvider);
      final leaderboardApiClient = ref.watch(leaderboardApiClientProvider);
      final leaderboardCache = ref.watch(leaderboardCacheRepositoryProvider);
      return GuestFallbackUseCaseDecorator<LeaderboardQuery, Leaderboard>(
        authenticated:
            AuthenticatedUseCaseDecorator<LeaderboardQuery, Leaderboard>(
              inner: GetLeaderboardUseCase(
                authSessionRepository: authSessionRepository,
                leaderboardApiClient: leaderboardApiClient,
                leaderboardCache: leaderboardCache,
              ),
              authSessionRepository: authSessionRepository,
              onSessionExpired: () {
                ref
                    .read(authControllerProvider.notifier)
                    .clearSession(sessionExpired: true);
              },
            ),
        anonymous: GetLeaderboardUseCase.anonymous(
          leaderboardApiClient: leaderboardApiClient,
          leaderboardCache: leaderboardCache,
        ),
        authSessionRepository: authSessionRepository,
      );
    });
```

- **`AuthenticatedUseCaseDecorator`** (`application/use_cases/authenticated_use_case_decorator.dart`): checks for an active, non-expired `AuthSession` before calling `inner`, and catches `SessionExpiredException` (HTTP `401`) centrally — clearing `auth_session`, switching back to `'guest'` without deleting local `Progress`, and firing `onSessionExpired` once.
- **`GuestFallbackUseCaseDecorator`** (`application/use_cases/guest_fallback_use_case_decorator.dart`): when no `AuthSession` exists, routes directly to the anonymous path (Guests never trigger expiry); when signed in, routes through the unchanged `AuthenticatedUseCaseDecorator` and, on `SessionExpiredException`, retries the anonymous path exactly once so the player still sees the guest leaderboard alongside `SessionExpiredBanner`.
- **`PostResultSyncDecorator`** (`application/sync/post_result_sync_decorator.dart`): wraps `RecordGameResultUseCase` and fires `SyncCoordinator.onGameResultRecorded()` non-blockingly after local `Progress` is persisted.
- **`LevelCatalogSyncLoggingDecorator`** (`application/sync/level_catalog_sync_logging_decorator.dart`): wraps `SyncLevelCatalogUseCase` and reports skipped invalid levels, offline syncs (warning), and failed syncs (error) to `ILogger` (`DeveloperLogger`), isolating logging failures from sync execution.
- *(Domain-layer decorators: `TimedRulesDecorator` over `IGameRules` and `BonusMultiplierDecorator` over `IScoringPolicy` follow the same pattern inside the pure engine.)*

### 3.4 Error Hierarchy: `AuthSyncException`

Defined in [`lib/application/auth/auth_exceptions.dart`](../lib/application/auth/auth_exceptions.dart) as a `sealed class` so ViewModels and decorators handle every case exhaustively:

```text
AuthSyncException (sealed)
├── InvalidCredentialsException  (401 on login — never reveals whether account exists)
├── DuplicateAccountException    (409 on register — optional conflicting field)
├── SessionExpiredException      (401 on authenticated calls or locally expired JWT)
├── NetworkUnavailableException  (offline, timeout, 5xx, 429, malformed JSON, unconfigured URL)
└── ApiValidationException       (400 / 422 — optional per-field error map)
```

### 3.5 Authentication, Guest Mode & Multi-Profile Isolation

- **Storage (`AppDatabase` SQLite v5, WAL mode):** `auth_session` (single row, `id = 1`) stores the JWT, expiry timestamp, and `Account` snapshot (`account_id`, `username`, `email`, `role`). Web uses `InMemoryAuthSessionRepository`.
- **Profile scoping (`ProfileIds.guest` vs `account.id`):** Every row in `progress`, `level_records`, `saved_sessions`, and `leaderboard_cache` is partitioned by `profile_id`. `ProfileScopedProgressRepository` and `SqliteSavedSessionRepository` read `authControllerProvider.activeProfileId` dynamically so gameplay use cases remain completely unaware of accounts ([`ADR-0012`](adr/0012-auth-profile-isolation-and-progress-sync.md)).
- **One-time Guest migration (`GuestProgressMigrator`):** On `register` or `login`, local `'guest'` `Progress` is monotonically merged (`Progress.merge`) into the signing-in `account.id` with `pending_sync = true`, and `'guest'` `Progress` is cleared immediately so a subsequent account on the same device never inherits it (`BR-G5`). `SavedSession`s stay strictly local per profile and are never migrated or synced.
- **Offline sign-out safety (`UC-014 A1`):** If unsynced `Progress` exists and pre-logout sync fails offline, `LogoutUseCase` returns `pendingUnsyncedConfirmationRequired` so the UI prompts confirmation. On confirmed sign-out (`force: true`), `auth_session` is cleared and the active profile returns to `'guest'`, while the signed-out account's SQLite rows remain isolated under its `profile_id` and recover cleanly when that account signs back in.

---

## 4. End-to-End Flows (Who Calls Whom)

### 4.1 Startup & Local State Initialization (`UC-015`)

```text
MainApp.initState() / build()  [lib/infrastructure/app.dart]
  ├── LevelCatalogSyncCoordinator.onAppStarted()  [unawaited, guests included]
  ├── settingsControllerProvider → SettingsViewModel.load()
  │     └── LoadPreferencesUseCase → IPreferencesRepository (SQLite app_preferences)
  │           └── HomeEntryScreen holds TitleScreen until settings finish loading (no flicker)
  ├── authControllerProvider → AuthViewModel.restore()
  │     ├── RestoreAuthSessionUseCase → IAuthSessionRepository.load()
  │     │     └── if persisted & non-expired: AuthViewState(session: ..., isAuthenticated: true)
  │     │         else: Guest mode (activeProfileId == 'guest')
  │     └── onSessionRestored() → SyncCoordinator.onSessionRestored()  [non-blocking]
  └── syncCoordinatorProvider eagerly bound (subscribes to IConnectivityMonitor)
```

### 4.2 Registration, Sign-In & Guest Progress Migration (`UC-012`, `UC-013`)

```text
LoginScreen / RegisterScreen
  → LoginNotifier.submit() / RegisterNotifier.submit()
      → LoginViewModel / RegisterViewModel (CredentialValidator)
          → LoginUseCase / RegisterUseCase
              → IAuthApiClient.login(...) / register(...)  [POST /api/v1/auth/{login,register}]
              → IAuthSessionRepository.save(session)       [SQLite auth_session]
              → GuestProgressMigrator.migrateToAccount(account.id)
                  ├── IProfileProgressStore.getAllForProfile('guest')
                  ├── Progress.merge(accountLocal, guestLocal) → saveForProfile(account.id, pendingSync: true)
                  └── IProfileProgressStore.clearProfile('guest')
      → onAuthenticated(session):
          ├── AuthNotifier.setAuthenticatedSession(session)
          │     ↳ HomeNotifier & LevelListNotifier listen to (activeProfileId, progressSyncRevision) → reload
          └── SyncCoordinator.onLoggedIn() / onRegistered()  [unawaited cloud sync]
```

### 4.3 Playing a Variant Turn, Undo/Redo, Pause & Recording Result (`UC-003`–`UC-011`)

```text
HomeScreen → (GameMode.levels ? LevelListScreen → FindLevelUseCase : direct) → GameScreen(gameId, config)
  → VariantUiRegistry.get(gameId).createController(ref)  [HexaLines/Fit/MergeUiAdapter]
      → GameViewModel.start(resume:, config:)
          → StartGameUseCase → GameVariantRegistry.get(gameId) → GameEngineAssembler.assemble(...)
              ↳ wires AudioGameObserver (EngineSoundMapper + variant ISoundEventMapper → IAudioService)
  → Player gesture (drag/drop, rotate, or 6-direction slide)
      → GameViewModel.submitMove(move)
          → SubmitMoveUseCase → GameEngine.runTurn(move)
              ├── IGamePhase guard → IGameRules (validate → apply → resolveStep ≤100 → evaluate)
              ├── IScoringPolicy.score(...) → EventPublisher.publish(...) → AudioGameObserver (microtask SFX)
              └── IVariantPresenter.present(state, lastEvents) → immutable <Variant>BoardView
          ├── if endless & still playing: PersistSessionUseCase → ISavedSessionRepository (SQLite saved_sessions)
          └── if terminal (Victory / GameOver):
                → PostResultSyncDecorator (AOP)
                    ├── RecordGameResultUseCase → IProgressRepository (ProfileScopedProgressRepository)
                    │     └── Progress.merge(...) saved under activeProfileId with pendingSync: true
                    └── SyncCoordinator.onGameResultRecorded()  [non-blocking background sync]
  → Undo / Redo: UndoMoveUseCase / RedoMoveUseCase → UndoableEngine (restores GameSnapshot + RandomSnapshot)
  → Pause / App background: GameViewModel.pause() → GameEngine.pause() (freezes TimedEngine IClock)
```

### 4.4 Cloud Progress Sync & Sign-Out (`UC-014`, `UC-016`)

```text
Triggers: onRegistered | onLoggedIn | onSessionRestored | onGameResultRecorded
        | onAppResumed (onlyIfPending) | onConnectivityRegained (onlyIfPending) | syncNow (Settings)
  → SyncCoordinator._scheduleSync(...)   [single-flight lock + at most 1 coalesced follow-up]
      → AuthenticatedUseCaseDecorator (AOP)
          ├── checks AuthSession locally; on expired / 401 clears session & notifies AuthNotifier
          └── SyncProgressUseCase
                ├── IProgressSyncApiClient.fetchProgress(jwt)       [GET /api/v1/progress]
                ├── for each gameId in local ∪ remote:
                │     merged = local.merge(remote)                  [monotonic, BR-G3]
                │     if pending || remote == null || merged != remote:
                │       serverMerged = upsertProgress(jwt, merged)  [PUT /api/v1/progress/{gameId}]
                │       re-read latestLocal, merge again, save & markSynced when clean
                │     else if local != merged:
                │       re-read latestLocal, merge & save locally
                └── AuthNotifier.recordSyncResult(output) → bumps progressSyncRevision

Sign-Out (SettingsScreen → AuthNotifier.logout(force:)):
  → LogoutUseCase
      ├── if !force && pendingCount > 0:
      │     → SyncCoordinator.asSyncUseCase() (serialized pre-logout sync)
      │         ↳ if offline & still pending → returns pendingUnsyncedConfirmationRequired (UI dialog)
      ├── best-effort IAuthApiClient.logout(jwt)  [POST /api/v1/auth/logout]
      └── IAuthSessionRepository.clear()          [returns to 'guest'; account SQLite rows preserved]
```

### 4.5 Background Level Catalog Sync & Offline Merge (`UC-002`, `RF-013`, `ADR-0013`)

```text
Triggers: MainApp.initState (onAppStarted) | AppLifecycleState.resumed (onAppResumed)
        | IConnectivityMonitor regain (onConnectivityRegained)   [runs for Guests too]
  → LevelCatalogSyncCoordinator  [single-flight + 1 queued follow-up; iterates registered mappers]
      → LevelCatalogSyncLoggingDecorator (AOP → ILogger / DeveloperLogger)
          → SyncLevelCatalogUseCase(gameId)
              ├── loads stored ETag from IDownloadedLevelStore (SQLite level_catalog_sync)
              ├── ILevelCatalogApiClient.fetchCatalog(gameId, etag)  [GET /api/v1/levels?gameId=...]
              │     ├── 304 Not Modified → no-op
              │     ├── 200 [] → clears cached downloaded levels (bundled levels remain)
              │     └── 200 [...] → validates each entry via IDownloadedLevelMapper (HexaFitDownloadedLevelMapper)
              │           ├── valid entries replace cache in SqliteDownloadedLevelStore
              │           ├── invalid/unreadable entries skipped & logged (last valid copy kept; ETag withheld)
              │           └── onCatalogChanged(gameId) → MergedLevelCatalogRepository.invalidate(gameId)
              └── offline / 429 / 5xx / 4xx → cache & ETag untouched; never surfaces error to player

On read (LevelListViewModel / LoadHomeUseCase / FindLevelUseCase):
  → MergedLevelCatalogRepository (Composite):
      CatalogLevelRepository (bundled) overlaid by SqliteDownloadedLevelStore by Level Number,
      exposing only the contiguous run starting at Level Number 1.
```

*(See dedicated diagram: [`docs/diagrams/level-catalog-sync/level-catalog-sync-diagram.svg`](diagrams/level-catalog-sync/level-catalog-sync-diagram.svg).)*

### 4.6 Global Leaderboard, Guest Fallback & Offline Cache (`UC-017`, `RF-012`)

```text
HomeScreen (trophy button) → LeaderboardScreen
  → LeaderboardNotifier → LeaderboardViewModel.load() / selectTab(gameId) / selectLevel(n)
      ├── tabs derived dynamically from GameVariantRegistry; levels from ListLevelNumbersUseCase
      └── getLeaderboardUseCaseProvider (DI-composed AOP stack):
            GuestFallbackUseCaseDecorator
              ├── no AuthSession → GetLeaderboardUseCase.anonymous (no token, viewedAsGuest: true)
              └── has AuthSession → AuthenticatedUseCaseDecorator
                    ├── inner: GetLeaderboardUseCase (Bearer JWT → includes Player Standing)
                    └── on expired / 401: clears session, fires onSessionExpired (SessionExpiredBanner),
                        then GuestFallbackUseCaseDecorator retries anonymous path ONCE
            Inside GetLeaderboardUseCase:
              ├── network first: ILeaderboardApiClient.fetchLeaderboard(...)  [GET /api/v1/leaderboard]
              │     └── on 200: stamp fetchedAtUtc, save to ILeaderboardCacheRepository (SQLite v5 leaderboard_cache)
              └── on NetworkUnavailableException:
                    └── load cached row for (profileId, gameId, levelNumber ?? 0)
                          ├── hit → return cached.asStale() ("Data not up to date" notice)
                          └── miss → rethrow (error state + Retry)
  → LeaderboardNotifier listens to authControllerProvider.isAuthenticated (false → true only)
    so signing in or registering from the Guest banner reloads with Player Standing automatically.
```

*(See dedicated diagram: [`docs/diagrams/leaderboard/leaderboard-diagram.svg`](diagrams/leaderboard/leaderboard-diagram.svg).)*

---

## 5. Design Patterns — Updated Summary Table

| Pattern | Category | Concrete Classes | Role & Justification |
|---|---|---|---|
| **Abstract Factory** *(mandatory)* | Creational | `IGameVariantFactory`, `HexaLinesFactory`, `HexaFitFactory`, `HexaMergeFactory` | Produces a coherent family of variant rules, scoring, piece source, initial state, progress model, and optional undo history. |
| **Builder** | Creational | `GameEngineAssembler` | Assembles a ready-to-play `AssembledGame` with optional `UndoableEngine` and `TimedEngine` facets. |
| **Prototype** | Creational | `IPrototype<T>`, `Board<TCell>`, `Piece<TCell>` | Immutable `copy()` / `copyWith()` for safe move previews, rotations, and snapshot cloning. |
| **Composite** | Structural | `Piece<TCell>`, `CustomShape`, `MergedLevelCatalogRepository` | Composes relative hex offsets into rotatable units and overlays bundled + downloaded level catalogs transparently behind `ILevelCatalogRepository`. |
| **Decorator** | Structural | `UndoableEngine`, `TimedEngine`, `TimedRulesDecorator`, `BonusMultiplierDecorator`, `AuthenticatedUseCaseDecorator`, `GuestFallbackUseCaseDecorator`, `PostResultSyncDecorator`, `LevelCatalogSyncLoggingDecorator` | Composes optional engine capabilities and library-free AOP concerns without modifying core classes. |
| **Adapter / Facade** | Structural | `Http*ApiClient`, `Sqlite*Repository`, `AudioplayersAudioService`, `ConnectivityPlusMonitor`, `DeveloperLogger`, `IVariantUiAdapter` | Isolates HTTP, SQLite, audio, connectivity, logging, and Flutter UI behind pure-Dart ports. |
| **Strategy** *(mandatory)* | Behavioral | `IGameRules`, `IScoringPolicy`, `IPieceSource`, `IBoardTopology`, `IProgressModel`, `IStarRule`, `IVariantPresenter`, `ISessionStateCodec`, `ILevelMapper`, `IDownloadedLevelMapper`, `ISoundEventMapper` | Encapsulates every axis of variant variability behind polymorphic interfaces (zero `switch (gameId)` in engine/use cases). |
| **Template Method** | Behavioral | `GameEngine.runTurn` | Fixes the invariant turn lifecycle while delegating rule steps and scoring to variant strategies. |
| **State** | Behavioral | `IGamePhase` (`Playing`, `Resolving`, `Paused`, `Victory`, `GameOver`) | Enforces legal operations per lifecycle state, including deferred pause during resolution. |
| **Observer** | Behavioral | `EventPublisher` / `IGameObserver`, `AudioGameObserver`, `SyncCoordinator`, `LevelCatalogSyncCoordinator` | Decouples turn events from audio playback and connectivity events from background sync retries. |
| **Command + Memento** | Behavioral | `MoveCommand<TState>`, `GameSnapshot<TState>`, `BoundedUndoHistory<TState>` | Enables bounded or unlimited undo/redo with exact `RandomSnapshot` restoration. |
| **Iterator** | Behavioral | `HexTopology.neighbors`, `HexTopology.lines`, `Board.lines` | Uniform traversal of 6-neighbor adjacency and 3-axis lines across any `IBoardShape`. |
| **Registry** | Architectural | `GameVariantRegistry`, `VariantUiRegistry`, `SessionStateCodecRegistry`, `SoundEventMapperRegistry`, `SoundAssetRegistry` | Open/Closed lookup tables populated once at the DI composition root (`providers.dart`). |

---

## 6. Testing — Who Tests What

Mandatory hybrid layered strategy documented in [`docs/TESTING_ARCHITECTURE.md`](TESTING_ARCHITECTURE.md) ([`ADR-0004`](adr/0004-testing-strategy.md)): **AAA (Given / When / Then)**, `should_<expected_result>_when_<condition>` naming, state-over-interaction assertions, zero real SQLite in tests, and zero `Random()`/`DateTime.now()` in `domain/`.

| Suite Directory | Runner | Files | Tests | What It Verifies & Doubles Used |
|---|---|---:|---:|---|
| [`test/domain/`](../test/domain/) | `dart test` | 13 | 174 | Pure-Dart topology, seeded invariants (6×60° rotation, neighbor symmetry, immutability, `maxResolutionSteps`), generic `GameEngine`/`UndoableEngine` proven variant-independent via **`FakeCell` + `StubRules` + `EngineScenario`**, and all 3 variant rules. Zero mocks. |
| [`test/application/`](../test/application/) | `dart test` | 23 | 156 | Sociable generic use cases (gameplay, auth, sync, level catalog, leaderboard), `SyncCoordinator`, `LevelCatalogSyncCoordinator`, `AudioGameObserver`, and all AOP decorators using `ApplicationGameHarness` and hand-written in-memory fakes (`mocktail` only for `ILogger`). |
| [`test/adapters/`](../test/adapters/) | `dart test` | 33 | 298 | Pure-Dart ViewModels (`GameTestHarness` + real use cases/domain), variant presenters, SQLite row mappers (v1–v5), JSON session codecs, level mappers, and network DTO/error mappers. |
| [`test/integration/`](../test/integration/) | `dart test` | 7 | 78 | In-memory persistence & multi-profile isolation round-trips, full engine solution replay of all 15 bundled Hexa Fit levels, and downloaded level catalog sync/merge/offline/gap scenarios. |
| [`test/contracts/`](../test/contracts/) | `dart test` | 5 | 54 | Client–backend HTTP/JSON contract fixture tests for `/api/v1/auth/*`, `/api/v1/progress`, `/api/v1/progress/{gameId}`, `/api/v1/levels?gameId=`, and `/api/v1/leaderboard` (`ETag`/`304`, `currentPlayer`, error envelopes). |
| [`test/infrastructure/`](../test/infrastructure/) | `flutter test` | 10 | 27 | Riverpod DI wiring (`API_BASE_URL` switching, platform connectivity monitor, Web in-memory stores, AOP composition), `ConnectivityPlusMonitor`, and `DeveloperLogger`. |
| [`test/widget/`](../test/widget/) | `flutter test` | 36 | 297 | Screen rendering, hex gestures, streak/tile animations, auth flows, background sync triggers, downloaded levels, leaderboard (tabs, level selector, guest CTA, session-expired banner, stale cache), and navigation via `ProviderScope` overrides + thin Widget Robots. |
| **Total** | | **127** | **1,084** | Enforced in CI (`.github/workflows/ci.yml`) alongside `python3 tool/check_architecture.py` and `flutter analyze --fatal-infos`. |

---

## 7. Quick Index — "Where Does X Live?"

| Question | File(s) |
|---|---|
| Where is the variant-agnostic game engine? | [`lib/domain/engine/core/game_engine.dart`](../lib/domain/engine/core/game_engine.dart), [`game_engine_assembler.dart`](../lib/domain/engine/factory/game_engine_assembler.dart) |
| Where is the hexagonal grid math (pointy-top axial)? | [`lib/domain/topology/hex_topology.dart`](../lib/domain/topology/hex_topology.dart), [`hex_board.dart`](../lib/domain/topology/hex_board.dart) |
| Where are the 3 game variants implemented? | [`lib/domain/variants/hexa_lines/`](../lib/domain/variants/hexa_lines/), [`hexa_fit/`](../lib/domain/variants/hexa_fit/), [`hexa_merge/`](../lib/domain/variants/hexa_merge/) |
| Where is the entire dependency graph wired? | [`lib/infrastructure/di/providers.dart`](../lib/infrastructure/di/providers.dart) |
| What can the frontend ask the backend? | [`lib/application/ports/auth_api_client.dart`](../lib/application/ports/auth_api_client.dart), [`progress_sync_api_client.dart`](../lib/application/ports/progress_sync_api_client.dart), [`level_catalog_api_client.dart`](../lib/application/ports/level_catalog_api_client.dart), [`leaderboard_api_client.dart`](../lib/application/ports/leaderboard_api_client.dart) |
| How are HTTP requests, timeouts, and `API_BASE_URL` handled? | [`lib/infrastructure/network/api_config.dart`](../lib/infrastructure/network/api_config.dart), [`http_client_support.dart`](../lib/infrastructure/network/http_client_support.dart), `http_*_api_client.dart` |
| Where are the typed auth/sync/network errors defined? | [`lib/application/auth/auth_exceptions.dart`](../lib/application/auth/auth_exceptions.dart), [`lib/adapters/network/auth_api_error_mapper.dart`](../lib/adapters/network/auth_api_error_mapper.dart) |
| How does session expiry (AOP) work across Sync & Leaderboard? | [`lib/application/use_cases/authenticated_use_case_decorator.dart`](../lib/application/use_cases/authenticated_use_case_decorator.dart), [`guest_fallback_use_case_decorator.dart`](../lib/application/use_cases/guest_fallback_use_case_decorator.dart) |
| How is cloud progress merged and retried in the background? | [`lib/application/use_cases/sync_progress_use_case.dart`](../lib/application/use_cases/sync_progress_use_case.dart), [`lib/application/sync/sync_coordinator.dart`](../lib/application/sync/sync_coordinator.dart), [`post_result_sync_decorator.dart`](../lib/application/sync/post_result_sync_decorator.dart) |
| How does Guest progress migrate safely without cross-account leaks? | [`lib/application/auth/guest_progress_migrator.dart`](../lib/application/auth/guest_progress_migrator.dart), [`lib/adapters/persistence/profile_scoped_progress_repository.dart`](../lib/adapters/persistence/profile_scoped_progress_repository.dart) |
| Where is the SQLite v5 schema and migration logic? | [`lib/adapters/persistence/persistence_schema.dart`](../lib/adapters/persistence/persistence_schema.dart), [`lib/infrastructure/persistence/app_database.dart`](../lib/infrastructure/persistence/app_database.dart) |
| How are bundled & downloaded Hexa Fit levels merged and validated? | [`assets/levels/levels.json`](../assets/levels/levels.json), [`lib/adapters/levels/merged_level_catalog_repository.dart`](../lib/adapters/levels/merged_level_catalog_repository.dart), [`lib/application/use_cases/sync_level_catalog_use_case.dart`](../lib/application/use_cases/sync_level_catalog_use_case.dart) |
| How does the Global Leaderboard work (including offline cache)? | [`lib/application/use_cases/get_leaderboard_use_case.dart`](../lib/application/use_cases/get_leaderboard_use_case.dart), [`lib/adapters/presentation/leaderboard_view_model.dart`](../lib/adapters/presentation/leaderboard_view_model.dart), [`lib/infrastructure/ui/leaderboard/leaderboard_screen.dart`](../lib/infrastructure/ui/leaderboard/leaderboard_screen.dart) |
| How are app lifecycle triggers (startup, resume, reconnect) bound? | [`lib/infrastructure/app.dart`](../lib/infrastructure/app.dart), [`lib/infrastructure/network/connectivity_plus_monitor.dart`](../lib/infrastructure/network/connectivity_plus_monitor.dart) |
| How are the 4 Clean Architecture layers, ports, and adapters organized? | [`docs/diagrams/clean-architecture/clean-architecture-diagram.svg`](diagrams/clean-architecture/clean-architecture-diagram.svg), [`clean-architecture-diagram.drawio`](diagrams/clean-architecture/clean-architecture-diagram.drawio) |
| How is a 4th variant added with zero engine edits? | [`docs/EXTENSIBILITY.md`](EXTENSIBILITY.md), [`docs/diagrams/extensibility/extensibility-diagram.svg`](diagrams/extensibility/extensibility-diagram.svg) |
| Where are the ADRs, diagrams, and testing rules? | [`docs/adr/README.md`](adr/README.md), [`docs/diagrams/`](diagrams/), [`docs/TESTING_ARCHITECTURE.md`](TESTING_ARCHITECTURE.md) |
