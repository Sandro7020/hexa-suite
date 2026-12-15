# HexaBlock Suite

A multi-variant hexagonal puzzle game domain built around a single variant-agnostic engine supporting endless and level-based play modes.

## Language

### Board & Geometry

**Coord**:
An axial coordinate pair `(q, r)` identifying a position in an infinite pointy-top hexagonal plane, with implied third coordinate `s = -q - r` and screen-down `+r`.
_Avoid_: Point, Position, Index, CellKey

**Topology**:
The geometric rules of a grid — directions, neighbor adjacency, clockwise 60° rotation, and axis alignment — independent of grid boundaries or contents.
_Avoid_: CoordinateSystem, GridMath

**Shape**:
The finite set of valid **Coord** positions that define a **Board**'s playable boundaries.
_Avoid_: Bounds, Mask, Layout

**Line**:
An ordered sequence of all **Coord** positions within a **Shape** that share a constant axis coordinate (`q`, `r`, or `s`).
_Avoid_: Row, Column, Strip, Axis

**Board**:
An immutable grid combining a **Topology**, a **Shape**, and the current values placed at occupied **Coord** positions.
_Avoid_: Grid, TileMap, Matrix

**Piece**:
An immutable composite of cell values at relative **Coord** offsets, treated as a single unit for placement and rotation.
_Avoid_: Block, Shape (when referring to a movable polyhex), Cluster

### Turn Execution & Lifecycle

