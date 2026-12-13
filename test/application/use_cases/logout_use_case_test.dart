import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/persistence/in_memory_saved_session_repository.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_auth_api_client.dart';
import '../../_support/fakes/fake_auth_session_repository.dart';
import '../../_support/fakes/fake_profile_progress_store.dart';
import '../../_support/fakes/fake_progress_sync_api_client.dart';
import '../../_support/mothers/session_mother.dart';

void main() {
  const aliceSession = AuthSession(
    accessToken: 'jwt-alice-token',
    account: Account(
      id: 'acc_alice',
      username: 'AliceHex',
      email: 'alice@example.com',
    ),
  );
  const bobSession = AuthSession(
    accessToken: 'jwt-bob-token',
    account: Account(
      id: 'acc_bob',
      username: 'BobHex',
      email: 'bob@example.com',
    ),
  );

  group('LogoutUseCase', () {
    test(
      'should_sync_pending_progress_and_clear_session_when_online_with_pending_changes',
      () async {
        // Given — Signed-in account with pending unsynced progress and reachable backend (AC-014-1)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 2400),
            },
          },
          initialPendingSync: <String, Set<String>>{
            'acc_alice': <String>{'hexa_lines'},
          },
        );
        final syncApi = FakeProgressSyncApiClient();
        final syncUseCase =
            AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
              inner: SyncProgressUseCase(
                authSessionRepository: sessionRepo,
                profileProgressStore: store,
                progressSyncApiClient: syncApi,
              ),
              authSessionRepository: sessionRepo,
            );
        final useCase = LogoutUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          syncProgressUseCase: syncUseCase,
        );

        // When
        final output = await useCase(const LogoutInput());

        // Then — Pending progress synced to server, AuthSession cleared, Alice's local rows stay isolated
        expect(output.status, equals(LogoutStatus.signedOut));
        expect(output.isSignedOut, isTrue);
        expect(output.syncedBeforeLogout, isTrue);
        expect(output.pendingGameCount, equals(0));
        expect(output.sessionExpired, isFalse);
        expect(sessionRepo.current, isNull);
        expect(
          syncApi.remoteSnapshot['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 2400)),
        );
        expect(store.pendingGameIdsForProfile('acc_alice'), isEmpty);
        expect(
          store.snapshotForProfile('acc_alice')['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 2400)),
        );
      },
    );

    test(
      'should_skip_sync_and_clear_session_immediately_when_no_pending_progress_exists',
      () async {
        // Given — Signed-in account with zero pending changes while backend is offline
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 1200),
            },
          },
        );
        final syncApi = FakeProgressSyncApiClient(
          fetchError: const NetworkUnavailableException(),
        );
        final syncUseCase = SyncProgressUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          progressSyncApiClient: syncApi,
        );
        final useCase = LogoutUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          syncProgressUseCase: syncUseCase,
        );

        // When
        final output = await useCase(const LogoutInput());

        // Then — Signs out immediately without invoking sync API
        expect(output.status, equals(LogoutStatus.signedOut));
        expect(output.syncedBeforeLogout, isFalse);
        expect(output.pendingGameCount, equals(0));
        expect(sessionRepo.current, isNull);
        expect(syncApi.fetchCallCount, equals(0));
      },
    );

    test(
      'should_require_confirmation_and_keep_session_when_offline_with_pending_progress',
      () async {
        // Given — Signed-in account with pending unsynced progress and unreachable backend (UC-014 A1)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 3100),
              'hexa_merge': Progress.highScore('hexa_merge', 2048),
            },
          },
          initialPendingSync: <String, Set<String>>{
            'acc_alice': <String>{'hexa_lines', 'hexa_merge'},
          },
        );
        final syncApi = FakeProgressSyncApiClient(
          fetchError: const NetworkUnavailableException(),
        );
        final syncUseCase =
            AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
              inner: SyncProgressUseCase(
                authSessionRepository: sessionRepo,
                profileProgressStore: store,
                progressSyncApiClient: syncApi,
              ),
              authSessionRepository: sessionRepo,
            );
        final useCase = LogoutUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          syncProgressUseCase: syncUseCase,
        );

        // When
        final output = await useCase(const LogoutInput());

        // Then — Confirmation required, session NOT cleared, pending rows intact
        expect(
          output.status,
          equals(LogoutStatus.pendingUnsyncedConfirmationRequired),
        );
        expect(output.requiresConfirmation, isTrue);
        expect(output.isSignedOut, isFalse);
        expect(output.pendingGameCount, equals(2));
        expect(sessionRepo.current, equals(aliceSession));
        expect(
          store.pendingGameIdsForProfile('acc_alice'),
          equals(<String>{'hexa_lines', 'hexa_merge'}),
        );
      },
    );

    test(
      'should_complete_local_sign_out_and_preserve_isolated_rows_when_force_confirmed_offline',
      () async {
        // Given — Offline account with pending progress confirming offline sign-out (UC-014 A1, BR-G5)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 3100),
            },
          },
          initialPendingSync: <String, Set<String>>{
            'acc_alice': <String>{'hexa_lines'},
          },
        );
        final syncApi = FakeProgressSyncApiClient(
          fetchError: const NetworkUnavailableException(),
        );
        final useCase = LogoutUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          syncProgressUseCase: SyncProgressUseCase(
            authSessionRepository: sessionRepo,
            profileProgressStore: store,
            progressSyncApiClient: syncApi,
          ),
        );

        // When
        final output = await useCase(const LogoutInput(force: true));

        // Then — AuthSession cleared without syncing, Alice's isolated pending rows remain intact
        expect(output.status, equals(LogoutStatus.signedOut));
        expect(output.isSignedOut, isTrue);
        expect(output.syncedBeforeLogout, isFalse);
        expect(output.pendingGameCount, equals(1));
        expect(sessionRepo.current, isNull);
        expect(syncApi.fetchCallCount, equals(0));
        expect(
          store.snapshotForProfile('acc_alice')['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 3100)),
        );
        expect(
          store.pendingGameIdsForProfile('acc_alice'),
          equals(<String>{'hexa_lines'}),
        );
        expect(store.snapshotForProfile(ProfileIds.guest), isEmpty);
      },
    );

    test(
      'should_always_complete_local_sign_out_when_session_repository_clear_throws',
      () async {
        // Given — Storage clear fails unexpectedly on force sign-out
        final sessionRepo = FakeAuthSessionRepository(
          initial: aliceSession,
          clearError: StateError('disk I/O failure'),
        );
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 900),
            },
          },
          initialPendingSync: <String, Set<String>>{
            'acc_alice': <String>{'hexa_lines'},
          },
        );
        final useCase = LogoutUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          syncProgressUseCase: SyncProgressUseCase(
            authSessionRepository: sessionRepo,
            profileProgressStore: store,
            progressSyncApiClient: FakeProgressSyncApiClient(),
          ),
        );

        // When
        final output = await useCase(const LogoutInput(force: true));

        // Then — Never throws or traps player in signed-in state
        expect(output.status, equals(LogoutStatus.signedOut));
        expect(output.isSignedOut, isTrue);
      },
    );

    test(
      'should_sign_out_cleanly_without_trapping_user_when_pre_logout_sync_returns_401',
      () async {
        // Given — Pre-logout sync encounters HTTP 401 via AuthenticatedUseCaseDecorator
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 4200),
            },
          },
          initialPendingSync: <String, Set<String>>{
            'acc_alice': <String>{'hexa_lines'},
          },
        );
        var sessionExpiredNotified = false;
        final syncApi = FakeProgressSyncApiClient(
          fetchError: const SessionExpiredException(),
        );
        final decoratedSync =
            AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
              inner: SyncProgressUseCase(
                authSessionRepository: sessionRepo,
                profileProgressStore: store,
                progressSyncApiClient: syncApi,
              ),
              authSessionRepository: sessionRepo,
              onSessionExpired: () => sessionExpiredNotified = true,
            );
        final useCase = LogoutUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          syncProgressUseCase: decoratedSync,
        );

        // When
        final output = await useCase(const LogoutInput());

        // Then — Signed out cleanly, session cleared, expired flagged, Alice's local rows intact
        expect(output.status, equals(LogoutStatus.signedOut));
        expect(output.isSignedOut, isTrue);
        expect(output.sessionExpired, isTrue);
        expect(sessionExpiredNotified, isTrue);
        expect(sessionRepo.current, isNull);
        expect(
          store.snapshotForProfile('acc_alice')['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 4200)),
        );
        expect(
          store.pendingGameIdsForProfile('acc_alice'),
          equals(<String>{'hexa_lines'}),
        );
      },
    );

    test(
      'should_isolate_account_a_from_guest_and_account_b_and_recover_unsynced_rows_when_account_a_signs_back_in',
      () async {
        // Given — Full Account A -> offline Logout -> Guest -> Account B -> Account A re-sign-in flow (AC-013-3, BR-G5)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final store = FakeProfileProgressStore();
        var activeProfileId = aliceSession.account.id;
        final savedSessionRepo = InMemorySavedSessionRepository(
          activeProfileId: () => activeProfileId,
        );
        final syncApi = FakeProgressSyncApiClient(
          fetchError: const NetworkUnavailableException(),
        );
        final authApi = FakeAuthApiClient();
        final syncUseCase =
            AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
              inner: SyncProgressUseCase(
                authSessionRepository: sessionRepo,
                profileProgressStore: store,
                progressSyncApiClient: syncApi,
              ),
              authSessionRepository: sessionRepo,
            );
        final logoutUseCase = LogoutUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          syncProgressUseCase: syncUseCase,
        );
        final loginUseCase = LoginUseCase(
          authApiClient: authApi,
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
        );

        // Account A earns unsynced progress and saves a mid-game session
        await store.saveForProfile(
          'acc_alice',
          Progress.highScore('hexa_lines', 7700),
          pendingSync: true,
        );
        await savedSessionRepo.save(SessionMother.hexaLines(score: 880));

        // When — Account A taps Sign out offline, gets confirmation, then force-confirms
        final firstAttempt = await logoutUseCase(const LogoutInput());
        expect(firstAttempt.requiresConfirmation, isTrue);

        final confirmed = await logoutUseCase(const LogoutInput(force: true));
        expect(confirmed.isSignedOut, isTrue);
        activeProfileId = ProfileIds.guest;

        // Then — Guest sees zero Account A progress or saved sessions
        expect(await store.getAllForProfile(ProfileIds.guest), isEmpty);
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isFalse);

        // When — Account B signs in on the same device
        authApi.nextSession = bobSession;
        final bobLogin = await loginUseCase(
          const LoginInput(identifier: 'bob@example.com', password: 'password123'),
        );
        activeProfileId = bobLogin.session.account.id;

        // Then — Account B sees zero progress and zero saved sessions from Account A (AC-013-3)
        expect(bobLogin.migratedGuestProgress, isFalse);
        expect(await store.getAllForProfile('acc_bob'), isEmpty);
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isFalse);

        // When — Account B signs out and Account A signs back in after connectivity returns
        await logoutUseCase(const LogoutInput());
        activeProfileId = ProfileIds.guest;

        authApi.nextSession = aliceSession;
        final aliceRelogin = await loginUseCase(
          const LoginInput(
            identifier: 'alice@example.com',
            password: 'password123',
          ),
        );
        activeProfileId = aliceRelogin.session.account.id;

        // Then — Account A's isolated local rows and saved session are intact and ready to sync
        expect(
          (await store.getAllForProfile('acc_alice'))['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 7700)),
        );
        expect(
          await store.getPendingSync('acc_alice'),
          containsPair('hexa_lines', Progress.highScore('hexa_lines', 7700)),
        );
        expect(await savedSessionRepo.hasSavedSession('hexa_lines'), isTrue);

        // When — Connectivity returns and sync runs
        syncApi.fetchError = null;
        final syncOutput = await syncUseCase(const NoParams());

        // Then — Account A's recovered offline progress uploads cleanly to cloud
        expect(syncOutput.status, equals(SyncProgressStatus.synced));
        expect(
          syncApi.remoteSnapshot['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 7700)),
        );
        expect(await store.getPendingSync('acc_alice'), isEmpty);
      },
    );

    test(
      'should_call_remote_logout_best_effort_and_still_sign_out_when_logout_endpoint_succeeds_or_fails',
      () async {
        // Given — Remote logout succeeds
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final store = FakeProfileProgressStore();
        final syncApi = FakeProgressSyncApiClient();
        final authApi = FakeAuthApiClient();
        final logoutUseCase = LogoutUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          syncProgressUseCase: SyncProgressUseCase(
            authSessionRepository: sessionRepo,
            profileProgressStore: store,
            progressSyncApiClient: syncApi,
          ),
          authApiClient: authApi,
        );

        // When
        final outputOk = await logoutUseCase(const LogoutInput());

        // Then
        expect(outputOk.isSignedOut, isTrue);
        expect(authApi.logoutCallCount, equals(1));
        expect(
          authApi.recordedLogoutTokens,
          equals(<String>['jwt-alice-token']),
        );
        expect(await sessionRepo.load(), isNull);

        // Given — Remote logout fails offline
        await sessionRepo.save(bobSession);
        authApi.logoutError = const NetworkUnavailableException();

        // When
        final outputOffline = await logoutUseCase(const LogoutInput());

        // Then — Local sign-out still succeeds without throwing
        expect(outputOffline.isSignedOut, isTrue);
        expect(authApi.logoutCallCount, equals(2));
        expect(
          authApi.recordedLogoutTokens,
          equals(<String>['jwt-alice-token', 'jwt-bob-token']),
        );
        expect(await sessionRepo.load(), isNull);
      },
    );
  });
}
