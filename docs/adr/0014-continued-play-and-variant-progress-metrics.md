# ADR-0014: Opt-in Continued Play after Victory, generic monotonic Progress metrics, and Hexa Merge tile cap

- Status: accepted
- Date: 2026-12-15

## Context

`hexa_merge` previously ended permanently in `VictoryPhase` when a **Tile** reached the fixed `2048` **Target Tile**, whereas players expect to celebrate the win and optionally keep sliding in **Continued Play** until no valid **Slide** remains (`GameOver`), while carrying their all-time **Highest Tile** forward so subsequent sessions raise the **Target Tile**.

Three existing architectural constraints govern how this must be built:

1. **Variant-agnostic engine and outer layers (`AGENTS.md` §3, `ADR-0006`, `ADR-0008`):** `GameEngine`, `VictoryPhase`, `GameViewModel`, `GameScreen`, and `Progress` cannot branch on `gameId` or `MergeState`, and `hexa_fit` victories must remain strictly terminal.
2. **Backend sync contract stability (`ADR-0012`):** `PUT /api/v1/progress/{gameId}` and `GET /api/v1/progress` currently exchange only `bestScore` and `levelRecords`; sending unknown fields would violate the NestJS DTO contract until the backend adds metric support.
3. **Cross-platform integer safety (`ADR-0001`):** `Tile` validates powers of two with bitwise `(value & (value - 1)) != 0`, which truncates to 32-bit integers on Flutter Web (JS), and a radius-2 hexagonal board (19 cells) has a finite mathematical ceiling of $2^{20} = 1{,}048{,}576$.

## Decision

- **Opt-in post-victory continuation capability (`IContinuableRules` + `IContinuable`):**
  - Introduce a small optional domain rule interface (`IContinuableRules<TState>`) and an optional engine capability (`IContinuable`) exposed as a nullable facet on `AssembledGame` / `RunningGame` (`ADR-0006`).
  - Reaching the **Target Tile** still transitions `GameEngine` into `GameStatus.won` / `VictoryPhase` and emits `Victory`. Variants whose rules implement `IContinuableRules<TState>` may transition back from `VictoryPhase` to `PlayingPhase` via `continuePlay()`, entering **Continued Play** where further victory triggers are disabled for the rest of the session.
  - `UndoableEngine` clears its undo/redo history upon `continuePlay()`, making Victory → **Continued Play** a one-way commitment boundary.
  - `HexaMergeRules` continues to skip post-slide tile spawning on the winning turn; because a **Merge** always frees at least one cell, this guarantees at least one empty cell (and thus at least one valid **Slide**) when **Continued Play** begins. Normal spawning resumes on the next slide.
  - `PersistSessionUseCase` preserves `SavedSession` when `status == GameStatus.won` and the session is continuable (so closing/backgrounding at the Victory prompt lets the player resume it); explicit **Home** from Victory, **Play Again**, and `GameOver` discard the `SavedSession`.

- **Generic monotonic `Progress.metrics` in SQLite v6, local-only on REST sync for now:**
  - Extend domain `Progress` with an unmodifiable `Map<String, int> metrics` (default empty) merged monotonically via `math.max` inside `Progress.merge()`, and pass variant-extracted metrics through `GameResult` (recorded strictly on `Victory` and `GameOver`, matching existing endless-variant recording semantics).
  - `StartGameUseCase` loads `Progress` before assembling a fresh session and supplies it to `IGameVariantFactory.createInitialState(...)` (optional parameter with default `null`), allowing `HexaMergeFactory` to derive each new session's **Target Tile** as `clamp(max(2048, highestTile * 2), 2048, Tile.maxValue)`.
  - Bump SQLite schema from v5 to v6 (`ADR-0009`), adding a normalized `progress_metrics(profile_id, game_id, metric_key, metric_value)` table with `ON DELETE CASCADE` to `progress` so **Profile** isolation and guest-to-account migration (`ADR-0012`) preserve metrics automatically.
  - Keep `Progress.metrics` local-only in `ProgressSyncMapper` until the REST API adds support (tracked in local untracked `docs/local/rest-api-tasks.md`).

- **Cap `Tile.maxValue` at `1,048,576` ($2^{20}$):**
  - Bound `Tile` to powers of two in `[2, 1048576]` and return `false` from `Tile.canMerge()` when `value >= Tile.maxValue`, so two capped tiles act as unmergeable blockers without overflowing.
  - Reaching `1,048,576` on subsequent runs still triggers Victory with **Continued Play** available.
  - Render compact tile labels (`131K`, `262K`, `524K`, `1M`) above `65536` on the hex board for mobile legibility, and switch the Hexa Merge HUD Target slot to display the live highest tile on the board once in **Continued Play**.

## Considered Options

- **Emit a `hexa_merge`-only non-terminal `TargetReached` event and never enter `VictoryPhase`:** rejected — loses the engine's `Victory` event and requires custom modal/pause plumbing outside `GameEngine`'s `VictoryPhase`.
- **Spawn a new tile on the winning slide:** rejected — could fill the final empty cell into a board with zero valid slides, creating an immediate Game Over upon tapping "Keep going" and breaking existing winning-slide spawn invariants.
- **Store `highestTile` as a dedicated `hexa_merge` column on `progress` or in a separate repository:** rejected — leaks variant-specific fields into generic `Progress` / `IProgressRepository` (`AGENTS.md` §3) or duplicates **Profile**-scoped migration logic.
- **Cap `Tile.maxValue` at $2^{30}$ (`1,073,741,824`) or `int64` max:** rejected — $2^{20}$ is the exact mathematical upper bound of a 19-cell board, stays well within 32-bit JS bitwise safety on Web (`ADR-0001`), and avoids unreadable 10-digit labels.

## Consequences

- `hexa_fit` and `hexa_lines` do not implement `IContinuableRules` and remain completely unaffected (no continue button, terminal Victory on `hexa_fit`, unchanged `SavedSession` deletion).
- `HexaMergeSessionStateCodec` adds an optional `isContinued` boolean (defaulting to `false`), remaining backward-compatible with v1 saved sessions.
- `Progress.metrics` will not sync across devices until the backend `PUT/GET /api/v1/progress` endpoints are updated; local guest-to-account migration on the same device still preserves `highest_tile` via `Progress.merge()`.
- Future variants needing post-victory continuation or monotonic progression metrics can opt in via `IContinuableRules` and `Progress.metrics` without touching `GameEngine`, `GameViewModel`, `GameScreen`, or SQLite repositories.
