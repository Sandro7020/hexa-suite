# AGENTS.md — HexaBlock Suite

Flutter app with 3 variants on ONE generic engine: **Hexa Lines, Hexa Fit, Hexa Merge**.
**Hexa Sort is NOT implemented in this project.** Do not create Sort classes, levels, UI entries or tests.
The engine must stay generic enough that Sort (or any 4th variant) could be added later without touching it.
The goal is **one engine**, not three games. Duplicated board/render/persistence/flow per variant is a failure.
Class diagram reference: `docs/domain-engine-class-diagram.puml` (Sort elements in it are out of scope).

## 1. Clean Architecture

Layers (inner → outer): `domain/` → `application/` → `adapters/` → `infrastructure/`

| Layer | Contains | May import |
|---|---|---|
| `domain/` | `Board<TCell>`, `Coord`, `Piece`, `GameEngine`, `IGameRules`, scoring, variant rules | Dart core only |
| `application/` | Use cases + ports (`IProgressRepository`, ...) | `domain/` |
| `adapters/` | Presenters/ViewModels, repository impls, mappers/DTOs | `domain/`, `application/` |
| `infrastructure/` | Flutter UI, SQLite/Hive, HTTP, audio, DI wiring | everything |

Rules:
- **Dependencies point inward only.** Inner layers never import outer ones.
- **`domain/` has zero imports of `package:flutter`, DB, HTTP or any third-party package.** Check imports on every change.
- Use cases are generic/parameterized by variant. Never create `ApplyMoveUseCaseForLines`.
- Frameworks/DB/UI are deferrable details behind ports.

## 2. Design patterns (use where they pay off, justify each)

Don't add a pattern without a reason. Record the justification in the PR description and the README *Design Patterns* table.

