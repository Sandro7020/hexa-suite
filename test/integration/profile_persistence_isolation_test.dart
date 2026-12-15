import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';
import 'package:test/test.dart';

import '../_support/mothers/hexa_merge_mother.dart';
import '../_support/mothers/progress_mother.dart';
import '../_support/mothers/session_mother.dart';

/// Pure-Dart row-backed [IProfileProgressStore] exercising the real
/// [ProgressRowMapper] with SQLite v3 `pending_sync` semantics (`ADR-0012`).
final class _RowBackedProfileProgressStore implements IProfileProgressStore {
  static const ProgressRowMapper _mapper = ProgressRowMapper();
  final Map<(String, String), Map<String, Object?>> _progressRows =
      <(String, String), Map<String, Object?>>{};
  final Map<(String, String), List<Map<String, Object?>>> _levelRows =
      <(String, String), List<Map<String, Object?>>>{};
  final Map<(String, String), List<Map<String, Object?>>> _metricRows =
      <(String, String), List<Map<String, Object?>>>{};
  int _clockMs = 1764500000000;

  @override
  Future<Map<String, Progress>> getAllForProfile(String profileId) async {
    return _mapper.fromAllRows(
      _progressRows.values.toList(),
      <Map<String, Object?>>[
        for (final rows in _levelRows.values) ...rows,
      ],
      metricRows: <Map<String, Object?>>[
        for (final rows in _metricRows.values) ...rows,
      ],
      profileId: profileId,
    );
  }

  @override
  Future<void> saveForProfile(
    String profileId,
    Progress progress, {
    required bool pendingSync,
  }) async {
    _clockMs += 1000;
    final key = (profileId, progress.gameId);
    _progressRows[key] = _mapper.toProgressRow(
      progress,
      profileId: profileId,
      updatedAtMs: _clockMs,
      pendingSync: pendingSync,
    );
    _levelRows[key] = _mapper.toLevelRecordRows(
      progress,
      profileId: profileId,
    );
    _metricRows[key] = _mapper.toMetricRows(
      progress,
      profileId: profileId,
    );
  }

  @override
  Future<void> clearProfile(String profileId) async {
    _progressRows.removeWhere((key, _) => key.$1 == profileId);
    _levelRows.removeWhere((key, _) => key.$1 == profileId);
    _metricRows.removeWhere((key, _) => key.$1 == profileId);
  }

  @override
  Future<Map<String, Progress>> getPendingSync(String profileId) async {
    final pendingRows = _progressRows.values
        .where(
          (row) =>
              row[ProgressTable.colProfileId] == profileId &&
              _mapper.isPendingSync(row),
        )
        .toList();
    return _mapper.fromAllRows(
      pendingRows,
      <Map<String, Object?>>[
        for (final rows in _levelRows.values) ...rows,
      ],
      metricRows: <Map<String, Object?>>[
        for (final rows in _metricRows.values) ...rows,
      ],
      profileId: profileId,
    );
  }

  @override
  Future<void> markSynced(String profileId, String gameId) async {
    final key = (profileId, gameId);
    final existing = _progressRows[key];
    if (existing == null) return;
    _progressRows[key] = <String, Object?>{
      ...existing,
      ProgressTable.colPendingSync: 0,
    };
  }
}

