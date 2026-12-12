# ADR-0011: Single per-`gameId` level catalog document, verified solutions, and a generic level list

- Status: accepted; **partially superseded by [ADR-0013](0013-downloaded-levels-merge-and-offline-cache.md)**:
  only the sentence "The server payload for RF-013 reuses the same document shape; downloaded
  levels are appended after existing `order`s and never renumber them (BR-002-3)." Everything
  else in this ADR remains in force.
- Date: 2026-12-01
- Requirements: RF-005, RF-013, RF-028, RF-029, RF-033, UC-002, UC-011, BR-002-1, BR-002-2, BR-002-3

## Context

Hexa Fit needs at least 15 progressive **Level**s loaded from configuration files
(RF-028), a level list with locked/available/completed levels (UC-002), and a
future server source for new levels (RF-013, BR-002-3). The domain already
validates that piece area equals **Shape** area on load, but area equality does
not prove a **Level** is solvable. Hexa Sort is out of scope, yet the engine and
level flow must stay open to a fourth level-based variant.

## Decision

- **One catalog document with a section per `gameId`.** Bundled levels live in
  `assets/levels/levels.json` shaped as
  `{ "schemaVersion": 1, "games": { "<gameId>": [ level, … ] } }`. A Hexa Fit
  level is `{ levelId, order, shape: [[q,r],…], pieces: [[[q,r],…],…],
  par: { moves, seconds }, solution: [ { piece, rotation, origin: [q,r] }, … ] }`.
  The server payload for RF-013 reuses the same document shape; downloaded levels
  are appended after existing `order`s and never renumber them (BR-002-3).
- **Every bundled level ships with a verified solution.** An integration test
  replays each `solution` through the real engine and requires `won`; the UI
  never reads it. At runtime the loader skips any invalid level (UC-002 E1), but
  CI guarantees no bundled level is ever skipped.
- **Level list and Level Status are generic.** An application port
  (`ILevelCatalogRepository`, keyed by `gameId`) and a `LoadLevelListUseCase`
  derive **Level Status** (`Locked` / `Available` / `Completed`) from
  **Progress** and `order` — never stored. Home routes any `GameMode.levels`
  variant to the level list without naming Hexa Fit.
- **Par counts engine moves; undo and redo are free.** Stars compare the generic
  `GameSession` move count and elapsed time against **Par**. Undo restores the
  snapshot's move count, so undo/redo never add moves, while an explicit removal
  does. Charging for undo would require editing the engine, which the
  Open/Closed rule forbids.
- **Level-based variants have no SavedSession.** Leaving a **Level** mid-play
  discards the attempt (UC-007 E1).

## Considered Options

- **One file per level (`assets/levels/hexa_fit/level_NN.json`).** Smaller diffs
  when editing one level, but it contradicts the documented single-schema rule
  and needs a separate wrapper for the server payload. Rejected.
- **Area-only validation without stored solutions.** Cheaper to author, but an
  unsolvable level would only be found by players. Rejected.
- **Fit-specific level screen and use case.** Simpler today, but a fourth
  level-based variant would have to duplicate it. Rejected.

## Consequences

- Adding a level means editing one shared document; the per-level solution test
  pinpoints which entry broke.
- Par values must be authored with rotations and removals in mind.
- A future level-based variant only adds its `gameId` section, its level mapper,
  and its factory; the catalog port, use case, and level list are reused.