Mandatory (they carry the engine's variability):
- **Strategy** — rules, scoring, piece source are swappable (`IGameRules`, `IScoringPolicy`, `IPieceSource`).
- **Abstract Factory** — one `IGameVariantFactory` per variant produces rules + scoring + piece source + initial state + progress model.

Already designed (see diagram): Template Method (turn skeleton), State (`IGamePhase`), Observer (events), Command + Memento (undo/redo for Fit and Merge), Decorator (`TimedRulesDecorator`, `BonusMultiplierDecorator`, `UndoableEngine`, AOP), Prototype (`copy()` of pieces/boards), Composite (`Piece`), Iterator (axes/neighbors), Adapter/Facade (external libs, services).

Don't force Singleton: prefer scoped DI.

## 3. Extending the engine

- **A new variant only adds classes/config. It never edits the engine** (`GameEngine`, `Board`, `IGameRules`, use cases, existing variants).
- New variant = `XxxRules`, `XxxFactory`, `XxxState`, `XxxMove`, cell type, events, registration in `GameVariantRegistry`, level JSON if applicable.
- **No `if (variant == ...)` / `is HexaFitRules` in the engine, use cases or presenters.** Variability goes through the interfaces (LSP).
- If a change seems to require touching the engine, stop and propose an abstraction instead.
- Use bounded generics only when the engine needs a capability (e.g. `TCell extends IMergeable<TCell>`); document why in README.
- Optional capabilities go in small interfaces (`IUndoable`, `ITimed`, `IRandomSeeded`). Hexa Lines does not implement undo.
- Keep `docs/EXTENSIBILITY.md` and diagrams in sync when extension points change.

## 4. Testing — follow `docs/TESTING_ARCHITECTURE.md` (mandatory, see `docs/adr/0004-testing-strategy.md`)

**Non-negotiables**
- **Behavior-focused (Classical School):** cover every observable behavior, contract, and required edge case; do not force boilerplate tests for trivial 1-line getters.
- **AAA** expressed as **Given / When / Then**.
- Names: `should_<expected_result>_when_<condition>` (English), e.g. `should_clear_three_lines_when_piece_completes_all_axes`.
- **State over interaction:** assert state/results, not internal calls. Use `mocktail` **only** when the interaction IS the observable behavior (AOP decorators/logging, `IApiClient`, observer/audio dispatch). Zero `mocktail` in `domain/`.
- **Refactor resistance:** tests must survive internal refactors.
- **No real DB in tests:** test persistence and level loading purely in memory (in-memory fake repositories, mapper/DTO round-trips, real JSON level files).

**Hybrid / Layered test architecture**
- **`domain/` (primitives, engine, variants):** direct `package:test` unit tests + deterministic seeded invariant loops (zero extra PBT packages). Direct constructors are allowed for simple VOs (`Coord`, `Score`, `Tile`, moves); use fluent **Builders** (`BoardBuilder`, `PieceBuilder`, `LevelConfigBuilder`) for complex structures and a generic **`EngineScenario<TCell, TMove, TState>`** helper for multi-turn engine/undo/event flows.
- **`application/` & `adapters/presentation/` (use cases & pure-Dart ViewModels):** **sociable** tests against real `domain/` (and real use cases for ViewModels) + hand-written **in-memory fake repositories**. Add a lightweight **Test Harness / Testing API** only when setup involves multi-port wiring or repeated scenarios.
- **`integration/` & `contracts/`:** in-memory end-to-end progress/sync flows + mapper round-trips + JSON load/area validation for all ≥15 Hexa Fit levels; lightweight **JSON/OpenAPI contract fixture tests** for client–backend DTOs and `gameId` filtering (no native `libpact_ffi`).
- **`widget/`:** `flutter_test` screen & navigation tests using Riverpod `ProviderScope` overrides with in-memory fakes and thin **Widget Robots** (no brittle pixel-golden snapshots).

**Tooling**
- `package:test` for `domain/`, `application/`, `adapters/`, `integration/`, `contracts/`; `flutter_test` for `widget/`.
- `mocktail` (no codegen) strictly for unmanaged boundaries and AOP interaction checks.
- Repositories/ports: **hand-written in-memory fakes**, not mocks and not real SQLite.

**Layout**
```
test/
  _support/{builders,scenarios,harnesses,fakes,robots,fixtures}/
  domain/        # primitives, seeded invariants, generic engine & variant rules
  application/   # generic use cases & AOP decorators
  adapters/      # pure-Dart ViewModels & persistence/DTO mapper round-trips
  integration/   # in-memory progress/sync flows & all Hexa Fit JSON levels
  contracts/     # client-backend JSON/OpenAPI contract fixtures
  widget/        # Flutter screen & navigation tests (Widget Robots)
```

**Project-specific rules**
- Engine tests use a **fake cell type** (`FakeCell` + stub rules) to prove independence from variants.
- RNG is always injected with a fixed seed (`SeededRandom`). No `Random()` or `DateTime.now()` in `domain/`.
- Required edge cases & invariants: empty board, full board, piece that exactly fits / overflows the edge, rotation by multiples of 60° with wraparound (6×60° = identity), neighbor symmetry, board/state immutability, simultaneous multi-line clear (Lines), exact figure coverage / gaps / overlap (Fit), no valid move (Merge), merge chain order in one slide (Merge), resolution loop termination (`MAX_RESOLUTION_STEPS`), undo/redo after a random spawn (restore `RandomSnapshot`), undo with empty history, undo limit 1 (Merge) vs unlimited (Fit), Hexa Lines without `IUndoable`.
- Every AI-generated code path must be covered by tests before commit.
- CI runs all suites plus `domain/` and `adapters/` import checks; line coverage is informational (no hard % threshold).
- Checklist before closing a test: AAA Given/When/Then; `should_..._when_...` name; state-based (mocks only at unmanaged boundaries/AOP); pragmatic helpers without VO ceremony; no `Random()`/Flutter (in pure layers)/real DB; survives internal refactors.

## 5. Git, commits and docs

- **Commits, PR titles and README are in English.** Conventional Commits: `type(scope): subject`.
  Types: `feat fix refactor test docs chore ci perf`. Scopes: `engine`, `hexa-lines`, `hexa-fit`, `hexa-merge`, `ui`, `sync`, etc.
  Example: `feat(hexa-merge): implement slide fusion rule`
- Small, granular commits (needed to trace AI-assisted changes). No direct pushes to `main`; branch + PR; CI must pass.
- README must keep the required sections (Architecture, Generic Engine, Design Patterns, SOLID, AOP, Getting Started, Running Tests, AI Usage, Contributing, License).
- Diagrams: source files (`.puml`/`.drawio`) AND exported images live in `docs/`. Update when classes change.

## 6. AI usage log (mandatory)

Every significant session appends an entry to `AI_USAGE.md` under `## Usage Log`, following the template in that file. Also keep the **Tools Used** table (tool, model, role) up to date and bump **Last updated**.

Entry format (increment `XXX`: 001, 002, …):
```
### Entry XXX — Task overview title

**Task:** description of the asked task.

**Session Prompts (paraphrase):** paraphrase of the user's prompts for this task.

**Result obtained:** tangible results (files/folders, code, tests, compilation).

**Team modifications:** modifications the team made to the AI output (may be none).

**Lessons learned:** what the session taught.
```
Rules: never edit or delete past entries; no secrets, credentials or user data in prompts; the team must be able to explain every line in the defense.

## 7. Other conventions

- **Immutability:** boards and states are immutable; moves return new state (`withCell`, `place`). Needed for undo and safe previews.
- **AOP without libraries:** cross-cutting concerns (logging, metrics, auth, cache, error handling) are decorators/proxies over use cases. No logger calls in domain/business code.
- **Backend sync:** `gameId` is a mandatory dimension for progress, leaderboard and levels. One level schema with a per-`gameId` section.
- **i18n:** no hardcoded UI strings; Spanish + English from day one.
- **Levels (Hexa Fit):** loaded from JSON/YAML via Builder; validate on load (sum of piece areas == figure area). Minimum 15 levels, progressive difficulty.
- **Dependencies:** third-party packages only in `infrastructure/`/`adapters/`, behind a port. Justify new ones.
- **Definition of done:** tests green, `domain/` import check clean, no engine edits for variant work, docs/diagrams updated, `AI_USAGE.md` entry added.

## 8. Working agreements for Agents

- Before big changes, state which layer the code belongs to.
- If a request conflicts with these rules (e.g. Flutter import in `domain/`), say so and propose a compliant alternative.
- Prefer the smallest change; don't refactor unrelated code.
- Ask when requirements are ambiguous, especially variant rules.

## Agent skills

### Issue tracker

GitHub Issues on `Sandro7020/hexa-suite` via the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

Default five-role vocabulary (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context layout (`GLOSSARY.md` + `docs/adr/` at the repo root). See `docs/agents/domain.md`.
