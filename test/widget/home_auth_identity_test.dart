import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/persistence/in_memory_progress_repository.dart';
import 'package:hexa/infrastructure/ui/home/home_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_auth_session_repository.dart';
import '../_support/robots/home_robot.dart';

void main() {
  group('HomeScreen auth identity and profile-scoped progress', () {
    testWidgets(
      'should_restore_persisted_account_username_and_profile_progress_when_app_starts',
      (tester) async {
        // Given — Persisted AuthSession for Alice plus isolated Guest & Alice progress
        const aliceSession = AuthSession(
          accessToken: 'jwt-alice',
          account: Account(
            id: 'acc_alice',
            username: 'AliceHex',
            email: 'alice@example.com',
          ),
        );
        final authRepo = FakeAuthSessionRepository(initial: aliceSession);
        final progressStore = InMemoryProgressRepository(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 120),
            },
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 4800),
            },
          },
        );
        final robot = HomeRobot(tester);

        // When
        await robot.pumpApp(
          authSessionRepository: authRepo,
          profileProgressStore: progressStore,
          locale: const Locale('en'),
        );

        // Then — Home displays AliceHex and Alice's progress (not Guest's 120)
        expect(
          find.descendant(
            of: robot.playerIdentity,
            matching: find.text('AliceHex'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.playerIdentity,
            matching: find.text('Guest'),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: robot.variantCard('hexa_lines'),
            matching: find.text('Best score: 4800'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_self_heal_to_guest_identity_and_guest_progress_when_auth_session_restore_fails',
      (tester) async {
        // Given — Corrupt/unreadable auth session storage
        final authRepo = FakeAuthSessionRepository(
          loadError: const FormatException('corrupt auth_session row'),
        );
        final progressStore = InMemoryProgressRepository(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 350),
            },
            'acc_alice': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 9900),
            },
          },
        );
        final robot = HomeRobot(tester);

        // When
        await robot.pumpApp(
          authSessionRepository: authRepo,
          profileProgressStore: progressStore,
          locale: const Locale('es'),
        );

        // Then — Home gracefully shows localized Guest and Guest's progress
        expect(
          find.descendant(
            of: robot.playerIdentity,
            matching: find.text('Invitado'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.variantCard('hexa_lines'),
            matching: find.text('Récord: 350'),
          ),
          findsOneWidget,
        );
        expect(authRepo.clearCount, equals(1));
      },
    );

    testWidgets(
      'should_reload_home_username_and_variant_progress_automatically_when_active_profile_changes',
      (tester) async {
        // Given — Guest starts with score 250; Account A has 1750; Account B has none
        final authRepo = FakeAuthSessionRepository();
        final progressStore = InMemoryProgressRepository(
          initialByProfile: <String, Map<String, Progress>>{
            ProfileIds.guest: <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 250),
            },
            'acc_a': <String, Progress>{
              'hexa_lines': Progress.highScore('hexa_lines', 1750),
            },
          },
        );
        final robot = HomeRobot(tester);
        await robot.pumpApp(
          authSessionRepository: authRepo,
          profileProgressStore: progressStore,
          locale: const Locale('en'),
        );

        expect(
          find.descendant(
            of: robot.playerIdentity,
            matching: find.text('Guest'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.variantCard('hexa_lines'),
            matching: find.text('Best score: 250'),
          ),
          findsOneWidget,
        );

        // When — Active profile switches to Account A
        final container = ProviderScope.containerOf(
          tester.element(find.byType(HomeScreen)),
        );
        container
            .read(authControllerProvider.notifier)
            .setAuthenticatedSession(
              const AuthSession(
                accessToken: 'jwt-a',
                account: Account(
                  id: 'acc_a',
                  username: 'PlayerA',
                  email: 'a@example.com',
                ),
              ),
            );
        await tester.pumpAndSettle();

        // Then — Home updates to PlayerA and 1750 automatically
        expect(
          find.descendant(
            of: robot.playerIdentity,
            matching: find.text('PlayerA'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.variantCard('hexa_lines'),
            matching: find.text('Best score: 1750'),
          ),
          findsOneWidget,
        );

        // When — Active profile switches to Account B (no progress)
        container
            .read(authControllerProvider.notifier)
            .setAuthenticatedSession(
              const AuthSession(
                accessToken: 'jwt-b',
                account: Account(
                  id: 'acc_b',
                  username: 'PlayerB',
                  email: 'b@example.com',
                  role: AccountRole.admin,
                ),
              ),
            );
        await tester.pumpAndSettle();

        // Then — Zero leakage from Account A or Guest
        expect(
          find.descendant(
            of: robot.playerIdentity,
            matching: find.text('PlayerB'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.variantCard('hexa_lines'),
            matching: find.text('No record yet'),
          ),
          findsOneWidget,
        );

        // When — Active session clears back to Guest
        container.read(authControllerProvider.notifier).clearSession();
        await tester.pumpAndSettle();

        // Then — Home returns to Guest identity and Guest progress
        expect(
          find.descendant(
            of: robot.playerIdentity,
            matching: find.text('Guest'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.variantCard('hexa_lines'),
            matching: find.text('Best score: 250'),
          ),
          findsOneWidget,
        );
      },
    );
  });
}
