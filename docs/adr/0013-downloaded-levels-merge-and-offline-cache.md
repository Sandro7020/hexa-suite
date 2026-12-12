# ADR-0013: Downloaded Levels merged by Level Number, cached in SQLite, synced on start, resume and reconnect

- Status: accepted
- Date: 2026-12-12
- Supersedes: **part of [ADR-0011](0011-level-catalog-schema-and-generic-level-list.md)**, only the
  sentence of its first decision bullet that reads *"The server payload for RF-013 reuses the
  same document shape; downloaded levels are appended after existing `order`s and never
  renumber them (BR-002-3)."* The rest of ADR-0011 (the bundled `levels.json` document,
  verified solutions for **Bundled Level**s, the generic level list, Par counting and no
  SavedSession for level-based variants) stays in force.
- Extends: [ADR-0012](0012-auth-profile-isolation-and-progress-sync.md) (connectivity regain becomes real)
- Requirements: RF-013, RF-028, RNF-15, UC-002 (step 1, A1, E1), UC-016, BR-002-3, BR-G1

## Context

The backend now serves `GET /api/v1/levels?gameId=<gameId>`. It is public, returns a bare
array of `{ gameId, levelNumber, difficulty, version, config }` ordered by `levelNumber`,
and supports a weak `ETag` / `If-None-Match` → `304`. That ETag is derived only from the
level count and the highest `version`. Its Hexa Fit `config` uses `figure.cells` with
`{q,r}` objects, `pieces[].{pieceId, cells}`, and flat optional `parMoves` / `parSeconds`.
That is **not** the shape of `levels.json`, so ADR-0011's assumption that the server reuses
the bundled document shape no longer holds. The backend is owned separately and is not
changed by this decision. The server seeds the same 15 levels that ship in the app, so
**Downloaded Level**s and **Bundled Level**s overlap by **Level Number**.

## Decision

- **The server identity is the identity.** A **Level** is identified by
  `(gameId, Level Number)`. The client `order` *is* the server `levelNumber`. The local
  `levelId` is always derived as `formatLevelId(gameId, levelNumber)` (for example
  `hexa_fit_01`). The optional `config.levelId` from the server is ignored. The
  `levelId <-> levelNumber` codec moves out of `ProgressSyncMapper` into
  `adapters/levels/`, and progress sync and level sync both use it.
- **Merge, never replace, never renumber.** The **Level Catalog** is the **Bundled Level**s
  overlaid by the **Downloaded Level**s with the same **Level Number**. New numbers are
  appended. Nothing is removed or renumbered. This keeps BR-002-3.
- **Only the contiguous run from 1 is offered.** Levels after a gap are hidden, not
  renumbered. They appear once the gap is filled. Progress for hidden or changed levels is
  kept, because Progress is monotonic.
- **Validate per level, skip invalid ones.** A downloaded level that fails area,
  format or Par validation is skipped (UC-002 E1). For that number the last valid cached
  **Downloaded Level** is used, otherwise the **Bundled Level**, otherwise the number is a
  gap. Solutions are not replayed at runtime: solvability of downloaded levels is the
  server's responsibility. Skips are returned in the use case result and logged by a
  decorator (AOP), never by business code. The player sees no error (UC-002 A1).
- **Wire-format cache in SQLite (DB v4).** `downloaded_levels(game_id, level_number,
  version, config_json)` stores the server `config` as received and maps it on read, so
  no third document shape is introduced. `level_catalog_sync(game_id, etag)` stores the
  ETag. Web uses the in-memory twin (ADR-0009).
- **Fetch outcomes are distinct:**

  | Outcome | Effect |
  |---|---|
  | `200 []` | Authoritative: clears that game's cache, so only **Bundled Level**s remain |
  | Network error, timeout, `429`, `5xx`, body that is not a JSON array | Leaves cache and ETag untouched; reported as `offline` |
  | An entry with an unreadable envelope (no string `gameId`, positive integer `levelNumber`, integer `version` or object `config`) | Skipped like an invalid level; the other entries still apply and the ETag is not stored |
  | `400`, `422` | Leaves cache and ETag untouched; reported as `failed` and logged as an error, since retrying the same request cannot succeed |
  | `304` | No-op |
  | `200` with any skipped level | ETag is **not** stored, so the next sync does a full GET (works around the weak ETag) |

- **Generic, guest-friendly, non-blocking sync.** A `SyncLevelCatalogUseCase(gameId)`,
  separate from the auth-bound `SyncCoordinator`, runs for guests too. It runs for every
  `gameId` that has a registered downloaded-level mapper, with no `if variant`. It is
  single-flight. It is triggered on app start, on foreground resume and on
  `IConnectivityMonitor` regain, always `unawaited`.
- **Applied on next read.** A composite `ILevelCatalogRepository` over the bundled catalog
  and the cache invalidates its memo after a sync that changed something. A running game
  is never altered, and the level list picks up the new catalog the next time it loads.
- **Real connectivity regain.** `connectivity_plus` is added behind `IConnectivityMonitor`
  in `infrastructure/`. It replaces the `ManualConnectivityMonitor` stub, which never emitted
  in production, on Android (the target platform) and Web (the development target, ADR-0001).
  Other platforms keep the stub. ADR-0012 avoids *unnecessary* native plugins. This one is necessary for
  the explicit "sync on reconnect" requirement (UC-016, RF-013), and it also completes
  progress sync.

## Considered Options

- **Replace the whole bundled set with the server set.** Simpler merge, but it contradicts
  BR-002-3 and UC-002 step 1. Rejected.
- **Reject the whole download if any level is invalid.** Atomic, but one bad level would
  block every valid update. Rejected in favour of per-level skip with last-good fallback.
- **Accept gaps in Level Numbers.** Completing 15 would unlock 18 and break progressive
  difficulty. Rejected.
- **Translate downloaded levels into the `levels.json` shape before storing.** Adds a
  lossy translation step and couples the cache to the bundled schema. Rejected.
- **Track "sync on reconnect" in a follow-up issue and keep the stub.** Leaves UC-016 and
  this feature unmet in production. Rejected.

## Consequences

- Editing a server level without raising the highest `version` is invisible to clients that
  hold the ETag. This is a known backend limitation, mitigated only for skipped levels.
- `connectivity_plus` reports that a network interface is available, not that the internet
  is reachable. A sync that fails then is treated as "unknown" and changes nothing.
- A new level-based variant adds its downloaded-level mapper and registration only. The
  sync use case, the cache, the composite repository and the triggers are reused.