/// Pure-Dart row-backed [ISavedSessionRepository] dynamically scoped to the
/// active **Profile**, exercising [SavedSessionMapper] (`BR-G5`).
final class _RowBackedScopedSavedSessionRepository
    implements ISavedSessionRepository {
  final SavedSessionMapper _mapper;
  final String Function() _activeProfileId;
  final Map<(String, String), Map<String, Object?>> _rows =
      <(String, String), Map<String, Object?>>{};
  int _clockMs = 1764500000000;

  _RowBackedScopedSavedSessionRepository({
    required SessionStateCodecRegistry codecs,
    required this._activeProfileId,
  }) : _mapper = SavedSessionMapper(codecs: codecs);

  @override
  Future<bool> hasSavedSession(String gameId) async {
    if (!_mapper.supports(gameId)) return false;
    return _rows.containsKey((_activeProfileId(), gameId));
  }

  @override
  Future<void> save<TState>(SavedSession<TState> savedSession) async {
    if (!_mapper.supports(savedSession.gameId)) return;
    _clockMs += 1000;
    final profileId = _activeProfileId();
    _rows[(profileId, savedSession.gameId)] = _mapper.toRow<TState>(
      savedSession,
      profileId: profileId,
      updatedAtMs: _clockMs,
    );
  }

  @override
  Future<SavedSession<TState>?> load<TState>(String gameId) async {
    if (!_mapper.supports(gameId)) return null;
    final key = (_activeProfileId(), gameId);
    final row = _rows[key];
    if (row == null) return null;
    try {
      return _mapper.fromRow<TState>(row);
    } on FormatException {
      _rows.remove(key);
      return null;
    }
  }

  @override
  Future<void> delete(String gameId) async {
    _rows.remove((_activeProfileId(), gameId));
  }
}

/// Pure-Dart row-backed [IAuthSessionRepository] exercising
/// [AuthSessionRowMapper] and self-healing cleanup of corrupt rows (`UC-015`).
final class _RowBackedAuthSessionRepository implements IAuthSessionRepository {
  static const AuthSessionRowMapper _mapper = AuthSessionRowMapper();
  Map<String, Object?>? _row;

  void putRawRow(Map<String, Object?> row) {
    _row = Map<String, Object?>.of(row);
  }

  bool get hasRawRow => _row != null;

  @override
  Future<AuthSession?> load() async {
    final row = _row;
    if (row == null) return null;
    try {
      return _mapper.fromRow(row);
    } on FormatException {
      _row = null;
      return null;
    }
  }

  @override
  Future<void> save(AuthSession session) async {
    _row = _mapper.toRow(session);
  }

  @override
  Future<void> clear() async {
    _row = null;
  }
}

