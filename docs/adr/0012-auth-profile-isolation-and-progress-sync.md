# ADR-0012: Application-layer Account/AuthSession, SQLite v3 Profile isolation, and offline-first Progress sync

- Status: accepted
- Date: 2026-12-08
- Requirements: RF-001, RF-002, RF-003, RF-004, RF-007, RF-010, RF-011, RF-015, RNF-02, RNF-07, RNF-08, RNF-09, RNF-15, UC-012, UC-013, UC-014, UC-015, UC-016, BR-G1, BR-G3, BR-G4, BR-G5

## Context

HexaBlock Suite needs client-side authentication (**Account** registration, sign-in, sign-out, and startup session restoration) and cloud **Progress** synchronization (`UC-012`–`UC-016`) ready to connect to the NestJS backend without blocking offline-first guest play (`BR-G1`) or leaking **Progress** between **Account**s on a shared device (`BR-G5`). The live backend is not integrated yet, and three existing architectural constraints govern the design:

1. **Pure, auth-agnostic domain engine (`ADR-0002`):** `lib/domain/` models only the generic hexagonal game engine, `Progress`, and `LevelRecord`; app-shell concerns such as `AppPreferences` already live in `lib/application/` (`ADR-0010`).
2. **Offline-first SQLite with Web preview (`ADR-0001`, `ADR-0009`, `ADR-0010`):** local storage uses `AppDatabase` with a `kIsWeb` in-memory fallback and avoids unnecessary native platform plugins that complicate Android/Web builds.
3. **Zero churn in gameplay use cases (`ADR-0008`) & library-free AOP (`RNF-08`):** existing gameplay use cases (`LoadHomeUseCase`, `RecordGameResultUseCase`, `LoadLevelListUseCase`, `PersistSessionUseCase`) must remain variant-agnostic and free of `profileId` or auth plumbing.

## Decision

- **Keep `Account` and `AuthSession` in `lib/application/auth/`, leaving `lib/domain/` untouched.** `Account`, `AccountRole`, `AuthSession`, credential format validation, and typed auth/sync failures live in pure Dart under `lib/application/auth/`. `lib/domain/` remains strictly the reusable puzzle engine plus monotonic `Progress` and `LevelRecord` (whose existing `merge()` enforces `BR-G3`).
- **Persist `AuthSession` and `pending_sync` in SQLite v3 behind dedicated ports.**
  - Bump `AppDatabase` from schema v2 to v3, adding a `pending_sync` flag per `(profile_id, game_id)` on `progress` and a single-row `auth_session` table behind a pure-Dart `IAuthSessionRepository` port (with `kIsWeb` in-memory fallback, swappable to encrypted platform storage later without touching use cases).
  - Keep `IProgressRepository` and `ISavedSessionRepository` unchanged for gameplay use cases, dynamically scoped to the active **Profile** (`account.id` when authenticated, `'guest'` otherwise).
  - Introduce `IProfileProgressStore` for explicit multi-**Profile** operations used solely by auth and sync use cases: migrating `'guest'` **Progress** into an **Account** on register/login, clearing `'guest'` **Progress** immediately after migration so a later **Account** on the same device never inherits it (`BR-G5`), and managing per-`gameId` `pending_sync` flags.
  - Keep **SavedSession** strictly local per **Profile** (never synced to the cloud and never merged across **Profile**s). On confirmed offline sign-out (`UC-014 A1`), clear **AuthSession** and switch back to `'guest'` while keeping the signed-out **Account**'s SQLite rows isolated under its own `profile_id` so unsynced offline progress is recoverable if that same **Account** signs back in.
- **Tentative REST + JWT client contract gated by `API_BASE_URL`.**
  - Define `IAuthApiClient` and `IProgressSyncApiClient` ports in `lib/application/ports/`, pure-Dart DTOs/mappers in `lib/adapters/network/` (reusing `ProgressDto`), and `package:http` adapters in `lib/infrastructure/network/` (enforced infrastructure-only by `tool/check_architecture.py`).
  - Tentative endpoints: `POST /auth/register`, `POST /auth/login`, `GET /progress`, and idempotent `PUT /progress` (requiring `gameId` in the payload per `AC-016-2`, with server-authoritative `achievedAt` for leaderboard tie-breaking), locked down by JSON contract fixtures in `test/contracts/`.
  - Activate the HTTP adapters when `--dart-define=API_BASE_URL=...` is configured; otherwise default to an explicit offline/unconfigured stub so the running app cleanly exercises offline fallback flows (`UC-012 E3`, `UC-013 E2`, `UC-016 E1`).
- **Centralize session enforcement via library-free AOP (`RNF-08`) and reactive sync triggers.**
  - Wrap authenticated use cases (starting with `SyncProgressUseCase`) in `AuthenticatedUseCaseDecorator` over `IUseCase`: missing/expired **AuthSession** or HTTP `401` clears **AuthSession**, restores `'guest'` **Profile** without discarding local **Progress** (`UC-016 E2`), and emits a session-expired state so the UI prompts re-authentication (`UC-014 A2`).
  - Abstract connectivity notifications behind `IConnectivityMonitor` and retry `pending_sync` progress non-blockingly via `SyncCoordinator` on register, login, game end/abandon with new record, logout, startup, foreground resume, connectivity regain, and manual Settings sync.

## Considered Options

- **Place `Account` inside a new `lib/domain/account/` package.** Rejected: on the mobile client `Account` has no rich enterprise invariants (hashing, uniqueness, and RBAC live on the NestJS server), and keeping `lib/domain/` strictly focused on the puzzle engine + `Progress` matches the existing `AppPreferences` boundary (`ADR-0010`).
- **Use `flutter_secure_storage` immediately for `AuthSession`.** Deferred: adds a native Android plugin and Gradle/Keystore configuration surface right before delivery while `IAuthSessionRepository` already makes encrypted storage a single-class swap later.
- **Pass `profileId` into `IProgressRepository` and every gameplay use case.** Rejected: leaks multi-account awareness into every gameplay use case and test when active-**Profile** scoping plus `IProfileProgressStore` keeps gameplay completely unaware of accounts.
- **Delete the signed-out `Account`'s local rows on offline logout (`UC-014 A1`).** Rejected: because every query scopes strictly by `profile_id`, keeping isolated rows preserves unsynced offline progress for that same **Account** on future sign-in while still guaranteeing zero leakage to Guest or other **Account**s (`BR-G5`, `AC-013-3`).

## Consequences

- `lib/domain/` and `docs/diagrams/class/domain-engine-class-diagram.puml` need zero edits for authentication or cloud sync.
- `tool/check_architecture.py` forbids `package:http` in `lib/domain/`, `lib/application/`, and `lib/adapters/`.
- When the NestJS backend is deployed, connecting the app requires only supplying `API_BASE_URL` and reconciling any endpoint/field diffs caught by `test/contracts/`.
- Widget test robots must override the auth/sync/connectivity providers alongside existing persistence/audio overrides so headless VM widget tests stay offline and deterministic.
