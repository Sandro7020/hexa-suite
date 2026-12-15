# ⬡ HexaBlock Suite — Three Games, One Generic Engine · Flutter Client

[![CI](https://github.com/hexablock-suite-team/hexablock-game/actions/workflows/ci.yml/badge.svg)](https://github.com/hexablock-suite-team/hexablock-game/actions/workflows/ci.yml)
![Flutter](https://img.shields.io/badge/Flutter-3.50.1-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.14%2B-0175C2?logo=dart&logoColor=white)
![Architecture](https://img.shields.io/badge/Architecture-Clean%20%2B%20MVVM-blueviolet)
![Tests](https://img.shields.io/badge/Tests-1084%20across%20127%20suites-success)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

**HexaBlock Suite** is a multi-variant hexagonal puzzle game client built with **Flutter**, **Dart 3.14+**, **Riverpod 3**, and **SQLite**, designed around a single pure-Dart, variant-agnostic generic engine. Instead of shipping three duplicated apps, **Hexa Lines**, **Hexa Fit**, and **Hexa Merge** are three concrete instantiations of the exact same `GameEngine<TCell, TMove, TState>`, `HexBoard<TCell>`, use cases, `GameViewModel`, persistence pipeline, and shared Flutter screen shell.

> **Scope note:** *Hexa Sort* is intentionally out of scope for this repository. However, the generic engine, registries, use cases, persistence codecs, audio mappers, and UI shell are strictly Open/Closed so a fourth variant can be added exclusively by adding new classes and configuration — with zero edits to the engine.

Semester project for **Software Development (UCAB · NRC 15671 · 2026)**. This repository is the **Flutter client**; the companion NestJS + PostgreSQL REST API lives in [`hexablock-backend`](https://github.com/hexablock-suite-team/hexablock-backend).

---

## Demo / Screenshots

| Title Screen | Home & Variant Selector | Hexa Lines | Hexa Fit | Hexa Merge |
| :---: | :---: | :---: | :---: | :---: |
| ![Title Screen](docs/screenshots/title-screen.png) | ![Home & Variant Selector](docs/screenshots/main-menu-screen.png) | ![Hexa Lines](docs/screenshots/hexa-lines-screen.png) | ![Hexa Fit](docs/screenshots/hexa-fit-screen.png) | ![Hexa Merge](docs/screenshots/hexa-merge-screen.png) |

---

## Table of Contents

- [Demo / Screenshots](#demo--screenshots)
- [Features](#features)
- [Game Variants, Mechanics & Scoring](#game-variants-mechanics--scoring)
- [Getting Started](#getting-started)
- [Architecture](#architecture)
- [Generic Engine & Extensibility](#generic-engine--extensibility)
- [Diagrams](#diagrams)
- [SOLID Principles](#solid-principles)
- [Design Patterns](#design-patterns)
- [Aspect-Oriented Programming (AOP)](#aspect-oriented-programming-aop)
- [Backend Communication, Persistence & Level Catalog](#backend-communication-persistence--level-catalog)
- [Running Tests](#running-tests)
- [CI/CD Pipeline](#cicd-pipeline)
- [UI, Theme, Audio & Internationalization](#ui-theme-audio--internationalization)
- [Third-Party Dependencies](#third-party-dependencies)
- [AI Usage Documentation](#ai-usage-documentation)
- [Contributing](#contributing)
- [Project Structure](#project-structure)
- [Additional Documentation](#additional-documentation)
- [Team](#team)
- [License](#license)

---

## Features

| Feature | Description | Where It Lives |
|---|---|---|
| ⬡ **3 Variants on 1 Generic Engine** | **Hexa Lines** (endless line-clearing), **Hexa Fit** (15 exact-fit levels), and **Hexa Merge** (6-direction numeric merging) share one engine, board, use-case layer, and UI shell. | [`lib/domain/engine/`](lib/domain/engine/) · [`lib/domain/variants/`](lib/domain/variants/) |
| 🗺️ **15 Validated Hexa Fit Levels** | Progressive custom-shape puzzles loaded from a single per-`gameId` JSON catalog (`schemaVersion: 1`), each with a verified solution replayed through the real engine in tests. | [`assets/levels/levels.json`](assets/levels/levels.json) · [`CatalogLevelRepository`](lib/adapters/levels/catalog_level_repository.dart) |
| ↩️ **Generic Undo & Redo** | Command + Memento history via `UndoableEngine` and `BoundedUndoHistory` with deterministic RNG snapshot restoration: unlimited in Hexa Fit, 1-step in Hexa Merge, omitted in Hexa Lines. | [`UndoableEngine`](lib/domain/engine/capabilities/undoable_engine.dart) · [`UndoMoveUseCase`](lib/application/use_cases/undo_move_use_case.dart) |
| ⏸️ **Pause & Background Auto-Pause** | Shared pause menu across all variants that freezes `ITimed` elapsed clocks in `PausedPhase` and automatically pauses on app lifecycle backgrounding. | [`GameEngine`](lib/domain/engine/core/game_engine.dart) · [`GameScreen`](lib/infrastructure/ui/game/game_screen.dart) |
| 📥 **Downloaded Hexa Fit Levels** | New and corrected levels published on the backend (`GET /api/v1/levels?gameId=hexa_fit`) reach players without an app release. They download in the background on start, resume and reconnect (guests included), are cached in SQLite for offline play, and are merged with the **Bundled Level**s by **Level Number**. | [`SyncLevelCatalogUseCase`](lib/application/use_cases/sync_level_catalog_use_case.dart) · [`MergedLevelCatalogRepository`](lib/adapters/levels/merged_level_catalog_repository.dart) |
| 💾 **Offline-First SQLite v6 & Session Resume** | Local WAL-mode SQLite persistence for monotonic `Progress` (including variant-agnostic `progress_metrics`), per-level `LevelRecord`s, device `AppPreferences`, resumable endless `SavedSession`s (including continuable victories), and the last fetched **Leaderboard** per Profile (with volatile in-memory fallback on Web). | [`AppDatabase`](lib/infrastructure/persistence/app_database.dart) · [`SessionStateCodecRegistry`](lib/adapters/persistence/session_state_codec_registry.dart) |
| 👤 **JWT Auth, Guest Mode & Profile Isolation** | Full guest play without an account; optional register/login/logout (`POST /api/v1/auth/register`, `POST /api/v1/auth/login`, `POST /api/v1/auth/logout`), startup session restoration, and strict SQLite `profile_id` isolation (`'guest'` vs `account.id`). | [`lib/application/auth/`](lib/application/auth/) · [`LoginScreen`](lib/infrastructure/ui/auth/login_screen.dart) |
| ☁️ **Monotonic Cloud Progress Sync** | Reactive, coalesced cloud sync (`GET /api/v1/progress`, `PUT /api/v1/progress/{gameId}`) triggered non-blockingly on login, register, game end, startup, foreground resume, connectivity regain, and manual sync. | [`SyncCoordinator`](lib/application/sync/sync_coordinator.dart) · [`SyncProgressUseCase`](lib/application/use_cases/sync_progress_use_case.dart) |
| 🏆 **Global Leaderboard & Offline Cache** | Per-variant (and per-level for level modes) top-50 rankings (`GET /api/v1/leaderboard`) with rank tiers, highlighted/pinned Player Standing, Guest CTA, expired-session guest fallback (`GuestFallbackUseCaseDecorator`), and SQLite v5 offline stale cache. | [`GetLeaderboardUseCase`](lib/application/use_cases/get_leaderboard_use_case.dart) · [`LeaderboardScreen`](lib/infrastructure/ui/leaderboard/leaderboard_screen.dart) |
| 🔊 **Procedural Offline Audio (15 WAV SFX)** | Deterministically synthesized `.wav` sound effects with zero third-party audio assets, microtask-coalesced event playback via `AudioGameObserver`, and volume/mute persistence. | [`tool/generate_audio_assets.py`](tool/generate_audio_assets.py) · [`AudioplayersAudioService`](lib/infrastructure/audio/audioplayers_audio_service.dart) |
| 🌐 **Live EN/ES i18n & Material 3 Themes** | English and Spanish ARB localizations plus Light, Dark, and System forest-green/mint themes, hot-switchable from Settings with zero hardcoded UI strings. | [`lib/l10n/`](lib/l10n/) · [`AppTheme`](lib/infrastructure/ui/theme/app_theme.dart) |

---

## Game Variants, Mechanics & Scoring

All three variants share the same pointy-top axial hexagonal coordinate system (`Coord(q, r)` with implied `s = -q - r`), immutable `Board<TCell>`, `Piece<TCell>`, `GameEngine` turn pipeline, and `HexBoardWidget` canvas. Their differences live strictly behind domain strategies and registries:

| Dimension | Hexa Lines (`hexa_lines`) | Hexa Fit (`hexa_fit`) | Hexa Merge (`hexa_merge`) |
|---|---|---|---|
| **Cell type (`TCell`)** | `HexColor` | `PieceId` | `Tile` (`IMergeable<Tile>`) |
| **Board shape** | Regular hexagon, radius 4 (61 cells) | Arbitrary `CustomShape` per level | Regular hexagon, radius 2 (19 cells) |
| **Move (`TMove`)** | `LinesMove` (`PlacePiece` \| `RotatePiece`, 60° rotatable 3-slot tray) | `FitMove` (place / remove / rotate 60°) | `Slide` (6 axial directions) |
| **Resolution rule** | Clear complete lines on all 3 axes (`q`, `r`, `s`) | None (exact full-board coverage check) | Slide & leading-edge-first single merge + random tile spawn (`2`/`4`) |
| **Piece source** | `RandomPieceSource` (seeded, 3-slot tray) | Fixed `Piece Pool` per level JSON | Deterministic seeded spawn (`80%` `2`, `20%` `4`) |
| **End condition** | Loss when no tray piece fits | Victory when 100% of shape is covered (no loss) | Victory on progressive **Target Tile** (`2048` → `1,048,576`, `2^20` cap) with opt-in **Continued Play** (`IContinuable`) / Loss when no slide changes the board |
| **Progress model** | `HighScoreProgress` (endless) | `LevelStarsProgress` (15 levels, 1–3 ★) | `HighScoreProgress` (endless) |
| **Undo / Redo** | None (`createHistory() == null`) | Unlimited (`BoundedUndoHistory()`) | 1-step (`BoundedUndoHistory(limit: 1)`) |
| **Timer (`ITimed`)** | No | Yes (`TimedEngine` + Par time) | No |

### Scoring Rules

- **Hexa Lines** ([`HexaLinesScoringPolicy`](lib/domain/variants/hexa_lines/hexa_lines_scoring.dart)):
  ```text
  turnScore = placedCells + (linesCleared > 0 ? 10 × linesCleared² × streak : 0)
  ```
  Clearing multiple lines in one turn triggers a quadratic **Combo** bonus; clearing at least one line on consecutive turns increments the **Streak** multiplier (resetting to `0` on any non-clearing turn).
- **Hexa Fit** ([`HexaFitScoringPolicy`](lib/domain/variants/hexa_fit/hexa_fit_scoring.dart) & [`FitParStarRule`](lib/domain/variants/hexa_fit/fit_par_star_rule.dart)):
  Completing a level awards `shape.cells().length` points and **1–3 stars** evaluated against each level's `parMoves` and `parTime`:
  ```text
  stars = 1 + (moveCount <= parMoves ? 1 : 0) + (elapsed <= parTime ? 1 : 0)
  ```
- **Hexa Merge** ([`HexaMergeScoringPolicy`](lib/domain/variants/hexa_merge/hexa_merge_scoring.dart)):
  ```text
  turnScore = Σ mergedTile.value   // sum of all newly merged Tile values in the turn
  ```

---

## Getting Started

### Prerequisites

- **Flutter `3.50.1`** (stable channel) with **Dart `^3.14.0`** — verify with `flutter --version`.
- **Python 3** — used for the Clean Architecture guard script ([`tool/check_architecture.py`](tool/check_architecture.py)) and deterministic audio synthesis ([`tool/generate_audio_assets.py`](tool/generate_audio_assets.py)).
- An Android emulator/device (primary target, [`ADR-0001`](docs/adr/0001-platform-scope.md)) or Chrome (web development preview).

### Installation & Local Execution

```bash
# 1. Clone the repository
git clone https://github.com/hexablock-suite-team/hexablock-game.git
cd hexablock-game

# 2. Install Flutter & Dart dependencies
flutter pub get

# 3. (Optional) Regenerate localization files if ARB files were edited
flutter gen-l10n

# 4. Run locally in offline/guest mode (default when API_BASE_URL is omitted)
flutter run
```

### Connecting to the Backend API

The backend base URL is injected at compile time via `--dart-define=API_BASE_URL` ([`api_config.dart`](lib/infrastructure/network/api_config.dart)). When omitted or empty, the app boots with explicit offline stubs so guest gameplay works cleanly without network calls:

```bash
# Against a local hexablock-backend instance (NestJS on port 3000):
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000      # Android emulator
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:3000  # Web preview
```

### Build & Quality Commands

```bash
python3 tool/check_architecture.py                 # Clean Architecture import & test hygiene guards
flutter analyze --fatal-infos                      # Static analysis (zero infos/warnings/errors)
flutter build apk --release --split-per-abi        # Split Android release APKs (matches CI/Release)
```

---

## Architecture

HexaBlock Suite follows **4-layer Clean Architecture** with **Flutter-free MVVM** ([`ADR-0003`](docs/adr/0003-presentation-mvvm.md)) and **Riverpod 3** as the composition root. **Dependencies point strictly inward** toward `domain/` and are enforced automatically on every PR by [`tool/check_architecture.py`](tool/check_architecture.py).

```text
┌─────────────────────────────────────────────────────────────────────────┐
│  4. infrastructure/  (Flutter UI · Riverpod DI · SQLite · HTTP · Audio) │
│        │                                                                │
│        ▼                                                                │
│  3. adapters/        (Pure-Dart ViewModels · Presenters · Mappers/DTOs) │
│        │                                                                │
│        ▼                                                                │
│  2. application/     (Generic Use Cases · Ports · AOP Decorators · Sync)│
│        │                                                                │
│        ▼                                                                │
│  1. domain/          (HexBoard<TCell> · GameEngine · Variants · Rules)  │
│                       ↳ 100% Pure Dart (zero Flutter/DB/HTTP/3rd-party) │
└─────────────────────────────────────────────────────────────────────────┘
```

> See the full concentric 4-layer diagram with port/adapter boundaries and the Dependency Rule legend in [Clean Architecture Layers Diagram](#clean-architecture-layers-diagram) (editable source: [`docs/diagrams/clean-architecture/clean-architecture-diagram.drawio`](docs/diagrams/clean-architecture/clean-architecture-diagram.drawio) · architecture reference: [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md)).

| Layer | Directory | Responsibilities | Forbidden Imports (CI-Enforced) |
|---|---|---|---|
| **Domain** | [`lib/domain/`](lib/domain/) | Generic hexagonal topology (`Coord`, `HexTopology`, `Board<TCell>`, `Piece<TCell>`), `GameEngine`, optional capability decorators (`UndoableEngine`, `TimedEngine`), `Progress`, and the 3 variant packages (`hexa_lines`, `hexa_fit`, `hexa_merge`). | Everything outside `dart:core`, `dart:collection`, `dart:math`, and `lib/domain/`. Zero `Random()` or `DateTime.now()` ([`ADR-0002`](docs/adr/0002-domain-purity.md)). |
| **Application** | [`lib/application/`](lib/application/) | Variant-agnostic use cases (`StartGameUseCase`, `SubmitMoveUseCase`, `UndoMoveUseCase`, `RedoMoveUseCase`, `RecordGameResultUseCase`, `SyncProgressUseCase`, auth/preferences/levels), outbound ports (`I*`), `AudioGameObserver`, `SyncCoordinator`, and library-free AOP decorators. | `package:flutter`, `flutter_riverpod`, `adapters/`, `infrastructure/`, and third-party I/O packages (`sqflite`, `http`, `audioplayers`). |
| **Adapters** | [`lib/adapters/`](lib/adapters/) | Pure-Dart ViewModels (`GameViewModel`, `HomeViewModel`, `LevelListViewModel`, `LeaderboardViewModel`, `SettingsViewModel`, `AuthViewModel`, `LoginViewModel`, `RegisterViewModel`), variant `IVariantPresenter`s, SQLite row mappers, JSON session codecs, level mappers, network DTOs, and sound event mappers. | `package:flutter`, `flutter_riverpod`, `dart:ui`, `infrastructure/`, and external drivers ([`ADR-0003`](docs/adr/0003-presentation-mvvm.md)). |
| **Infrastructure** | [`lib/infrastructure/`](lib/infrastructure/) | Flutter screens (`TitleScreen`, `HomeScreen`, `LevelListScreen`, `GameScreen`, `LeaderboardScreen`, `SettingsScreen`, `LoginScreen`, `RegisterScreen`), custom `HexBoardWidget`, variant UI adapters, `AppDatabase` (SQLite), `Http*ApiClient`, `AudioplayersAudioService`, and composition root [`providers.dart`](lib/infrastructure/di/providers.dart). | Business/game rules (all rules stay in `domain/` and `application/`). |

**MVVM & Domain Events in Practice:** All ViewModels in `lib/adapters/presentation/` are pure Dart and expose immutable view states (`GameViewState`, `HomeViewState`, `AuthViewState`, `SettingsViewState`, …). Thin Riverpod `Notifier`s in [`lib/infrastructure/di/providers.dart`](lib/infrastructure/di/providers.dart) forward state changes to Flutter screens. During a turn, `GameEngine` publishes typed `IDomainEvent`s (`MovePlayed`, `LineCleared`, `TileMerged`, `Victory`, `GameOver`) to `IGameObserver`s such as `AudioGameObserver` without knowing Flutter exists.

---

## Generic Engine & Extensibility

The core challenge of HexaBlock Suite is modeling hexagonal puzzle mechanics **once** using parametric and bounded polymorphism so every variant is a typed instantiation rather than a copy.

### Core Parameterized Types

| Generic Type | Parameters | Role | File |
|---|---|---|---|
| `Board<TCell>` / `HexBoard<TCell>` | `TCell` | Immutable hexagonal grid storing `Map<Coord, TCell>` over an `IBoardTopology` + `IBoardShape`, providing `withCell`, `without`, `canPlace`, `place`, `neighbors`, and `lines`. | [`board.dart`](lib/domain/topology/board.dart) · [`hex_board.dart`](lib/domain/topology/hex_board.dart) |
| `Piece<TCell>` | `TCell` | Immutable composite of relative axial `Coord` offsets mapped to `TCell` payloads; supports `rotate(steps, topology)` and `translate(origin)`. | [`piece.dart`](lib/domain/topology/piece.dart) |
| `IGameState<TCell>` | `TCell` | Minimal immutable state contract requiring every variant state to expose `Board<TCell> get board`. | [`game_state.dart`](lib/domain/engine/core/game_state.dart) |
| `IGameRules<TCell, TMove, TState>` | `TCell`, `TMove`, `TState` | Composed Strategy (`IMoveValidator`, `IMoveApplier`, `IResolver`, `IOutcomeEvaluator`) defining variant gameplay. | [`game_rules.dart`](lib/domain/engine/rules/game_rules.dart) |
| `GameEngine<TCell, TMove, TState>` | `TCell`, `TMove`, `TState` | Variant-agnostic turn orchestrator running the Template Method pipeline (`validate → apply → resolveStep loop (≤100) → score → evaluate → publish`). | [`game_engine.dart`](lib/domain/engine/core/game_engine.dart) |
| `IPieceSource<TPiece>` | `TPiece` | Swappable piece generator (`RandomPieceSource<TPiece>` with `SeededRandom`, or `FixedPieceSource<TPiece>`). | [`piece_source.dart`](lib/domain/engine/random/piece_source.dart) |
| `IScoringPolicy<TState>` | `TState` | Pure per-turn `Score` delta strategy over post-turn state and emitted `IDomainEvent`s. | [`scoring_policy.dart`](lib/domain/engine/rules/scoring_policy.dart) |
| `IGameVariantFactory<TCell, TMove, TState>` | `TCell`, `TMove`, `TState` | Abstract Factory producing coherent rules, scoring, piece source, initial state, progress model, and optional undo history. | [`game_variant.dart`](lib/domain/engine/factory/game_variant.dart) |
| `GameEngineAssembler` & `AssembledGame<TCell, TMove, TState>` | `TCell`, `TMove`, `TState` | Assembles a ready-to-play engine decorated with optional `UndoableEngine` / `TimedEngine` facets while keeping typed capability handles accessible ([`ADR-0006`](docs/adr/0006-engine-capability-decorators.md)). | [`game_engine_assembler.dart`](lib/domain/engine/factory/game_engine_assembler.dart) |

### Level-Based Extension Points

Level-based variants (`GameMode.levels`) plug into two generic level pipelines with one small Strategy each. Neither pipeline knows any variant:

| Extension point | Port | Hexa Fit implementation | Reused generically |
|---|---|---|---|
| **Bundled Levels** (`assets/levels/levels.json`, [`ADR-0011`](docs/adr/0011-level-catalog-schema-and-generic-level-list.md)) | [`ILevelMapper`](lib/adapters/levels/level_mapper.dart) | [`HexaFitLevelMapper`](lib/adapters/levels/hexa_fit_level_mapper.dart) | `CatalogLevelRepository`, `LoadLevelListUseCase`, `FindLevelUseCase`, `LevelListScreen` |
| **Downloaded Levels** (`GET /api/v1/levels`, [`ADR-0013`](docs/adr/0013-downloaded-levels-merge-and-offline-cache.md)) | [`IDownloadedLevelMapper`](lib/application/ports/downloaded_level_mapper.dart) | [`HexaFitDownloadedLevelMapper`](lib/adapters/levels/hexa_fit_downloaded_level_mapper.dart) | `SyncLevelCatalogUseCase`, `LevelCatalogSyncCoordinator`, `MergedLevelCatalogRepository`, the SQLite cache and every sync trigger |

A variant is synced from the backend as soon as its downloaded-level mapper is registered in `downloadedLevelMappersProvider`. The sync iterates the registered `gameId`s, with no `if (variant == ...)` anywhere ([`docs/EXTENSIBILITY.md`](docs/EXTENSIBILITY.md)).

### Bounded Generics & Design Rationale

Bounded type parameters are introduced **only** where an algorithm genuinely depends on a capability of the type parameter — never over-constraining `Board<TCell>` or `GameEngine`:

| Constraint | Where Used | Why This Bound Was Chosen |
|---|---|---|
| `TMove extends IMove` | `GameEngine`, `IGameRules`, `IGameVariantFactory`, `GameEngineAssembler` | Guarantees every submitted player intent satisfies the domain move marker contract and carries a safe type-checked payload inside `MovePlayed<TMove>` events. |
| `TState extends IGameState<TCell>` | `GameEngine`, `IGameRules`, `IResolver`, `IOutcomeEvaluator`, `IGameVariantFactory` | Guarantees every variant state owns an immutable `Board<TCell>` so generic engine layers, snapshots, and rules can rely on board presence without downcasting. |
| `TCell extends IMergeable<TCell>` | [`HexaMergeRules<TCell>`](lib/domain/variants/hexa_merge/hexa_merge_rules.dart), [`MergeState<TCell>`](lib/domain/variants/hexa_merge/merge_state.dart) | Keeps `Board<TCell>` unconstrained for non-merging variants (`HexColor`, `PieceId`) while letting the entire 6-direction slide-and-merge algorithm operate generically on *any* cell type that defines `canMerge(other)` and `merge(other)` (instantiated with [`Tile`](lib/domain/variants/hexa_merge/tile.dart), testable with any fake mergeable cell). |
| `IPrototype<T>` | [`Board<TCell>`](lib/domain/topology/board.dart), [`Piece<TCell>`](lib/domain/topology/piece.dart) | Self-bounded prototype interface ensuring `copy()` returns the exact concrete type (`Board<TCell>`, `Piece<TCell>`) for safe previews and snapshot cloning. |

### Variant Instantiations

```dart
// Each variant instantiates the exact same generic engine via its Abstract Factory:
HexaLinesFactory extends IGameVariantFactory<HexColor, LinesMove,  LinesState>
HexaFitFactory   extends IGameVariantFactory<PieceId,  FitMove,    FitState>
HexaMergeFactory extends IGameVariantFactory<Tile,     Slide,      MergeState<Tile>>
```

### Hexagonal Topology (Pointy-Top Axial Coordinates)

Board math lives once in [`HexTopology`](lib/domain/topology/hex_topology.dart) ([`ADR-0005`](docs/adr/0005-hex-axial-coordinate-convention.md)):
- Coordinates use axial `(q, r)` with implied cube axis `s = -q - r` and screen-down `+r`.
- Six axial unit directions (`HexDirection`: `east`, `northEast`, `northWest`, `west`, `southWest`, `southEast`).
- Exact 60° clockwise rotation `(q, r) → (-r, q + r)` with wraparound (`rotate(coord, 6) == coord`).
- Arbitrary board silhouettes via `IBoardShape` (`HexagonShape(radius)` for Lines/Merge; `CustomShape(coords)` for Fit levels) and axial `Line` iteration across all 3 axes.

📐 **Extensibility Proof:** Adding a 4th variant (such as *Hexa Fill* or *Hexa Sort*) requires **zero edits** to `lib/domain/engine/`, `lib/application/`, `GameViewModel`, `HomeScreen`, `LevelListScreen`, or `GameScreen`. See the full step-by-step guide in [`docs/EXTENSIBILITY.md`](docs/EXTENSIBILITY.md).

---

## Diagrams

### Full Class Diagram

Shows the generic domain engine, template parameters, variant instantiations, application use cases, adapters, and design pattern roles across layers:

![HexaBlock Suite Class Diagram](docs/diagrams/class/class-diagram.svg)

> Editable sources: [`docs/diagrams/class/class-diagram.drawio`](docs/diagrams/class/class-diagram.drawio) · Domain-engine PlantUML reference: [`docs/diagrams/class/domain-engine-class-diagram.puml`](docs/diagrams/class/domain-engine-class-diagram.puml).

### Extensibility Diagram

Concise overview showing the closed generic engine core, the open extension seams & registries, and how the three implemented variants (plus any future 4th variant) plug in with zero core edits:

![HexaBlock Suite Extensibility Overview](docs/diagrams/extensibility/extensibility-overview.svg)

> Editable source: [`docs/diagrams/extensibility/extensibility-overview.drawio`](docs/diagrams/extensibility/extensibility-overview.drawio).
>
> **Detailed version:** A more detailed extensibility diagram (listing every concrete variant class, hook signature, optional capability, and DI registry) is available in [`docs/diagrams/extensibility/`](docs/diagrams/extensibility/) ([`extensibility-diagram.svg`](docs/diagrams/extensibility/extensibility-diagram.svg) / [`extensibility-diagram.drawio`](docs/diagrams/extensibility/extensibility-diagram.drawio)) and embedded in [`docs/EXTENSIBILITY.md`](docs/EXTENSIBILITY.md).

### Level Catalog Sync Diagram

Shows how **Downloaded Level**s flow from the backend into the offline cache and the merged **Level Catalog**: the coordinator and its triggers, the use case behind its logging decorator, the ports, and their adapters in each layer:

![Level Catalog Sync Diagram](docs/diagrams/level-catalog-sync/level-catalog-sync-diagram.svg)

> Editable source: [`docs/diagrams/level-catalog-sync/level-catalog-sync-diagram.puml`](docs/diagrams/level-catalog-sync/level-catalog-sync-diagram.puml) · Decision record: [`ADR-0013`](docs/adr/0013-downloaded-levels-merge-and-offline-cache.md).

### Leaderboard Architecture Diagram

Shows how the generic **Leaderboard** flow spans `application/`, `adapters/`, and `infrastructure/`: the DI-composed AOP decorator stack (`GuestFallbackUseCaseDecorator` → `AuthenticatedUseCaseDecorator` → `GetLeaderboardUseCase`), the per-Profile SQLite v5 cache, `LeaderboardViewModel`, and `LeaderboardScreen`:

![Leaderboard Architecture Diagram](docs/diagrams/leaderboard/leaderboard-diagram.svg)

> Editable source: [`docs/diagrams/leaderboard/leaderboard-diagram.puml`](docs/diagrams/leaderboard/leaderboard-diagram.puml) · Use case: [`UC-017`](docs/use-cases/UC-017-consultar-clasificacion-global.md).

### Clean Architecture Layers Diagram

Visualizes the four concentric Clean Architecture layers (`domain/`, `application/`, `adapters/`, `infrastructure/`), their main app components, the outbound/inbound ports (interfaces) and adapters across boundaries, and the strict inward Dependency Rule enforced by `tool/check_architecture.py`:

![HexaBlock Suite Clean Architecture Layers](docs/diagrams/clean-architecture/clean-architecture-diagram.svg)

> Editable source: [`docs/diagrams/clean-architecture/clean-architecture-diagram.drawio`](docs/diagrams/clean-architecture/clean-architecture-diagram.drawio) · Full layer & call-flow guide: [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

---

## SOLID Principles

Every principle is applied in the codebase and backed by concrete classes — never generic textbook placeholders:

| Principle | Real Example in This Repository |
|---|---|
| **S — Single Responsibility** | [`HexTopology`](lib/domain/topology/hex_topology.dart) computes pure axial hex geometry (neighbors, 60° rotation, lines); [`HexaLinesScoringPolicy`](lib/domain/variants/hexa_lines/hexa_lines_scoring.dart) computes only score deltas; [`HexaLinesRules`](lib/domain/variants/hexa_lines/hexa_lines_rules.dart) handles turn transitions; [`SqliteProgressRepository`](lib/infrastructure/persistence/sqlite_progress_repository.dart) handles SQLite storage. Each class has a single reason to change. |
| **O — Open/Closed** | [`GameVariantRegistry`](lib/domain/engine/factory/game_variant_registry.dart), [`VariantUiRegistry`](lib/infrastructure/ui/game/variant_ui_registry.dart), [`SessionStateCodecRegistry`](lib/adapters/persistence/session_state_codec_registry.dart), and [`SoundEventMapperRegistry`](lib/application/audio/sound_event_mapper_registry.dart): adding a new variant is purely additive registration — `GameEngine`, use cases, `GameViewModel`, and `GameScreen` stay closed to modification. |
| **L — Liskov Substitution** | [`HexaLinesRules`](lib/domain/variants/hexa_lines/hexa_lines_rules.dart), [`HexaFitRules`](lib/domain/variants/hexa_fit/hexa_fit_rules.dart), and [`HexaMergeRules`](lib/domain/variants/hexa_merge/hexa_merge_rules.dart) are 100% interchangeable wherever `IGameRules<TCell, TMove, TState>` is expected; `GameEngine` and use cases contain zero `is HexaFitRules` or `switch (gameId)` conditionals. Likewise, `AuthenticatedUseCaseDecorator` and `PostResultSyncDecorator` substitute transparently for `IUseCase<TInput, TOutput>`. |
| **I — Interface Segregation** | [`IGameRules`](lib/domain/engine/rules/game_rules.dart) composes four small single-method interfaces (`IMoveValidator`, `IMoveApplier`, `IResolver`, `IOutcomeEvaluator`). Optional capabilities are segregated into [`IUndoable`](lib/domain/engine/capabilities/undoable.dart), [`IContinuable`](lib/domain/engine/capabilities/continuable.dart) / [`IContinuableRules`](lib/domain/engine/rules/continuable_rules.dart), [`ITimed`](lib/domain/engine/capabilities/timed.dart), [`IRandomSeeded`](lib/domain/engine/capabilities/random_seeded.dart), and [`IParGoals`](lib/domain/engine/progress/par_goals.dart) — so Hexa Lines never implements `IUndoable`, `IContinuable`, or `ITimed`. |
| **D — Dependency Inversion** | Every use case in [`lib/application/use_cases/`](lib/application/use_cases/) depends exclusively on pure-Dart ports (`IProgressRepository`, `ISavedSessionRepository`, `ILevelCatalogRepository`, `IAuthApiClient`, `IProgressSyncApiClient`, `ILeaderboardApiClient`, `ILeaderboardCacheRepository`, `IAudioService`, `IConnectivityMonitor`). Concrete implementations (`Sqlite*`, `Http*`, `AudioplayersAudioService`) are wired only in the composition root [`lib/infrastructure/di/providers.dart`](lib/infrastructure/di/providers.dart). |

```dart
// ISP + LSP in lib/domain/engine/rules/game_rules.dart:
// Four small contracts composed into one polymorphic Strategy without variant conditionals.
abstract interface class IGameRules<
  TCell,
  TMove extends IMove,
  TState extends IGameState<TCell>
>
    implements
        IMoveValidator<TCell, TMove, TState>,
        IMoveApplier<TCell, TMove, TState>,
        IResolver<TCell, TState>,
        IOutcomeEvaluator<TCell, TState> {}
```

---

## Design Patterns

All Gang of Four (GoF) patterns in the project are chosen to carry real architectural variability (especially **Strategy** and **Abstract Factory**, which power the generic engine):

| Pattern | Category | Role & Justification | Code |
|---|---|---|---|
| **Abstract Factory** *(mandatory)* | Creational | `IGameVariantFactory<TCell, TMove, TState>` produces a coherent family of variant rules, scoring, piece source, initial state, progress model, and optional undo history for `GameEngineAssembler`. | [`game_variant.dart`](lib/domain/engine/factory/game_variant.dart) · [`game_engine_assembler.dart`](lib/domain/engine/factory/game_engine_assembler.dart) |
| **Prototype** | Creational | Immutable `copy()` / `copyWith()` on `Board<TCell>`, `Piece<TCell>`, and variant states enables safe move previews, rotations, and snapshot restoration. | [`prototype.dart`](lib/domain/topology/prototype.dart) · [`board.dart`](lib/domain/topology/board.dart) · [`piece.dart`](lib/domain/topology/piece.dart) |
| **Composite** | Structural | `Piece<TCell>` groups axial `Coord` offsets and cell payloads into a single rotatable/translatable unit; `CustomShape` composes arbitrary level regions; `MergedLevelCatalogRepository` composes the bundled `CatalogLevelRepository` and the cached **Downloaded Level**s into one `ILevelCatalogRepository`, so callers cannot tell a merged catalog from a single one. | [`piece.dart`](lib/domain/topology/piece.dart) · [`custom_shape.dart`](lib/domain/topology/custom_shape.dart) · [`merged_level_catalog_repository.dart`](lib/adapters/levels/merged_level_catalog_repository.dart) |
| **Decorator** | Structural | Composes optional engine capabilities (`UndoableEngine`, `TimedEngine`, `TimedRulesDecorator`, `BonusMultiplierDecorator`) and library-free AOP use-case concerns (`AuthenticatedUseCaseDecorator`, `GuestFallbackUseCaseDecorator`, `PostResultSyncDecorator`, `LevelCatalogSyncLoggingDecorator`) without bloating core types. `GuestFallbackUseCaseDecorator` wraps the unchanged `AuthenticatedUseCaseDecorator` so the Leaderboard, which also works for Guests, runs the usual session-expiry flow and then retries once without a token. | [`undoable_engine.dart`](lib/domain/engine/capabilities/undoable_engine.dart) · [`timed_engine.dart`](lib/domain/engine/capabilities/timed_engine.dart) · [`rules_decorator.dart`](lib/domain/engine/rules/rules_decorator.dart) · [`authenticated_use_case_decorator.dart`](lib/application/use_cases/authenticated_use_case_decorator.dart) · [`guest_fallback_use_case_decorator.dart`](lib/application/use_cases/guest_fallback_use_case_decorator.dart) · [`post_result_sync_decorator.dart`](lib/application/sync/post_result_sync_decorator.dart) · [`level_catalog_sync_logging_decorator.dart`](lib/application/sync/level_catalog_sync_logging_decorator.dart) |
| **Adapter / Facade** | Structural | Pure-Dart ports (`IAudioService`, `IPreferencesRepository`, `IProgressRepository`, `IProfileProgressStore`, `ISavedSessionRepository`, `IAuthSessionRepository`, `IAuthApiClient`, `IProgressSyncApiClient`, `ILeaderboardApiClient`, `ILeaderboardCacheRepository`, `ILevelCatalogApiClient`, `IDownloadedLevelStore`, `IConnectivityMonitor`, `ILogger`) isolate `audioplayers`, SQLite, HTTP, `connectivity_plus`, `dart:developer` logging, and Riverpod UI behind clean boundaries. | [`audio_service.dart`](lib/application/ports/audio_service.dart) · [`connectivity_monitor.dart`](lib/application/ports/connectivity_monitor.dart) · [`providers.dart`](lib/infrastructure/di/providers.dart) |
| **Strategy** *(mandatory)* | Behavioral | Swaps rules (`IGameRules`), scoring (`IScoringPolicy`), piece generation (`IPieceSource`), state projection (`IVariantPresenter`), star calculation (`IStarRule`), domain-event sound mapping (`ISoundEventMapper`), and backend level mapping (`IDownloadedLevelMapper`, one per `gameId` in the `downloadedLevelMappersProvider` registry) without modifying engine or use cases. | [`game_rules.dart`](lib/domain/engine/rules/game_rules.dart) · [`scoring_policy.dart`](lib/domain/engine/rules/scoring_policy.dart) · [`piece_source.dart`](lib/domain/engine/random/piece_source.dart) · [`sound_event_mapper.dart`](lib/application/audio/sound_event_mapper.dart) · [`downloaded_level_mapper.dart`](lib/application/ports/downloaded_level_mapper.dart) |
| **Template Method** | Behavioral | `GameEngine.runTurn` defines the invariant turn pipeline (`validate → apply → resolveStep loop → score → evaluate → publish events`), delegating variant logic to `IGameRules` and `IScoringPolicy`. | [`game_engine.dart`](lib/domain/engine/core/game_engine.dart) |
| **State** | Behavioral | `IGamePhase` (`PlayingPhase`, `ResolvingPhase`, `PausedPhase`, `VictoryPhase`, `GameOverPhase`) enforces legal operations for move submission, pause/resume (including deferred pause during resolution), and terminal locks. | [`game_phase.dart`](lib/domain/engine/phases/game_phase.dart) |
| **Observer** | Behavioral | `IEventPublisher` / `IGameObserver` decouple turn execution from subscribers; `AudioGameObserver` batches synchronous turn events via microtask coalescing to trigger SFX cleanly, and `SyncCoordinator` and `LevelCatalogSyncCoordinator` subscribe to `IConnectivityMonitor` to retry pending cloud syncs and download new **Downloaded Level**s on connectivity regain. | [`event_publisher.dart`](lib/domain/engine/events/event_publisher.dart) · [`audio_game_observer.dart`](lib/application/audio/audio_game_observer.dart) · [`sync_coordinator.dart`](lib/application/sync/sync_coordinator.dart) · [`level_catalog_sync_coordinator.dart`](lib/application/sync/level_catalog_sync_coordinator.dart) |
| **Command + Memento** | Behavioral | `MoveCommand<TState>` + `GameSnapshot<TState>` (`GameSession` + `RandomSnapshot`) enable bounded undo/redo in `UndoableEngine` while preserving exact deterministic RNG replay. | [`move_command.dart`](lib/domain/engine/capabilities/move_command.dart) · [`undoable_engine.dart`](lib/domain/engine/capabilities/undoable_engine.dart) |
| **Iterator** | Behavioral | `HexTopology` / `HexBoard` expose uniform neighbor and 3-axis `Line` iteration across any `IBoardShape` without leaking internal storage. | [`hex_topology.dart`](lib/domain/topology/hex_topology.dart) · [`line.dart`](lib/domain/topology/line.dart) |
| **Registry** | Architectural | Open/Closed `gameId`- or `SoundCue`-keyed registries decouple variant discovery, UI adapters, session codecs, sound event mappers, and bundled audio assets. | [`game_variant_registry.dart`](lib/domain/engine/factory/game_variant_registry.dart) · [`variant_ui_registry.dart`](lib/infrastructure/ui/game/variant_ui_registry.dart) · [`sound_asset_registry.dart`](lib/infrastructure/audio/sound_asset_registry.dart) |

```dart
// Abstract Factory + Strategy assembly in GameEngineAssembler:
// One generic assembler wires any registered variant with its optional capabilities.
final assembled = GameEngineAssembler.assemble(
  factory: variantFactory,   // HexaLinesFactory | HexaFitFactory | HexaMergeFactory
  config: config,            // EndlessConfig(seed: ...) | LevelConfig(...)
  clock: clock,              // Provided for timed variants (Hexa Fit)
);
```

---

## Aspect-Oriented Programming (AOP)

Cross-cutting concerns are implemented **without AOP libraries** using the SOLID **Decorator** pattern over the uniform application contract [`IUseCase<TInput, TOutput>`](lib/application/use_cases/use_case.dart) (and over `IGameRules` / `IScoringPolicy` in the domain). Because use cases are generic across variants, wrapping a single use case automatically applies the aspect to **Hexa Lines, Hexa Fit, Hexa Merge, and any future variant**:

| Aspect | Decorator Class | Target Interface | Behavior |
|---|---|---|---|
| **Security & Session Enforcement** | [`AuthenticatedUseCaseDecorator<TInput, TOutput>`](lib/application/use_cases/authenticated_use_case_decorator.dart) | `IUseCase<TInput, TOutput>` | Verifies an active, non-expired `AuthSession` before invoking the inner use case and intercepts HTTP `401` (`SessionExpiredException`) centrally — clearing `AuthSession`, switching the active `Profile` back to `'guest'` without discarding local `Progress`, and notifying the UI. |
| **Guest Fallback** | [`GuestFallbackUseCaseDecorator<TInput, TOutput>`](lib/application/use_cases/guest_fallback_use_case_decorator.dart) | `IUseCase<TInput, TOutput>` | For use cases that also work without an account (the Leaderboard): with no `AuthSession` it calls the anonymous path directly; otherwise it calls the path wrapped in `AuthenticatedUseCaseDecorator` and, on `SessionExpiredException`, retries the anonymous path exactly once. |
| **Reactive Post-Result Cloud Sync** | [`PostResultSyncDecorator`](lib/application/sync/post_result_sync_decorator.dart) | `IUseCase<RecordGameResultInput, RecordGameResultOutput>` | Fires a non-blocking background cloud sync via `SyncCoordinator` after local `Progress` is saved on game completion or abandon-with-new-record, keeping `RecordGameResultUseCase` completely unaware of accounts or networking. |
| **Logging** | [`LevelCatalogSyncLoggingDecorator`](lib/application/sync/level_catalog_sync_logging_decorator.dart) | `ISyncLevelCatalog` (`IUseCase<String, LevelCatalogSyncResult>`) | Logs every skipped invalid **Downloaded Level** and offline (warning) or failed (error) **Level Catalog** syncs through the `ILogger` port (`DeveloperLogger`, `dart:developer`), keeping `SyncLevelCatalogUseCase` free of logger calls. A failing logger never breaks the sync. |
| **Time Limit Enforcement** | [`TimedRulesDecorator`](lib/domain/engine/rules/timed_rules_decorator.dart) | `IGameRules<TCell, TMove, TState>` | Adds a maximum duration guard via `ITimed`, rejecting moves with `Rejection.timeExpired` and transitioning to `GameStatus.lost` when time expires without modifying base rules. |
| **Dynamic Score Multiplier** | [`BonusMultiplierDecorator`](lib/domain/engine/rules/bonus_multiplier_decorator.dart) | `IScoringPolicy<TState>` | Scales any inner `IScoringPolicy` delta by a static or dynamic factor `(after, events) -> int` without editing variant scoring classes. |

```dart
// lib/infrastructure/di/providers.dart — aspects are composed at the DI root, never in business logic:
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
```

**Why Decorator over `IUseCase<TInput, TOutput>`?** Every decorated use case shares the uniform `Future<TOutput> call(TInput input)` interface, allowing multiple cross-cutting concerns (auth enforcement, post-result sync, level sync logging, and future metrics/caching decorators) to be stacked cleanly in `providers.dart` while preserving Liskov Substitution and zero coupling in `domain/` and `application/`.

---

## Backend Communication, Persistence & Level Catalog

### Backend REST + JWT Contract

Outbound network calls pass strictly through four pure-Dart application ports — [`IAuthApiClient`](lib/application/ports/auth_api_client.dart), [`IProgressSyncApiClient`](lib/application/ports/progress_sync_api_client.dart), [`ILevelCatalogApiClient`](lib/application/ports/level_catalog_api_client.dart) and [`ILeaderboardApiClient`](lib/application/ports/leaderboard_api_client.dart) — implemented in `lib/infrastructure/network/` using `package:http` and validated by JSON contract tests in [`test/contracts/`](test/contracts/):

```text
Use Cases ──► AuthenticatedUseCaseDecorator (AOP) ──► IAuthApiClient / IProgressSyncApiClient
                                                              │
                                        ┌─────────────────────┴─────────────────────┐
                                        ▼ API_BASE_URL set                          ▼ API_BASE_URL unset
                            HttpAuthApiClient / HttpProgressSyncApiClient   Unconfigured*ApiClient (offline stub)
                                        │ Authorization: Bearer <JWT>
                                        ▼
                            hexablock-backend (NestJS + PostgreSQL)
                                        ▲
                                        │ public, no JWT · If-None-Match: <ETag>
                            HttpLevelCatalogApiClient  (or UnconfiguredLevelCatalogApiClient when API_BASE_URL is unset)
                                        ▲
SyncLevelCatalogUseCase ◄── LevelCatalogSyncLoggingDecorator (AOP) ──► ILevelCatalogApiClient
```

| Port Method | Endpoint | Auth | Notes |
|---|---|---|---|
| `register` | `POST /api/v1/auth/register` | Public | Creates account and returns JWT `AuthSession` (`expiresInSeconds` + `user`); migrates local Guest progress once. |
| `login` | `POST /api/v1/auth/login` | Public | Authenticates by username/email + password; migrates local Guest progress monotonically. |
| `logout` | `POST /api/v1/auth/logout` | JWT | Best-effort stateless logout acknowledgement before clearing local `AuthSession`. |
| `fetchProgress` | `GET /api/v1/progress` | JWT | Pulls remote progress entries indexed by canonical `gameId`. |
| `fetchCatalog` | `GET /api/v1/levels?gameId={gameId}` | Public | Bare array of `{ gameId, levelNumber, difficulty, version, config }` ordered by `levelNumber`. Sends `If-None-Match` with the stored weak `ETag`; `304` → `LevelCatalogNotModified`. `429`, `5xx`, timeouts and a body that is not a JSON array → `NetworkUnavailableException`; an entry with an unreadable envelope (e.g. no `levelNumber`) is returned as rejected and skipped, not failing the rest; `400` / `422` → `ApiValidationException`. Runs for guests too. |
| `fetchLeaderboard` | `GET /api/v1/leaderboard?gameId={gameId}&levelNumber={n}&limit=50` | Optional JWT | Top 50 **Leaderboard Entries** in server order plus `currentPlayer` (the **Player Standing**, `null` for Guests); `levelNumber` only for level-based variants. `401` → `SessionExpiredException`; `400` / `422` → `ApiValidationException`; `5xx`, timeouts and malformed bodies → `NetworkUnavailableException`. |
| `upsertProgress` | `PUT /api/v1/progress/{gameId}` | JWT | Idempotent upsert with `gameId` in URL path and array `levelRecords` for level-based variants; merges monotonically (`BR-G3`). |

### Offline-First SQLite v6 & Multi-Profile Isolation

[`AppDatabase`](lib/infrastructure/persistence/app_database.dart) (schema v6, WAL journal mode, foreign keys enabled; `kIsWeb` volatile in-memory fallback per [`ADR-0009`](docs/adr/0009-local-sqlite-persistence.md), [`ADR-0012`](docs/adr/0012-auth-profile-isolation-and-progress-sync.md), and [`ADR-0014`](docs/adr/0014-continued-play-and-variant-progress-metrics.md)):
- **Profile isolation (`profile_id`):** Every `progress`, `progress_metrics`, `level_records`, `saved_sessions`, and `leaderboard_cache` row is scoped to `'guest'` or `account.id`. Switching accounts never leaks progress between players on a shared device.
- **Monotonic merge (`Progress.merge`):** Local and cloud records never regress — best score, stars, fewest moves, shortest elapsed time, and variant-agnostic `metrics` (`progress_metrics`, v6, `ON DELETE CASCADE` to `progress`, e.g. `hexa_merge`'s `highest_tile`) only improve.
- **Resumable endless sessions:** `HexaLinesSessionStateCodec` and `HexaMergeSessionStateCodec` registered in `SessionStateCodecRegistry` persist mid-game `SavedSession`s locally (including `SeededRandomSnapshot`). Leaving a level-based `Hexa Fit` session discards the attempt.
- **Downloaded Level cache (v4, [`ADR-0013`](docs/adr/0013-downloaded-levels-merge-and-offline-cache.md)):** `downloaded_levels(game_id, level_number, version, config_json)` stores each server `config` exactly as received (mapped on read), and `level_catalog_sync(game_id, etag)` stores the last `ETag`. The cache is device-wide, not per **Profile**, because levels are public. Web uses the in-memory twin.
- **Leaderboard cache (v5, `UC-017 E2`):** `leaderboard_cache(profile_id, game_id, level_number, payload_json, fetched_at_ms)` keeps the last ranking fetched per **Profile**, `gameId` and **Level Number** (one row per key, no expiry; `level_number = 0` for endless variants because SQLite treats `NULL`s in a primary key as distinct). The ranking is stored in the backend response shape. When the server cannot be reached the Leaderboard shows it with a "Data not up to date" notice. Web uses the in-memory twin.
- **Pending sync tracking:** Per-`(profile_id, game_id)` `pending_sync` flags allow `SyncCoordinator` to coalesce and retry offline completions automatically on connectivity regain, app foreground resume, startup, or manual sync.

### Single-Document Per-`gameId` Level Catalog

Level-based variants share one JSON schema in [`assets/levels/levels.json`](assets/levels/levels.json) (`{ "schemaVersion": 1, "games": { "hexa_fit": [ ... ] } }`, [`ADR-0011`](docs/adr/0011-level-catalog-schema-and-generic-level-list.md)):
- Loaded generically by [`CatalogLevelRepository`](lib/adapters/levels/catalog_level_repository.dart) using per-variant `ILevelMapper` implementations (`HexaFitLevelMapper`).
- Validates area invariants on load (`sum(piece areas) == shape area`) and skips corrupt/duplicate entries without breaking the rest of the catalog.
- **15 curated Hexa Fit levels** ship with embedded `solution` move sequences that [`bundled_fit_levels_test.dart`](test/integration/bundled_fit_levels_test.dart) replays through the real `GameEngine` until `GameStatus.won` — an unsolvable level cannot pass CI.

### Downloaded Levels (Published on the Backend)

[`ADR-0013`](docs/adr/0013-downloaded-levels-merge-and-offline-cache.md) adds levels published on the backend on top of the bundled ones:

- **Background, guest-friendly sync:** [`LevelCatalogSyncCoordinator`](lib/application/sync/level_catalog_sync_coordinator.dart) runs [`SyncLevelCatalogUseCase`](lib/application/use_cases/sync_level_catalog_use_case.dart) for every `gameId` with a registered downloaded-level mapper on app start, foreground resume and connectivity regain, always `unawaited`. It is single-flight: triggers during a pass coalesce into at most one queued follow-up, protecting the backend rate limit.
- **Merge by Level Number:** [`MergedLevelCatalogRepository`](lib/adapters/levels/merged_level_catalog_repository.dart) overlays the **Bundled Level**s with the **Downloaded Level**s of the same **Level Number** and appends new numbers. Nothing is removed or renumbered (BR-002-3). Only the contiguous run from 1 is offered; levels after a gap stay hidden until it is filled. The local `levelId` is always `formatLevelId(gameId, levelNumber)` (`hexa_fit_01`), shared with progress sync through [`LevelIdCodec`](lib/adapters/levels/level_id_codec.dart).
- **Per-level validation:** an invalid **Downloaded Level**, or a served entry whose envelope cannot be read (for example, without a `levelNumber`), is skipped and logged while the rest of the download applies. Its last valid cached version is kept when its **Level Number** is known, otherwise the **Bundled Level** is used. The player never sees a network error (UC-002 A1).
- **Fetch outcomes:** `200` replaces the cache; `200 []` clears it, so only the **Bundled Level**s remain; `304` is a no-op; network errors, timeouts, `429`, `5xx`, `400` and `422` leave the cache and `ETag` untouched. A changed catalog applies on the next read; a running game is never altered.

> ⚠️ **Known risk: weak backend `ETag`.** The backend derives `W/"levels-{gameId}-{count}-{maxVersion}"` from the level count and the highest `version` only. Editing a level's `config` without raising the highest `version` keeps the same `ETag`, so clients that hold it get `304` and never see the edit. The client mitigates this only partly: it does not store the `ETag` when any level was skipped, so the next sync does a full `GET`. Publishers should always bump `version` when they edit a level.

---

## Running Tests

The repository maintains **1,084 automated tests across 127 test suites**, following the mandatory hybrid layered strategy documented in [`docs/TESTING_ARCHITECTURE.md`](docs/TESTING_ARCHITECTURE.md) ([`ADR-0004`](docs/adr/0004-testing-strategy.md)):

| Suite Directory | Runner | Files | Tests | Focus & Doubles |
|---|---|---:|---:|---|
| [`test/domain/`](test/domain/) | `dart test` | 13 | 174 | Pure-Dart primitives, seeded invariants (6×60° rotation, neighbor symmetry, immutability, `maxResolutionSteps`), `GameEngine` tested with **`FakeCell` + `StubRules`**, and all 3 variant rule sets. Zero mocks. |
| [`test/application/`](test/application/) | `dart test` | 23 | 156 | Sociable generic use cases (including `GetLeaderboardUseCase` & `ListLevelNumbersUseCase`), `AudioGameObserver`, `SyncCoordinator`, `LevelCatalogSyncCoordinator`, and AOP decorators (`AuthenticatedUseCaseDecorator`, `GuestFallbackUseCaseDecorator`, `PostResultSyncDecorator`, `LevelCatalogSyncLoggingDecorator`) with hand-written in-memory fakes (`mocktail` only for the logger). |
| [`test/adapters/`](test/adapters/) | `dart test` | 33 | 298 | Flutter-free ViewModels (`LeaderboardViewModel`, `GameViewModel`, `HomeViewModel`, etc. sociable against real use cases + domain), variant presenters, SQLite row mappers (v1–v5), JSON session codecs, and network DTO round-trips. |
| [`test/integration/`](test/integration/) | `dart test` | 7 | 78 | In-memory end-to-end persistence/profile isolation round-trips, full solution replay of all 15 bundled Hexa Fit JSON levels, and downloaded **Level Catalog** sync outcomes (merge, `304`, `200 []`, failures, skipped/unreadable levels, gaps, restart). |
| [`test/contracts/`](test/contracts/) | `dart test` | 5 | 54 | Client–backend JSON/HTTP contract fixture tests for `/api/v1/auth/login`, `/api/v1/auth/register`, `/api/v1/auth/logout`, `/api/v1/progress`, `/api/v1/progress/{gameId}`, `/api/v1/levels?gameId=`, and `/api/v1/leaderboard` (including `levelNumber` mapping, `ETag` / `304`, `currentPlayer`, and error envelopes). |
| [`test/infrastructure/`](test/infrastructure/) | `flutter test` | 10 | 27 | DI provider wiring (`API_BASE_URL` switching, connectivity monitor per platform, in-memory profile/cache stores, sync logging), `ConnectivityPlusMonitor` transitions, and `DeveloperLogger`. |
| [`test/widget/`](test/widget/) | `flutter test` | 36 | 297 | Screen rendering, drag/drop & slide interactions, streak animations, audio cues, auth flows, progress and level sync triggers, downloaded levels, global **Leaderboard** (tabs, rank tiers, level selector, guest banner/registration, expired-session fallback, offline cache), and navigation using `ProviderScope` overrides + thin Widget Robots. |

### Testing Conventions

- **AAA (Given / When / Then)** and `should_<expected_result>_when_<condition>` naming, enforced by [`tool/check_architecture.py`](tool/check_architecture.py).
- **State over interaction:** assert observable state/results rather than internal calls; hand-written in-memory fakes for all persistence/API ports (zero real SQLite in tests).
- **Engine independence:** `GameEngine` and `UndoableEngine` are verified with [`FakeCell`](test/_support/fakes/fake_cell.dart) + [`StubRules`](test/_support/fakes/stub_rules.dart) + [`EngineScenario`](test/_support/scenarios/engine_scenario.dart) to prove zero coupling to any concrete variant.
- **Deterministic RNG:** `SeededRandom` (web-safe 32-bit Mulberry32) with opaque `RandomSnapshot` restoration; zero `Random()` or `DateTime.now()` calls in `domain/`.

```dart
// Real test from test/domain/engine/core/game_engine_test.dart (FakeCell + EngineScenario):
test('should_leave_session_untouched_and_publish_no_events_when_move_is_invalid', () {
  // Given
  final scenario = assembleScenario(rulesBuilder: (_) => StubRules());
  final initialSession = scenario.session;

  // When
  final result = scenario.play(const FakeMove.invalid());

  // Then
  expect(result.accepted, isFalse);
  expect(result.rejection?.code, equals('stub.invalid_move'));
  expect(result.events, isEmpty);
  expect(result.session, equals(initialSession));
});
```

### Commands

```bash
# 1. Clean Architecture import & test naming guards
python3 tool/check_architecture.py

# 2. Pure-Dart test suites (fast, millisecond feedback, with optional coverage)
dart test --reporter=expanded test/domain test/application test/adapters test/integration test/contracts
dart test --coverage=coverage test/domain test/application test/adapters test/integration test/contracts
python3 tool/summarize_coverage.py coverage

# 3. Flutter widget & infrastructure suites
flutter test --reporter=expanded test/widget test/infrastructure

# 4. Run a single targeted test by name
dart test test/domain/ --name should_leave_session_untouched
```

---

## CI/CD Pipeline

Two GitHub Actions workflows automate quality enforcement and Android delivery:

- **CI ([`.github/workflows/ci.yml`](.github/workflows/ci.yml))** — runs on every PR and push to `develop` / `main` (with branch concurrency cancellation):
  ```text
  architecture-guards (check_architecture.py)
  analyze             (flutter analyze --fatal-infos)
  test-pure-dart      (dart test + informational coverage summary)
  test-widget         (flutter test test/widget test/infrastructure)
          │
          ▼  (conditional on Flutter/Android/i18n changes on develop PRs; always on main)
  build-android       (flutter build apk --split-per-abi [--dart-define=API_BASE_URL] + artifact upload)
          │
          ▼
  ci-gate             (single required status check aggregating all jobs)
  ```
- **Release ([`.github/workflows/release.yml`](.github/workflows/release.yml))** — triggers on `main` pushes, `v*.*.*` tags, or manual dispatch: re-runs all verification checks, builds split-per-ABI release APKs (injecting `--dart-define=API_BASE_URL` when configured as a repository variable), generates `SHA256SUMS.txt`, and publishes a GitHub Release automatically.

---

## UI, Theme, Audio & Internationalization

- **Theme & Design Tokens ([`AppTheme`](lib/infrastructure/ui/theme/app_theme.dart)):** Material 3 Light (`#F4F8F5` surface / `#0F7659` primary) and Dark (`#0A1410` surface / `#5EEAD4` mint primary) forest-green palettes with dedicated `ThemeExtension` tokens (`HexaPalette`, `HexaMergePalette`, `HexaUiTokens`) and per-variant accents. Supports Light, Dark, and System modes persisted in SQLite.
- **Custom Hex Canvas ([`HexBoardWidget`](lib/infrastructure/ui/widgets/hex_board.dart)):** Shared pointy-top hexagonal renderer supporting drag-and-drop ghost previews (Lines & Fit), tap-to-select + 60° rotation bar (Fit), animated sliding/merging tiles + directional pad/swipes (Merge), and optional high-contrast tile labels.
- **Offline Procedural Audio ([`tool/generate_audio_assets.py`](tool/generate_audio_assets.py)):** 15 `.wav` sound effects under [`assets/audio/`](assets/audio/) synthesized deterministically using Python's standard library (`math`, `struct`, `wave`) — zero third-party audio assets or licensing risk. Played via pooled low-latency `AudioplayersAudioService` behind `IAudioService`, routed by `AudioGameObserver` and `SoundAssetRegistry` (`ADR-0010`).
- **Internationalization ([`lib/l10n/`](lib/l10n/)):** English ([`app_en.arb`](lib/l10n/app_en.arb)) and Spanish ([`app_es.arb`](lib/l10n/app_es.arb)) via `flutter_localizations` + `intl`. Switchable live in Settings; domain `Rejection` codes and API error codes are mapped to localized copy only at the presentation boundary.

---

## Third-Party Dependencies

All third-party packages are confined to outer layers (`infrastructure/` / `adapters/`) behind pure-Dart application ports (`AGENTS.md §7`, strictly enforced by [`tool/check_architecture.py`](tool/check_architecture.py)):

| Package | Layer | Justification |
|---|---|---|
| **`flutter_riverpod`** | `infrastructure/di/`, `infrastructure/ui/` | Scoped dependency injection and composition root ([`providers.dart`](lib/infrastructure/di/providers.dart)) bridging Flutter-free ViewModels to Flutter screens without singletons (`ADR-0003`). |
| **`sqflite`** & **`path`** | `infrastructure/persistence/` | Local WAL-mode SQLite v6 storage (`AppDatabase`) for `Progress`, `progress_metrics`, `LevelRecord`s, `SavedSession`s, `AppPreferences`, `AuthSession`, cached **Downloaded Level**s and cached **Leaderboard**s behind pure-Dart repository ports, with `kIsWeb` in-memory fallback (`ADR-0009`, `ADR-0012`, `ADR-0014`). |
| **`audioplayers`** | `infrastructure/audio/` | Low-latency pooled playback of the 15 bundled `.wav` SFX assets behind `IAudioService`, degrading gracefully on Web and headless test VMs (`ADR-0010`). |
| **`http`** | `infrastructure/network/` | REST + JWT transport in `HttpAuthApiClient`, `HttpProgressSyncApiClient`, `HttpLeaderboardApiClient`, and the public `HttpLevelCatalogApiClient` behind `IAuthApiClient`, `IProgressSyncApiClient`, `ILeaderboardApiClient`, and `ILevelCatalogApiClient`, gated by `--dart-define=API_BASE_URL` (`ADR-0012`). |
| **`connectivity_plus`** | `infrastructure/network/` | Real connectivity-regain events behind `IConnectivityMonitor` (`ConnectivityPlusMonitor`, used on Android and Web; other platforms keep the idle `ManualConnectivityMonitor`). Required by the explicit "sync on reconnect" requirement (UC-016, RF-013) for both **Progress** and the **Level Catalog** (`ADR-0013`). |
| **`flutter_localizations`** & **`intl`** | `infrastructure/ui/`, `lib/l10n/` | Official Flutter ARB localization runtime for live English and Spanish switching. |
| **`material_ui`** | `infrastructure/ui/` | Material 3 UI primitives and theming components confined strictly to Flutter UI widgets. |
| **`test`**, **`flutter_test`**, **`flutter_lints`**, **`flutter_launcher_icons`** *(dev)* | `test/` / tooling | Pure-Dart and widget test runners, static lint rules, and adaptive Android/Web launcher icon generation. |
| **`mocktail`** *(dev)* | `test/` only | Codegen-free mocks used strictly where the interaction **is** the observable behavior (AOP logging decorators, `ILogger`), as `ADR-0004` allows. Ports and repositories keep hand-written in-memory fakes. |

---

## AI Usage Documentation

AI assistance is transparently documented in [`AI_USAGE.md`](AI_USAGE.md) in compliance with Section 7 of the project specification:

- **Chronological audit trail:** **39 detailed entries** covering every significant architectural interview, specification, TDD implementation, performance diagnosis, UI redesign, test refactor, and code review — recording the task, paraphrased prompts, tangible outputs, team modifications, and lessons learned.
- **Tools & models used:** **Antigravity** (Gemini), **Claude Code** (Claude), and **OpenCode** (DeepSeek), used for structured design interviews (`/grill-me`), ADR drafting, TDD implementation, and two-axis code reviews (standards + spec compliance).
- **Human ownership & quality gates:** Architectural decisions (`ADR-0001`–`ADR-0014`), domain modeling (`GLOSSARY.md`), and bounded-generic boundaries are reviewed and owned by the team. Every AI-assisted change must pass `tool/check_architecture.py`, `flutter analyze --fatal-infos`, and the full pure-Dart + Flutter widget test suite before merging.

---

## Contributing

### Branching Workflow (Gitflow)

- **`main`** — stable release branch (protected; merges trigger release builds).
- **`develop`** — integration branch for completed features.
- **`feature/<topic>` · `fix/<topic>` · `docs/<topic>`** — short-lived topic branches merged into `develop` via Pull Request. No direct pushes to `main`.

### Commit Conventions (Conventional Commits)

All commits, PR titles, and documentation are written in **English** following [Conventional Commits](https://www.conventionalcommits.org/):

```text
type(scope): concise imperative subject
```

- **Types:** `feat`, `fix`, `refactor`, `test`, `docs`, `chore`, `ci`, `perf`
- **Scopes:** `engine`, `hexa-lines`, `hexa-fit`, `hexa-merge`, `ui`, `auth`, `sync`, `audio`, `persistence`, `ci`, `readme`
- **Examples:**
  - `feat(engine): add generic HexBoard with axial coordinates`
  - `feat(hexa-merge): implement six-direction slide fusion rule`
  - `fix(hexa-fit): preserve piece rotation across pool return`
  - `test(engine): add GameEngine unit tests with FakeCell`
  - `docs(readme): document bounded generics and AOP strategy`

### Pull Request Checklist

1. Run `python3 tool/check_architecture.py` (clean layer boundaries and `should_..._when_...` test names).
2. Run `flutter analyze --fatal-infos` (zero issues).
3. Run both `dart test` and `flutter test` suites and verify CI Gate is green.
4. Keep variant changes strictly additive — zero edits to `lib/domain/engine/` or generic `lib/application/` use cases.
5. Update `docs/` diagrams and append an entry to `AI_USAGE.md` for significant AI-assisted sessions.

---

## Project Structure

```text
lib/
├── domain/                   # Layer 1 — Pure Dart (0 Flutter / DB / HTTP / 3rd-party imports)
│   ├── topology/             #   Coord, HexTopology, Board<TCell>, HexBoard<TCell>, Piece<TCell>, Shapes
│   ├── engine/               #   GameEngine, IGameRules, IScoringPolicy, Phases, Events, Capabilities,
│   │                         #   SeededRandom, Progress, IGameVariantFactory, GameEngineAssembler, Registry
│   └── variants/             #   Self-contained variant packages:
│       ├── hexa_lines/       #     HexColor, LinesMove (PlacePiece | RotatePiece), LinesState, HexaLinesRules, HexaLinesFactory
│       ├── hexa_fit/         #     PieceId, FitMove, FitState, HexaFitRules, FitParStarRule, HexaFitFactory
│       └── hexa_merge/       #     Tile (IMergeable), Slide, MergeState<TCell>, HexaMergeRules, HexaMergeFactory
├── application/              # Layer 2 — Generic Use Cases, Ports, AOP Decorators & Sync
│   ├── use_cases/            #   Start/Submit/Undo/Redo/Continue/Persist/Record/Home/Levels/Auth/Sync,
│   │                         #   GetLeaderboardUseCase, ListLevelNumbersUseCase,
│   │                         #   AuthenticatedUseCaseDecorator, GuestFallbackUseCaseDecorator
│   ├── ports/                #   IProgressRepository, ISavedSessionRepository, ILevelCatalogRepository,
│   │                         #   IAuthApiClient, IProgressSyncApiClient, ILeaderboardApiClient,
│   │                         #   ILeaderboardCacheRepository, ILevelCatalogApiClient, IDownloadedLevelStore,
│   │                         #   IDownloadedLevelMapper, ILogger, IAudioService, IConnectivityMonitor, ...
│   ├── auth/                 #   Account, AuthSession, CredentialValidator, GuestProgressMigrator
│   ├── leaderboard/          #   Leaderboard, LeaderboardEntry, LeaderboardQuery
│   ├── sync/                 #   PostResultSyncDecorator & LevelCatalogSyncLoggingDecorator (AOP),
│   │                         #   SyncCoordinator, LevelCatalogSyncCoordinator
│   ├── audio/                #   SoundCue, AudioGameObserver, EngineSoundMapper, SoundEventMapperRegistry
│   └── preferences/          #   AppPreferences (theme, locale, SFX volume/mute)
├── adapters/                 # Layer 3 — Pure-Dart ViewModels, Presenters, Mappers & Codecs
│   ├── presentation/         #   GameViewModel, HomeViewModel, LevelListViewModel, LeaderboardViewModel,
│   │                         #   Auth/Login/Register/Settings VMs, IVariantPresenter + variant presenters
│   ├── persistence/          #   SQLite schema & row mappers (v1–v6), ProgressDto, SessionStateCodecRegistry
│   ├── levels/               #   CatalogLevelRepository, MergedLevelCatalogRepository, HexaFitLevelMapper,
│   │                         #   HexaFitDownloadedLevelMapper, LevelIdCodec, CatalogFitLevelCatalog
│   ├── network/              #   Auth/Progress/Level Catalog/Leaderboard DTOs, error & sync mappers
│   └── audio/                #   Variant SoundCues & ISoundEventMapper implementations
├── infrastructure/           # Layer 4 — Flutter UI, Riverpod DI, SQLite, HTTP & Audio Drivers
│   ├── di/                   #   providers.dart (composition root wiring all 4 layers)
│   ├── ui/                   #   Title/Home/Levels/Game/Leaderboard/Settings/Auth screens, HexBoardWidget,
│   │                         #   VariantUiAdapters, Theme
│   ├── persistence/          #   AppDatabase (SQLite v6 WAL), Sqlite* & InMemory* repositories, level and leaderboard caches
│   ├── network/              #   ApiConfig, Http{Auth,ProgressSync,Leaderboard,LevelCatalog}ApiClient,
│   │                         #   offline stubs, ConnectivityPlusMonitor
│   ├── logging/              #   DeveloperLogger (ILogger over dart:developer)
│   ├── audio/                #   AudioplayersAudioService, SoundAssetRegistry
│   └── levels/ · random/ · time/
└── l10n/                     # English & Spanish ARB files + generated AppLocalizations

test/
├── _support/                 # Builders · Scenarios (EngineScenario) · Harnesses · Mothers · Fakes · Robots · Fixtures
├── domain/                   # 13 suites (174 tests) — primitives, invariants, FakeCell engine, 3 variants
├── application/              # 23 suites (156 tests) — generic use cases, AOP decorators, sync, audio observer
├── adapters/                 # 33 suites (298 tests) — pure-Dart ViewModels, presenters, mappers & codecs
├── integration/              #  7 suites ( 78 tests) — in-memory persistence, 15 Fit JSON levels, level catalog sync
├── contracts/                #  5 suites ( 54 tests) — REST/JWT, levels, leaderboard & gameId JSON contract fixtures
├── infrastructure/           # 10 suites ( 27 tests) — DI wiring, connectivity monitor & logger
└── widget/                   # 36 suites (297 tests) — Flutter screens, gestures, animations, auth, leaderboard, sync & navigation

assets/
├── levels/levels.json        # Single per-gameId level catalog (15 validated Hexa Fit levels)
├── audio/                    # 15 deterministically generated offline .wav SFX assets
└── Hexa Suite Logo.png       # App launcher icon source

docs/                         # Diagrams (.svg/.drawio/.puml), ADRs, Use Cases, Extensibility & Testing guides
tool/                         # check_architecture.py · generate_audio_assets.py · summarize_coverage.py
```

---

## Additional Documentation

| Document | Contents |
|---|---|
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | Code-audited frontend architecture guide: 4-layer class inventory, backend HTTP/JWT & AOP contracts, end-to-end call flows, design patterns, and quick file index |
| [`docs/EXTENSIBILITY.md`](docs/EXTENSIBILITY.md) | Step-by-step guide and verification checklist for adding a 4th/5th variant without touching the engine |
| [`docs/TESTING_ARCHITECTURE.md`](docs/TESTING_ARCHITECTURE.md) | Mandatory hybrid layered testing methodology, naming rules, doubles policy, and templates |
| [`docs/adr/README.md`](docs/adr/README.md) | Index of Architecture Decision Records (`ADR-0001` through `ADR-0013`) |
| [`docs/use-cases/README.md`](docs/use-cases/README.md) | Consolidated specification of all 19 use cases (`UC-001`–`UC-019`) and traceability matrix |
| [`docs/REQUIREMENTS_CATALOG.md`](docs/REQUIREMENTS_CATALOG.md) | Functional requirements (`RF-001`–`RF-049`), non-functional requirements (`RNF-01`–`RNF-18`), and constraints |
| [`GLOSSARY.md`](GLOSSARY.md) | Ubiquitous domain language across topology, engine lifecycle, progress, accounts, and variants |
| [`docs/diagrams/`](docs/diagrams/) | High-resolution SVG diagrams and editable `.drawio` / `.puml` source files (including the Level Catalog sync diagram) |
| [`AI_USAGE.md`](AI_USAGE.md) | Complete chronological audit log of AI-assisted development |

---

## Team

UCAB · Software Development (NRC 15671) · 2026

- **Alessandro Ventresca**
- **Daniela Castaldo**
- **Mariangel Goncalves**

Flutter Client: [`hexablock-suite-team/hexablock-game`](https://github.com/hexablock-suite-team/hexablock-game) · Backend API: [`hexablock-suite-team/hexablock-backend`](https://github.com/hexablock-suite-team/hexablock-backend)

## License

[MIT](LICENSE)