void main() {
  group('Multi-profile persistence isolation and pending_sync', () {
    late _RowBackedProfileProgressStore progressStore;
    late String activeProfile;
    late ProfileScopedProgressRepository scopedProgress;
    late _RowBackedScopedSavedSessionRepository scopedSessions;
    late RecordGameResultUseCase recordResult;
    late LoadHomeUseCase loadHome;

    setUp(() {
      activeProfile = ProfileIds.guest;
      progressStore = _RowBackedProfileProgressStore();
      scopedProgress = ProfileScopedProgressRepository(
        store: progressStore,
        activeProfileId: () => activeProfile,
      );
      final codecs = SessionStateCodecRegistry()
        ..register(const HexaLinesSessionStateCodec())
        ..register(const HexaMergeSessionStateCodec());
      scopedSessions = _RowBackedScopedSavedSessionRepository(
        codecs: codecs,
        activeProfileId: () => activeProfile,
      );
      recordResult = RecordGameResultUseCase(
        progressRepository: scopedProgress,
      );
      final registry = GameVariantRegistry()
        ..register(HexaLinesFactory())
        ..register(HexaMergeFactory());
      loadHome = LoadHomeUseCase(
        registry: registry,
        progressRepository: scopedProgress,
        savedSessionRepository: scopedSessions,
      );
    });

    test(
      'should_isolate_progress_and_saved_sessions_strictly_across_profiles_when_active_profile_switches',
      () async {
        // Given — Guest earns 300 in hexa_lines and saves a hexa_merge session
        await recordResult(
          const RecordGameResultInput(
            gameId: 'hexa_lines',
            progressModel: HighScoreProgress(),
            score: Score(300),
            status: GameStatus.lost,
            moveCount: 5,
            elapsed: Duration(seconds: 20),
          ),
        );
        await scopedSessions.save<MergeState<Tile>>(
          SessionMother.hexaMerge(
            board: HexaMergeMother.mergeablePairBoard(radius: 1, value: 2),
            target: Tile(2048),
            score: 64,
            moveCount: 3,
            seed: 10,
          ),
        );

        // When — Switch to Account A and record 1900 in hexa_lines
        activeProfile = 'acc_a';
        final homeAccountABefore = await loadHome();
        await recordResult(
          const RecordGameResultInput(
            gameId: 'hexa_lines',
            progressModel: HighScoreProgress(),
            score: Score(1900),
            status: GameStatus.lost,
            moveCount: 18,
            elapsed: Duration(seconds: 90),
          ),
        );
        final homeAccountAAfter = await loadHome();

        // When — Switch to Account B (brand new profile)
        activeProfile = 'acc_b';
        final homeAccountB = await loadHome();

        // When — Switch back to Guest
        activeProfile = ProfileIds.guest;
        final homeGuest = await loadHome();

        // Then — Zero leakage between Guest, Account A, and Account B
        expect(
          homeAccountABefore.variants
              .firstWhere((v) => v.gameId == 'hexa_lines')
              .hasRecord,
          isFalse,
        );
        expect(
          homeAccountABefore.variants
              .firstWhere((v) => v.gameId == 'hexa_merge')
              .hasSavedSession,
          isFalse,
        );
        expect(
          homeAccountAAfter.variants
              .firstWhere((v) => v.gameId == 'hexa_lines')
              .bestScore,
          equals(1900),
        );
        expect(
          homeAccountB.variants
              .firstWhere((v) => v.gameId == 'hexa_lines')
              .hasRecord,
          isFalse,
        );
        expect(
          homeAccountB.variants
              .firstWhere((v) => v.gameId == 'hexa_merge')
              .hasSavedSession,
          isFalse,
        );
        expect(
          homeGuest.variants
              .firstWhere((v) => v.gameId == 'hexa_lines')
              .bestScore,
          equals(300),
        );
        expect(
          homeGuest.variants
              .firstWhere((v) => v.gameId == 'hexa_merge')
              .hasSavedSession,
          isTrue,
        );
      },
    );

    test(
      'should_flag_authenticated_progress_as_pending_sync_when_changed_and_clear_on_mark_synced',
      () async {
        // Given — Guest write stays pending_sync = 0
        await scopedProgress.save(
          ProgressMother.highScore(gameId: 'hexa_lines', bestScore: 200),
        );
        expect(await progressStore.getPendingSync(ProfileIds.guest), isEmpty);

        // When — Authenticated Account A writes a new record, then retries unchanged
        activeProfile = 'acc_a';
        await scopedProgress.save(
          ProgressMother.highScore(gameId: 'hexa_lines', bestScore: 1200),
        );
        final pendingAfterWrite = await progressStore.getPendingSync('acc_a');

        await progressStore.markSynced('acc_a', 'hexa_lines');
        final pendingAfterSync = await progressStore.getPendingSync('acc_a');

        // Re-saving identical progress does not re-flag pending_sync
        await scopedProgress.save(
          ProgressMother.highScore(gameId: 'hexa_lines', bestScore: 1200),
        );
        final pendingAfterNoOp = await progressStore.getPendingSync('acc_a');

        // Then
        expect(pendingAfterWrite.keys, equals(<String>['hexa_lines']));
        expect(pendingAfterWrite['hexa_lines']?.bestScore, equals(1200));
        expect(pendingAfterSync, isEmpty);
        expect(pendingAfterNoOp, isEmpty);
      },
    );

    test(
      'should_clear_only_target_profile_rows_when_clear_profile_is_called',
      () async {
        // Given
        await progressStore.saveForProfile(
          ProfileIds.guest,
          ProgressMother.withLevels(
            gameId: 'hexa_fit',
            bestScore: 500,
            levelRecords: {
              'hexa_fit_01': ProgressMother.levelRecord(stars: 3),
            },
          ),
          pendingSync: false,
        );
        await progressStore.saveForProfile(
          'acc_a',
          ProgressMother.highScore(gameId: 'hexa_lines', bestScore: 2500),
          pendingSync: true,
        );

        // When
        await progressStore.clearProfile(ProfileIds.guest);

        // Then
        expect(await progressStore.getAllForProfile(ProfileIds.guest), isEmpty);
        final accountA = await progressStore.getAllForProfile('acc_a');
        expect(accountA['hexa_lines']?.bestScore, equals(2500));
      },
    );

    test(
      'should_restore_persisted_auth_session_and_self_heal_corrupt_row_when_using_row_mapper',
      () async {
        // Given
        final authRepo = _RowBackedAuthSessionRepository();
        final fixedNow = DateTime.utc(2026, 12, 10, 12, 0, 0);
        final restore = RestoreAuthSessionUseCase(
          authSessionRepository: authRepo,
          nowUtc: () => fixedNow,
        );
        final session = AuthSession(
          accessToken: 'jwt-persisted',
          account: const Account(
            id: 'acc_9',
            username: 'maria',
            email: 'maria@example.com',
            role: AccountRole.player,
          ),
          expiresAt: fixedNow.add(const Duration(days: 1)),
        );

        // When — Save and restore valid session
        await authRepo.save(session);
        final validResult = await restore();

        // When — Corrupt the persisted row and restore again
        authRepo.putRawRow(<String, Object?>{
          AuthSessionTable.colId: AuthSessionTable.singletonId,
          AuthSessionTable.colAccessToken: 'jwt-corrupt',
          AuthSessionTable.colExpiresAtMs: 'bad-timestamp',
          AuthSessionTable.colAccountId: 'acc_9',
          AuthSessionTable.colUsername: 'maria',
          AuthSessionTable.colEmail: 'maria@example.com',
          AuthSessionTable.colRole: 'unknown_role',
        });
        final healedResult = await restore();

        // Then
        expect(validResult.session, equals(session));
        expect(healedResult.session, isNull);
        expect(healedResult.loadFailed, isFalse);
        expect(authRepo.hasRawRow, isFalse);
      },
    );

    test(
      'should_migrate_guest_highest_tile_monotonically_to_account_without_leaking_across_profiles_when_migrating',
      () async {
        // Given — Guest achieved 8192 (score 12000), Account A already has 2048 (score 20000), Account B has none
        await progressStore.saveForProfile(
          ProfileIds.guest,
          Progress(
            gameId: HexaMergeFactory.defaultGameId,
            bestScore: 12000,
            metrics: const <String, int>{
              HexaMergeFactory.highestTileMetricKey: 8192,
            },
          ),
          pendingSync: false,
        );
        await progressStore.saveForProfile(
          'acc_a',
          Progress(
            gameId: HexaMergeFactory.defaultGameId,
            bestScore: 20000,
            metrics: const <String, int>{
              HexaMergeFactory.highestTileMetricKey: 2048,
            },
          ),
          pendingSync: false,
        );
        final migrator = GuestProgressMigrator(
          profileProgressStore: progressStore,
        );

        // When — Guest signs into Account A
        final migratedCount = await migrator.migrateToAccount('acc_a');
        final accountA = await progressStore.getAllForProfile('acc_a');
        final accountB = await progressStore.getAllForProfile('acc_b');
        final guestAfter = await progressStore.getAllForProfile(
          ProfileIds.guest,
        );

        // Then — Account A retains higher bestScore (20000) AND gains higher highest_tile (8192),
        // Guest profile is cleared, and Account B has zero leaked metrics
        expect(migratedCount, equals(1));
        expect(accountA[HexaMergeFactory.defaultGameId]?.bestScore, equals(20000));
        expect(
          accountA[HexaMergeFactory.defaultGameId]?.metrics,
          equals(const <String, int>{
            HexaMergeFactory.highestTileMetricKey: 8192,
          }),
        );
        expect(accountB, isEmpty);
        expect(guestAfter, isEmpty);
      },
    );
  });
}