**Move**:
A single player intent submitted to the engine during play.
_Avoid_: Action, Input, Command (when referring to the player's intent)

**Transition**:
One atomic change to a **GameState** together with the domain events it produced, arising either from applying a **Move** or from a single resolution step.
_Avoid_: StepResult, Delta, Mutation

**Turn**:
One complete engine cycle — validating a **Move**, applying it, running resolution steps to stability, scoring the delta, evaluating win/loss outcome, and publishing events.
_Avoid_: Round, Tick, Step

**GameState**:
The variant-specific immutable play state at a point in time, always owning a **Board**.
_Avoid_: WorldState, Model, Snapshot

**GameSession**:
The variant-agnostic runtime envelope pairing a **GameState** with accumulated score, win/loss status, and move count.
_Avoid_: Match, Run, GameContext

**GamePhase**:
The engine's lifecycle state (`Playing`, `Resolving`, `Paused`, `Victory`, `GameOver`) that determines which operations are currently permitted; variants that support **Continued Play** may transition from `Victory` back to `Playing`.
_Avoid_: ScreenState, Mode, GameStatus

**Rejection**:
A machine-readable domain reason explaining why a **Move** was not accepted, carrying no localized UI text.
_Avoid_: Error, Exception, FailureMessage

**GameSnapshot**:
An immutable point-in-time capture of a **GameSession** and its randomness state, used to restore prior state on undo, redo, or session resumption.
_Avoid_: Checkpoint, SaveState, Memento

**SavedSession**:
An in-progress resumable **GameSession** stored for an endless **GameVariant** together with its initial seed and **GameSnapshot**, allowing the player to continue or discard it on re-entry.
_Avoid_: Autosave, SuspendedMatch, ResumeData

### Progress & Variants

**GameVariant**:
A registered game definition identified by a canonical `gameId` (`hexa_lines`, `hexa_fit`, `hexa_merge`), specifying whether play is endless or level-based.
_Avoid_: GameMode, GameType, Minigame

**GameResult**:
An immutable summary of a finished **GameSession** (score, outcome status, move count, elapsed time, and optional level identifier) used to update **Progress**.
_Avoid_: MatchResult, Summary, ScoreReport

**LevelRecord**:
The best recorded outcome for a single level (stars earned, best score, fewest moves, and shortest elapsed time).
_Avoid_: LevelProgress, LevelScore

**Progress**:
A player's cumulative, monotonic record for a **GameVariant** — best score, per-level **LevelRecord** entries, and optional variant metrics — that never degrades on retry or synchronization.
_Avoid_: SaveData, Stats, Profile

### Accounts & Sync

**Account**:
A registered player or administrator identity (username, email, and role) used for cloud synchronization and global leaderboards.
_Avoid_: User, PlayerAccount

**AuthSession**:
An active authenticated session binding an **Account** to the device until sign-out or expiration.
_Avoid_: Session, LoginSession, Token

**Profile**:
A local storage scope isolating **Progress**, **SavedSession** and cached **Leaderboard** records on the device — either Guest or a specific **Account** — so one **Account**'s data never leaks into another.
_Avoid_: Workspace, Tenant, Namespace

**Leaderboard**:
The server-wide ranking of **Account**s by best score for one **GameVariant** — and, for level-based variants, one **Level Number** — ordered by score descending, earlier achievement first on ties. Players with no positive score are not ranked.
_Avoid_: Ranking, Clasificación, Scoreboard, High Scores

**Leaderboard Entry**:
One ranked row of a **Leaderboard**: rank, username, score and the moment the score was achieved.
_Avoid_: Row, Rank (when meaning the whole row), Score Record

**Player Standing**:
The signed-in **Account**'s own **Leaderboard Entry**, known whether or not it falls inside the page being shown; Guests have none.
_Avoid_: My Rank, Current Player, Own Position

### Level Catalog

**Level Number**:
The stable positive ordinal of a **Level** within its **GameVariant**, shared with the server as the **Level**'s identity and never renumbered.
_Avoid_: Order, Index, Position, Level ID (as identity)

**Bundled Level**:
A **Level** shipped inside the app, always available offline as the base of the **Level Catalog**.
_Avoid_: Local Level, Default Level, Built-in Level

**Downloaded Level**:
A **Level** obtained from the server and kept on the device for offline play, taking the place of the **Bundled Level** with the same **Level Number**.
_Avoid_: Remote Level, Server Level, Cached Level

**Level Catalog**:
The ordered set of **Level**s offered for a **GameVariant**, combining **Bundled Level**s and **Downloaded Level**s by **Level Number**, of which only the unbroken run starting at **Level Number** 1 is offered to the player.
_Avoid_: Level Pack, Level Set, Level List (the list is its presentation)

### Hexa Lines

**Tray**:
The fixed-slot set of currently available **Piece** offerings in `hexa_lines` (default 3 nullable slots) that keep stable indices as pieces are placed, may be rotated in place in 60° increments before placement, and replenish together once all slots are empty.
_Avoid_: Hand, Deck, Queue, Pool

**Combo**:
The simultaneous clearing of multiple complete **Line**s within a single **Turn**, scaling that turn's clear bonus.
_Avoid_: Streak, Cascade (when referring to same-turn simultaneous clears)

**Streak**:
The count of consecutive **Turn**s in `hexa_lines` that cleared at least one **Line**, resetting to zero on any **Turn** that clears none.
_Avoid_: Chain, Combo (when referring to multi-turn consecutive clears)

### Hexa Fit

**Level**:
A predefined `hexa_fit` puzzle consisting of a **Shape** to cover and a fixed set of **Piece**s whose total cell count equals the **Shape**'s cell count.
_Avoid_: Stage, Puzzle, Map, Figure (the area to cover is the **Shape**)

**Piece Pool**:
The **Piece**s of a `hexa_fit` **Level** not currently placed on the **Board**, each keeping its current orientation; it is never refilled, and removed pieces return to it.
_Avoid_: Tray, Hand, Inventory

**Par**:
The target move count and elapsed play time for a `hexa_fit` **Level**, against which a win is awarded 1–3 stars; every accepted **Move** (placement, removal or rotation) counts toward the move target, while undo and redo rewind or replay the count rather than adding to it.
_Avoid_: Goal, Target, Benchmark

**Level Status**:
The derived availability of a **Level** for a player — `Locked`, `Available` or `Completed` — computed from **Progress** and **Level Number** (the first **Level** is always available; each next one becomes available once the previous is completed), never stored.
_Avoid_: LevelState, Unlocked flag, LevelLock

### Hexa Merge

**Tile**:
An immutable power-of-two numeric cell value on a `hexa_merge` **Board** (from `2` up to `1,048,576`) that can **Merge** with an equal adjacent **Tile** into double its value until reaching the maximum cap.
_Avoid_: Block, Number, Chip, Token

**Slide**:
A **Move** in `hexa_merge` that moves all **Tile**s simultaneously along one of the six hexagonal directions until each reaches the **Board** edge or another **Tile**.
_Avoid_: Swipe, Push, Shift

**Merge**:
The single-turn replacement of two equal adjacent **Tile**s colliding during a **Slide** by one **Tile** of double value, occurring at most once per **Tile** per **Turn** from the leading edge inward.
_Avoid_: Combine, Fuse, Stack

**Target Tile**:
The **Tile** value configured for a `hexa_merge` **GameSession** (default `2048`, or the next power of two above the player's **Highest Tile** up to the cap) whose creation triggers victory and prompts the player to stop or enter **Continued Play**.
_Avoid_: Goal, WinCondition, MaxTile

**Continued Play**:
The post-victory phase of a **GameSession** in a continuable **GameVariant** (such as `hexa_merge`) where further victory prompts are disabled and play runs uninterrupted until `GameOver`.
_Avoid_: Endless Mode (overloads endless **GameVariant** mode), Overtime, Free Play

**Highest Tile**:
The largest **Tile** value a player has ever produced in `hexa_merge`, retained monotonically in **Progress** to raise the **Target Tile** of subsequent **GameSession**s.
_Avoid_: MaxTile, BestTile, HighTile

