# Architecture Decision Records

Decisions that are hard to reverse, surprising without context, and the result of a real
trade-off. Read the ones that touch the area you are working in before changing it.

Format and rules: [`.agents/skills/domain-modeling/ADR-FORMAT.md`](../../.agents/skills/domain-modeling/ADR-FORMAT.md).
ADRs are immutable once merged: to change a decision, add a new ADR that supersedes the
old one and mark the old one `superseded by ADR-NNNN`.

| ADR | Title | Status |
|---|---|---|
| [0001](0001-platform-scope.md) | Android-first Flutter build, web as development target | accepted |
| [0002](0002-domain-purity.md) | Domain layer is pure Dart | accepted |
| [0003](0003-presentation-mvvm.md) | MVVM with Flutter-free ViewModels | accepted |
| [0004](0004-testing-strategy.md) | Hybrid layered testing strategy without real DB | accepted |
| [0005](0005-hex-axial-coordinate-convention.md) | Pointy-top axial hex coordinates with screen-down `+r` and clockwise rotation | accepted |
| [0006](0006-engine-capability-decorators.md) | Engine capability decorators, snapshot restore, and `AssembledGame` facets | accepted |
| [0007](0007-factory-rng-and-piece-source-wiring.md) | Share `IRandomSource` and `IPieceSource` across factory setup and rules | accepted |
| [0008](0008-variant-agnostic-application-and-presentation-seam.md) | Variant-agnostic application and presentation seam via registered variant adapters | accepted |
| [0009](0009-local-sqlite-persistence.md) | Local SQLite persistence for Progress and SavedSession with codec registry and Web fallback | accepted |
| [0010](0010-preferences-and-audio-architecture.md) | Device-global SQLite preferences and Open/Closed SFX audio architecture | accepted |
| [0011](0011-level-catalog-schema-and-generic-level-list.md) | Single per-`gameId` level catalog document, verified solutions, and a generic level list | accepted; partially superseded by 0013 (server payload shape) |
| [0012](0012-auth-profile-isolation-and-progress-sync.md) | Application-layer Account/AuthSession, SQLite v3 Profile isolation, and offline-first Progress sync | accepted |
| [0013](0013-downloaded-levels-merge-and-offline-cache.md) | Downloaded Levels merged by Level Number, cached in SQLite, synced on start, resume and reconnect | accepted |
| [0014](0014-continued-play-and-variant-progress-metrics.md) | Opt-in Continued Play after Victory, generic monotonic Progress metrics, and Hexa Merge tile cap | accepted |

## Not yet recorded

Candidates that still need an ADR:

- One generic engine, variants via Abstract Factory; Hexa Sort out of scope.
- Flutter + Riverpod as framework and DI/state container.
