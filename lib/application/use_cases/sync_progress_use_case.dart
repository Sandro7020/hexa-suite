import 'package:hexa/domain/domain.dart';

import '../auth/auth_exceptions.dart';
import '../ports/auth_session_repository.dart';
import '../ports/profile_progress_store.dart';
import '../ports/progress_sync_api_client.dart';
import 'use_case.dart';

/// Outcome status of a [SyncProgressUseCase] run (`UC-016`, `ADR-0012`).
enum SyncProgressStatus {
  /// Remote and local **Progress** were merged and synced cleanly.
  synced,

  /// Sync could not complete because the device/backend is offline or
  /// unreachable (`UC-016 E1`). Local records remain intact with
  /// `pending_sync = true`.
  offline,

  /// One or more records were rejected by the server with a non-auth
  /// validation error (`AC-016-2`). Local records remain intact with
  /// `pending_sync = true`.
  failed,
}

/// Immutable summary produced by [SyncProgressUseCase] (`UC-016`).
final class SyncProgressOutput {
  final SyncProgressStatus status;
  final int syncedGameCount;
  final int updatedLocalCount;
  final int pendingGameCount;

  const SyncProgressOutput({
    required this.status,
    this.syncedGameCount = 0,
    this.updatedLocalCount = 0,
    this.pendingGameCount = 0,
  });

  /// Whether the backend was reachable and sync completed cleanly.
  bool get isOnline => status == SyncProgressStatus.synced;

  /// Whether any local `gameId` still has unsynced changes.
  bool get hasPendingChanges => pendingGameCount > 0;

  /// Whether at least one local **Progress** record changed during sync.
  bool get didUpdateLocalProgress => updatedLocalCount > 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SyncProgressOutput &&
          other.status == status &&
          other.syncedGameCount == syncedGameCount &&
          other.updatedLocalCount == updatedLocalCount &&
          other.pendingGameCount == pendingGameCount;

  @override
  int get hashCode => Object.hash(
    status,
    syncedGameCount,
    updatedLocalCount,
    pendingGameCount,
  );

  @override
  String toString() =>
      'SyncProgressOutput(status: $status, syncedGameCount: $syncedGameCount, '
      'updatedLocalCount: $updatedLocalCount, '
      'pendingGameCount: $pendingGameCount)';
}

