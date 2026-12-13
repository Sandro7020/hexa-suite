import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/persistence/in_memory_progress_repository.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_auth_session_repository.dart';
import '../_support/fakes/fake_progress_sync_api_client.dart';
import '../_support/robots/auth_robot.dart';

void main() {
  const aliceSession = AuthSession(
    accessToken: 'jwt-alice-123',
    account: Account(
      id: 'acc_alice',
      username: 'AliceHex',
      email: 'alice@example.com',
    ),
  );

  group('Cloud Progress sync UI, ConnectionStatusPill, and Session Expiry', () {
    testWidgets(
      'should_sync_manually_from_settings_update_home_progress_and_flip_pill_online_when_cloud_has_higher_records',
      (tester) async {
        // Given — Signed-in player with pending local score (900) and higher cloud records
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final progressStore = InMemoryProgressRepository(
          initialByProfile: <String, Map<String, Progress>>{
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 900),
            },
          },
        );
        await progressStore.saveForProfile(
          'acc_alice',
          Progress.highScore('hexa_lines', 900),
          pendingSync: true,
        );
        final syncGate = Completer<void>();
        final syncApi = FakeProgressSyncApiClient(
          initialRemote: <String, Progress>{
            'hexa_lines': Progress.highScore('hexa_lines', 3450),
            'hexa_fit': Progress(
              gameId: 'hexa_fit',
              bestScore: 300,
              levelRecords: const <String, LevelRecord>{
                'fit_01': LevelRecord(
                  stars: 3,
                  bestScore: 300,
                  bestMoves: 4,
                  bestElapsed: Duration(seconds: 15),
                ),
              },
            ),
          },
          // Start offline so startup auto-sync completes non-blockingly as
          // Offline, leaving local score 900 pending for manual Sync now.
          fetchError: const NetworkUnavailableException(),
        );
        final robot = AuthRobot(tester);
        await robot.pumpApp(
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          progressSyncApiClient: syncApi,
          locale: const Locale('en'),
        );

        // Before manual sync — Home shows Offline and local score 900
        expect(
          find.descendant(
            of: robot.home.connectionStatusPill,
            matching: find.text('Offline'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.variantCard('hexa_lines'),
            matching: find.text('Best score: 900'),
          ),
          findsOneWidget,
        );

        // When — Open Settings, observe offline-pending status, bring backend online with gate, and tap Sync now
        await robot.settings.openFromHome();
        expect(
          find.descendant(
            of: robot.settings.syncStatus,
            matching: find.text('Offline — unsynced progress pending'),
          ),
          findsOneWidget,
        );

        syncApi.fetchError = null;
        syncApi.fetchGate = syncGate;
        await robot.settings.tapSyncNow(settle: false);
        await tester.pump();

        // While in flight — Syncing status shown and button disabled
        expect(
          find.descendant(
            of: robot.settings.syncStatus,
            matching: find.text('Syncing progress...'),
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<ButtonStyleButton>(robot.settings.syncNowButton).onPressed,
          isNull,
        );

        // Complete network sync
        syncGate.complete();
        await tester.pumpAndSettle();

        // Then — Settings shows Synced and pending_sync cleared
        expect(
          find.descendant(
            of: robot.settings.syncStatus,
            matching: find.text('Cloud progress synced'),
          ),
          findsOneWidget,
        );
        expect(await progressStore.getPendingSync('acc_alice'), isEmpty);

        // When — Return to Home
        await robot.settings.tapBack();

        // Then — Home ConnectionStatusPill is Online and displays merged cloud progress
        expect(
          find.descendant(
            of: robot.home.connectionStatusPill,
            matching: find.text('Synced'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.variantCard('hexa_lines'),
            matching: find.text('Best score: 3450'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_flip_pill_to_offline_and_preserve_pending_progress_when_manual_sync_fails_offline',
      (tester) async {
        // Given — Signed-in player already synced Online, then goes offline with pending record
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final progressStore = InMemoryProgressRepository();
        final syncApi = FakeProgressSyncApiClient();
        final robot = AuthRobot(tester);
        await robot.pumpApp(
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          progressSyncApiClient: syncApi,
          locale: const Locale('en'),
        );

        await robot.settings.openFromHome();
        await robot.settings.tapSyncNow();
        expect(
          find.descendant(
            of: robot.settings.syncStatus,
            matching: find.text('Cloud progress synced'),
          ),
          findsOneWidget,
        );

        // Save new offline record and fail next sync
        await progressStore.saveForProfile(
          'acc_alice',
          Progress.highScore('hexa_merge', 2048),
          pendingSync: true,
        );
        syncApi.fetchError = const NetworkUnavailableException();

        // When — Tap Sync now while offline
        await robot.settings.tapSyncNow();

        // Then — Non-blocking offline-pending status shown and local record preserved
        expect(
          find.descendant(
            of: robot.settings.syncStatus,
            matching: find.text('Offline — unsynced progress pending'),
          ),
          findsOneWidget,
        );
        final pending = await progressStore.getPendingSync('acc_alice');
        expect(pending['hexa_merge'], equals(Progress.highScore('hexa_merge', 2048)));

        // Returning to Home shows Offline pill while staying signed in as AliceHex
        await robot.settings.tapBack();
        expect(
          find.descendant(
            of: robot.home.playerIdentity,
            matching: find.text('AliceHex'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.connectionStatusPill,
            matching: find.text('Offline'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_clear_session_preserve_local_progress_and_show_session_expired_prompt_when_sync_returns_401',
      (tester) async {
        // Given — Signed-in player whose token is rejected with HTTP 401 (AC-014-2, UC-016 E2)
        final sessionRepo = FakeAuthSessionRepository(initial: aliceSession);
        final progressStore = InMemoryProgressRepository();
        await progressStore.saveForProfile(
          'acc_alice',
          Progress.highScore('hexa_lines', 5100),
          pendingSync: true,
        );
        final syncApi = FakeProgressSyncApiClient(
          // Start offline so startup auto-sync leaves session active until manual sync hits 401.
          fetchError: const NetworkUnavailableException(),
        );
        final robot = AuthRobot(tester);
        await robot.pumpApp(
          authSessionRepository: sessionRepo,
          profileProgressStore: progressStore,
          progressSyncApiClient: syncApi,
          locale: const Locale('en'),
        );

        // When — Token expires before manual sync in Settings -> HTTP 401 intercepted by AOP decorator
        await robot.settings.openFromHome();
        syncApi.fetchError = const SessionExpiredException();
        await robot.settings.tapSyncNow();

        // Then — AuthSession cleared, local Alice progress preserved, prompt visible in Settings
        expect(sessionRepo.current, isNull);
        expect(
          (await progressStore.getAllForProfile('acc_alice'))['hexa_lines'],
          equals(Progress.highScore('hexa_lines', 5100)),
        );
        expect(robot.settings.sessionExpiredBanner, findsOneWidget);
        expect(find.text('Session expired'), findsOneWidget);
        expect(robot.settings.signInButton, findsOneWidget);

        // When — Return to Home without dismissing yet
        await robot.settings.tapBack();

        // Then — Home shows Guest, Offline pill, and Session expired prompt with Sign in button
        expect(
          find.descendant(
            of: robot.home.playerIdentity,
            matching: find.text('Guest'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.connectionStatusPill,
            matching: find.text('Offline'),
          ),
          findsOneWidget,
        );
        expect(robot.home.sessionExpiredBanner, findsOneWidget);

        // When — Tap direct Sign in action on the prompt
        await robot.home.tapSessionExpiredSignIn();

        // Then — Navigates directly to LoginScreen
        expect(robot.loginScreen, findsOneWidget);
      },
    );

    testWidgets(
      'should_render_localized_spanish_session_expired_prompt_and_allow_dismiss_when_startup_session_expired',
      (tester) async {
        // Given — Persisted AuthSession already expired at startup in Spanish (BR-G2, UC-014 A2)
        final expiredSession = AuthSession(
          accessToken: 'jwt-old',
          account: aliceSession.account,
          expiresAt: DateTime.utc(2020, 1, 1),
        );
        final sessionRepo = FakeAuthSessionRepository(initial: expiredSession);
        final robot = AuthRobot(tester);

        // When
        await robot.pumpApp(
          authSessionRepository: sessionRepo,
          locale: const Locale('es'),
        );

        // Then — Spanish localized session-expired banner is visible on Home
        expect(robot.home.sessionExpiredBanner, findsOneWidget);
        expect(find.text('Sesión expirada'), findsOneWidget);
        expect(
          find.descendant(
            of: robot.home.sessionExpiredSignInButton,
            matching: find.text('Iniciar sesión'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.home.sessionExpiredDismissButton,
            matching: find.text('Descartar'),
          ),
          findsOneWidget,
        );

        // When — Dismiss the banner
        await robot.home.tapSessionExpiredDismiss();

        // Then — Banner disappears cleanly and player continues as Guest
        expect(robot.home.sessionExpiredBanner, findsNothing);
        expect(
          find.descendant(
            of: robot.home.playerIdentity,
            matching: find.text('Invitado'),
          ),
          findsOneWidget,
        );
      },
    );
  });
}
