import '../auth/auth_exceptions.dart';
import '../auth/auth_session.dart';
import '../ports/auth_api_client.dart';
import '../ports/auth_session_repository.dart';
import '../ports/profile_progress_store.dart';
import 'sync_progress_use_case.dart';
import 'use_case.dart';

/// Input payload for [LogoutUseCase] (`UC-014`).
final class LogoutInput {
  /// When `true`, bypasses pre-logout sync and completes local sign-out
  /// immediately even if unsynced **Progress** remains (`UC-014 A1`).
  final bool force;

  const LogoutInput({this.force = false});

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is LogoutInput && other.force == force;

  @override
  int get hashCode => force.hashCode;

  @override
  String toString() => 'LogoutInput(force: $force)';
}

/// Outcome status of a [LogoutUseCase] execution (`UC-014`, `UC-014 A1`).
enum LogoutStatus {
  /// Local sign-out completed: persisted [AuthSession] was cleared and the
  /// device returned to Guest mode.
  signedOut,

  /// Pre-logout sync failed while pending unsynced **Progress** still exists
  /// and `force` was `false`. The player stays signed in until they confirm
  /// offline sign-out (`UC-014 A1`).
  pendingUnsyncedConfirmationRequired,
}

/// Immutable outcome produced by [LogoutUseCase] (`UC-014`).
final class LogoutOutput {
  final LogoutStatus status;
  final bool syncedBeforeLogout;
  final int pendingGameCount;
  final bool sessionExpired;

  const LogoutOutput({
    required this.status,
    this.syncedBeforeLogout = false,
    this.pendingGameCount = 0,
    this.sessionExpired = false,
  });

  /// Whether local sign-out completed.
  bool get isSignedOut => status == LogoutStatus.signedOut;

  /// Whether the UI must warn the player about unsynced progress and ask for
  /// confirmation (`UC-014 A1`).
  bool get requiresConfirmation =>
      status == LogoutStatus.pendingUnsyncedConfirmationRequired;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LogoutOutput &&
          other.status == status &&
          other.syncedBeforeLogout == syncedBeforeLogout &&
          other.pendingGameCount == pendingGameCount &&
          other.sessionExpired == sessionExpired;

  @override
  int get hashCode => Object.hash(
    status,
    syncedBeforeLogout,
    pendingGameCount,
    sessionExpired,
  );

  @override
  String toString() =>
      'LogoutOutput(status: $status, syncedBeforeLogout: $syncedBeforeLogout, '
      'pendingGameCount: $pendingGameCount, sessionExpired: $sessionExpired)';
}

/// Generic application use case signing out the active **Account** and
/// returning the device to Guest mode (`UC-014`, `BR-G5`, `ADR-0012`).
///
/// 1. When pending unsynced **Progress** exists for the active **Account** and
///    [LogoutInput.force] is `false`, attempts a final sync via the
///    authenticated [SyncProgressUseCase] (`UC-014` Step 1, `AC-014-1`).
/// 2. If sync fails offline (or backend is unavailable) and unsynced records
///    remain, returns [LogoutStatus.pendingUnsyncedConfirmationRequired]
///    without clearing [AuthSession] so the UI can warn the player
///    (`UC-014 A1`).
/// 3. Once sync succeeds, [LogoutInput.force] is `true`, no pending changes
///    exist, or the session is already expired/absent, always completes local
///    sign-out without trapping the player signed in, while keeping the
///    signed-out **Account**'s local rows isolated under its own `profile_id`
///    (`BR-G5`).
final class LogoutUseCase implements IUseCase<LogoutInput, LogoutOutput> {
  final IAuthSessionRepository _authSessionRepository;
  final IProfileProgressStore _profileProgressStore;
  final IUseCase<NoParams, SyncProgressOutput> _syncProgressUseCase;
  final IAuthApiClient? _authApiClient;

  const LogoutUseCase({
    required this._authSessionRepository,
    required this._profileProgressStore,
    required this._syncProgressUseCase,
    this._authApiClient,
  });

  @override
  Future<LogoutOutput> call(LogoutInput input) async {
    final session = await _loadSessionSafely();
    if (session == null) {
      await _clearSessionSafely();
      return const LogoutOutput(status: LogoutStatus.signedOut);
    }

    final profileId = session.account.id;
    final pendingCount = await _readPendingCountSafely(profileId);

    if (input.force || pendingCount == 0) {
      await _notifyBackendLogoutSafely(session.accessToken);
      await _clearSessionSafely();
      return LogoutOutput(
        status: LogoutStatus.signedOut,
        pendingGameCount: pendingCount,
      );
    }

    try {
      final syncOutput = await _syncProgressUseCase(const NoParams());
      if (syncOutput.status == SyncProgressStatus.synced &&
          !syncOutput.hasPendingChanges) {
        await _notifyBackendLogoutSafely(session.accessToken);
        await _clearSessionSafely();
        return const LogoutOutput(
          status: LogoutStatus.signedOut,
          syncedBeforeLogout: true,
        );
      }

      final remainingPending = syncOutput.pendingGameCount > 0
          ? syncOutput.pendingGameCount
          : await _readPendingCountSafely(profileId);
      if (remainingPending > 0) {
        return LogoutOutput(
          status: LogoutStatus.pendingUnsyncedConfirmationRequired,
          pendingGameCount: remainingPending,
        );
      }

      await _notifyBackendLogoutSafely(session.accessToken);
      await _clearSessionSafely();
      return const LogoutOutput(status: LogoutStatus.signedOut);
    } on SessionExpiredException {
      // AuthenticatedUseCaseDecorator already cleared storage & notified UI;
      // ensure local session is cleared and never trap the player signed in.
      await _clearSessionSafely();
      return LogoutOutput(
        status: LogoutStatus.signedOut,
        pendingGameCount: pendingCount,
        sessionExpired: true,
      );
    } on Object {
      final remainingPending = await _readPendingCountSafely(profileId);
      if (remainingPending > 0) {
        return LogoutOutput(
          status: LogoutStatus.pendingUnsyncedConfirmationRequired,
          pendingGameCount: remainingPending,
        );
      }
      await _notifyBackendLogoutSafely(session.accessToken);
      await _clearSessionSafely();
      return const LogoutOutput(status: LogoutStatus.signedOut);
    }
  }

  Future<AuthSession?> _loadSessionSafely() async {
    try {
      return await _authSessionRepository.load();
    } on Object {
      return null;
    }
  }

  Future<int> _readPendingCountSafely(String profileId) async {
    try {
      final pending = await _profileProgressStore.getPendingSync(profileId);
      return pending.length;
    } on Object {
      return 0;
    }
  }

  Future<void> _notifyBackendLogoutSafely(String accessToken) async {
    final authApiClient = _authApiClient;
    if (authApiClient == null) {
      return;
    }
    try {
      await authApiClient.logout(accessToken: accessToken);
    } on Object {
      // Best-effort remote acknowledgement (`UC-014`): offline or expired
      // tokens must never block local sign-out.
    }
  }

  Future<void> _clearSessionSafely() async {
    try {
      await _authSessionRepository.clear();
    } on Object {
      // Local sign-out must never throw and trap the player in a signed-in state.
    }
  }
}
