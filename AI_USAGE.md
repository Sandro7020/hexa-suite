# AI Usage Documentation

**Repository:** hexablock-game — HexaBlock Suite Game (Flutter client)
**Course:** Desarrollo de Software NRC 15671
**Last updated:** 2026-12-15

---

## Tools Used


| Tool                    | Model             | Role                                                                                                             |
| ----------------------- | ----------------- | ---------------------------------------------------------------------------------------------------------------- |
| OpenCode                | DeepSeek V4.1 Flash Free | Split and reorganize the use case specification into per-use-case files.                                  |
| OpenCode                | DeepSeek V4.1 Flash Free | Review, rewrite and index the architecture decision records.                                              |
| Antigravity             | Gemini 4 Neon (High) | Critically evaluate and redesign the frontend testing architecture across all Clean Architecture layers. |
| Antigravity             | Gemini 4 Neon        | Design interview (ADRs/glossary/spec) and TDD implementation of the pure-Dart generic domain engine.     |
| Antigravity             | Gemini 4 Neon        | Design interview, ADR-0007, spec (Issue #2), and TDD implementation of the Hexa Lines domain variant.    |
| Antigravity             | Gemini 4 Neon        | Plan and implement GitHub Actions CI workflow, Clean Architecture import guards, and coverage reporting. |
| Antigravity             | Gemini 4 Neon        | Design ADR-0008, implement Spec #5 end-to-end match flow (Home, GameScreen, Hexa Lines UI, drag-and-drop, resume), and resolve code-review findings. |
| Antigravity             | Gemini 4 Neon        | Re-enable conditional Android APK build in `.github/workflows/ci.yml` and add tag-triggered `.github/workflows/release.yml`. |
| Antigravity             | Gemini 4 Neon        | Design interview, Glossary update, Spec (Issue #15), and TDD implementation of the pure-Dart Hexa Merge domain variant. |
| Antigravity             | Gemini 4 Neon        | Spec #16 (Tickets #17–#21) TDD implementation making Hexa Merge playable end-to-end (generic Undo, UI adapter, controls, animations) and two-axis code-review fixes. |
| Antigravity             | Gemini 4 Neon (High) | Issue #24 TDD implementation of local SQLite persistence (`Progress`, `LevelRecord`, `SavedSession`, codec registry, `SeededRandomSnapshot`, `kIsWeb` fallback, and ADR-0009). |
| Antigravity             | Gemini 4 Neon (High) | Spec #27 (Tickets #28–#34) TDD implementation of SQLite v2 preferences, Settings screen, live theme & EN/ES switching, mid-game auto-pause, Open/Closed SFX audio architecture (`ADR-0010`), variant sound mappers, offline `.wav` assets, and two-axis code-review fixes. |
| Claude Code             | Claude Opus 5.5      | Design interview (glossary), Spec (Issue #25), TDD implementation of the pure-Dart Hexa Fit domain variant, and two-axis code-review fixes. |
| Claude Code             | Claude Opus 5.5      | Design interview to make Hexa Fit playable: glossary terms, ADR-0011, Spec (Issue #35) and tickets #36–#41. |
| Claude Code             | Claude Opus 5.5      | TDD implementation of the bundled Hexa Fit level catalog (Issue #36): 15 levels with verified solutions, generic catalog port and loader, two-axis code review. |
| Claude Code             | Claude Opus 5.5      | TDD implementation of the generic level list (Issue #37): `LoadLevelListUseCase`, `FindLevelUseCase`, `LevelListViewModel`, `LevelListScreen`, Home level progress and routing by `GameMode`, two-axis code review. |
| Claude Code             | Claude Opus 5.5      | TDD implementation of Hexa Fit level play (Issue #38): `HexaFitPresenter`, `HexaFitUiAdapter` (drag, rotate, remove), level config handoff, two-axis code review. |
| Claude Code             | Claude Opus 5.5      | TDD implementation of the Par HUD and level victory screen (Issue #39): `IParGoals`, `LocateLevelUseCase`, level context in `GameViewState`, Next level / Retry / Levels, two-axis code review. |
| Claude Code             | Claude Opus 5.5      | TDD implementation of generic redo (Issue #40): `RedoMoveUseCase`, `GameViewModel.redo()`, redo button on the shared Game screen, one-step redo for Hexa Merge, two-axis code review. |
| Claude Code             | Claude Opus 5.5      | TDD implementation of pause and background auto-pause for all variants (Issue #41): `GameViewModel.pause()` / `resume()`, `isPaused`, pause button and menu on the shared Game screen, lifecycle observer, two-axis code review. |
| Antigravity             | Gemini 4 Neon (High) | Integrate `feature/hexa-fit` into `feat/integrate-fit` (`develop` base), resolve conflicts & ADR-0011 collision, verify Hexa Fit SQLite `Progress`/`LevelRecord` persistence, and implement Hexa Fit SFX cues, mapper, and offline `.wav` assets. |
| Antigravity             | Gemini 4 Neon (High) | Diagnose and fix progressive gameplay lag across all three variants on Android/Web (`AudioplayersAudioService` `FramePositionUpdater` callback leak & `SoundPoolPlayer` LRU reuse, SQLite WAL mode, and hex board/label paint optimizations) with regression tests. |
| Antigravity             | Gemini 4 Neon (High) | Implement Issue #47 infrastructure-only UI/UX redesign (forest-green/mint theme & tokens, redesigned Home menu with per-variant cold accents & hex emblems, clean Game AppBar + shared action bar, borderless Hexa Fit Par HUD & live stars, board contrast, tap-to-select + rotate bar, and carousel piece pool) with TDD and two-axis code review. |
| Antigravity             | Gemini 4 Neon (High) | Plan and implement infrastructure-only UI polish for endless score bars (`HudMetricColumn`, always-visible Hexa Lines streak & borderless tray, highlighted Hexa Merge target), Victory/Game Over/Pause modals (`GameModalCard`, centered metric cards, rounded-rectangle buttons, side-by-side Fit Retry/Levels), and consistent Home-aligned `HexaAppBar` margins across Settings, Level List, and Game screens. |
| Antigravity             | Gemini 4 Neon (High) | Run `/grill-me` design interview and implement launch `TitleScreen` and `HomeEntryScreen` entry gate (animated radius-3 hex hero, light/dark theme and EN/ES persistence loading gate, dynamic variant strip, in-memory session dismissal, and widget tests). |
| Antigravity             | Gemini 4 Neon (High) | Implement Issue #53 test-only refactor of pure-Dart suites (`ApplicationGameHarness`, `GameTestHarness` presets, aggregate/variant Object Mothers, `EngineScenario.staged`, ViewModel suite decomposition, containment event assertions, and two-axis code review fixes). |
| Antigravity             | Gemini 4 Neon (High) | Implement Spec #54 (Tickets #55–#60) end-to-end: ADR-0012, SQLite v3 multi-Profile isolation, startup `AuthSession` restoration, REST + JWT auth and progress clients with JSON contract tests, `LoginScreen` and `RegisterScreen`, monotonic cloud `Progress` sync, library-free AOP `AuthenticatedUseCaseDecorator` and `PostResultSyncDecorator`, Sign Out with offline confirmation, `SyncCoordinator` automatic triggers, and two-axis code review fixes. |
| Antigravity             | Gemini 4 Neon (High) | Align REST auth and progress sync adapters, HTTP clients, DI wiring, and JSON contract tests with the live NestJS OpenAPI specification (`/api/v1/auth/*`, `/api/v1/progress`, `/api/v1/progress/{gameId}`). |
| Antigravity             | Gemini 4 Neon (High) | Plan and implement Hexa Lines 60° piece rotation (`LinesMove`, `RotatePiece`, `PieceRotated`, rotation-aware defeat evaluation), replace the 29 pre-rotated catalog entries with 13 canonical base shapes (+3-cell V-bend, +4-cell L-hook, +4-cell inverted L-hook), wire `pieceRotate` SFX, and extract a shared `PieceRotateBar` widget reused by Hexa Fit and Hexa Lines. |
| Claude Code             | Claude Opus 5.5      | Design interview (glossary, ADR-0013), Spec #67 and tickets #68–#75, then TDD implementation of background Hexa Fit **Level Catalog** download, SQLite v4 offline cache, merge with the **Bundled Level**s, logging decorator, `connectivity_plus` reconnect detection, resume/reconnect triggers, documentation, and two-axis code review per ticket. |
| Claude Code             | Claude Opus 5.5      | Design interview for the **Leaderboard** (glossary terms, UC-017 deviation for Guests), Spec #76 and tickets #77–#81, then TDD implementation of the Leaderboard screen per ticket with a two-axis code review. |
| Antigravity             | Gemini 4 Neon (High) | Two-axis Standards + Spec code review of PR #82 (`feat/remote-levels-sync`) and PR #83 (`feature/leaderboard`), and remediation of all findings on `fix/levels-sync-and-leaderboard-review`. |
| Antigravity             | Gemini 4 Neon (High) | Implement Spec #1 (ADR-0014, Tickets #2–#5): `Tile.maxValue` $2^{20}$ cap & compact board labels, opt-in `IContinuableRules`/`IContinuable` Continued Play after Victory, continuable Victory `SavedSession` preservation & Home discard, generic monotonic `Progress.metrics` (SQLite v6 `progress_metrics`), progressive `Target Tile` derivation from `Highest Tile`, and local REST API follow-up backlog. |

---

## Usage Log Template

### Entry XXX — Task overview title

**Task:** description of the asked task.

**Session Prompts (paraphrase):** paraphrasing of the session user's prompts to complete the task at hand.

**Result obtained:** tangible results obtained. Files/Folders, code, tests, compilation. 

**Team modifications:** description for the team's asked modifications to the provided implementation. There could be none.

**Lessons learned:** what is the lesson learned behind the session?

## Usage Log

### Entry 001 — Split the use case specification into one file per use case

**Task:** Segregate `USE_CASE_SPEC.md` (consolidated v3.1) into `docs/use-cases/`, creating one file per use case and a separate first file for the specification principles and conventions.

**Session Prompts (paraphrase):** "Segregate into individual files for each use case from USE_CASE_SPEC.md into docs/use-cases/. Include the principles and conventions as the first separate file."

**Result obtained:** Created `docs/use-cases/README.md` (index of the 19 use cases plus the traceability matrix), `docs/use-cases/00-principles-and-conventions.md` (actors, canonical `gameId` table and transversal BR-G rules) and 19 files `UC-001-<slug>.md` through `UC-019-<slug>.md`. Each file keeps the original ID, actors, goal, status, requirements, preconditions, flows, postconditions, business rules and Given/When/Then acceptance criteria. Content was split mechanically from the source and verified: all 19 bodies match the original, all 54 acceptance criteria are present and every index link resolves.

**Team modifications:** None.

**Lessons learned:** Splitting documentation mechanically from the canonical source avoids transcription drift, and a per-directory index keeps the traceability matrix discoverable. The SDD recommendation to split UC-004 into `UC-004a`–`UC-004c` per variant remains recorded in its status line but was not applied, because the request was one file per use case.

### Entry 002 — Review and rewrite the ADRs

**Task:** Assess whether the three ADRs in `docs/adr/` were well specified, explain how to detail them, and apply the proposed rewrites.

**Session Prompts (paraphrase):** "Are the ADRs under docs/adr/ well specified? How to detail them?" and then "Apply the rewrites."

**Result obtained:** Reviewed the three ADRs against `ADR-FORMAT.md`, `AGENTS.md` and `REQUIREMENTS_CATALOG.md`. Found missing rationale, consequences that restated the decision instead of following from it, no rejected alternatives, an ambiguous iOS scope, an undefined meaning of "pure Dart", and a contradiction between ADR-0003 and the layering table in AGENTS.md. Rewrote `0001-platform-scope.md`, renamed `0002-domain-limitation.md` to `0002-domain-purity.md`, and renamed `0003-presentation-layer-infrastructure.md` to `0003-presentation-mvvm.md`, each now with Context, a falsifiable Decision, Considered Options and Consequences that include an enforcement mechanism. Added `docs/adr/README.md` as an index with the pending ADR candidates. No code or tests changed.

**Team modifications:** None.

**Lessons learned:** An ADR that only states the decision cannot be used to defend it or to detect a violation. Two checks keep them useful: every consequence must stop making sense if the decision is removed, and every deliberate deviation from the obvious path must name the rejected alternative. Reviewing the ADRs against the layering rules also surfaced an undecided question (whether a ViewModel may be a Riverpod `Notifier`), which is exactly the kind of trade-off that belongs in an ADR.

### Entry 003 — Revisit and redesign the testing architecture

**Task:** Evaluate whether the uniform 3-level Testing Architecture in `docs/TESTING_ARCHITECTURE.md` fits the pure-Dart, non-DDD game engine in `docs/domain-engine-class-diagram.puml`, explore alternatives through a structured design interview, and update the testing documentation, agent rules, and ADRs.

**Session Prompts (paraphrase):** "Check AGENTS.md, docs/TESTING_ARCHITECTURE.md, and docs/domain-engine-class-diagram.puml. Knowing the diagram covers only the domain layer and the domain does not follow DDD, is this the best testing option and what are the alternatives? Grill me on the design decisions." Follow-up: "Avoid using a real DB for persistence and level loading tests, then apply the agreed decisions to the docs."

**Result obtained:** Rewrote `docs/TESTING_ARCHITECTURE.md` with a hybrid layered testing strategy (Classical-school unit tests + fluent board/piece builders + generic `EngineScenario` + deterministic seeded invariants in `domain/`; sociable use-case and ViewModel tests with in-memory fakes, pragmatic harnesses, and `mocktail` strictly at unmanaged boundaries/AOP; in-memory integration + JSON level validation without a real DB; lightweight JSON/OpenAPI contract fixtures; Widget Robots in `flutter_test`; informational CI coverage). Synced §4 of both `AGENTS.md` and `CLAUDE.md`, created `docs/adr/0004-testing-strategy.md`, and indexed it in `docs/adr/README.md`. No application code changed.

**Team modifications:** Directed the strategy away from using an in-memory SQLite database (`sqflite_common_ffi`) for persistence and level loading tests in favor of pure in-memory fakes, mapper round-trips, and real JSON level loading.

**Lessons learned:** Importing a backend DDD 3-level testing framework wholesale onto an immutable hexagonal game engine adds ceremony to pure value objects and obscures spatial setups. Matching test abstractions to each layer's real complexity (while keeping the written project spec's AAA, naming, fake-cell, and determinism guarantees) gives higher refactor resistance with less boilerplate.

### Entry 004 — Implement the pure-Dart generic domain engine (Issue #1)

**Task:** Implement the complete variant-agnostic pure-Dart domain engine in `lib/domain/` following Issue #1 (`feat(engine): implement generic pure-Dart domain engine`), `docs/domain-engine-class-diagram.puml`, `ADR-0002`, `ADR-0004`, `ADR-0005`, and `ADR-0006`, using red-green TDD at the agreed testing seams and updating the domain class diagram in sync.

**Session Prompts (paraphrase):** Run `/grill-with-docs` to resolve coordinate, decorator, lifecycle, progress, and factory design details for the generic domain engine; run `/to-spec` to publish Issue #1; then run `/implement` to build the pure-Dart generic engine and its test suite autonomously.

**Result obtained:**
- Implemented all eight pure-Dart domain packages under `lib/domain/` (`topology/`, `engine/{core,rules,random,events,phases,capabilities,progress,factory}/`) plus barrel export `lib/domain/domain.dart`: pointy-top axial `Coord` / `HexDirection` / `Line` / `HexTopology` / `HexagonShape` / `CustomShape` / `Piece` / `Board` / `HexBoard`; `GameEngine` turn pipeline with `maxResolutionSteps = 100`, deferred pause during `ResolvingPhase`, atomic exception rollback, `restore()`, and `IGamePhase` state hierarchy; segregated `IGameRules`, `RulesDecorator`, `TimedRulesDecorator`, `IScoringPolicy`, and `BonusMultiplierDecorator`; web-safe 32-bit `SeededRandom` with opaque `RandomSnapshot`, `RandomPieceSource`, and `FixedPieceSource`; snapshot-safe `EventPublisher` and engine events (`MovePlayed`, `MoveUndone`, `MoveRedone`, `Victory`, `GameOver`); `UndoableEngine`, `BoundedUndoHistory(limit, allowRedo)`, `MoveCommand`, `IClock`, and `TimedEngine`; monotonic `Progress` / `LevelRecord`, `HighScoreProgress`, and `LevelStarsProgress`; and `IGameConfig`, `IGameVariantFactory`, `AssembledGame`, `GameEngineAssembler`, and `GameVariantRegistry`.
- Added explicit `test` dev dependency in `pubspec.yaml` and built pure-Dart test support (`test/_support/{fakes,builders,scenarios}/`) and test suites under `test/domain/` using `FakeCell` + `StubRules` and seeded invariant loops.
- Synced `docs/domain-engine-class-diagram.puml` with ADR-0005 and ADR-0006 contracts.
- Verified all tests pass via `dart test test/domain/`, zero issues from `dart analyze`, and zero forbidden imports or nondeterministic calls (`Random()`, `DateTime.now()`) in `lib/domain/`.

**Team modifications:** Directed terminal phase policy so `GameOver` and `Victory` strictly disallow undo/redo across all variants (reflected in `UC-005` and `UndoableEngine`) and approved the testing seams before implementation.

**Lessons learned:** Using 16-bit split multiplication in `SeededRandom` (Mulberry32) guarantees identical deterministic output across 64-bit Dart VM and JS/Web runtimes while supporting opaque state snapshots. Returning an explicit `AssembledGame` capability bundle from `GameEngineAssembler` prevents decorator stacking (`TimedEngine(UndoableEngine(GameEngine))`) from hiding inner optional capability interfaces behind `IGameEngine`.

### Entry 005 — Design and implement the Hexa Lines domain variant (Issue #2)

**Task:** Specify and implement the first concrete `IGameVariantFactory` instantiation—**Hexa Lines** (`hexa_lines`)—in the pure-Dart domain layer alongside the ADR-0007 factory/assembler RNG and piece-source wiring refinement, following red-green TDD and keeping `GameEngine`, `Board`, and `lib/domain/domain.dart` completely variant-agnostic.

**Session Prompts (paraphrase):** Run `/grill-with-docs` to design the Hexa Lines variant domain definitions against the project specification; run `/to-spec` to publish Issue #2 (`feat(hexa-lines): add Hexa Lines variant domain definitions`); commit the glossary/ADR-0007 docs; and run `/implement #2` with TDD and code review.

**Result obtained:**
- Added Hexa Lines terms (**Tray**, **Combo**, **Streak**) to `GLOSSARY.md` and recorded and indexed `docs/adr/0007-factory-rng-and-piece-source-wiring.md`.
- Refined `IGameVariantFactory` (`createRules`, `createInitialState`) and `GameEngineAssembler.assemble` per ADR-0007 so a single `IRandomSource` and `IPieceSource` instance are shared across initial deal and rule refills, verified by new assembler contract tests in `test/domain/engine/factory/variant_registry_test.dart`.
- Implemented the pure-Dart `hexa_lines` variant under `lib/domain/variants/hexa_lines/` (`hex_color.dart`, `place_piece.dart`, `lines_state.dart`, `hexa_lines_events.dart`, `hexa_lines_catalog.dart`, `hexa_lines_rules.dart`, `hexa_lines_scoring.dart`, `hexa_lines_factory.dart`, and barrel `hexa_lines.dart`) with a 29-piece 1-to-5-cell connected polyhex catalog, simultaneous multi-axis line clearing, combo/streak scoring (`placedCells + 10 * lines^2 * streak`), fixed-slot tray replenishment, and anchor-independent defeat evaluation.
- Added catalog, factory, gameplay, scoring, decorator composition, defeat, pause/resume, and deterministic seeded invariant tests under `test/domain/variants/hexa_lines/`.
- Synced `docs/domain-engine-class-diagram.puml` with ADR-0007 signatures and Hexa Lines domain classes and events.

**Team modifications:** Directed invalid move rejections in Hexa Lines to stay generic via `Rejection.invalidMove` rather than adding variant-specific rejection codes, and confirmed the `EngineScenario.assemble` + `GameEngineAssembler` testing seams.

**Lessons learned:** Checking whether a placement completes any line during `HexaLinesRules.apply` allows `LinesState` to reset `streak` cleanly on non-clearing turns without adding hidden internal resolution fields or extra `resolveStep` passes. Designing a radius-2 test board with one isolated empty cell per `q`, `r`, and `s` axis avoids accidental boundary-line clears when testing mid-tray and post-refill defeat detection.

### Entry 006 — Add GitHub Actions CI workflow and Clean Architecture guard scripts

**Task:** Propose, plan, and implement a GitHub Actions CI workflow (`.github/workflows/ci.yml`) and reusable guard/coverage scripts (`tool/check_architecture.py`, `tool/summarize_coverage.py`) to validate pull requests and pushes targeting `develop` and `main`, enforcing Clean Architecture purity (`ADR-0002`, `ADR-0003`), hybrid testing suites with informational coverage (`ADR-0004`), static analysis, and conditional Android APK builds (`ADR-0001`).

**Session Prompts (paraphrase):** "Use `/plan` to propose a CI/CD workflow to protect pushing towards `develop` and later `main`." Approved the plan with the following decisions: commit directly on `feature/generic-engine`, keep conditional Android APK builds on PRs to `develop` (always building on `main`, pushes, and Flutter/Android/CI diffs), omit `dart format` enforcement, and defer the tag-triggered `release.yml` CD workflow until the first game variant is implemented.

**Result obtained:**
- Created `.github/workflows/ci.yml` targeting `develop` and `main` (PR, push, and `workflow_dispatch`) with 6 jobs: `Architecture Guards`, `Static Analysis` (`flutter analyze --fatal-infos`), `Pure-Dart Tests & Coverage` (`dart test` + informational `$GITHUB_STEP_SUMMARY` table), `Widget Tests` (auto-skips gracefully until Flutter widget tests exist), conditional `Android APK Build` (JDK 17 + Gradle cache + APK artifact upload), and a single `CI Gate` aggregator job for Branch Protection.
- Created `tool/check_architecture.py` to enforce `lib/domain/**`, `lib/application/**`, `lib/adapters/**`, and `test/domain/**` import boundaries, ban unseeded `Random()` / `DateTime.now()` in `domain/`, and check `should_<result>_when_<condition>` test naming.
- Created `tool/summarize_coverage.py` to parse Dart VM JSON / LCOV coverage into a layer-grouped Markdown table with no hard percentage gate (`ADR-0004`).
- Verified locally: YAML structure validation, 9/9 synthetic violation negative tests (0 false positives) + clean repo scan, `flutter analyze --fatal-infos` (0 issues), 72/72 pure-Dart tests passing, and informational coverage table generation (`lib/domain`: 561/742 lines, 75.6%).

**Team modifications:** Directed implementation onto `feature/generic-engine`, omitted `dart format` from CI, kept conditional Android APK builds on PRs to `develop`, and deferred `release.yml` until the first variant exists.

**Lessons learned:** Querying the GitHub rulesets API up front revealed that private repositories on GitHub Free cannot enable server-side Branch Protection Rules (`HTTP 403`), allowing the team to plan switching visibility or activating GitHub Education/Team while still getting automated CI checks immediately via a single `CI Gate` job. Writing negative synthetic tests for the architecture guard script caught an off-by-one line number bug caused by matching a leading newline before `import`.

### Entry 007 — Implement end-to-end Start Game & Match Flow for Hexa Lines and resolve code-review findings (Spec #5)

**Task:** Implement the complete offline playable vertical slice on `start_game_match_flow` (ADR-0008, generic application use cases, pure-Dart `HomeViewModel` / `GameViewModel` / `HexaLinesPresenter`, shared Flutter `HomeScreen` / `GameScreen`, pointy-top `HexBoardWidget` + `HexGeometry`, `HexaLinesUiAdapter` with drag-and-drop and tap-to-place, Game Over overlay, mid-session resume, and EN/ES localization) with zero edits to `lib/domain/`, and fix all findings raised by the two-axis Standards + Spec code review.

**Session Prompts (paraphrase):** Design and implement Spec #5 (`start_game_match_flow`) keeping the engine, use cases, ViewModels, and shared screens strictly variant-agnostic; run a two-axis code review; then resolve all review findings: enforce immutable view state (`ADR-0003`) by removing public `runningGame`/`engine` getters on `GameViewModel` and deriving `lastClearedCoords` in `HexaLinesPresenter`, deduplicate placement preview helpers, eliminate the OCP `gameId` switch in `variant_l10n.dart` via `IVariantUiAdapter`, move the Hexa Lines `Streak` badge into the shared HUD accessory slot, add smooth animated snap-back (~180ms `Curves.easeOutCubic`) on invalid/cancelled drags, avoid flagging `sessionSaveFailed` when terminal `SavedSession.delete` throws, align `_localizeRejection` with domain `Rejection` constants and clean dead ARB keys, deduplicate `HexGeometry._unitBounds`, remove the test-only `onSelectVariant` hook, and update `docs/EXTENSIBILITY.md` and `AI_USAGE.md`.

**Result obtained:**
- Implemented and refined the Clean Architecture application (`lib/application/`), pure-Dart presentation (`lib/adapters/presentation/`), and Flutter UI (`lib/infrastructure/`) layers with zero edits to `lib/domain/`:
  - `IVariantPresenter.present` accepts optional `lastEvents` so `GameViewModel` passes turn events generically and `HexaLinesBoardView` exposes immutable `lastClearedCoords` plus deduplicated `previewPlacement`/`canPlace`/`previewCoords`.
  - Removed mutable `runningGame`/`engine` public getters from `GameViewModel`; `HexaLinesSessionController.previewPlacement` reads strictly from `viewModel.state.boardView`.
  - Added `localizedTitle`, `localizedDescription`, and optional `buildHudAccessory` to `IVariantUiAdapter`, removing the `gameId` switch from `variant_l10n.dart` and rendering the Hexa Lines `Streak` badge inside the shared `_GameHudBar`.
  - Added smooth 180ms `Curves.easeOutCubic` piece snap-back animation in `_HexaLinesPlayArea` using per-slot `GlobalKey`s and `TickerProviderStateMixin`, cancelling cleanly on new drags or resolution locks.
  - Scoped `SubmitMoveUseCase` `sessionSaveFailed` strictly to `GameStatus.playing` checkpoints, switched `GameScreen._localizeRejection` to domain `Rejection` constants, removed dead ARB keys, and regenerated `AppLocalizations` via `flutter gen-l10n`.
  - Extracted `HexGeometry._unitBounds`, removed the test-only `onSelectVariant` hook from `MainApp`/`HomeScreen`, and updated `HomeScreen` tests to assert real navigation to `GameScreen` with `progressRepository.saveCount == 0`.
  - Documented the variant extension workflow in `docs/EXTENSIBILITY.md`.
- Verified `python3 tool/check_architecture.py` (0 violations), `flutter analyze --fatal-infos` (0 issues), `dart test test/domain test/application test/adapters`, `flutter test test/widget`, and empty `git diff develop...HEAD -- lib/domain/`.

**Team modifications:** Applied all two-axis code review recommendations across presentation purity, OCP localization, HUD placement, animated drag snap-back, terminal session-delete error handling, and documentation.

**Lessons learned:** Keeping `GameViewModel` free of public mutable domain/engine accessors and projecting event-derived UI data (`lastClearedCoords`) inside `IVariantPresenter.present(state, lastEvents: ...)` prevents subtle `ADR-0003` boundary leaks in Flutter adapters. Putting variant copy and optional HUD accessories behind `IVariantUiAdapter` keeps `HomeScreen`, `GameScreen`, and `variant_l10n.dart` genuinely Open/Closed with zero `gameId` switches.

### Entry 008 — Re-enable Android APK CI build and add tag-triggered Release workflow

**Task:** Add the Android APK build job back into `.github/workflows/ci.yml` and create the tag-triggered CD workflow `.github/workflows/release.yml` now that the first playable variant (Hexa Lines) and i18n scaffolding (`flutter: generate: true`, `l10n.yaml`, `lib/l10n/*.arb`) are in place.

**Session Prompts (paraphrase):** "Now I'd like to add the Android APK build to the CI/CD pipeline in `.github/workflows/ci.yml`, now that I have a minimal product." Follow-up: "Yes, also the release."

**Result obtained:**
- Updated `.github/workflows/ci.yml`:
  - Restored `fetch-depth: 0` and the `android-filter` step (`should_build_android` output) in `architecture-guards`, extending the PR-to-`develop` path filter to include `l10n.yaml` alongside `lib/main.dart`, `lib/infrastructure/`, `lib/l10n/`, `android/`, `pubspec.(yaml|lock)`, and `.github/workflows/ci.yml`.
  - Added the `build-android` job (`Android APK Build`) running after `architecture-guards`, `analyze`, `test-pure-dart`, and `test-widget` with JDK 17 (`temurin`), Gradle caching (`gradle/actions/setup-gradle@v4`), Flutter caching, `flutter build apk --release` on `main` / `--debug` on other branches, and APK artifact upload (`retention-days: 7`).
  - Wired `build-android` back into `ci-gate` so required builds must succeed while conditionally skipped builds pass cleanly.
- Created `.github/workflows/release.yml` triggered on pushes/PR merges to `main`, `v*.*.*` git tags, and `workflow_dispatch`:
  - Runs a `verify` gate (Clean Architecture guards, `flutter analyze --fatal-infos`, pure-Dart tests, and Flutter widget tests) before building.
  - Resolves the release tag from `pubspec.yaml` + `github.run_number` (`v<version>-build.<run_number>`) on `main` / manual runs or uses the pushed tag directly.
  - Builds a universal release APK (`flutter build apk --release`), packages `dist/hexablock-<tag>.apk` with `SHA256SUMS.txt`, uploads a workflow artifact (14-day retention), and publishes a GitHub Release via `gh release create` (using least-privilege `contents: write` scoped only to `release-android`).
- Verified YAML syntax for both workflows and ran `python3 tool/check_architecture.py` (0 violations).

**Team modifications:** Requested adding `.github/workflows/release.yml` alongside the CI APK build.

**Lessons learned:** Checking `android/settings.gradle.kts` (AGP 9.3.1) and `android/gradle/wrapper/gradle-wrapper.properties` (Gradle 9.5.0) confirmed JDK 17 satisfies the Gradle/AGP 9.x baseline and matches `android/app/build.gradle.kts`. Using `gh release create` with job-scoped `contents: write` avoids third-party release action dependencies while supporting idempotent re-runs via `--clobber` and automatic pre-release detection for hyphenated SemVer tags.

### Entry 009 — Design and implement the Hexa Merge domain variant (Issue #15)

**Task:** Specify and implement Step 1 (pure-Dart Domain Layer) for the **Hexa Merge** (`hexa_merge`) variant following `docs/EXTENSIBILITY.md` and Issue #15 (`feat(hexa-merge): add pure-Dart domain definitions for Hexa Merge variant`), with zero edits to `lib/domain/engine/` or `lib/application/`.

**Session Prompts (paraphrase):** Run `/grill-with-docs` to resolve all design decisions for Hexa Merge in the domain layer following `docs/EXTENSIBILITY.md` (setting spawn probability to 80% `2` / 20% `4` and confirming bounded generics, `Slide(HexDirection)`, leading-edge-first single-merge-per-turn rules, skip-spawn on victory, and single-step undo without redo); publish the spec as Issue #15 via `/to-spec`; then run `/implement` on Issue #15 with TDD and a two-axis code review.

**Result obtained:**
- Added Hexa Merge domain terms (**Tile**, **Slide**, **Merge**, **Target Tile**) to `GLOSSARY.md` and published GitHub Issue #15.
- Implemented the pure-Dart `hexa_merge` variant under `lib/domain/variants/hexa_merge/` (`tile.dart`, `slide.dart`, `merge_state.dart`, `hexa_merge_events.dart`, `hexa_merge_rules.dart`, `hexa_merge_scoring.dart`, `hexa_merge_factory.dart`, and barrel `hexa_merge.dart`):
  - Immutable `Tile` (`IMergeable<Tile>`, `Comparable<Tile>`) enforcing power-of-two values `>= 2`.
  - Compile-time-safe `Slide(HexDirection)` mapping onto the three hexagonal axes (`q`, `r`, `s` per ADR-0005).
  - Bounded-generic `MergeState<TCell extends IMergeable<TCell>>` and `HexaMergeRules<TCell extends IMergeable<TCell>>` with six-direction simultaneous sliding, leading-edge-first single-merge-per-turn fusion, no-op rejection (`Rejection.invalidMove`), deterministic post-slide spawning (80% `2` / 20% `4`), skip-spawn on victory, and victory-over-deadlock outcome evaluation.
  - Generic domain events (`TileMovement<TCell>`, `TilesSlid<TCell>`, `TileMerged<TCell>`, `TileSpawned<TCell>`) and stateless `HexaMergeScoringPolicy`.
  - `HexaMergeFactory` (`gameId = 'hexa_merge'`, radius-2 board, target `2048`, 2 initial tiles, `HighScoreProgress`, `BoundedUndoHistory(limit: 1, allowRedo: false)`, `createPieceSource() => null`).
- Added 30 pure-Dart unit, gameplay, empty-board, undo/RNG-restore, seeded-invariant, and bounded-generic `FakeMergeable` tests under `test/domain/variants/hexa_merge/`.
- Updated `docs/domain-engine-class-diagram.puml` to reflect `Slide(direction : HexDirection)`, `HexaMergeScoringPolicy`, `TileMovement`, `TilesSlid`, and `TileSpawned`.
- Resolved all two-axis Standards + Spec code-review findings (extracted `_orderedLines` and hoisted `TileMovement` recording in `HexaMergeRules`, used `Tile.compareTo` in `HexaMergeFactory`, tightened `Given`/`When`/`Then` separation and glossary terminology, and added explicit empty-board evaluation coverage).

**Team modifications:** Specified 80% `Tile(2)` / 20% `Tile(4)` spawn weighting during the design interview and approved the testing seams before implementation.

**Lessons learned:** Parameterizing `HexaMergeRules` and `MergeState` over `IMergeable<TCell>` with an injectable `spawnCell` callback and optional `isTargetReached` predicate proves bounded-generic reuse directly via `StubVariantFactory` while keeping `HexaMergeFactory` thin. Checking a read-only `_canSlide` predicate in `validate` and `evaluate` avoids allocating intermediate boards and event lists across all six directions on every turn while matching `_simulateSlide` semantics identically.

### Entry 010 — Make Hexa Merge playable end-to-end and resolve code-review findings (Spec #16, Tickets #17–#21)

**Task:** Implement Spec #16 (`feat(hexa-merge): make Hexa Merge playable in the app`, Tickets #17–#21) on top of the untouched domain layer—covering generic Undo (`UC-005`), Home discovery & resume (`UC-001`, `UC-003`, `UC-015`), responsive 6-direction pad gameplay & terminal Victory/Game Over/Play Again flows (`UC-004`, `UC-009`, `UC-010`), 6-sector board swipe & desktop/web keyboard controls, slide/merge-pop/spawn animations & directional rejection shake, and EN/ES localization—then fix all issues raised by the two-axis Standards + Spec code review.

**Session Prompts (paraphrase):** Implement Spec #16 in vertical TDD slices across Tickets #17–#21 without touching `lib/domain/`; run a two-axis code review against `feature/hexa-merge...HEAD`; then fix every review finding: add regression tests and convert `HexaMergeKeyboardHandler` to a `StatefulWidget` with a managed `FocusNode` so keyboard shortcuts reclaim focus after same-route AppBar Undo and terminal overlay Play Again without stealing focus from modal dialogs or breaking back navigation, extract shared hex-path and adaptive cell-label painting helpers between `hex_board.dart` and `hexa_merge_motion.dart`, split pure motion math & `HexaMergeMotionFrame` into `hexa_merge_motion_frame.dart`, extract duplicated `_savedMergeSession` test helpers into a pure-Dart builder under `test/_support/builders/`, and update `docs/EXTENSIBILITY.md` and `AI_USAGE.md`.

**Result obtained:**
- **Generic Application & Presentation (`lib/application/`, `lib/adapters/presentation/`):** Added generic `UndoMoveUseCase` (re-syncing `SavedSession` checkpoints and discarding stale checkpoints when undoing back to move 0), exposed `supportsUndo` and `undo()` on `GameViewState` / `GameViewModel`, and added `HexaMergePresenter` + `HexaMergeBoardView` (projecting `lastMovements`, `lastMergedCoords`, `lastSpawnedCoord`, and `hasResolutionFeedback`). Zero changes in `lib/domain/`.
- **Shared UI & Hexa Merge Infrastructure (`lib/infrastructure/`, `lib/l10n/`):**
  - Extended `IGameSessionController` with `undo()`, added optional `IVariantUiAdapter.localizeRejection(...)`, rendered the conditional AppBar Undo button in `GameScreen`, and extended `HexBoardWidget` with optional cell labels & adaptive font sizing via shared `HexGeometry.hexPathAt` and `lib/infrastructure/ui/widgets/hex_paint_helpers.dart`.
  - Built `HexaMergeUiAdapter`, `HexaMergeSessionController`, `HexaMergePalette` (light/dark power-of-two color scale), `HexaMergeBoardSurface`, responsive `HexaMergeDirectionPad`, `HexaMergeSwipeDetector` (6-sector `ADR-0005` swipe quantization), `HexaMergeKeyboardHandler` (managed `FocusNode` reclaiming focus safely after Undo and Play Again), `HexaMergeMotionFrame` (`lib/infrastructure/ui/game/hexa_merge_motion_frame.dart`), and `HexaMergeAnimatedBoard` / `HexaMergeMotionPainter` (`lib/infrastructure/ui/game/hexa_merge_motion.dart`).
  - Registered `HexaMergeFactory` and `HexaMergeUiAdapter` in `providers.dart` and added full EN/ES localization keys.
- **Tests & Docs:** Extracted shared pure-Dart `buildSavedMergeSession` in `test/_support/builders/saved_merge_session_builder.dart`, added pure-Dart and Flutter widget suites covering generic undo, gameplay, controls (including post-Undo and post-Play-Again keyboard focus regressions), and animations, updated `docs/EXTENSIBILITY.md`, and verified `python3 tool/check_architecture.py`, `flutter analyze --fatal-infos`, `dart test`, `flutter test`, and empty `git diff feature/hexa-merge...HEAD -- lib/domain/`.

**Team modifications:** Applied all two-axis Standards and Spec code-review recommendations (managed keyboard focus reclamation, shared hex/label painting helpers, motion frame file split, shared pure-Dart saved-session test builder, and documentation sync).

**Lessons learned:** A stateless `Focus(autofocus: true, skipTraversal: true)` loses keyboard focus permanently on same-route state transitions when a sibling control disables (AppBar Undo) or unmounts (Play Again overlay); managing an explicit `FocusNode` with `ModalRoute.of(context)?.isCurrent` and same-route focus-scope guards restores active-play shortcuts without interfering with modal dialogs or AppBar keyboard traversal. Sharing hex path construction and adaptive label layout helpers between static and animated `CustomPainter`s prevents visual drift between idle and transitioning tiles.

### Entry 011 — Implement local SQLite persistence for Progress and SavedSession (Issue #24)

**Task:** Implement Issue #24 (`Local SQLite persistence for Progress and SavedSession`) on `feature/sqlite-persistence` using red-green TDD at the agreed domain, adapter, and sociable integration seams, adding relational SQLite storage (`progress`, `level_records`, `saved_sessions`), extensible `ISessionStateCodec<TState>` dispatch, `profile_id` multi-account readiness, self-healing corruption recovery (`UC-015 E1`), `kIsWeb` in-memory fallback (`ADR-0001`), and `ADR-0009` with zero edits to application ports/use cases or existing domain variants.

**Session Prompts (paraphrase):** Run `/implement #24` to fetch GitHub Issue #24, implement local SQLite persistence test-first across `domain/`, `adapters/`, and `infrastructure/`, run code review, verify all suites, and commit to the current branch.

**Result obtained:**
- **Domain (`lib/domain/engine/random/seeded_random.dart`):** Promoted `_Mulberry32Snapshot` to public immutable `SeededRandomSnapshot` exposing its validated unsigned 32-bit `state` integer, with unit tests in `test/domain/engine/random/random_and_piece_source_test.dart`.
- **Pure-Dart Persistence Adapters (`lib/adapters/persistence/`):** Added `PersistenceSchema` / table constants (`persistence_schema.dart`), `ProgressRowMapper` (`progress_row_mapper.dart`), `SavedSessionFormatException` (`saved_session_format_exception.dart`), `ISessionStateCodec<TState>` (`session_state_codec.dart`), `SessionStateCodecRegistry` (`session_state_codec_registry.dart`), shared `HexBoardJsonCodec` (`hex_board_json_codec.dart`), `HexaLinesSessionStateCodec` (`hexa_lines_session_state_codec.dart`), `HexaMergeSessionStateCodec` (`hexa_merge_session_state_codec.dart`), and `SavedSessionMapper` (`saved_session_mapper.dart`), exported via `lib/adapters/adapters.dart` and covered by unit tests in `test/adapters/persistence/` plus sociable end-to-end persistence round-trip tests in `test/integration/local_persistence_round_trip_test.dart`.
- **SQLite Infrastructure & DI (`lib/infrastructure/`, `pubspec.yaml`):** Added `sqflite` and `path`, implemented lazy memoized `AppDatabase` (`PRAGMA foreign_keys = ON`, v1 relational DDL with `profile_id` keys and `ON DELETE CASCADE` on `level_records`), `SqliteProgressRepository` (transactional update-then-insert upsert + `level_records` reconciliation), and `SqliteSavedSessionRepository` (safe unregistered-codec no-op + self-healing corrupt-row deletion on `FormatException`), wired `appDatabaseProvider`, `sessionStateCodecRegistryProvider`, and `kIsWeb`-guarded repository providers in `lib/infrastructure/di/providers.dart`, and updated `HomeRobot` / `GameRobot` to always override `savedSessionRepositoryProvider` with in-memory fakes in widget tests.
- **Docs & Guards:** Created `docs/adr/0009-local-sqlite-persistence.md`, indexed it in `docs/adr/README.md`, updated `docs/EXTENSIBILITY.md` and `docs/domain-engine-class-diagram.puml`, and extended `tool/check_architecture.py` to forbid `sqflite` and `path` imports in `lib/application/` and `lib/adapters/`.

**Team modifications:** Applied two-axis code-review fixes: replaced `ON CONFLICT DO UPDATE` with Android API <= 29 compatible transactional update-then-insert in `SqliteProgressRepository`, extracted shared `HexBoardJsonCodec`, removed the split `codecs`/`mapper` constructor risk in `SqliteSavedSessionRepository` via `SavedSessionMapper.supports`, added coverage for all codec/mapper error branches, and split multi-act integration tests into single-behavior AAA tests including terminal victory session discard.

**Lessons learned:** SQLite `INSERT ... ON CONFLICT DO UPDATE` requires SQLite 3.24+ (Android API 30+), so a transactional update-then-insert inside `db.transaction` is both universally compatible down to older Android APIs and avoids `INSERT OR REPLACE` triggering `ON DELETE CASCADE` on child tables. Ensuring `HomeRobot` and `GameRobot` unconditionally override `savedSessionRepositoryProvider` with `FakeSavedSessionRepository` keeps headless VM widget tests isolated from platform channels once real SQLite repositories become the non-web default.

### Entry 012 — Implement device-global preferences, live theme/locale/pause settings, and Open/Closed SFX audio (Spec #27, Tickets #28–#34)

**Task:** Implement Spec #27 (`feat: preferences persistence, Settings screen, live theme & locale switching, mid-game auto-pause, and Open/Closed SFX audio`) across Tickets #28–#34 on `feature/game-configs` with zero edits to `lib/domain/`, keeping `lib/application/` and `lib/adapters/` strictly pure Dart (`ADR-0002`, `ADR-0003`, `ADR-0010`), and resolve all two-axis Standards + Spec code-review findings.

**Session Prompts (paraphrase):** Run `/grill-with-docs` and `/to-spec` to design ADR-0010 and publish Spec #27 with Tickets #28–#34 (SQLite v2 key-value `app_preferences`, Settings screen with System/Light/Dark theme and System/EN/ES language switching, mid-game Settings auto-pause/resume, `IAudioService` + `audioplayers` SFX-only v1 foundation, generic microtask-coalescing `AudioGameObserver` + `SoundEventMapperRegistry`, `HexaLinesSoundMapper` & `HexaMergeSoundMapper`, and synthesized offline `.wav` assets); implement each ticket in vertical red-green TDD slices; then run a two-axis code review and fix every finding (slider mid-drag lock at `0%`, `GameScreen._openSettings` loading pause race and `canPause` state derivation, deduplicated enum parsing, shared `SafeAudioPlayback.playSafely`, shared `IVariantUiAdapter.createStartGameUseCase`, and `AI_USAGE.md`).

**Result obtained:**
- **Architecture & Docs (`docs/`, `README.md`, `tool/check_architecture.py`):** Recorded and indexed `docs/adr/0010-preferences-and-audio-architecture.md`, updated `docs/EXTENSIBILITY.md` and `README.md`, and extended `tool/check_architecture.py` to forbid `audioplayers` imports in `lib/application/` and `lib/adapters/`.
- **Pure-Dart Preferences & Audio Application Layer (`lib/application/`):** Added `AppPreferences`, `ThemePreference`, `LocalePreference`, `IPreferencesRepository`, `LoadPreferencesUseCase`, and `UpdatePreferencesUseCase`; added open `SoundCue` value object, `IAudioService` port + `SafeAudioPlayback.playSafely`, `ISoundEventMapper`, `SoundEventMapperRegistry`, `EngineSoundMapper`, `AudioGameObserver` (microtask turn-batch coalescing + `IDisposableGameObserver`), and observer lifecycle cleanup in `RunningGame.dispose()` / `StartGameUseCase`.
- **Pure-Dart Adapters (`lib/adapters/`):** Upgraded `PersistenceSchema.databaseVersion` to `2` with `AppPreferencesTable` and self-healing `PreferencesRowMapper` (shared `_parseEnum`); added `SettingsViewState` / `SettingsViewModel` (optimistic in-session updates, audio sync, mute volume preservation, `0%` auto-mute, `50%` restore on unmute from `0%`, `previewSfxVolume()`); extended `GameViewState` (`isPaused`, `canPause`) and `GameViewModel` (`pause()`, `resume()`, `_setPaused`, loading-race pause queueing, and `SoundCue.invalidMove` on rejection); and added `HexaLinesSoundCues` / `HexaLinesSoundMapper` and `HexaMergeSoundCues` / `HexaMergeSoundMapper`.
- **Infrastructure, Assets & Localization (`lib/infrastructure/`, `lib/l10n/`, `assets/audio/`, `tool/generate_audio_assets.py`):** Extended `AppDatabase` (`v2` in `onCreate` and `onUpgrade`), added `SqlitePreferencesRepository` and `InMemoryPreferencesRepository` (`kIsWeb` fallback), added `SoundAssetRegistry` and `AudioplayersAudioService` behind `audioServiceProvider`, generated 13 offline `.wav` SFX assets via `tool/generate_audio_assets.py`, updated `MainApp` for live `ThemeMode` and hot EN/ES `Locale` resolution, built `SettingsScreen` (with stateful `_SfxAudioCard` keeping mid-drag `0%` slider enabled until `onChangeEnd`), wired `HomeScreen` and `GameScreen` Settings navigation/auto-pause + `IVariantUiAdapter.createStartGameUseCase` + `playSafely` UI/tray cues, and updated EN/ES ARB translations.
- **Tests & Verification:** Added unit, mapper, round-trip integration, and widget tests across `test/application/`, `test/adapters/`, `test/integration/`, and `test/widget/` (including `FakePreferencesRepository`, `FakeAudioService`, `SettingsRobot`, mid-drag `0%` slider recovery, and loading-race pause queueing), and verified empty `lib/domain/` diff, `python3 tool/check_architecture.py`, `flutter analyze --fatal-infos`, `dart test`, and `flutter test`.

**Team modifications:** Scoped v1 audio intentionally to SFX-only while keeping the key-value `app_preferences` schema extensible for future BGM (`UC-018`), chose `sqflite` key-value storage over `shared_preferences`, and applied all two-axis code-review fixes (slider mid-drag state, loading-race pause queueing + `canPause`, and deduplication refactors).

**Lessons learned:** Persisting slider volume inside `onChanged` while `0%` auto-mutes `sfxEnabled` disables the `Slider` mid-gesture before `onChangeEnd`; holding transient drag state locally in `_SfxAudioCard` preserves live audio preview without prematurely locking the control. Tracking queued pause intent when `pause()` is invoked during async session startup prevents Settings navigation races without allowing terminal overlays (`canPause == false`) to invoke `pause()` or `resume()`.

### Entry 013 — Design and implement the Hexa Fit domain variant (Issue #25)

**Task:** Add the Hexa Fit (`hexa_fit`) exact-cover level variant to `lib/domain/variants/hexa_fit/` following `docs/EXTENSIBILITY.md`, without editing the generic engine, use cases or other variants; domain layer only (no JSON level loader, presenter, UI, l10n or DI).

**Session Prompts (paraphrase):** Grill the Hexa Fit domain design against `docs/EXTENSIBILITY.md` and RF-028–RF-034, updating the glossary; turn the agreed design into a spec issue; decide whether tickets were needed (no: single-session build); implement the spec test-first at the agreed seams (assembled engine via `EngineScenario`, progress model); prefix Fit moves/events to avoid a name clash with Hexa Lines; run a two-axis code review and fix its findings.

**Result obtained:**
- **Glossary:** added **Level** and **Piece Pool** (Figure avoided as an alias of **Shape**).
- **Spec:** GitHub Issue #25 (`ready-for-agent`), plus a comment recording the `Fit` prefix rename.
- **Domain (`lib/domain/variants/hexa_fit/`):** `PieceId` cell type; immutable `FitState` (board, Piece Pool, `PlacedPiece`s); sealed `FitMove` (`FitPlacePiece`, `FitRemovePiece`, `FitRotatePiece`); events `FitPiecePlaced`/`FitPieceRemoved`/`FitPieceRotated`; `HexaFitRules` with `hexa_fit.*` rejection codes, no resolution steps, win on full coverage and no loss; `HexaFitScoringPolicy` (Shape area on the winning turn only); `HexaFitFactory` (levels mode, timed, unlimited undo/redo, area validation on load, piece ids stamped by level order); `FitLevelGoals`, `IFitLevelCatalog` port + `InMemoryFitLevelCatalog`; `FitParStarRule` (3/2/1 stars from par moves and par time) wired into `LevelStarsProgress`.
- **Tests:** `test/domain/variants/hexa_fit/` (36 tests) covering initialization and load validation, exact fit/overflow/overlap, remove with kept orientation, rotation wraparound and no-op rejection, victory/no-loss/scoring, deep undo/redo and immutability, pause-aware timing, and par-based stars with monotonic records.
- **Docs:** `docs/domain-engine-class-diagram.puml` updated with the Hexa Fit classes.
- Verified `flutter analyze --fatal-infos`, `python3 tool/check_architecture.py`, the full `flutter test` suite, and zero diff in `lib/domain/engine/`, `lib/application/`, `lib/adapters/` and `lib/infrastructure/`.

**Team modifications:** Chose the `Fit` prefix for moves/events during implementation. Applied code-review fixes: factory accepts `LevelConfig` with any piece payload type, deduplicated piece coordinate translation, added explicit deep-undo and best-score assertions.

**Lessons learned:** Dart generics are reified, so an `is LevelConfig<PieceId>` check silently rejects configs a JSON loader would build as `LevelConfig<Object?>`; check the raw type and normalise the payload instead. Variant barrels share one namespace at composition roots, so variant-specific move/event names need a variant prefix. Making rotation a real move keeps it undoable without engine changes, at the cost of counting toward the move-based star par.

### Entry 014 — Apply Hexa Fit code-review follow-ups (Issue #25)

**Task:** Apply two code-review follow-ups to the Hexa Fit domain variant: report signed rotation steps in `FitPieceRotated`, and move the in-memory level catalog out of the domain to comply with ADR-0002.

**Session Prompts (paraphrase):** Keep the signed rotation steps in `FitPieceRotated` (e.g. `-1` instead of `5`) so UI animations rotate the shortest way; move `InMemoryFitLevelCatalog` to `adapters/`, keeping `IFitLevelCatalog` in the domain; verify with `flutter test`, `flutter analyze` and the architecture check before committing.

**Result obtained:**
- `FitPieceRotated.steps` now carries the shortest signed equivalent turn (`-2..3`): `-1` stays `-1`, `4` becomes `-2`, `7` becomes `1`; covered by new/updated domain tests.
- `InMemoryFitLevelCatalog` moved to `lib/adapters/levels/` (exported from `adapters.dart`) with its own adapter test; domain tests now use a hand-written `FakeFitLevelCatalog` in `test/_support/fakes/`; `IFitLevelCatalog` stays in the domain and is shown as a `<<Port>>` in `docs/domain-engine-class-diagram.puml`.
- Verified `flutter analyze --fatal-infos`, `python3 tool/check_architecture.py` and the full `flutter test` suite (352 tests).

**Team modifications:** None.

**Lessons learned:** "Shortest way" for a hex rotation event means mapping the normalised step to the signed range `-2..3`, not echoing the raw input (a raw `7` or `-5` would still animate the long way). Running `dart format` on whole directories in a CRLF working copy rewrites unrelated files; format only the files a change touches.

### Entry 015 — Design the playable Hexa Fit feature (Issue #35)

**Task:** Plan how to make Hexa Fit playable end-to-end (levels, level list, play area, victory flow) plus the cross-variant redo and pause requirements, without implementing code yet.

**Session Prompts (paraphrase):** Run a design interview ("grill with docs") on "make Hexa Fit playable", answering each round of questions; write ADR-0010 for the level catalog; turn the conversation into a spec on the issue tracker; break the spec into tracer-bullet tickets with blocking edges; require AAA `// Given / // When / // Then` comments and `should_<expected>_when_<condition>` test names; commit the docs on `feature/hexa-fit` and log the session.

**Result obtained:**
- **Decisions:** scope covers level list, play, victory, redo and pause; server-delivered levels deferred. Every accepted **Move** counts toward **Par**, while undo/redo rewind the count. Level-based variants have no **SavedSession**. Level list and **Level Status** are generic over `gameId`. Pause and redo are added once in the shared game screen for all variants.
- **Glossary:** added **Par** and **Level Status**.
- **ADR:** `docs/adr/0010-level-catalog-schema-and-generic-level-list.md` (single catalog document with a section per `gameId`, stored solutions verified by tests, generic level list, Par/undo trade-off), indexed in `docs/adr/README.md`, replacing the earlier "Level schema" candidate.
- **Spec:** GitHub Issue #35 (`ready-for-agent`) with 52 user stories and four agreed test seams (catalog loader integration, level-list ViewModel, `GameViewModel` with the real Fit factory, widget robots).
- **Tickets:** sub-issues #36 (level catalog) → #37 (level list) → #38 (play a level) → #39 (Par HUD and victory screen), plus unblocked #40 (redo) and #41 (pause), with native GitHub blocking edges.

**Team modifications:** Chose a single catalog document with a per-`gameId` section over one file per level, to match the documented level schema rule; asked to keep the "play a level" ticket unsplit and redo/pause unblocked.

**Lessons learned:** Checking the existing ADR index and `CLAUDE.md` before writing an ADR caught a contradiction with an already agreed answer (one file per level vs. one schema with per-`gameId` sections). Engine-owned counters (move count restored by undo snapshots) constrain variant scoring choices, so trade-offs such as "undo is free for Par" are worth recording rather than fixing with an engine edit.

### Entry 016 — Bundled Hexa Fit level catalog with verified solutions (Issue #36)

**Task:** Ship at least 15 progressive Hexa Fit **Level**s in the single per-`gameId` catalog document (ADR-0010), load them through a generic catalog port that skips invalid entries, make the catalog the production source of **Par**, and register Hexa Fit in the composition root.

**Session Prompts (paraphrase):** Implement ticket #36 test-first at the seams agreed in Spec #35, run the code review, and commit to the current branch.

**Result obtained:**
- `assets/levels/levels.json` (`schemaVersion: 1`, `games.hexa_fit`): 15 levels growing from 3 pieces on an 8-cell **Shape** to 9 pieces on a 30-cell **Shape**, with more pieces needing rotation in later levels. Each stores a `solution` read only by tests. Levels were authored with a seeded tiling generator (kept outside the repo), so every solution is correct by construction and then re-verified by the engine.
- Application port `ILevelCatalogRepository` (`listLevels`, `findLevel`) with `LevelSummary`.
- Adapters `CatalogLevelRepository` (memoized document read through `ILevelDocumentSource`; per-`gameId` `ILevelMapper`s; skips malformed, area-mismatched, duplicate-id and duplicate-order entries, `UC-002 E1`), `HexaFitLevelMapper` and `CatalogFitLevelCatalog` (production `IFitLevelCatalog`).
- Infrastructure `BundledLevelDocumentSource` (asset bundle), providers for the document source and catalog, and `HexaFitFactory` registered in `gameVariantRegistryProvider`; asset declared in `pubspec.yaml`.
- Tests: `test/integration/bundled_fit_levels_test.dart` (schema, ≥15 unique levels, area = Shape area, achievable **Par**, every solution replayed to `won`, difficulty growth) and `test/adapters/levels/catalog_level_repository_test.dart` (ordering, invalid-entry skipping, retry after a failed read, **Par** lookup and stars). Full suite green; `flutter analyze --fatal-infos` and `tool/check_architecture.py` clean.
- Docs: `docs/EXTENSIBILITY.md` (level catalog section and mapper registration) and the class diagram (catalog port, repository, mapper and Fit catalog adapter).
- Code review (Standards + Spec) follow-ups applied: Fit catalog adapter split from the generic repository, an untested catch removed, uniqueness asserted on the raw document, duplicated test parsing extracted, and the diagram completed.

**Team modifications:** None yet.

**Lessons learned:** Generating levels from a tiling guarantees solvability, but replaying the stored solutions through the real engine is what proves the document, mapper and rotation semantics agree. Registering a variant in the domain registry immediately surfaces it on Home, so UI routing (#37) has to follow before the branch is merged.

### Entry 017 — Browse Hexa Fit levels from Home (Issue #37)

**Task:** Let a player open any level-based variant (Hexa Fit today) from Home and see its level list with derived **Level Status** (`Locked` / `Available` / `Completed`), stars and overall progress, with a localized message when a locked level is tapped, and show level progress on the Home card instead of a best score.

**Session Prompts (paraphrase):** Implement ticket #37 test-first at the seams the ticket names, run the two-axis code review, and commit to the current branch.

**Result obtained:**
- Application: `LoadLevelListUseCase` (keyed by `gameId`; `LevelStatus`, `LevelListItem`, `LevelList.derive`, `LevelProgressSummary` with 3 stars per level; unreadable catalog or **Progress** flagged, never blocking), `FindLevelUseCase`, and `LoadHomeUseCase` adding a `LevelProgressSummary` (no resume lookup) for `GameMode.levels` variants.
- Adapters: Flutter-free `LevelListViewModel` with `selectLevel` returning `PlayableLevel` (config handed onward), `LockedLevel` (level to complete first) or `UnavailableLevel`; `levelProgress` on `VariantSummaryView`.
- Infrastructure: generic `LevelListScreen` with an `onPlayLevel` hook for ticket #38, `levelListControllerProvider` family owning the ViewModel, Home routing by `GameMode` and the "Levels 4/15 · ★ 10/45" card label; new English and Spanish strings.
- Tests: sociable `LevelListViewModel` tests over the real use cases with an in-memory fake catalog and **Progress** (including the real `CatalogLevelRepository` skipping an invalid entry), new `LoadHomeUseCase` cases, and `HomeRobot` widget tests for Home → level list, the locked-level message, Spanish copy, catalog failure and unchanged endless routing. Full suite green; `flutter analyze --fatal-infos` and `tool/check_architecture.py` clean.
- Docs: `docs/EXTENSIBILITY.md` (generic level list) and the class diagram (level list use cases and ViewModel).
- Code review (Standards + Spec) follow-ups applied: the ViewModel now goes through `FindLevelUseCase`, a Riverpod provider owns it, untested error paths gained tests, a catalog read failure is shown on the list and flagged on Home, and the robot takes a typed `LevelStatus`.

**Team modifications:** None yet.

**Lessons learned:** Running `dart format` over the whole tree reformats unrelated files with this SDK, so format only new files to keep commits granular. Numbering levels by catalog `order` rather than list position keeps numbers stable when an invalid entry is skipped or server levels are appended (BR-002-3).

### Entry 018 — Play a Hexa Fit level (Issue #38)

**Task:** Make an available Hexa Fit **Level** playable from the level list: project the **Shape**, placed pieces and **Piece Pool**, let the player drag pieces in with snap-to-hex and a valid/invalid preview, tap to rotate (plus ⟳/⟲ on the selected piece), tap a placed piece to return it, undo without limit, and record the win through the existing generic flow.

**Session Prompts (paraphrase):** Implement ticket #38 test-first at the seams the ticket names, run the two-axis code review, and commit to the current branch.

**Result obtained:**
- Adapters: Flutter-free `HexaFitPresenter` / `FitBoardView` (Shape, canvas, placed pieces and pool in stable `PieceId` order, palette color index, `pieceAt`, drag preview delegated to `HexaFitRules`). `GameViewModel.playAgain()` now replays the started config, so retrying restarts the same level.
- Infrastructure: `HexaFitUiAdapter` and `HexaFitSessionController` registered in the UI registry; `StopwatchClock` behind `clockProvider` for the timed engine; `IGameSessionController.start` and `GameScreen` take an optional `IGameConfig`, and Home wires `LevelListScreen.onPlayLevel` to open the selected level (no `gameId` checks). No session persistence for Fit, so leaving mid-level discards the attempt. New English and Spanish strings (title, description, pool label, rotate tooltips, out-of-shape and overlap rejections).
- Tests: sociable `GameViewModel` tests with the real `HexaFitFactory` and `HexaFitPresenter` (clean start, place, six rotations, remove in current orientation, out-of-shape and overlap rejections, drag preview, unlimited undo, 3- and 2-star wins, monotonic retry). `HexaFitRobot` widget tests for level list → level → rotate/⟲ → drag → tap to remove → win → level list (Completed / next Available), off-shape rejection, Spanish overlap message and discarding a mid-level exit. Full suite green; `flutter analyze --fatal-infos` and `tool/check_architecture.py` clean.
- Docs: `docs/EXTENSIBILITY.md` (config handoff, clock, no session persistence for levels) and the class diagram (`HexaFitPresenter`, `FitBoardView`, `StopwatchClock`).
- Code review (Standards + Spec) follow-ups applied: the preview no longer duplicates domain rules, the view owns canvas coords and pool lookup, the palette is indexed once, the factory lookup fails loudly, `resume` is documented as ignored, and a 2-star test was added. Not done: the README has no Design Patterns table to update, and the Shape is shown by contrast rather than a drawn outline.

**Team modifications:** None yet.

**Lessons learned:** Wrapping a `GestureDetector` in a different parent when its selection changes (for example, adding rotate buttons around the selected piece) re-creates it mid-gesture and silently drops the drag, so the widget tree shape must not depend on selection. Asking the domain rules for preview validity keeps the drag outline and the actual move verdict from drifting apart.

### Entry 019 — Par HUD and level victory screen (Issue #39)

**Task:** While playing a level-based variant, show the level number and the time and moves against **Par** (in a warning color once exceeded), and on a win show a level victory screen with 1–3 stars, time and moves against **Par**, a new-record badge, and Next level / Retry / Levels. All of it had to work without checking the variant in shared code, and endless variants had to stay unchanged.

**Session Prompts (paraphrase):** Implement ticket #39 test-first at the seams the ticket names, run the two-axis code review, and commit to the current branch.

**Result obtained:**
- Domain: a new optional capability `IParGoals` (`parMoves`, `parTime`) extending `ILevelGoals`, implemented by `FitLevelGoals`.
- Application: a generic `LocateLevelUseCase` returns a level's catalog `order` and next level (`LevelPosition`). `RecordGameResultOutput` and `SubmitMoveOutput` now carry the attempt's own `LevelRecord` (its stars, computed by the variant's progress model) and `isNewLevelRecord` (the stored record improved).
- Adapters: `GameViewState.level` (`GameLevelView`: level id, order, Par, next level, stars, new record, over-par checks, `isLastLevel`). `GameViewModel` fills it from the started `LevelConfig`, `IParGoals` and `LocateLevelUseCase`, and gains `refreshElapsed()` and `startNextLevel()`. `playAgain()` now also replays the started clock.
- Infrastructure: `GameScreen` shows level / time / moves against **Par** for levels (score / best for endless), ticks the clock every second while a level is played, and extends the shared result overlay with a level section (stars, Par results, new-record badge, "all levels completed" on the last level) and Next level / Retry / Levels. A failed next level returns to the level list with a snackbar (UC-011 E1). `IGameSessionController` gains `startNextLevel` and `refreshElapsed`. New English and Spanish strings.
- Tests: a sociable level-play `GameViewModel` test with the real Hexa Fit, the real catalog adapter and `FakeClock` (level context, last level, unknown position, elapsed and moves over par, 3/2/1 stars, new record, retry, next level, next-level failure). Unit tests for `LocateLevelUseCase` and for the attempt record in `RecordGameResultUseCase`. Widget robot tests for the HUD warnings, the victory screen, Next level, Retry, a worse retry, the last level (Spanish), Levels, and a next level that fails to load. Full suite green (501); `flutter analyze --fatal-infos` and `tool/check_architecture.py` clean.
- Docs: `docs/EXTENSIBILITY.md` (level HUD and victory wiring, controller methods) and the class diagram (`IParGoals`, `LocateLevelUseCase`).
- Code review (Standards + Spec) follow-ups applied: direct tests for `LocateLevelUseCase` and the attempt record; an unknown catalog position no longer counts as the last level; one behaviour per widget test; the endless HUD tiles were left as they were; the Retry button and HUD helpers were simplified. Not done (judgement calls): moving `startNextLevel` / `refreshElapsed` out of the shared controller contract, and bundling `levelRecord` / `isNewLevelRecord` into one type. The new-record badge shows when any stored best improves (stars, score, moves or time), as the ticket wording implies.

**Team modifications:** None yet.

**Lessons learned:** Running the variant's own progress model against empty progress gives the attempt's stars without duplicating the star rule in presentation. A "not found" catalog lookup must not be read as "last level": the two need separate states, or a catalog error turns into a false "all levels completed". Running `dart format` over the whole tree rewrites files the change never touched, so format only the files you edit.

### Entry 020 — Redo for undoable variants (Issue #40)

**Task:** Let players of any variant that supports undo redo the moves they undid. A generic `RedoMoveUseCase` mirrors `UndoMoveUseCase`. The ViewModel and the session controller gain `redo()`. The shared HUD shows a redo button next to undo only for `IUndoable` games, enabled by `canRedo`. Hexa Merge gets one-step redo, Hexa Fit unlimited redo, and Hexa Lines no buttons. Undo and redo never add to the move count (**Par**).

**Session Prompts (paraphrase):** Implement ticket #40 test-first at the seams the ticket names, run the two-axis code review, and commit to the current branch.

**Result obtained:**
- Domain: `HexaMergeFactory.createHistory()` now uses `BoundedUndoHistory(limit: 1)` with redo allowed. Before, it was `allowRedo: false` (see Entry 009 and ADR-0006). This is a variant configuration change only. The engine (`UndoableEngine`, `BoundedUndoHistory`) is untouched.
- Application: a generic `RedoMoveUseCase` (`UC-006`) that redoes through the `IUndoable` facet and re-syncs the `SavedSession` checkpoint without blocking.
- Adapters: `GameViewModel.redo()`. Undo and redo share one private history-step flow, with the same guards (loading, resolving, terminal) and the same state projection.
- Infrastructure: `IGameSessionController.redo()` in the three variant controllers. A redo button in the shared `GameScreen` app bar, shown only when `supportsUndo` and enabled by `canRedo` while playing. Merge wires redo with session persistence. New `redoTooltip` strings in English ("Redo") and Spanish ("Rehacer").
- Tests:
  - Unit: `RedoMoveUseCase` (restore and checkpoint, save failure, no redo or no undo support).
  - Sociable `GameViewModel`: Merge undo→redo restores score, board and spawned tile, and a new move disables redo. Lines has no undo or redo. Fit has unlimited redo, and a new move clears it.
  - Merge domain tests updated to the redo policy, plus redo and new-move-clears-redo cases.
  - Widget: the redo button is hidden for Lines; shown and disabled for Merge; redo replays a move; Spanish tooltip; enabled-state matrix; Fit undo→redo replays a rotation.
  - Full suite green (517); `flutter analyze --fatal-infos` and `tool/check_architecture.py` clean.
- Docs: ADR-0006 amendment (Merge redo). UC-005 and UC-006 now cover redo in both undoable variants and Par (BR-006-2, AC-006-3). `docs/EXTENSIBILITY.md` and the class diagram (`RedoMoveUseCase`, Merge history policy).
- Code review follow-ups applied: UC-006 references in doc comments, removed unrelated formatting reflows, a corrected test name, and Fit redo coverage in the ViewModel and widget tests. Not done (judgement calls): merging the undo/redo Input/Output types into one shared type; moving undo/redo out of the controller contract so they stop being per-controller pass-throughs; adding a pause check to the redo button, which belongs to the pause ticket (#41). The README is still a stub with no feature sections, so there was nothing redo-specific to add there.

**Team modifications:** None yet.

**Lessons learned:** An issue can overturn an earlier variant rule (here, "Merge has no redo" in UC-006 and ADR-0006). When that happens, amend the ADR and the use case instead of quietly diverging from them. Running `dart format` on a touched file still reflows lines the change never meant to edit. Check `git diff --stat` after formatting and re-apply only your own hunks.

### Entry 021 — Pause and background auto-pause for all variants (Issue #41)

**Task:** Let players of every variant pause during active play (UC-007). `GameViewModel` and the session controller gain `pause()` and `resume()`, delegating to the engine, which already freezes elapsed time. The view state exposes `isPaused`. The shared Game screen shows a pause button only during active play, covers the board with a Resume / Exit menu, and auto-pauses when the app goes to the background, staying paused until Resume.

**Session Prompts (paraphrase):** Implement ticket #41 test-first at the seams the ticket names, run the two-axis code review, and commit to the current branch.

**Result obtained:**
- Domain and application: unchanged. The engine's `PausedPhase` and `TimedEngine` already covered pause and frozen time.
- Adapters: `GameViewState.isPaused`, `GameViewModel.pause()` / `resume()`.
  - While paused, moves, undo and redo are refused.
  - A pause in the resolution feedback window completes the resolution first (UC-007 A1).
  - Pausing twice, or at a terminal status, changes nothing (A3).
  - A move or history step that finishes after a pause keeps the game paused and re-pauses the engine, unless that move ends the game; then the result screen shows instead.
  - A pause requested while loading is applied once the session is ready.
- Infrastructure:
  - `IGameSessionController.pause()` / `resume()` in the three variant controllers.
  - `GameScreen` observes the app lifecycle (`hidden` / `paused` → pause).
  - The pause button shows only during active play.
  - While paused, the play area is hidden but kept mounted, so the board keeps its widget state for Resume. Undo and redo are disabled and the HUD clock stops.
  - The pause menu has Resume and Exit (Exit = back action). Settings is omitted until UC-018 exists.
  - New strings in English and Spanish (`pauseTooltip`, `pausedTitle`, `resumeAction`, `exitAction`).
- Tests:
  - Sociable `GameViewModel` tests with `FakeClock` (Hexa Fit level): frozen time, refused moves, resume, A3, terminal status, pause while loading, a winning move completing after a pause.
  - Sociable `GameViewModel` tests with Hexa Merge: resolution completed by pause, a move completing after a pause, undo blocked while paused.
  - Widget robot tests for Lines and Merge: pause button and menu, Resume, background/foreground auto-pause, and Exit keeping the SavedSession.
  - Widget test for a Hexa Fit level: background auto-pause with the HUD clock frozen.
  - Spanish tooltip and menu; no pause button on the result overlay.
  - Full suite green (538). `flutter analyze --fatal-infos` and `tool/check_architecture.py` are clean.
- Docs: UC-007 now covers the hidden board, the omitted Settings, Exit = back action, and a new BR-007-3 (moves, undo and redo refused while paused; a move that finishes during the pause). `docs/EXTENSIBILITY.md` documents generic pause. The class diagram is unchanged because no engine classes changed.
- Code review follow-ups applied:
  - Reverted unrelated formatter reflows.
  - Pause now calls `completeResolution()`.
  - Applied pause requests made while loading.
  - Renamed the pause helper.
  - Added Hexa Fit auto-pause coverage.
  - Tightened AAA in the widget tests.
- Not done (judgement calls): collapsing the per-controller `pause` / `resume` pass-throughs into a shared base (same deferred Middle Man item as Entry 019); an `isInteractive` getter for the repeated button guards; a Hexa Fit Exit test, since Exit uses the same `maybePop` as the already-tested back action. Blocking undo and redo while paused goes beyond the ticket's "moves are blocked"; it is recorded as BR-007-3.

**Team modifications:** None yet.

**Lessons learned:** View-model flows that `await` persistence and then rebuild state from a captured `previousState` silently drop anything that changed during the await, such as a pause. Read such flags from the current state at completion, and re-pause the engine, because undo restores reset its phase. Hiding a widget with `Visibility(maintainState: true)` keeps the board's state for Resume and still makes it invisible to default test finders. Running `dart format` on touched files reflowed unrelated lines again, so compare against `dart format -o show` and keep only your own hunks.

### Entry 022 — Integrate Hexa Fit with develop, local SQLite persistence, and SFX audio (`feat/integrate-fit`)

**Task:** Merge `feature/hexa-fit` into `feat/integrate-fit` (branched from `develop` with `feature/game-configs` / Spec #27), resolve all merge conflicts and ADR/AI_USAGE numbering collisions, integrate Hexa Fit with local SQLite persistence (`Progress` + `LevelRecord` only, no `SavedSession`), and add Hexa Fit SFX cues, mapper, offline `.wav` assets, DI registration, and tests.

**Session Prompts (paraphrase):** Use `/plan` to integrate `feature/hexa-fit` into `develop` via `feat/integrate-fit`, resolving all merge conflicts, integrating the new variant with local persistence, and adding its respective sounds. Confirmed during planning: keep Hexa Fit on `Progress` + `LevelRecord` SQLite persistence without mid-level `SavedSession` (`UC-007 E1`, `ADR-0011`), and keep Settings exclusively in the `GameScreen` AppBar while leaving the Pause menu with Resume and Exit only.

**Result obtained:**
- **Merge & Conflict Resolution (`8749689`):** Merged `feature/hexa-fit` cleanly across all 25 overlapping files (`pubspec.yaml`, `application.dart`, `adapters.dart`, `GameViewState`, `GameViewModel`, `IVariantUiAdapter`, `HexaLinesUiAdapter`, `HexaMergeUiAdapter`, `HomeScreen`, `GameScreen` with `wasAlreadyPaused` Settings guard, `providers.dart`, EN/ES ARB + regenerated `AppLocalizations`, `HomeRobot`, `GameRobot`, and widget/ViewModel tests). Renamed `feature/hexa-fit`'s level-catalog ADR to `docs/adr/0011-level-catalog-schema-and-generic-level-list.md`, indexed both `ADR-0010` and `ADR-0011` in `docs/adr/README.md`, merged `docs/EXTENSIBILITY.md`, and renumbered `feature/hexa-fit` log entries in `AI_USAGE.md` to `013`–`021`.
- **Local SQLite Persistence & Settings Verification (`4bfdabc`):** Confirmed `HexaFit` persists completed levels, stars, `bestMoves`, and `bestElapsed` generically via `ProgressRowMapper` / `SqliteProgressRepository` without `SavedSession`. Added sociable round-trip tests against the bundled `assets/levels/levels.json` catalog in `test/integration/local_persistence_round_trip_test.dart` and Hexa Fit mid-level Settings auto-pause / pause-menu retention widget tests in `test/widget/game_settings_test.dart`.
- **Hexa Fit SFX Audio (`fdb8922`):** Added `HexaFitSoundCues` and `HexaFitSoundMapper` in `lib/adapters/audio/`, synthesized `assets/audio/fit_piece_rotate.wav` and `assets/audio/fit_piece_remove.wav` in `tool/generate_audio_assets.py`, registered the mapper and all 5 cues in `providers.dart`, wired `AudioGameObserver` (`persistSession: false`), rejection SFX, pickup, and snap-back cues in `HexaFitUiAdapter`, added `uiTap`/`invalidMove` cues in `LevelListScreen` and Pause/Victory actions in `GameScreen`, and added unit (`test/adapters/audio/hexa_fit_sound_mapper_test.dart`) and widget (`test/widget/hexa_fit_audio_test.dart`, `test/widget/audio_ui_taps_test.dart`) test coverage.
- **Verification:** `python3 tool/check_architecture.py` passed, `flutter analyze --fatal-infos` reported 0 issues, and all `dart test` and `flutter test` suites passed.

**Team modifications:** Confirmed Progress + `LevelRecord` persistence (no `SavedSession`) for Hexa Fit and keeping Settings in the `GameScreen` AppBar rather than duplicating it inside `_GamePauseMenu`.

**Lessons learned:** Merging two independent `pause()` designs surfaced two subtle edge cases: (1) `GameScreen._openSettings` must check `wasAlreadyPaused` before auto-pausing so returning from Settings while on the Pause menu does not auto-resume play, and (2) `HomeRobot.tapVariant` needs `ensureVisible` once a 3rd variant card wraps onto a second row below a warning banner on the default 800×600 test viewport.

### Entry 023 — Diagnose and fix progressive gameplay lag across all variants (`fix/performance`)

**Task:** Investigate progressive gameplay lag reported across Hexa Lines, Hexa Fit, and Hexa Merge on multiple modern Android devices, verify whether per-turn SQLite persistence was the root cause, and implement targeted infrastructure fixes with automated regression coverage.

**Session Prompts (paraphrase):** Use `/plan` to investigate why playing any of the three games for a while causes progressive lag that occasionally recovers briefly before immediately lagging again (suspecting per-turn persistence). Approved the resulting plan keeping per-turn checkpointing with SQLite WAL mode and confirmed the lag reproduced on multiple modern Android phones via the APK.

**Result obtained:**
- **Root-Cause Diagnosis:** Ruled out per-turn session persistence as the primary culprit (Hexa Fit does not write `SavedSession` checkpoints at all) and traced the progressive slowdown to `audioplayers` `6.8.1`'s default `FramePositionUpdater` inside `AudioplayersAudioService`: `FramePositionUpdater.start()` unconditionally schedules a new perpetual `SchedulerBinding` frame callback without cancelling existing ones, and Android `PlayerMode.lowLatency` (`SoundPoolPlayer`) never emits `onPlayerComplete`, causing every SFX cue to add another permanent 60/120 Hz `getCurrentPosition` `MethodChannel` loop. Also identified `SoundPoolPlayer.urlToPlayers` list growth on round-robin source switching, per-cue `AudioManager` focus contention, SQLite rollback-journal `fsync()` stalls, undisposed `TextPainter` instances, and redundant board/preview repaints.
- **Audio Infrastructure Fix (`lib/infrastructure/audio/audioplayers_audio_service.dart`):** Disabled `player.positionUpdater = null` on creation, replaced round-robin `player.play(...)` with an asset-keyed LRU player pool (`defaultNativePoolSize = 8`, `defaultWebPoolSize = 4`) configured once with `ReleaseMode.stop` and non-stealing Android `AudioContext` (`AndroidAudioFocus.none`, `AndroidUsageType.game`, `AndroidContentType.sonification`), serialized per-slot playback with generation guards, replayed cached assets via `stop()` + `resume()`, and called `release()` before switching assets on eviction.
- **Persistence & Rendering Optimizations:** Enabled SQLite `PRAGMA journal_mode = WAL` + `PRAGMA synchronous = NORMAL` with graceful fallback in `lib/infrastructure/persistence/app_database.dart`; disposed temporary `TextPainter`s in `lib/infrastructure/ui/widgets/hex_paint_helpers.dart`; added `RepaintBoundary`, reused fill `Paint`, and content-equal `shouldRepaint` (`listEquals`/`mapEquals`/`setEquals`) in `lib/infrastructure/ui/widgets/hex_board.dart` and `lib/infrastructure/ui/widgets/hex_piece_preview.dart`; cached `Listenable.merge` in `lib/infrastructure/ui/game/hexa_merge_motion.dart`.
- **Regression Tests & Verification (`test/widget/audioplayers_audio_service_test.dart`):** Added 4 red-to-green platform-channel regression tests proving zero `getCurrentPosition` polls / zero lingering frame callbacks, single-load slot reuse, `release()`-before-eviction ordering, and `AndroidAudioFocus.none` configuration. All 653 tests pass (`flutter test`), `flutter analyze --fatal-infos` reports 0 issues, and `python3 tool/check_architecture.py` passes cleanly.

**Team modifications:** Confirmed keeping per-turn checkpointing with SQLite WAL mode and provided Android multi-device reproduction context.

**Lessons learned:** `audioplayers`'s default `AudioPlayer` constructor attaches a `FramePositionUpdater` that is unsafe for fire-and-forget `PlayerMode.lowLatency` SFX unless explicitly cleared (`player.positionUpdater = null`); inspecting installed plugin source code alongside a real `MethodChannel` regression test pinpoints native/platform-channel performance bugs far faster than guessing from app-layer code alone.

### Entry 024 — Infrastructure UI/UX redesign: theme, Menu, shared Game chrome, and Hexa Fit ergonomics (Issue #47)

**Task:** Implement GitHub Issue #47 strictly within `lib/infrastructure/ui/` and `lib/l10n/` (keeping `domain/`, `application/`, and `adapters/` untouched): introduce a forest-green/mint dark and complementary light theme with semantic UI tokens, redesign the Home menu with per-variant cold accents and custom hex emblems, extract Undo/Redo and Pause from the Game AppBar into a shared variant-agnostic action bar, upgrade Hexa Fit with a borderless Par HUD, strict-overflow `+` capping, live dynamic 3-to-1 stars, high-contrast playable Shape cells with softened outer outlines, safe tap-to-select with second-tap 60° CW rotation, always-visible Rotate left/right buttons, and a backgroundless Piece Pool that becomes a horizontal carousel on overflow with directional drag disambiguation.

**Session Prompts (paraphrase):** Run `/implement #47` following TDD at the pre-agreed seams, run static analysis and the full test suite, run the two-axis `code-review` skill, and commit the work to the current branch (`feature/ui-ux-improve`).

**Result obtained:**
- **Theme, Semantic Tokens & Shared Chrome (`lib/infrastructure/ui/theme/app_theme.dart`, `lib/infrastructure/ui/widgets/`):**
  - Replaced default `ColorScheme.fromSeed` with custom forest-green/mint dark and high-contrast light `ColorScheme`s, zero-tint `AppBarTheme`, and outlined `CardThemeData`.
  - Added `HexaUiTokens` (`ThemeExtension`) providing light/dark `offlineBadge` (warm orange/brownish), `onlineBadge` (cool blueish), `variantAccents` (`green`, `blue`, `purple`, `neutral`), `fitShapeEmptyFill`, `mutedHexOutline`, and `starActive`/`starInactive`.
  - Created `RoundedChromeIconButton`, `ConnectionStatusPill`, and `VariantHexEmblem` (horizontal bar, `2`, checkmark, and neutral hexagon outline fallback).
- **Home Screen & Variant UI Contract (`lib/infrastructure/ui/home/home_screen.dart`, `variant_ui_adapter.dart`, `level_list_screen.dart`, `settings_screen.dart`):**
  - Extended `IVariantUiAdapter` with default `menuAccentRole` and `buildMenuEmblem` (Open/Closed) and provided concrete overrides for Hexa Lines (green + bar), Hexa Merge (blue + `2`), and Hexa Fit (purple + checkmark).
  - Lowered Home header with rounded Settings button, separated Player/Guest identity and Offline status pill, updated concise one-line EN/ES descriptions, replaced the `"In progress"` badge with a highlighted `Resume` CTA + accent card border (preserving `Continue / New Game` dialog), added the centered uppercase `"THREE WAYS TO PLAY."` / `"TRES FORMAS DE JUGAR."` footer, and applied rounded-background Back buttons across Level List, Settings, and Game screens.
- **Shared Game Shell & Hexa Fit Ergonomics (`game_screen.dart`, `hex_board.dart`, `hexa_lines_ui_adapter.dart`, `hexa_merge_ui_adapter.dart`, `hexa_fit_ui_adapter.dart`, `hexa_merge_input.dart`, `lib/l10n/`):**
  - Simplified `GameScreen` AppBar to rounded Back, Title (with discrete `Level N` subtitle), and rounded Settings; moved Undo/Redo and rounded Pause pill into a single variant-agnostic `_GameActionBar` passed via `buildPlayArea(..., actionBar:)` across all three variants (portrait and wide/landscape). Fixed `HexaMergeKeyboardHandler` focus reclaim (`hasPrimaryFocus`) after Undo moved inside the play area's focus subtree.
  - Added borderless `_LevelHudBar` with strict `>` Par `+` capping in error color without `/ par`, live dynamic 3-to-1 stars with localized semantics and Undo/Redo synchronization, while keeping actual final values on the Victory overlay.
  - Extended `HexBoardWidget` with optional `emptyCellFillOverride`, `mutedOutlineCoords`, and `mutedOutlineColor` (two-pass painter so playable Shape outlines render crisply over softened outer canvas cells).
  - Updated Hexa Fit so first tap selects without rotating, second tap rotates 60° CW, always-visible `Rotate left` / `Rotate right` buttons stay disabled until selection, and the backgroundless Piece Pool becomes a horizontal carousel on overflow using vertical-drag disambiguation for piece pickup.
  - Updated EN/ES ARB catalogs and regenerated `AppLocalizations` (removing unused legacy keys).
- **Tests, Code Review & Verification:**
  - Added `test/widget/connection_status_pill_test.dart` and expanded Home, Session Resume, Game Screen, Pause, Settings, Level List, Level Victory, and Hexa Fit play widget suites & robots.
  - Applied two-axis `code-review` follow-ups: fixed Hexa Fit `_selectedPiece` reset so Undo-to-0 preserves selection, merged duplicate `SliverFillRemaining` when variants are empty, extracted `_buildActionBar`, deduplicated drag handlers, made `RoundedChromeIconButton._styleFor` private, removed unused `piecePoolLabel`/`hudLevelLabel` ARB keys, and added tests for no-Par star-row hiding and stub fallback emblem.
  - Kept `_LevelHudBar` remaining-stars calculation in `infrastructure/` per Issue #47's explicit Out-of-Scope rule forbidding `adapters/` edits, and kept per-adapter `actionBar` layout placement per Implementation Decisions.
  - Verification: `python3 tool/check_architecture.py` passed, `flutter analyze --fatal-infos` reported 0 issues, and all 668 tests passed (`flutter test`).

**Team modifications:** None.

**Lessons learned:** Moving Undo into the shared play area placed it inside `HexaMergeKeyboardHandler`'s `Focus` subtree, where `_focusNode.hasFocus` remained true while the child Undo button was being disabled; checking `_focusNode.hasPrimaryFocus` on explicit reclaim preserved seamless desktop/web keyboard play after clicking Undo. Also, Flutter's Ahem test font renders wide square glyphs, so pairing `Expanded`/`Flexible` with `FittedBox(fit: BoxFit.scaleDown)` on compact mobile HUD and status rows catches and prevents narrow-screen Spanish layout overflows cleanly.

### Entry 025 — Infrastructure UI polish: endless score bars, borderless tray, modals, and consistent AppBar margins

**Task:** Refine the remaining UI surfaces strictly inside `lib/infrastructure/` and `lib/l10n/` (keeping `domain/`, `application/`, and `adapters/` untouched): redesign the Hexa Lines and Hexa Merge endless HUD score bars, remove the outer background from the Hexa Lines pieces tray, redesign the Victory, Game Over, and Pause modals to match the app's rounded-rectangle visual language, and give the Settings, Level List, and Game screen AppBars generous top and horizontal margins matching the Home menu header.

**Session Prompts (paraphrase):**
1. `/plan` (infrastructure-only) to redesign the Hexa Lines and Hexa Merge score bars (borderless `SCORE`, `BEST`, always-visible Hexa Lines streak starting at `×1` and highlighting in amber-orange with a flame icon from `×2` onwards, highlighted Hexa Merge `TARGET` tile) and remove the outer Hexa Lines tray background while keeping each individual piece background. Follow-up: center the endless score bar and its custom column slightly further inward from screen borders.
2. `/plan` (infrastructure-only) to redesign the Victory, Game Over, and Pause modals with centered score/metric cards, `Next level` as the primary Fit button above side-by-side `Retry` and `Levels` buttons, elapsed time and moves used without `/ max` (highlighted in red when over par), `14px` rounded-rectangle buttons, unchanged trophy/flag/pause icons and stars, and no modal subtitles.
3. Match the AppBar margins on Settings and game variant screens to the Home menu title and config button margins, then record the `AI_USAGE.md` entry.

**Result obtained:**
- **Theme Tokens & Shared UI Widgets (`lib/infrastructure/ui/theme/app_theme.dart`, `lib/infrastructure/ui/widgets/`):**
  - Added light and dark `streakActive`, `streakInactive`, and `targetHighlight` semantic tokens to `HexaUiTokens`.
  - Created `HudMetricColumn` (`hud_metric_column.dart`) for uppercase tracked captions above bold tabular-digit HUD values.
  - Created `GameModalCard`, `GameModalMetricCard`, `GameModalMetricRow`, and `GameModalButtonStyles` (`game_modal_card.dart`) providing unified `24px`-radius modal cards, centered `14px`-radius inset metric tiles, and `14px` rounded-rectangle primary/secondary button styles.
  - Created `HexaAppBar` (`hexa_app_bar.dart`) with `toolbarHeight: 80.0`, `20px` left/right margins, `24px` top offset, and `14px` bottom padding around `42px` rounded chrome icon buttons, matching `HomeScreen`'s header geometry pixel-for-pixel.
- **Endless HUD, Borderless Tray, Modals & Screen Chrome (`game_screen.dart`, `hexa_lines_ui_adapter.dart`, `hexa_merge_ui_adapter.dart`, `settings_screen.dart`, `level_list_screen.dart`, `lib/l10n/`):**
  - Redesigned `_GameHudBar` into a centered, inset (`maxWidth: 520`, `horizontal: 16`) borderless row with `SCORE`, muted `BEST`, and inline variant accessories.
  - Updated `HexaLinesUiAdapter` so `STREAK` is always visible (`×1` muted without flame → `🔥 ×2+` warm amber-orange from 2 consecutive clears) and removed `_HexaLinesTray`'s outer container decoration while preserving each `tray_slot_0..2` card.
  - Updated `HexaMergeUiAdapter` to render inline borderless `TARGET` / `OBJETIVO` with `targetHighlight` on `2048`.
  - Updated `_GameTerminalOverlay` and `_GamePauseMenu` to use `GameModalCard`, centered `GameModalMetricCard` tiles, rounded-rectangle buttons, preserved bare `48px` trophy/flag/pause icons and `40px` 3-star row, no subtitles, and level Victory time/moves without `/ par` (red `colors.error` when over par) plus `Next level` above side-by-side `Retry` and `Levels` buttons (promoting `Retry` on the final level).
  - Applied `HexaAppBar` across `SettingsScreen`, `GameScreen`, and `LevelListScreen`.
  - Added EN/ES ARB keys (`hudStreakLabel`, `hudStreakMultiplier`, `hudTargetLabel`, `resultTimeTakenLabel`, `resultMovesMadeLabel`) and regenerated `AppLocalizations` via `flutter gen-l10n`.
- **Tests & Verification:** Updated and expanded widget tests in `game_screen_test.dart`, `hexa_merge_home_and_start_test.dart`, `game_settings_test.dart`, `connection_status_pill_test.dart`, `level_victory_test.dart`, `game_over_overlay_test.dart`, `game_pause_test.dart`, `settings_screen_test.dart`, and `level_list_screen_test.dart`. Verified `python3 tool/check_architecture.py` (0 violations), `dart analyze` (`No issues found!`), and `flutter test` (all 669 tests passing).

**Team modifications:** During plan reviews and iterations, the team removed the Home card mode tag and in-progress highlight (`db4b02f`), confirmed `×1`/`×2` streak notation with the flame icon appearing from `×2` onwards, requested centering the endless score bar further inward from screen borders, chose bare unchanged trophy/flag/pause icons (Option A), requested red over-par highlights on the Level Victory modal, and opted to omit modal subtitles.

**Lessons learned:** Keeping `_GameTerminalOverlay` and `_GamePauseMenu` inside `GameScreen`'s play-area `Stack` preserves AppBar Settings access and non-blocking warning banner visibility (`game_settings_test.dart`, `game_over_overlay_test.dart`) while maintaining full board concealment on pause (`UC-007`). Sharing `HexaAppBar` across Settings, Level List, and Game screens keeps `find.byType(AppBar)` contracts intact while aligning the Settings gear and Back button to the exact `(20px, 24px)` inset of `HomeScreen`.

### Entry 026 — Launch title screen and in-memory entry gate

**Task:** Present a launch title screen matching the provided mockup as the app's entry point before `HomeScreen`, keeping EN/ES localization and light/dark theme loaded from local persistence, dismissing the title screen for the rest of the app's in-memory lifetime once the player presses Play, and keeping code changes scoped to `lib/infrastructure/` (plus `lib/l10n/` ARB keys and widget tests).

**Session Prompts (paraphrase):** Run `/grill-me` with the reference mockup image to clarify localization scope, light/dark theming, dynamic variant strip, programmatic hex hero with a bottom-left to top-right cell pop-in entrance, startup preferences loading gate, button styling, and existing widget test compatibility; then implement the agreed plan.

**Result obtained:**
- **Localization (`lib/l10n/app_en.arb`, `lib/l10n/app_es.arb`, regenerated `app_localizations*.dart`):** Added `titleEyebrow`, `titleHeadline`, `titleSubheadline`, `titlePlayAction`, and `titleFooterTagline` in English and Spanish.
- **Launch UI & Entry Gate (`lib/infrastructure/ui/home/title_screen.dart`, `lib/infrastructure/ui/home/home_entry_screen.dart`, `lib/infrastructure/di/providers.dart`, `lib/infrastructure/app.dart`):**
  - Added app-lifetime in-memory `titleScreenDismissedProvider` (`TitleScreenDismissedNotifier`) so once dismissed, the title screen never reappears until the app process restarts.
  - Built `TitleScreen` with a programmatic radius-3 pointy-top hex centerpiece (`CustomPaint` reusing `HexGeometry` and `HexaPalette`) animating cells from bottom-left to top-right (`~850ms` one-shot wave with `easeOutBack` pop-in, reduced-motion support, and immediately tappable Play CTA), dynamic variant strip from `GameVariantRegistry` + `VariantUiRegistry` (`LINES · MERGE · FIT`), `SoundCue.uiTap` feedback, responsive layout, and Light/Dark theme adaptation.
  - Built `HomeEntryScreen` wired into `MainApp.home` to hold rendering until `settingsControllerProvider` finishes loading persisted preferences (preventing theme/locale flicker) and fade smoothly into `HomeScreen` on Play.
- **Tests & Verification:** Updated `HomeRobot` (`skipTitleScreen: true` default) and `GameRobot` to preserve focus in existing Home/Game/Settings tests, and added `test/widget/title_screen_test.dart` (10 widget tests covering cold boot, persisted ES/EN + Light/Dark gating, audio cue, non-returnable transition across Settings changes, fresh process reset, mid-animation tap, reduced motion, custom variant registry, and compact/wide viewports). Verified `python3 tool/check_architecture.py`, `flutter analyze` (`No issues found!`), and `flutter test` (all 679 tests passing).

**Team modifications:** During `/grill-me`, confirmed adding EN/ES keys to `lib/l10n/`, adapting fully to `AppTheme.light()`, populating the variant strip dynamically from `GameVariantRegistry`, and animating each hex cell with a brief bottom-left to top-right pop-in.

**Lessons learned:** Gating `TitleScreen` behind `settingsControllerProvider.select((s) => s.isLoading)` only when `!dismissed` avoids first-frame theme/locale flicker on cold boot while preserving immediate `HomeScreen` mounting for existing widget tests that pump with `settle: false`.

### Entry 027 — Refactor pure-Dart test suite with shared Game Test Harness, Object Mothers, and resilient staging (Issue #53)

**Task:** Perform a test-only refactor of the pure-Dart test suites (`domain/`, `application/`, `adapters/`, `integration/`) aligned with `ADR-0004` to eliminate duplicated multi-port wiring, centralize complex aggregate construction, decouple generic `GameViewModel` and pause tests from concrete game variants, standardize mid-game staging, and relax brittle full event-list equality assertions without touching production code or Flutter widget tests.

**Session Prompts (paraphrase):** Run `/implement #53` to implement Issue #53 end-to-end with verification, two-axis code review, `AI_USAGE.md` update, and commit on the current branch.

**Result obtained:**
- **Shared Pure-Dart Harnesses (`test/_support/harnesses/`, `test/_support/fakes/fake_presentation_doubles.dart`):**
  - Created `ApplicationGameHarness` (pure `domain/` + `application/` imports) owning default in-memory fake ports and real generic use cases (`StartGameUseCase`, `SubmitMoveUseCase`, `UndoMoveUseCase`, `RedoMoveUseCase`, `PersistSessionUseCase`, `RecordGameResultUseCase`) plus `startRunningGame` / `startIsolatedGame` / `submitMoveTo` / `undoOn` / `redoOn` / `checkpoint` / `discardSavedSession` drivers.
  - Created `GameTestHarness` composing `ApplicationGameHarness` with optional level-catalog use cases (`LocateLevelUseCase`, `FindLevelUseCase`) and `GameViewModel`, exposing named presets (`fake`, `fakeProjected`, `hexaLines`, `hexaMerge`, `hexaFit`) and intent-revealing setup/driver helpers (`givenProgress`, `givenHighScore`, `givenSavedSession`, `start`, `startLevel`, `submitMove`, `submitMoves`, `undo`, `redo`, `pause`, `resume`, `playAgain`, `advanceClock`, `completeResolution`).
  - Added non-counting `seed(...)` helpers to `FakeProgressRepository` and `FakeSavedSessionRepository` so initial state seeding preserves exact fake `saveCount` assertions.
- **Object Mothers (`test/_support/mothers/`):**
  - Created pure-domain mothers (`ProgressMother`, `HexaLinesMother`, `HexaMergeMother`, `HexaFitMother`) delegating board/piece/level construction to existing fluent builders while leaving simple value objects (`Coord`, `Tile`, `Score`, moves) directly constructed.
  - Created `SessionMother` (`session`, `snapshot`, `savedSession`, `hexaLines`, `hexaMerge`) to isolate `application/`-layer `SavedSession` fixtures from pure-domain mothers, and delegated `saved_merge_session_builder.dart` to `SessionMother.hexaMerge` so widget tests remain untouched.
- **Standardized Mid-Game Staging & Resilient Event Assertions (`test/_support/scenarios/engine_scenario.dart`, `test/domain/`):**
  - Extended `EngineScenario` with `EngineScenario.staged(...)` and `scenario.stage(...)` and migrated `hexa_lines_gameplay_test.dart` and `hexa_merge_gameplay_test.dart` off scattered raw `engine.restore(...)` calls.
  - Relaxed the exact full-list event equality assertion in `hexa_lines_gameplay_test.dart` to `containsAll(...)` while preserving ordered event-list assertions in `game_engine_test.dart`.
- **Suite Decomposition & Migration (`test/application/`, `test/adapters/`, `test/integration/`):**
  - Split the monolithic `game_view_model_test.dart` into a pure fake-variant generic `GameViewModel` suite (`game_view_model_test.dart`), a dedicated sociable `hexa_lines` ViewModel suite (`hexa_lines_view_model_test.dart`), and relocated its two presenter tests into `hexa_lines_presenter_test.dart`.
  - Migrated `game_pause_view_model_test.dart`, `hexa_merge_view_model_test.dart`, `hexa_fit_view_model_test.dart`, `level_play_view_model_test.dart`, `home_view_model_test.dart`, `level_list_view_model_test.dart`, `hexa_merge_presenter_test.dart`, persistence mapper/codec tests, application use-case tests, and `local_persistence_round_trip_test.dart` onto the shared harnesses and mothers, eliminating all duplicated file-local ViewModel/use-case harnesses.
- **Two-Axis Code Review & Verification:**
  - Ran parallel Standards and Spec code reviews and resolved every architectural finding: split `ApplicationGameHarness` from `GameTestHarness` so `test/application/` never imports `adapters/`, moved `SavedSession` helpers from domain variant mothers to `SessionMother` so `test/domain/` never imports `application/`, guarded `givenProgress` against `progressRepositoryOverride`, cleaned up `findLevel` catalog lookup, and removed duplicated `_solve` helpers.
  - Verified zero changes to `lib/**` or `test/widget/**`, `python3 tool/check_architecture.py` (0 violations), `flutter analyze --fatal-infos` (`No issues found!`), `dart test` pure-Dart suites (475/475 passing, exact parity), and `flutter test test/widget` (205/205 passing).

**Team modifications:** None.

**Lessons learned:** Separating `ApplicationGameHarness` from `GameTestHarness` and keeping `SavedSession` helpers on `SessionMother` rather than domain variant mothers prevents test support helpers from accidentally introducing outward Clean Architecture dependencies across `test/domain/` and `test/application/`. Additionally, providing `startIsolatedGame()` avoids `StartGameUseCase`'s initial discard call from skewing `deleteCount` assertions in downstream use-case isolation tests.

### Entry 028 — Authentication, Profile isolation, and cloud Progress sync (Spec #54, Tickets #55–#60)

**Task:** Implement Spec #54 end-to-end across its six child tickets (#55–#60) on integration branch `feature/user-auth-sync`: SQLite v3 multi-**Profile** isolation and startup **AuthSession** restoration (#55), Sign In flow + REST auth client + Guest **Progress** migration (#56), Create Account flow with validation and duplicate handling (#57), monotonic cloud **Progress** synchronization + REST progress client + library-free AOP `AuthenticatedUseCaseDecorator` (#58), Sign Out with offline unsynced-progress confirmation (#59), and `SyncCoordinator` automatic background sync triggers with `IConnectivityMonitor` (#60), while leaving `lib/domain/` and `TitleScreen` completely untouched.

**Session Prompts (paraphrase):** Run `/implement-spec #54` to execute the task graph for Spec #54 (#55–#60) using isolated worktree implementers, TDD, merger verification, and a two-axis (`Standards` + `Spec`) code review on `feature/user-auth-sync`.

**Result obtained:**
- **Architecture & Glossary (`docs/adr/0012-auth-profile-isolation-and-progress-sync.md`, `GLOSSARY.md`, `README.md`, `docs/EXTENSIBILITY.md`, `tool/check_architecture.py`):**
  - Recorded `ADR-0012` and added `Account`, `AuthSession`, and `Profile` glossary definitions.
  - Added `http: ^1.3.0` strictly to `lib/infrastructure/` and updated `tool/check_architecture.py` to forbid `package:http` in `lib/domain/`, `lib/application/`, and `lib/adapters/`. Verified `lib/domain/` remained 100% untouched.
- **Application Layer (`lib/application/`):**
  - Added pure-Dart auth models and validation (`Account`, `AccountRole`, `AuthSession`, `ProfileIds`, `CredentialValidator`, sealed `AuthSyncException` hierarchy), `GuestProgressMigrator`, and five pure-Dart ports (`IAuthApiClient`, `IProgressSyncApiClient`, `IAuthSessionRepository`, `IProfileProgressStore`, `IConnectivityMonitor`).
  - Implemented `RestoreAuthSessionUseCase` (`UC-015`), `LoginUseCase` (`UC-013`), `RegisterUseCase` (`UC-012`), `SyncProgressUseCase` (`UC-016` with monotonic `Progress.merge` and re-read write-back safety), `LogoutUseCase` (`UC-014` with online pre-logout sync and `UC-014 A1` offline confirmation), library-free AOP `AuthenticatedUseCaseDecorator` (`RNF-08`, `UC-014 A2`, `UC-016 E2`), `PostResultSyncDecorator`, and coalescing `SyncCoordinator` covering registration, sign-in, startup, gameplay results, foreground resume, connectivity regain, manual sync, and pre-logout sync.
- **Adapters Layer (`lib/adapters/`):**
  - Bumped `PersistenceSchema.databaseVersion` from 2 to 3 (`progress.pending_sync` + `auth_session` table), added `AuthSessionRowMapper`, updated `ProgressRowMapper`, and added `ProfileScopedProgressRepository`.
  - Added pure-Dart auth/sync DTOs and mappers (`LoginRequestDto`, `RegisterRequestDto`, `AuthResponseDto`, `AccountDto`, `ApiErrorEnvelope`, `AuthApiErrorMapper`, `ProgressListResponseDto`, `ProgressSyncMapper`, `ProgressSyncErrorMapper`) and Flutter-free ViewModels (`AuthViewModel`, `LoginViewModel`, `RegisterViewModel`).
- **Infrastructure, UI & Localization (`lib/infrastructure/`, `lib/l10n/`):**
  - Upgraded `AppDatabase` with idempotent v2 → v3 migration, added `SqliteAuthSessionRepository` / `InMemoryAuthSessionRepository`, extended `SqliteProgressRepository` / `InMemoryProgressRepository` with `IProfileProgressStore`, and dynamically scoped `IProgressRepository` and `ISavedSessionRepository` to the active **Profile**.
  - Added pure-Dart `HttpAuthApiClient`, `HttpProgressSyncApiClient`, `HttpClientSupport`, unconfigured offline fallbacks gated by `--dart-define=API_BASE_URL`, and zero-plugin `ManualConnectivityMonitor`.
  - Built localized EN/ES Material 3 `LoginScreen`, `RegisterScreen`, `AuthNoticeBanner`, and `SessionExpiredBanner`; updated `HomeScreen` (interactive player identity, dynamic `ConnectionStatusPill`, profile-reactive progress, session-expired banner), `SettingsScreen` (Account card with Sign In / Create Account / sync status / Sync now / Sign out + offline confirmation dialog), and `MainApp` (`AppLifecycleState.resumed` retry trigger and startup restore).
- **Tests, Two-Axis Code Review & Verification:**
  - Added JSON contract tests (`test/contracts/auth_login_contract_test.dart`, `auth_register_contract_test.dart`, `progress_sync_contract_test.dart`), pure-Dart sociable use-case/coordinator/ViewModel/persistence suites, and widget flow tests via `AuthRobot`, `HomeRobot`, `SettingsRobot`, and `GameRobot`.
  - Applied all actionable two-axis `code-review` fixes: serialized pre-logout sync through `SyncCoordinator.asSyncUseCase()`, added dedicated localized `authLoginValidationError` for HTTP `400`/`422` login failures, aligned whitespace-only password rejection in `CredentialValidator.validateRegisterPassword`, removed unused `createAccountUnavailableMessage` ARB key, and deduplicated `HttpClientSupport`, `ProgressSyncMapper.parseValidatedProgressDto`, `SyncProgressUseCase._persistMergedProgress`, and `saveProgressWithPendingPolicy`. (Noted pre-existing `UC-009` abandon caller gap in `GameScreen` as outside Spec #54 scope; `PostResultSyncDecorator` is already wired on `RecordGameResultUseCase`.)
  - Verified `python3 tool/check_architecture.py`, `flutter analyze --fatal-infos`, all pure-Dart suites (`dart test`), and all Flutter widget/infrastructure suites (`flutter test`) pass cleanly.

**Team modifications:** None.

**Lessons learned:** Running `test/contracts/` under pure-Dart `dart test` in CI requires keeping `lib/infrastructure/network/` completely free of `package:flutter` imports. Additionally, re-reading and monotonically merging local `Progress` right before persisting sync responses prevents in-flight network requests from overwriting newer local scores or prematurely clearing `pending_sync`, and routing pre-logout sync through `SyncCoordinator` ensures strict single-flight mutual exclusion across every lifecycle trigger.

### Entry 029 — Add Hexa Lines piece rotation and 13-piece canonical catalog

**Task:** Update Hexa Lines (`hexa_lines`) rules and UI to support 60° clockwise and counter-clockwise tray piece rotation mirroring Hexa Fit, and replace the 29 pre-rotated catalog entries with 13 canonical base shapes (the 10 existing base shapes plus a 3-cell V-bend, a 4-cell L-hook, and its chiral mirror inverted L-hook), with zero edits to the generic engine.

**Session Prompts (paraphrase):** Plan and implement Hexa Lines piece rotation like Hexa Fit, removing pre-rotated tray options from the catalog and adding new base shapes (3-cell V-bend, 4-cell L-hook, and inverted 4-cell L-hook) along with matching Hexa Fit-style rotate bar and tap-selected-to-rotate controls, then commit the changes.

**Result obtained:**
- **Domain (`lib/domain/variants/hexa_lines/`):** Replaced `place_piece.dart` with `lines_move.dart` (`sealed class LinesMove` with `PlacePiece` and `RotatePiece`), added `PieceRotated` to `hexa_lines_events.dart`, condensed `defaultHexaLinesCatalog` to 13 connected, rotation-and-translation-distinct base shapes (adding 3-cell V-bend, 4-cell L-hook, and inverted 4-cell L-hook), updated `HexaLinesRules` (`validate`, `apply`, and rotation-aware `evaluate` checking all 6 orientations before declaring `GameStatus.lost`), and rebound `HexaLinesFactory` to `LinesMove`. Zero changes in `lib/domain/engine/`, `lib/domain/topology/`, or `lib/application/`.
- **Adapters & Infrastructure (`lib/adapters/audio/`, `lib/infrastructure/`):** Added `HexaLinesSoundCues.pieceRotate` and `PieceRotated` mapping in `HexaLinesSoundMapper`, registered `'audio/fit_piece_rotate.wav'` in `providers.dart`, extracted reusable `PieceRotateBar` (`lib/infrastructure/ui/widgets/piece_rotate_bar.dart`) shared by `HexaFitUiAdapter` and `HexaLinesUiAdapter`, and wired select-on-first-tap / rotate-CW-on-second-tap plus Rotate left / Rotate right buttons in `HexaLinesUiAdapter`.
- **Tests & Docs:** Updated harnesses and expanded domain, audio, presentation ViewModel, persistence round-trip, and Flutter widget tests (including a rotation-and-translation uniqueness catalog invariant and rotation-aware defeat tests), synced `docs/diagrams/domain-engine-class-diagram.puml` and `GLOSSARY.md`, and verified architecture guards, static analysis, `dart test`, and `flutter test`.

**Team modifications:** Chose the 3-cell V-bend and 4-cell L-hook as the initial additions, selected Hexa Fit-matching UI controls (rotate bar + second tap on selected slot rotates 60° CW), and requested adding the chiral mirror inverted 4-cell L-hook to complete the L-hook pair.

**Lessons learned:** When adding rotation to a placement game, updating defeat evaluation (`evaluate`) to test every topology orientation (`0..rotationSteps - 1`) is essential so players are never falsely declared defeated when a piece fits after rotating. Modeling rotation as a variant-local sealed move (`LinesMove`) automatically preserved streak, zero score delta, audio dispatch, and rotated-tray session persistence with zero changes to the generic engine or session codec.

### Entry 030 — Align auth and progress sync HTTP adapters with live NestJS OpenAPI contract

**Task:** Inspect the running NestJS backend's Swagger/OpenAPI specification (`http://localhost:3000/api/docs-json`) and align the Flutter client's authentication and progress-synchronization ports, DTOs, mappers, HTTP clients, DI wiring, and contract tests with the live `/api/v1/*` endpoints without touching `lib/domain/`.

**Session Prompts (paraphrase):** Plan and implement the real auth and progress sync endpoints against the live NestJS backend running on `localhost:3000` (`/api/docs#/`), keeping `409 DUPLICATE_ACCOUNT` decoupled from server error message text, filtering `stars < 1` / `fewestMoves < 1` on `LevelRecordSyncDto`, and adding best-effort `POST /api/v1/auth/logout`.

**Result obtained:**
- **Application (`lib/application/ports/auth_api_client.dart`, `lib/application/use_cases/logout_use_case.dart`):** Added `logout({required String accessToken})` to `IAuthApiClient` and wired best-effort remote logout notification into `LogoutUseCase` (never blocking local sign-out when offline or already expired).
- **Adapters (`lib/adapters/network/`):** Updated `AuthResponseDto` for `{ accessToken, expiresInSeconds, user }` with deterministic `toApplication({required DateTime now})`, extended `ApiErrorEnvelope` to parse `code` and `details` (`ErrorEnvelopeDto`), mapped HTTP `429` and authenticated `401` on `AuthApiErrorMapper` / `ProgressSyncErrorMapper` while keeping `409` decoupled from message text, and rewrote `ProgressSyncMapper` / `ProgressListResponseDto` for `SyncProgressRequestDto` (`levelRecords` array with `levelNumber`/`fewestMoves`/`shortestTimeMs`, omitted when empty for endless variants, skipping `stars < 1`, sending `fewestMoves: null` when `< 1`) and `PlayerProgressResponseDto` (`formatLevelId` `hexa_fit_01` ↔ `levelNumber: 1`).
- **Infrastructure (`lib/infrastructure/network/`, `lib/infrastructure/di/providers.dart`):** Updated `HttpAuthApiClient` (`POST /api/v1/auth/login`, `POST /api/v1/auth/register`, `POST /api/v1/auth/logout`), `UnconfiguredAuthApiClient`, `HttpProgressSyncApiClient` (`GET /api/v1/progress`, `PUT /api/v1/progress/{gameId}`), and injected `authApiClientProvider` into `logoutUseCaseProvider`.
- **Tests & Docs:** Updated `FakeAuthApiClient`, all JSON fixtures in `test/_support/fixtures/{auth,progress}/`, `auth_dtos_and_error_mapper_test.dart`, `progress_sync_mapper_test.dart`, `logout_use_case_test.dart`, `test/contracts/{auth_login,auth_register,progress_sync}_contract_test.dart`, and `README.md`. Verified `python3 tool/check_architecture.py`, `flutter analyze --fatal-infos`, `dart test` (612/612), and `flutter test` (268/268).

**Team modifications:** During plan review, the team confirmed that `409` uses a single closed `DUPLICATE_ACCOUNT` code and requested zero coupling to server error message text, approved skipping `stars < 1` / nullifying `fewestMoves < 1`, and approved best-effort `POST /api/v1/auth/logout`.

**Lessons learned:** Keeping local SQLite `ProgressDto` separate from network `ProgressSyncMapper` allowed switching the wire protocol from map-keyed `levelId` records to array-based `levelNumber` DTOs (`SyncProgressRequestDto` / `PlayerProgressResponseDto`) and moving `gameId` to the URL path (`PUT /api/v1/progress/{gameId}`) cleanly inside `adapters/network/` and `infrastructure/network/` with zero changes to `domain/` or local persistence.

### Entry 031 — Download Hexa Fit levels from the backend with an offline cache (Spec #67, Tickets #68–#75)

**Task:** Download the Hexa Fit levels published on the backend (`GET /api/v1/levels?gameId=hexa_fit`) in the background on app start and on reconnect, without blocking the UI, like the existing progress sync. Store it in SQLite for offline play, fall back to the 15 **Bundled Level**s when the backend has no levels or fails, map the backend format to the client model reusing the `levelId <-> levelNumber` translation, and read `../hexablock-backend` without modifying it.

**Session Prompts (paraphrase):** Run a design interview on the feature against the glossary and ADRs, then write the spec and split it into tracer-bullet tickets. Implement each ticket in order with `/implement` (TDD at agreed seams, regular typechecks, the full suite once, a two-axis Standards + Spec code review, then one commit per ticket on `feat/remote-levels-sync`). Keep everything in English except documents already written in Spanish, and do not push.

**Result obtained:**
- **Design:** `ADR-0013` (merge by **Level Number**, contiguous run from 1, per-level skip with last-valid fallback, wire-format SQLite cache, fetch outcome table, guest-friendly single-flight sync, real connectivity regain), new glossary terms (**Bundled Level**, **Downloaded Level**, **Level Catalog**, **Level Number**), Spec #67 and Tickets #68–#75.
- **Application (`lib/application/`):** ports `ILevelCatalogApiClient` (sealed `LevelCatalogFetch`: `LevelCatalogResponse` / `LevelCatalogNotModified`), `IDownloadedLevelStore`, `IDownloadedLevelMapper` and `ILogger`; `SyncLevelCatalogUseCase` (`ETag` / `304`, `200 []` clears, per-level validation with `SkippedLevel`s, `LevelCatalogSyncStatus`); `LevelCatalogSyncLoggingDecorator` (AOP); `LevelCatalogSyncCoordinator` (start, resume and connectivity-regain triggers; single-flight with at most one queued follow-up; never throws).
- **Adapters (`lib/adapters/`):** `LevelIdCodec` extracted from `ProgressSyncMapper` and shared with level sync, `HexaFitDownloadedLevelMapper`, `LevelCatalogResponseMapper`, `DownloadedLevelRowMapper`, and `MergedLevelCatalogRepository` (Bundled Levels overlaid by Downloaded Levels, memo invalidated after a changed sync, Par of a started level pinned).
- **Infrastructure (`lib/infrastructure/`):** `HttpLevelCatalogApiClient` and its offline stub, SQLite v4 migration (`downloaded_levels`, `level_catalog_sync`) with `SqliteDownloadedLevelStore` and an in-memory Web twin, `DeveloperLogger`, `ConnectivityPlusMonitor` (Android and Web), DI wiring, and the lifecycle observer triggering the level sync on start and resume.
- **Tests:** JSON contract tests for `/api/v1/levels` (`If-None-Match`, `304`, `429`/`5xx`/timeout, `400`/`422`, `200 []`), sociable integration tests for every sync outcome and app restart, coordinator coalescing and subscription tests, `mocktail` interaction tests for the logging decorator, connectivity transition tests, DI wiring tests, and guest widget tests for level sync at start (UI not blocked), on resume and on reconnect. The suite grew to 990 passing tests in 116 suites; `flutter analyze` and `tool/check_architecture.py` stay clean.
- **Docs:** README (level extension points, Design Patterns and AOP tables, `GET /api/v1/levels` contract row, SQLite v4, downloaded-levels section with the weak-`ETag` known risk, `connectivity_plus` and `mocktail` justification, test counts), `docs/EXTENSIBILITY.md` (a new level-based variant adds only a downloaded-level mapper and its registration), and the new `docs/diagrams/level-catalog-sync-diagram.puml`.

**Team modifications:** During the design interview the team decided to skip only the invalid level and log it instead of rejecting the whole download, and to show only the contiguous run of levels from 1, so levels after a gap (including a skipped level with no fallback) stay hidden until it is filled. The team also asked to keep `../hexablock-backend` read-only and not to push until the feature is reviewed.

**Lessons learned:** The backend's weak `ETag` (level count plus highest `version`) cannot see an edited `config` with an unchanged `version`, so the client must not store the `ETag` after a partial download, and publishers must bump `version`. A sync coordinator needs explicit coalescing (one queued follow-up) rather than sharing the in-flight pass, or a reconnect that arrives mid-download would be lost. Finally, `dart format` must run only on the files a change touches: formatting whole files or folders reformatted unrelated code several times and had to be reverted before committing.

### Entry 032 — Leaderboard design and trophy button with per-variant ranking tabs (Spec #76, Ticket #77)

**Task:** Implement the Leaderboard against the backend endpoint `GET /api/v1/leaderboard`, opened from a trophy icon button placed to the left of the settings button on the main menu only, reading `../hexablock-backend` without modifying it. This entry covers the design session and the first tracer-bullet ticket (#77).

**Session Prompts (paraphrase):** Run a design interview on the Leaderboard against the glossary, use cases and backend code; decide guest access, variant tabs, Hexa Fit levels, paging, offline cache, session expiry and glossary terms. Choose a guest fallback that does not change the shared authentication decorator. Confirm the test seams follow the project testing rules, publish the spec and five chained sub-issue tickets, then implement ticket #77 with TDD and commit once on `feature/leaderboard`.

**Result obtained:**
- **Design:** glossary terms **Leaderboard**, **Leaderboard Entry** and **Player Standing**; Spec #76 with six agreed test seams; Tickets #77–#81 chained linearly as sub-issues.
- **Application (`lib/application/`):** `Leaderboard`, `LeaderboardEntry` and `LeaderboardQuery` models; `ILeaderboardApiClient` port; generic `GetLeaderboardUseCase` (top 50, Bearer token only when an **AuthSession** exists).
- **Adapters (`lib/adapters/`):** `LeaderboardMapper` (backend `GetLeaderboardResponseDto` JSON both ways) with `LeaderboardErrorMapper`; Flutter-free `LeaderboardViewModel` (one tab per registered variant from `GameVariantRegistry`, level-based variants query Level Number 1 until #78, loading/loaded/empty/error, retry, refresh, stale responses ignored).
- **Infrastructure (`lib/infrastructure/`):** `HttpLeaderboardApiClient` and `UnconfiguredLeaderboardApiClient`, DI providers and the `LeaderboardNotifier`, `LeaderboardScreen` (variant chips, ranked list, empty and error states, pull-to-refresh), the trophy button on `HomeScreen`, and EN/ES strings.
- **Tests:** use case tests with in-memory fakes, mapper decode and round-trip tests, JSON contract fixtures mirroring the backend DTOs (query string, optional Bearer, `400`/`401`/`503`/timeout/malformed body), provider wiring tests, ViewModel tests, and widget tests through a new `LeaderboardRobot`. The full suite passes (1026 tests); `flutter analyze` and `tool/check_architecture.py` are clean.

**Team modifications:** The team chose to let Guests view the ranking (with a "log in to appear in the ranking" call to action, to be added in #79) instead of blocking them as UC-017 E1 said, and to update UC-017 accordingly. The team rejected extracting the session-expiry handling out of `AuthenticatedUseCaseDecorator`, in favour of a new decorator around the unchanged one (#80). The team also asked for a linear ticket chain with one commit per ticket.

**Lessons learned:** The backend's optional authentication conflicts with the client's always-authenticated decorator, so composing a new decorator around it keeps shared auth code untouched. The architecture check rejects test names built with string interpolation, so table-driven cases need literal names. Formatting whole folders again reformatted unrelated files and had to be reverted: format only the files the change touches.

### Entry 033 — Leaderboard level selector for level-based variants (Ticket #78)

**Task:** Add a **Level Number** selector to the Leaderboard tab of every variant whose play mode is `levels`, filled from the **Level Catalog**, defaulting to level 1 and reloading the ranking for the chosen level (BR-017-2, AC-017-2); endless variants show no selector, and an empty catalog hides it and shows the empty state.

**Session Prompts (paraphrase):** Implement ticket #78 with `/implement`: TDD at the agreed ViewModel and widget seams, regular typechecks, the full suite once, a two-axis Standards + Spec code review, and one commit on `feature/leaderboard`.

**Result obtained:**
- **Application:** `ListLevelNumbersUseCase` over the existing `ILevelCatalogRepository` port (an unreadable catalog yields no levels).
- **Adapters:** `LeaderboardViewModel` now exposes `levelNumbers` and `selectedLevelNumber`, adds `selectLevel`, decides the selector from the variant's `GameMode` (never its identity), skips the backend when a level-based catalog is empty, and keeps the chosen level on Retry.
- **Infrastructure:** `listLevelNumbersUseCaseProvider`, `LeaderboardNotifier.selectLevel`, and a level dropdown on `LeaderboardScreen` reusing the existing `levelNumberLabel` string.
- **Tests:** ViewModel tests (catalog levels with level 1 default, level change, endless tabs, empty and unreadable catalog, Retry keeps the level) and widget tests through `LeaderboardRobot` (selector only on level-based tabs, picking a level, empty catalog). The full suite passes (1035 tests); `flutter analyze` and `tool/check_architecture.py` are clean.

**Team modifications:** None beyond the ticket's agreed scope.

**Lessons learned:** The spec review caught that Retry reopened the tab and silently reset the chosen level to 1; a test now pins that Retry keeps the selection. Building the new use case inline inside the notifier broke the project's one-provider-per-use-case convention, which keeps use cases overridable in tests.

### Entry 034 — Leaderboard Player Standing and guest call to action (Ticket #79)

**Task:** Highlight the signed-in player's **Player Standing** when it is in the shown list, pin it below the list when it falls outside the top 50, show no row when there is no standing, and give Guests a "Log in to appear in the ranking" banner that opens the login screen and reloads the ranking after a successful login. Update UC-017 (precondition, E1, AC-017-3).

**Session Prompts (paraphrase):** Implement ticket #79 with `/implement`: TDD at the agreed ViewModel and widget seams, regular typechecks, the full suite once, a two-axis Standards + Spec code review, and one commit on `feature/leaderboard`.

**Result obtained:**
- **Application:** `Leaderboard.viewedAsGuest` (a Guest result can never carry a standing) set by `GetLeaderboardUseCase` when no **AuthSession** is stored, so the screen can tell a Guest apart from a signed-in player without a standing.
- **Adapters:** `LeaderboardViewState` exposes `isPlayerStanding(entry)` (matched by `userId`), `pinnedStanding` and `showsGuestCallToAction`.
- **Infrastructure:** `LeaderboardScreen` tints the own row and adds a "You" badge, pins the out-of-page standing under the list, shows the guest banner (also on an empty ranking), and refreshes after returning from login signed in. New EN/ES strings `leaderboardYouBadge` and `leaderboardGuestCallToAction`.
- **Docs:** UC-017 drops the authenticated-session precondition and rewrites step 4, E1, AC-017-3 and the failure postcondition for guest viewing.
- **Tests:** ViewModel tests (highlight, pin, no standing, guest call to action with no token), a use-case assertion of the guest flag, and widget tests through `LeaderboardRobot` (badge, pinned row below the list, no row/banner without standing, guest banner → login → reload with standing, Spanish banner on an empty ranking). The full suite passes; `flutter analyze` and `tool/check_architecture.py` are clean.

**Team modifications:** None beyond the ticket's agreed scope.

**Lessons learned:** A missing standing means two different things (Guest vs. signed in without a score), so the result needs an explicit guest flag rather than inferring it from a null standing. The review moved the highlight rule from a rank comparison in the View to a `userId` check in the ViewModel, keeping the View dumb (ADR-0003).

### Entry 035 — Leaderboard falls back to the guest ranking on session expiry (Ticket #80)

**Task:** When the stored **AuthSession** is locally expired or the server answers `401`, run the existing expiry flow (session cleared, Profile back to guest, "session expired" prompt) and still show the Leaderboard as the guest ranking fetched without a token; Guests never trigger the expiry flow. Add the decorator to the README Design Patterns table.

**Session Prompts (paraphrase):** Implement ticket #80 with `/implement`: TDD at the agreed application-harness and widget seams, regular typechecks, the full suite once, a two-axis Standards + Spec code review, and one commit on `feature/leaderboard`.

**Result obtained:**
- **Application:** generic `GuestFallbackUseCaseDecorator<TInput, TOutput>` (no session → anonymous path; otherwise the authenticated path, retrying the anonymous one exactly once on `SessionExpiredException`); `GetLeaderboardUseCase.anonymous` that never reads the session; `composeLeaderboardUseCase` composing guest fallback → the **unchanged** `AuthenticatedUseCaseDecorator` → `GetLeaderboardUseCase`.
- **Infrastructure:** `getLeaderboardUseCaseProvider` uses the composed chain and reports expiry through `AuthController.clearSession(sessionExpired: true)`, like progress sync.
- **Docs:** README Decorator row and a new "Guest Fallback" AOP row; `docs/EXTENSIBILITY.md` lists the new generic decorator.
- **Tests:** `LeaderboardQueryHarness` over in-memory fakes with an expiry-notification counter (no session, locally expired session, `401` with one tokenless retry, valid session) and a widget test (server rejects the session → guest ranking still shown, session-expired prompt back on home). `AuthenticatedUseCaseDecorator` and its tests are unchanged. The full suite passes (1049 tests); `flutter analyze` and `tool/check_architecture.py` are clean.

**Team modifications:** None beyond the ticket's agreed scope.

**Lessons learned:** The anonymous retry must not depend on the session having been cleared (clearing can fail silently), so the fallback path is a use case that never reads the session. Keeping the chain's composition in one application function lets the test harness exercise exactly what production wires; the review noted this places a composition root in `application/` rather than DI. Renamed it from `buildLeaderboardQuery` to avoid clashing with the `LeaderboardQuery` input type.

### Entry 036 — Leaderboard offline fallback to the last ranking (Ticket #81)

**Task:** Cache every successful Leaderboard fetch per (Profile, `gameId`, Level Number), one row per key with a fetched-at timestamp and no expiry; when offline or the server fails, show the cached ranking with a "Data not up to date" notice (UC-017 E2), and with nothing cached show the error with Retry. Add the cache port, an in-memory fake, the cache row mapper, and a SQLite table as database version 5.

**Session Prompts (paraphrase):** Implement ticket #81 with `/implement`: TDD at the agreed application-harness, mapper round-trip, ViewModel, provider-wiring and widget seams, regular typechecks, the full suite once, a two-axis Standards + Spec code review, and one commit on `feature/leaderboard`.

**Result obtained:**
- **Application:** `Leaderboard.fetchedAt` / `isStale`; `ILeaderboardCacheRepository` port; `GetLeaderboardUseCase` is network first, saves each fetch for the active Profile (`account.id` or Guest), and on `NetworkUnavailableException` returns the cached ranking marked stale or rethrows when nothing is cached. Cache read/write failures never hide a fresh ranking or the original outage.
- **Adapters:** `LeaderboardCacheRowMapper` storing the ranking in the backend response shape plus `fetched_at_ms`; `LeaderboardViewState.showsStaleNotice`.
- **Infrastructure:** SQLite `leaderboard_cache(profile_id, game_id, level_number, payload_json, fetched_at_ms)` created on fresh install and on upgrade from v4 (schema v5); `level_number = 0` for endless variants because SQLite treats `NULL`s in a primary key as distinct. `InMemoryLeaderboardCacheRepository` for Web, `leaderboardCacheRepositoryProvider`, and the "Data not up to date" / "Datos sin actualizar" notice on `LeaderboardScreen`.
- **Docs:** README (schema v5, cache bullet, ports lists, Profile isolation) and the GLOSSARY **Profile** definition.
- **Tests:** harness tests (overwrite on success, stale when offline, error without cache, Profile isolation on a shared device, per-level isolation) over a row-backed cache fake using the real mapper; mapper round-trips (account and Guest rows, fetched-at preserved, corrupt rows rejected, schema v5 pinned); ViewModel and widget tests (stale notice after a failed refresh, Spanish notice when reopened offline); provider wiring and in-memory cache tests. The full suite passes (1064+ tests); `flutter analyze` and `tool/check_architecture.py` are clean.

**Team modifications:** None beyond the ticket's agreed scope.

**Lessons learned:** A nullable column in a SQLite composite primary key never collides, so "one row per key" needs a sentinel for "no Level Number". An existing test pinned the schema version to exactly 4; bumping the schema meant relaxing it to "at least 4", as its sibling tests already do, and pinning v5 in the new mapper test. The review narrowed the cache fallbacks from `on Object` to `on Exception` so programming errors are not silently swallowed.

### Entry 037 — Two-axis code review and remediation of PR #82 (Level Catalog sync) and PR #83 (Leaderboard)

**Task:** Run a two-axis (Standards + Spec) code review covering both merged PR #82 (`feat/remote-levels-sync`, issues #67–#75) and PR #83 (`feature/leaderboard`, issues #76–#81), then plan and fix the reported Spec bugs, Standards hard violations, and scoped judgement calls on a dedicated branch off `develop`.

**Session Prompts (paraphrase):** Review the merged Level Catalog synchronization and Global Leaderboard PRs against repo standards and originating specs, draft an implementation plan for user approval (deferring the `providers.dart` notifier split to its own PR), and implement all approved fixes with regression tests, diagrams, and updated documentation.

**Result obtained:**
- **Application:** Fixed `SyncLevelCatalogUseCase._apply` so a non-empty `200` array containing only unidentifiable unreadable envelopes (`levelNumber: null`) preserves the existing offline cache while clearing `ETag` and reporting skipped entries (still clearing on authoritative `200 []`); added deep value equality (`==`/`hashCode`) to `DownloadedLevel` and removed `dart:convert` from `SyncLevelCatalogUseCase._sameLevels`; added `Leaderboard.requireFetchedAt()`; removed `composeLeaderboardUseCase` DI wiring from `get_leaderboard_use_case.dart`.
- **Adapters:** Extracted shared `coerceJsonObject` helper (`lib/adapters/network/json_object_helper.dart`) and `AuthSyncErrorMapper.mapError` (`auth_api_error_mapper.dart`) reused by `LeaderboardMapper`, `LevelCatalogResponseMapper`, `ProgressSyncMapper`, `LeaderboardErrorMapper`, and `ProgressSyncErrorMapper`; updated `LeaderboardCacheRowMapper` to use `Leaderboard.requireFetchedAt()`.
- **Infrastructure:** Wired `GuestFallbackUseCaseDecorator` → `AuthenticatedUseCaseDecorator` → `GetLeaderboardUseCase` directly in `providers.dart`, consolidated API client provider wiring via `_apiClientOrUnconfigured`, added a `false → true` `authControllerProvider.isAuthenticated` listener in `LeaderboardNotifier` so both sign-in and `LoginScreen -> pushReplacement(RegisterScreen)` reload the Leaderboard without double-fetching on session expiry, rendered `SessionExpiredBanner` directly on `LeaderboardScreen`, and simplified `InMemoryLeaderboardCacheRepository` with `requireFetchedAt()`.
- **Tests:** Added `test/application/ports/downloaded_level_test.dart`, unreadable-envelope-only cache-preservation test in `test/integration/downloaded_level_catalog_test.dart`, direct `SessionExpiredBanner` assertion and guest registration reload test in `test/widget/leaderboard_screen_test.dart`, `// Given` AAA phases in `test/infrastructure/logging/developer_logger_test.dart`, and `leaderboardCacheRepositoryProvider` override parity in `GameRobot` and `title_screen_test.dart`.
- **Docs & Diagrams:** Updated `docs/diagrams/level-catalog-sync-diagram.puml`/`.svg` (`RejectedLevelEntry` + `rejected`), added `docs/diagrams/leaderboard-diagram.puml`/`.svg`, and updated `README.md` inventory, badges, dependencies, and test counts (1,070 tests across 126 suites). `tool/check_architecture.py`, `flutter analyze --fatal-infos`, and all 1,070 tests pass with zero edits to `lib/domain/` or `AuthenticatedUseCaseDecorator`.

**Team modifications:** User confirmed deferring the `providers.dart` notifier split to its own dedicated refactor PR.

**Lessons learned:** Listening to `authControllerProvider.select((a) => a.isAuthenticated)` strictly on `false → true` handles both `LoginScreen` sign-in and `pushReplacement(RegisterScreen)` registration without breaking the single-retry invariant when a session expires (`true → false`). Similarly, guarding `served.isEmpty && rejected.isNotEmpty && rejected.every((e) => e.levelNumber == null)` cleanly separates corrupt non-empty payloads from an authoritative `200 []` cache clear.

### Entry 038 — Generic monotonic Progress.metrics (SQLite v6), progressive Hexa Merge Target Tile, and REST API backlog (Spec #1 / Ticket #5)

**Task:** Extend domain `Progress` with variant-agnostic monotonic `metrics`, persist them in a Profile-scoped SQLite v6 `progress_metrics` table while keeping REST sync backward-compatible, wire `StartGameUseCase` / `SubmitMoveUseCase` / `RecordGameResultUseCase` to forward `Progress` on fresh sessions and extracted metrics on `Victory`/`GameOver`, derive `hexa_merge`'s progressive **Target Tile** from its all-time **Highest Tile** (`clamp(max(2048, highestTile * 2), 2048, 1,048,576)`), add a gitignored local notes folder (`docs/local/`) for the untracked REST API follow-up backlog, and update extensibility docs and class diagrams.

**Session Prompts (paraphrase):** Implement Ticket #5 in vertical-slice TDD per `ADR-0014` and Spec #1: monotonic `Progress.metrics` and `GameResult.metrics`, variant-agnostic metric extraction and progress-aware initial state assembly, SQLite v6 `progress_metrics` table with `ON DELETE CASCADE` and guest-to-account monotonic migration, REST sync omission contract test, multi-session `GameTestHarness` flow (`2048` → Continued Play → `8192` → `GameOver` → next session Target Tile `16384`), `.gitignore` + untracked `docs/local/rest-api-tasks.md`, and updated `docs/EXTENSIBILITY.md`, `docs/diagrams/class/domain-engine-class-diagram.puml`, and `AI_USAGE.md`.

**Result obtained:**
- **Domain:** Added unmodifiable `Progress.metrics` (`Map<String, int>`, merged via `math.max` in `Progress.merge()`), `GameResult.metrics` (keeping `const` constructor), monotonic metric updates in `HighScoreProgress` and `LevelStarsProgress` (reusing `Progress.merge()`), optional `Progress? progress` on `IGameVariantFactory.createInitialState` and `GameEngineAssembler.assemble`, default `IGameVariantFactory.extractMetrics(TState)`, and `HexaMergeFactory.highestTileMetricKey` / `deriveTargetTile(Progress?)` / `extractMetrics(MergeState<Tile>)` while preserving explicit `targetTile` overrides and repeat `1,048,576` Victory + Continued Play.
- **Application:** Updated `StartGameUseCase` to load `Progress` before assembling fresh sessions (passing `progress` only for fresh sessions and leaving resumed `SavedSession` state untouched), wired `RunningGame.extractProgressMetrics()`, added `RecordGameResultInput.metrics`, and forwarded extracted metrics in `SubmitMoveUseCase` on `Victory` and `GameOver`.
- **Persistence & Network Adapters / Infrastructure:** Bumped `PersistenceSchema.databaseVersion` to `6`, added `ProgressMetricsTable`, updated `ProgressDto`, `ProgressMapper`, `ProgressRowMapper` (`toMetricRows`, `fromRows`, `fromAllRows`), `AppDatabase` (`_createProgressMetricsTable` in `_onCreate` and v5→v6 `_onUpgrade` with `ON DELETE CASCADE`), and `SqliteProgressRepository` (`getAllForProfile`, `saveForProfile`, `clearProfile`, `getPendingSync`, `_getForProfile`). Kept `ProgressSyncMapper` omitting `metrics` from REST sync payloads.
- **Tests:** Added unit, sociable, contract, and row-backed integration tests across `progress_test.dart`, `variant_registry_test.dart`, `hexa_merge_tile_and_factory_test.dart`, `record_game_result_use_case_test.dart`, `start_game_use_case_test.dart`, `submit_move_use_case_test.dart`, `hexa_merge_view_model_test.dart` (full multi-session `2048`→Continued Play→`8192`→`GameOver`→`16384` flow via `GameTestHarness`), `progress_mapper_test.dart`, `progress_row_mapper_test.dart`, `progress_sync_mapper_test.dart`, `progress_sync_contract_test.dart`, `local_persistence_round_trip_test.dart`, and `profile_persistence_isolation_test.dart` (guest-to-account monotonic migration & profile isolation).
- **Housekeeping & Docs:** Added `docs/local/` to `.gitignore`, created untracked `docs/local/rest-api-tasks.md`, and updated `docs/EXTENSIBILITY.md`, `docs/diagrams/class/domain-engine-class-diagram.puml`, and `AI_USAGE.md`.

**Team modifications:** None.

**Lessons learned:** Placing `extractMetrics(TState state)` as a default empty-map hook on `IGameVariantFactory<TCell, TMove, TState>` gives `HexaMergeFactory` full static typing over `MergeState<Tile>` with zero runtime casts or variant checks in `SubmitMoveUseCase`, while delegating `HighScoreProgress.update` and `LevelStarsProgress.update` to `current.merge(...)` guarantees single-source monotonic `max()` semantics across scores, level records, metrics, guest-to-account migration, and cloud sync merges.

### Entry 039 — Spec #1 end-to-end orchestration (Tickets #2–#4) and two-axis code review remediation

**Task:** Implement the remaining tickets of Spec #1 (`ADR-0014`) via `/implement-spec` parallel worktrees — Ticket #2 (`Tile` $2^{20}$ cap and compact 6–7 digit board labels), Ticket #3 (opt-in `IContinuableRules`/`IContinuable` **Continued Play** after Victory, **"Keep going"** prompt, live HUD, and EN/ES i18n), and Ticket #4 (continuable Victory `SavedSession` preservation, resume, `isContinued` codec, and explicit Home discard) — then run a two-axis (Standards + Spec) `/code-review` across `develop...HEAD` and remediate all raised findings.

**Session Prompts (paraphrase):** Run `/implement-spec` on issue #1 across isolated git worktrees for tickets #2–#5 (using TDD per ticket and merging sequentially onto `feature/hexa-merge`), then execute `/code-review` on the integrated branch and resolve all Standards violations, Spec bugs, and refactoring smells.

**Result obtained:**
- **Ticket #2 (`Tile` cap & compact labels):** Bounded `Tile` to powers of two in `[2, 1,048,576]` (`Tile.maxValue = 1048576`), blocked merging at `maxValue` so colliding capped tiles act as unmergeable blockers (yielding `GameOver` on deadlocked full boards), and introduced `formatHexaMergeTileLabel` (`<= 65536` exact; `131K`/`262K`/`524K`/`1M` above) across resting (`HexaMergeBoardSurface`) and animated (`HexaMergeMotionPainter`) board cells.
- **Ticket #3 (Opt-in Continued Play):** Added segregated `IContinuableRules<TState>` and `IContinuable` capabilities surfaced on `AssembledGame` / `RunningGame`, `VictoryPhase` → `PlayingPhase` transition, undo/redo history clearing in `UndoableEngine` and clock resume in `TimedEngine`, `MergeState.isContinued`, `HexaMergeRules` continuation & winning-slide no-spawn, generic `ContinueGameUseCase`, `GameViewState.canContinue` / `GameViewModel.continuePlay()`, live `highestTile` projection in `HexaMergePresenter`, primary **"Keep going"** action on `GameScreen` (absent on `hexa_fit`), live HUD metric switch in `HexaMergeUiAdapter`, and EN/ES ARB strings (`keepGoingAction`, `hudHighestTileLabel`, `highestTileLabel`).
- **Ticket #4 (Continuable Victory `SavedSession` lifecycle):** Added backward-compatible `isContinued` encoding/decoding in `HexaMergeSessionStateCodec` (defaulting legacy v1 payloads to `false`), preserved `SavedSession` on continuable `GameStatus.won` in `PersistSessionUseCase`, checkpointed immediately on `ContinueGameUseCase`, and added explicit `discardSavedSession()` on `GameViewModel` / `IGameSessionController` invoked when tapping **Home** from a continuable Victory overlay.
- **Code Review Remediation (`fix/code-review-issues`):**
  - Fixed `SyncProgressUseCase` (`_sameCloudProgress`) so local-only `Progress.metrics` (`ADR-0014`) never trigger redundant `PUT /api/v1/progress/{gameId}` calls when cloud-synced fields match, backed by two regression tests in `sync_progress_use_case_test.dart`.
  - Centralized `RunningGame.isContinuableVictory`, extracted `GameViewModel._projectTransition`, removed duplicate `highestTile` folding in `HexaMergePresenter`, extracted `ProgressRowMapper._groupByProfileAndGame` and `HexaMergeRules._hasValidSlide`, and renamed `_TargetHudMetric` → `_TargetOrHighestHudMetric`.
  - Synced `docs/diagrams/class/class-diagram.{drawio,svg}`, `docs/diagrams/extensibility/extensibility-diagram.{drawio,svg}`, `README.md`, and `AI_USAGE.md`.
- **Verification:** `python3 tool/check_architecture.py`, `dart analyze --fatal-infos`, all pure-Dart suites (`dart test`), and all Flutter infrastructure & widget suites (`flutter test`) pass with zero warnings.

**Team modifications:** None beyond the approved Spec #1 and ADR-0014 decisions.

**Lessons learned:** Because `Progress.==` includes variant-specific `metrics` while the current REST API keeps `metrics` local-only, sync diff checks must compare only cloud-synced fields (`bestScore`, `levelRecords`) so local metrics neither drop during pulls nor trigger redundant `PUT` uploads on every sync cycle. Running separate Standards and Spec review subagents caught both that subtle sync bug and stale `.drawio`/`.svg` diagram exports before closing the spec.