/// Generic application use case synchronizing all registered **GameVariant**s'
/// [Progress] monotonically between the active **Account**'s local **Profile**
/// and the backend (`UC-016`, `RF-011`, `BR-G3`, `BR-G4`, `ADR-0012`).
///
/// Intended to be wrapped by [AuthenticatedUseCaseDecorator] (`RNF-08`) so
/// missing/expired sessions and HTTP `401` ([SessionExpiredException]) are
/// handled centrally.
final class SyncProgressUseCase
    implements IUseCase<NoParams, SyncProgressOutput> {
  final IAuthSessionRepository _authSessionRepository;
  final IProfileProgressStore _profileProgressStore;
  final IProgressSyncApiClient _progressSyncApiClient;

  const SyncProgressUseCase({
    required this._authSessionRepository,
    required this._profileProgressStore,
    required this._progressSyncApiClient,
  });

  @override
  Future<SyncProgressOutput> call(NoParams input) async {
    final session = await _authSessionRepository.load();
    if (session == null) {
      throw const SessionExpiredException();
    }

    final profileId = session.account.id;
    final accessToken = session.accessToken;
    final localByGame = await _profileProgressStore.getAllForProfile(profileId);
    final pendingByGame = await _profileProgressStore.getPendingSync(profileId);
    final pendingGameIds = pendingByGame.keys.toSet();

    final Map<String, Progress> remoteByGame;
    try {
      remoteByGame = await _progressSyncApiClient.fetchProgress(
        accessToken: accessToken,
      );
    } on SessionExpiredException {
      rethrow;
    } on NetworkUnavailableException {
      return SyncProgressOutput(
        status: SyncProgressStatus.offline,
        pendingGameCount: pendingGameIds.length,
      );
    } on ApiValidationException {
      return SyncProgressOutput(
        status: SyncProgressStatus.failed,
        pendingGameCount: pendingGameIds.length,
      );
    }

    final allGameIds = <String>{...localByGame.keys, ...remoteByGame.keys};
    var syncedGameCount = 0;
    var updatedLocalCount = 0;
    var encounteredOffline = false;
    var encounteredValidationFailure = false;

    for (final gameId in allGameIds) {
      final local = localByGame[gameId];
      final remote = remoteByGame[gameId];
      final isPending = pendingGameIds.contains(gameId);

      final Progress merged;
      if (local != null && remote != null) {
        merged = local.merge(remote);
      } else if (local != null) {
        merged = local;
      } else {
        merged = remote!;
      }

      final needsPush =
          isPending || remote == null || !_sameCloudProgress(merged, remote);
      if (needsPush) {
        try {
          final serverMerged = await _progressSyncApiClient.upsertProgress(
            accessToken: accessToken,
            progress: merged,
          );
          final canonical = merged.merge(serverMerged);
          final persisted = await _persistMergedProgress(
            profileId: profileId,
            gameId: gameId,
            candidate: canonical,
            forcePendingSync: false,
            markSyncedWhenClean: true,
          );
          syncedGameCount += 1;
          if (local != persisted) {
            updatedLocalCount += 1;
          }
        } on SessionExpiredException {
          rethrow;
        } on NetworkUnavailableException {
          final persisted = await _persistMergedProgress(
            profileId: profileId,
            gameId: gameId,
            candidate: merged,
            forcePendingSync: true,
          );
          if (local != persisted) {
            updatedLocalCount += 1;
          }
          encounteredOffline = true;
        } on ApiValidationException {
          final persisted = await _persistMergedProgress(
            profileId: profileId,
            gameId: gameId,
            candidate: merged,
            forcePendingSync: true,
          );
          if (local != persisted) {
            updatedLocalCount += 1;
          }
          encounteredValidationFailure = true;
        }
      } else if (local != merged) {
        // Remote holds strictly higher progress (`UC-016 A1`): persist locally
        // while preserving any newer local write made during fetch (`BR-G3`).
        await _persistMergedProgress(
          profileId: profileId,
          gameId: gameId,
          candidate: merged,
          forcePendingSync: false,
        );
        syncedGameCount += 1;
        updatedLocalCount += 1;
      }
    }

    final remainingPending = await _profileProgressStore.getPendingSync(
      profileId,
    );
    final status = encounteredOffline
        ? SyncProgressStatus.offline
        : encounteredValidationFailure
        ? SyncProgressStatus.failed
        : SyncProgressStatus.synced;

    return SyncProgressOutput(
      status: status,
      syncedGameCount: syncedGameCount,
      updatedLocalCount: updatedLocalCount,
      pendingGameCount: remainingPending.length,
    );
  }

  /// Compares only the cloud-synced fields of [Progress] (`bestScore` and
  /// `levelRecords`). Local-only `metrics` are omitted from REST sync payloads
  /// (`ADR-0014`), so differences in `metrics` alone must not trigger
  /// redundant `PUT /api/v1/progress/{gameId}` uploads.
  bool _sameCloudProgress(Progress a, Progress b) {
    if (a.gameId != b.gameId || a.bestScore != b.bestScore) {
      return false;
    }
    if (a.levelRecords.length != b.levelRecords.length) {
      return false;
    }
    for (final entry in a.levelRecords.entries) {
      if (b.levelRecords[entry.key] != entry.value) {
        return false;
      }
    }
    return true;
  }

  Future<Progress> _persistMergedProgress({
    required String profileId,
    required String gameId,
    required Progress candidate,
    required bool forcePendingSync,
    bool markSyncedWhenClean = false,
  }) async {
    final latestLocal =
        (await _profileProgressStore.getAllForProfile(profileId))[gameId];
    final safeToPersist = latestLocal == null
        ? candidate
        : latestLocal.merge(candidate);
    final hasNewerLocalWrite = safeToPersist != candidate;
    final pendingSync = forcePendingSync || hasNewerLocalWrite;
    await _profileProgressStore.saveForProfile(
      profileId,
      safeToPersist,
      pendingSync: pendingSync,
    );
    if (markSyncedWhenClean && !pendingSync) {
      await _profileProgressStore.markSynced(profileId, gameId);
    }
    return safeToPersist;
  }
}
