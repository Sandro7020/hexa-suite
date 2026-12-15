import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_auth_session_repository.dart';
import '../../_support/fakes/fake_profile_progress_store.dart';
import '../../_support/fakes/fake_progress_sync_api_client.dart';

void main() {
  const aliceSession = AuthSession(
    accessToken: 'jwt-alice-token',
    account: Account(
      id: 'acc_alice',
      username: 'AliceHex',
      email: 'alice@example.com',
    ),
  );

  group('SyncProgressUseCase', () {
    test(
      'should_merge_endless_and_level_progress_monotonically_and_clear_pending_sync_when_online',
      () async {
        // Given — Local and remote each hold superior metrics across variants (AC-016-1, BR-G3)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 2400),
              'hexa_merge': Progress.highScore('hexa_merge', 512),
              'hexa_fit': Progress(
                gameId: 'hexa_fit',
                bestScore: 300,
                levelRecords: const <String, LevelRecord>{
                  'level_01': LevelRecord(
                    stars: 2,
                    bestScore: 200,
                    bestMoves: 6,
                    bestElapsed: Duration(seconds: 40),
                  ),
                  'level_02': LevelRecord(
                    stars: 3,
                    bestScore: 300,
                    bestMoves: 4,
                    bestElapsed: Duration(seconds: 22),
                  ),
                },
              ),
            },
          },
          initialPendingSync: <String, Set<String>>{
            'acc_alice': <String>{'hexa_lines', 'hexa_fit'},
          },
        );
        final api = FakeProgressSyncApiClient(
          initialRemote: <String, Progress>{
            'hexa_lines': Progress.highScore('hexa_lines', 1500),
            'hexa_merge': Progress.highScore('hexa_merge', 2048),
            'hexa_fit': Progress(
              gameId: 'hexa_fit',
              bestScore: 350,
              levelRecords: const <String, LevelRecord>{
                'level_01': LevelRecord(
                  stars: 3,
                  bestScore: 180,
                  bestMoves: 8,
                  bestElapsed: Duration(seconds: 25),
                ),
                'level_03': LevelRecord(
                  stars: 1,
                  bestScore: 120,
                  bestMoves: 10,
                  bestElapsed: Duration(seconds: 55),
                ),
              },
            ),
          },
        );
        final useCase = SyncProgressUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          progressSyncApiClient: api,
        );

        // When
        final output = await useCase(const NoParams());

        // Then — Result is synced with zero remaining pending items
        expect(output.status, equals(SyncProgressStatus.synced));
        expect(output.isOnline, isTrue);
        expect(output.pendingGameCount, equals(0));
        expect(output.hasPendingChanges, isFalse);
        expect(output.didUpdateLocalProgress, isTrue);
        expect(api.lastAccessToken, equals('jwt-alice-token'));

        // Then — Local & remote hold identical monotonically merged Progress
        final localAlice = store.snapshotForProfile('acc_alice');
        final expectedFit = Progress(
          gameId: 'hexa_fit',
          bestScore: 350,
          levelRecords: const <String, LevelRecord>{
            'level_01': LevelRecord(
              stars: 3,
              bestScore: 200,
              bestMoves: 6,
              bestElapsed: Duration(seconds: 25),
            ),
            'level_02': LevelRecord(
              stars: 3,
              bestScore: 300,
              bestMoves: 4,
              bestElapsed: Duration(seconds: 22),
            ),
            'level_03': LevelRecord(
              stars: 1,
              bestScore: 120,
              bestMoves: 10,
              bestElapsed: Duration(seconds: 55),
            ),
          },
        );

        expect(
          localAlice['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 2400)),
        );
        expect(
          localAlice['hexa_merge'],
          equals(Progress.highScore('hexa_merge', 2048)),
        );
        expect(localAlice['hexa_fit'], equals(expectedFit));

        expect(
          api.remoteSnapshot['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 2400)),
        );
        expect(
          api.remoteSnapshot['hexa_merge'],
          equals(Progress.highScore('hexa_merge', 2048)),
        );
        expect(api.remoteSnapshot['hexa_fit'], equals(expectedFit));

        expect(store.pendingGameIdsForProfile('acc_alice'), isEmpty);
      },
    );

    test(
      'should_pull_higher_remote_progress_into_local_profile_when_local_is_empty_or_lower',
      () async {
        // Given — Device has no local records yet while cloud has progress (UC-016 A1)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final store = FakeProfileProgressStore();
        final api = FakeProgressSyncApiClient(
          initialRemote: <String, Progress>{
            'hexa_lines': Progress.highScore('hexa_lines', 3200),
          },
        );
        final useCase = SyncProgressUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          progressSyncApiClient: api,
        );

        // When
        final output = await useCase(const NoParams());

        // Then — Pulled locally without unnecessary upsert, marked clean
        expect(output.status, equals(SyncProgressStatus.synced));
        expect(output.didUpdateLocalProgress, isTrue);
        expect(output.pendingGameCount, equals(0));
        expect(
          store.snapshotForProfile('acc_alice')['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 3200)),
        );
        expect(store.pendingGameIdsForProfile('acc_alice'), isEmpty);
        expect(api.upsertCallCount, equals(0));
      },
    );

    test(
      'should_be_idempotent_without_duplicates_when_sync_runs_repeatedly_with_identical_data',
      () async {
        // Given — Identical pending progress synced twice (BR-G3, BR-016-3)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final fitProgress = Progress(
          gameId: 'hexa_fit',
          bestScore: 500,
          levelRecords: const <String, LevelRecord>{
            'level_01': LevelRecord(
              stars: 3,
              bestScore: 500,
              bestMoves: 5,
              bestElapsed: Duration(seconds: 18),
            ),
          },
        );
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{'hexa_fit': fitProgress},
          },
          initialPendingSync: <String, Set<String>>{
            'acc_alice': <String>{'hexa_fit'},
          },
        );
        final api = FakeProgressSyncApiClient(
          initialRemote: <String, Progress>{'hexa_fit': fitProgress},
        );
        final useCase = SyncProgressUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          progressSyncApiClient: api,
        );

        // When
        final first = await useCase(const NoParams());
        final localAfterFirst = store.snapshotForProfile('acc_alice');
        final remoteAfterFirst = api.remoteSnapshot;

        // Re-flag pending to also prove repeated identical PUT is idempotent
        store.seed('acc_alice', fitProgress, pendingSync: true);
        final second = await useCase(const NoParams());
        final third = await useCase(const NoParams());

        // Then
        expect(first.status, equals(SyncProgressStatus.synced));
        expect(second.status, equals(SyncProgressStatus.synced));
        expect(third.status, equals(SyncProgressStatus.synced));
        expect(third.didUpdateLocalProgress, isFalse);
        expect(store.snapshotForProfile('acc_alice'), equals(localAfterFirst));
        expect(api.remoteSnapshot, equals(remoteAfterFirst));
        expect(store.pendingGameIdsForProfile('acc_alice'), isEmpty);
      },
    );

    test(
      'should_preserve_local_progress_and_pending_sync_flag_when_fetch_fails_offline',
      () async {
        // Given — Offline during GET /progress (UC-016 E1)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final localLines = Progress.highScore('hexa_lines', 1900);
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{'hexa_lines': localLines},
          },
          initialPendingSync: <String, Set<String>>{
            'acc_alice': <String>{'hexa_lines'},
          },
        );
        final api = FakeProgressSyncApiClient(
          fetchError: const NetworkUnavailableException(),
        );
        final useCase = SyncProgressUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          progressSyncApiClient: api,
        );

        // When
        final output = await useCase(const NoParams());

        // Then — Non-blocking offline result; local data and pending_sync intact
        expect(output.status, equals(SyncProgressStatus.offline));
        expect(output.isOnline, isFalse);
        expect(output.pendingGameCount, equals(1));
        expect(output.hasPendingChanges, isTrue);
        expect(
          store.snapshotForProfile('acc_alice')['hexa_lines'],
          equals(localLines),
        );
        expect(
          store.pendingGameIdsForProfile('acc_alice'),
          equals(<String>{'hexa_lines'}),
        );
      },
    );

    test(
      'should_keep_failed_game_pending_sync_while_clearing_synced_games_when_upsert_fails_mid_sync',
      () async {
        // Given — GET succeeds, hexa_lines PUT succeeds, hexa_merge PUT fails offline
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 1200),
              'hexa_merge': Progress.highScore('hexa_merge', 4096),
            },
          },
          initialPendingSync: <String, Set<String>>{
            'acc_alice': <String>{'hexa_lines', 'hexa_merge'},
          },
        );
        final api = FakeProgressSyncApiClient(
          upsertErrorByGameId: <String, Object>{
            'hexa_merge': const NetworkUnavailableException(),
          },
        );
        final useCase = SyncProgressUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          progressSyncApiClient: api,
        );

        // When
        final output = await useCase(const NoParams());

        // Then — hexa_lines synced, hexa_merge remains pending_sync = true
        expect(output.status, equals(SyncProgressStatus.offline));
        expect(output.syncedGameCount, equals(1));
        expect(output.pendingGameCount, equals(1));
        expect(
          store.pendingGameIdsForProfile('acc_alice'),
          equals(<String>{'hexa_merge'}),
        );
        expect(
          store.snapshotForProfile('acc_alice')['hexa_merge'],
          equals(Progress.highScore('hexa_merge', 4096)),
        );
      },
    );

    test(
      'should_rethrow_session_expired_without_modifying_local_progress_when_api_returns_401',
      () async {
        // Given — Backend returns 401 SessionExpiredException (UC-016 E2)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final localLines = Progress.highScore('hexa_lines', 2100);
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{'hexa_lines': localLines},
          },
          initialPendingSync: <String, Set<String>>{
            'acc_alice': <String>{'hexa_lines'},
          },
        );
        final api = FakeProgressSyncApiClient(
          fetchError: const SessionExpiredException(),
        );
        final useCase = SyncProgressUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          progressSyncApiClient: api,
        );

        // When & Then
        await expectLater(
          () => useCase(const NoParams()),
          throwsA(isA<SessionExpiredException>()),
        );
        expect(
          store.snapshotForProfile('acc_alice')['hexa_lines'],
          equals(localLines),
        );
        expect(
          store.pendingGameIdsForProfile('acc_alice'),
          equals(<String>{'hexa_lines'}),
        );
      },
    );

    test(
      'should_not_push_progress_when_only_local_metrics_differ_from_remote',
      () async {
        // Given — Local hexa_merge has local-only metrics (ADR-0014) while
        // cloud-synced fields match remote and pending_sync is clean.
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final localMerge = Progress(
          gameId: 'hexa_merge',
          bestScore: 2048,
          metrics: const <String, int>{'highest_tile': 4096},
        );
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{'hexa_merge': localMerge},
          },
        );
        final api = FakeProgressSyncApiClient(
          initialRemote: <String, Progress>{
            'hexa_merge': Progress.highScore('hexa_merge', 2048),
          },
        );
        final useCase = SyncProgressUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          progressSyncApiClient: api,
        );

        // When
        final output = await useCase(const NoParams());

        // Then — Zero redundant PUT calls and local metrics stay intact
        expect(output.status, equals(SyncProgressStatus.synced));
        expect(output.pendingGameCount, equals(0));
        expect(output.didUpdateLocalProgress, isFalse);
        expect(api.upsertCallCount, equals(0));
        expect(
          store.snapshotForProfile('acc_alice')['hexa_merge'],
          equals(localMerge),
        );
      },
    );

    test(
      'should_pull_higher_remote_score_without_pushing_and_preserve_local_metrics_when_remote_is_higher',
      () async {
        // Given — Remote has a higher score (with empty metrics) while local
        // holds local-only metrics and is not pending sync (ADR-0014).
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final localMerge = Progress(
          gameId: 'hexa_merge',
          bestScore: 2048,
          metrics: const <String, int>{'highest_tile': 4096},
        );
        final store = FakeProfileProgressStore(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{'hexa_merge': localMerge},
          },
        );
        final api = FakeProgressSyncApiClient(
          initialRemote: <String, Progress>{
            'hexa_merge': Progress.highScore('hexa_merge', 5000),
          },
        );
        final useCase = SyncProgressUseCase(
          authSessionRepository: sessionRepo,
          profileProgressStore: store,
          progressSyncApiClient: api,
        );

        // When
        final output = await useCase(const NoParams());

        // Then — Remote score is pulled without PUT while local metrics remain
        expect(output.status, equals(SyncProgressStatus.synced));
        expect(output.didUpdateLocalProgress, isTrue);
        expect(output.pendingGameCount, equals(0));
        expect(api.upsertCallCount, equals(0));
        expect(
          store.snapshotForProfile('acc_alice')['hexa_merge'],
          equals(
            Progress(
              gameId: 'hexa_merge',
              bestScore: 5000,
              metrics: const <String, int>{'highest_tile': 4096},
            ),
          ),
        );
      },
    );
  });
}
