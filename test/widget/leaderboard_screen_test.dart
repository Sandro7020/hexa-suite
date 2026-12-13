import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_auth_api_client.dart';
import '../_support/fakes/fake_auth_session_repository.dart';
import '../_support/fakes/fake_leaderboard_api_client.dart';
import '../_support/fakes/fake_level_catalog_repository.dart';
import '../_support/robots/auth_robot.dart';
import '../_support/robots/home_robot.dart';
import '../_support/robots/leaderboard_robot.dart';

LeaderboardEntry _entry(int rank, String username, int score) =>
    LeaderboardEntry(
      rank: rank,
      userId: 'user-$username',
      username: username,
      score: score,
      achievedAt: DateTime.utc(2026, 12, 1, 10),
    );

const _aliceSession = AuthSession(
  accessToken: 'jwt-alice',
  account: Account(
    id: 'user-alice',
    username: 'alice',
    email: 'alice@example.com',
  ),
);

void main() {
  group('Leaderboard screen', () {
    late FakeLeaderboardApiClient apiClient;

    setUp(() {
      apiClient = FakeLeaderboardApiClient();
    });

    Future<(HomeRobot, LeaderboardRobot)> pumpHome(
      WidgetTester tester, {
      Locale locale = const Locale('en'),
      ThemeMode? themeMode,
      FakeLevelCatalogRepository? levelCatalog,
      FakeAuthSessionRepository? authSessionRepository,
      FakeAuthApiClient? authApiClient,
    }) async {
      final home = HomeRobot(tester);
      await home.pumpApp(
        locale: locale,
        themeMode: themeMode,
        authSessionRepository: authSessionRepository,
        authApiClient: authApiClient,
        extraOverrides: [
          leaderboardApiClientProvider.overrideWithValue(apiClient),
          if (levelCatalog != null)
            levelCatalogRepositoryProvider.overrideWithValue(levelCatalog),
        ],
      );
      return (home, LeaderboardRobot(tester));
    }

    testWidgets(
      'should_show_trophy_button_left_of_settings_when_home_screen_is_shown',
      (tester) async {
        // Given — a guest on the main menu with an empty backend

        // When
        final (home, leaderboard) = await pumpHome(tester);

        // Then
        expect(leaderboard.trophyButton, findsOneWidget);
        expect(
          tester.getCenter(leaderboard.trophyButton).dx,
          lessThan(tester.getCenter(home.settingsButton).dx),
        );
        expect(
          tester.getCenter(leaderboard.trophyButton).dy,
          moreOrLessEquals(tester.getCenter(home.settingsButton).dy),
        );
        expect(find.byTooltip('Leaderboard'), findsOneWidget);
      },
    );

    testWidgets(
      'should_show_progress_indicator_when_ranking_is_still_loading',
      (tester) async {
        // Given
        final gate = Completer<void>();
        apiClient.fetchGate = gate;
        final (_, leaderboard) = await pumpHome(tester);

        // When
        await tester.tap(leaderboard.trophyButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        // Then
        expect(
          find.descendant(
            of: leaderboard.screen,
            matching: find.byType(CircularProgressIndicator),
          ),
          findsOneWidget,
        );
        gate.complete();
        await tester.pumpAndSettle();
        expect(leaderboard.emptyState, findsOneWidget);
      },
    );

    testWidgets('should_not_show_trophy_button_when_settings_screen_is_open', (
      tester,
    ) async {
      // Given
      final (home, leaderboard) = await pumpHome(tester);

      // When
      await home.tapSettings();

      // Then
      expect(leaderboard.trophyButton, findsNothing);
    });

    testWidgets(
      'should_open_leaderboard_with_one_tab_per_variant_and_ranked_entries_when_trophy_is_tapped',
      (tester) async {
        // Given
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 2,
            entries: [_entry(1, 'carlos', 1500), _entry(2, 'ana', 1000)],
          ),
        );
        final (_, leaderboard) = await pumpHome(tester);

        // When
        await leaderboard.openFromHome();

        // Then
        expect(leaderboard.screen, findsOneWidget);
        for (final gameId in ['hexa_lines', 'hexa_merge', 'hexa_fit']) {
          expect(leaderboard.tab(gameId), findsOneWidget);
        }
        expect(
          find.descendant(
            of: leaderboard.entry(1),
            matching: find.text('carlos'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: leaderboard.entry(1),
            matching: find.text('1500'),
          ),
          findsOneWidget,
        );
        expect(
          tester.getTopLeft(leaderboard.entry(1)).dy,
          lessThan(tester.getTopLeft(leaderboard.entry(2)).dy),
        );
      },
    );

    testWidgets(
      'should_show_selected_variant_ranking_when_another_tab_is_tapped',
      (tester) async {
        // Given
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_merge',
            totalEntries: 1,
            entries: [_entry(1, 'sofia', 4096)],
          ),
        );
        final (_, leaderboard) = await pumpHome(tester);
        await leaderboard.openFromHome();

        // When
        await leaderboard.tapTab('hexa_merge');

        // Then
        expect(find.text('sofia'), findsOneWidget);
        expect(apiClient.lastRequest?.gameId, 'hexa_merge');
      },
    );

    testWidgets(
      'should_show_level_selector_defaulting_to_level_one_only_when_level_based_tab_is_selected',
      (tester) async {
        // Given
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_fit',
            levelNumber: 1,
            totalEntries: 1,
            entries: [_entry(1, 'maria', 450)],
          ),
        );
        final (_, leaderboard) = await pumpHome(
          tester,
          levelCatalog: FakeLevelCatalogRepository.numbered('hexa_fit', 3),
        );
        await leaderboard.openFromHome();
        expect(leaderboard.levelSelector, findsNothing);

        // When
        await leaderboard.tapTab('hexa_fit');

        // Then
        expect(leaderboard.levelSelector, findsOneWidget);
        expect(
          find.descendant(
            of: leaderboard.levelSelector,
            matching: find.text('Level 1'),
          ),
          findsOneWidget,
        );
        expect(find.text('maria'), findsOneWidget);
        expect(apiClient.lastRequest?.levelNumber, 1);
      },
    );

    testWidgets(
      'should_show_chosen_level_ranking_when_another_level_is_picked',
      (tester) async {
        // Given
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_fit',
            levelNumber: 3,
            totalEntries: 1,
            entries: [_entry(1, 'pablo', 820)],
          ),
        );
        final (_, leaderboard) = await pumpHome(
          tester,
          levelCatalog: FakeLevelCatalogRepository.numbered('hexa_fit', 3),
        );
        await leaderboard.openFromHome();
        await leaderboard.tapTab('hexa_fit');

        // When
        await leaderboard.pickLevel(3);

        // Then
        expect(find.text('pablo'), findsOneWidget);
        expect(apiClient.lastRequest?.levelNumber, 3);
      },
    );

    testWidgets(
      'should_hide_level_selector_and_show_empty_state_when_level_catalog_is_empty',
      (tester) async {
        // Given
        final (_, leaderboard) = await pumpHome(
          tester,
          levelCatalog: FakeLevelCatalogRepository(),
        );
        await leaderboard.openFromHome();

        // When
        await leaderboard.tapTab('hexa_fit');

        // Then
        expect(leaderboard.levelSelector, findsNothing);
        expect(leaderboard.emptyState, findsOneWidget);
      },
    );

    testWidgets('should_show_empty_state_when_nobody_is_ranked_yet', (
      tester,
    ) async {
      // Given
      final (_, leaderboard) = await pumpHome(
        tester,
        locale: const Locale('es'),
      );

      // When
      await leaderboard.openFromHome();

      // Then
      expect(leaderboard.emptyState, findsOneWidget);
      expect(
        find.text('Aún no hay nadie en la clasificación. ¡Sé el primero!'),
        findsOneWidget,
      );
    });

    testWidgets(
      'should_show_error_with_retry_and_recover_when_backend_comes_back',
      (tester) async {
        // Given
        apiClient.fetchError = const NetworkUnavailableException();
        final (_, leaderboard) = await pumpHome(tester);
        await leaderboard.openFromHome();
        expect(leaderboard.errorState, findsOneWidget);
        apiClient
          ..fetchError = null
          ..seed(
            Leaderboard(
              gameId: 'hexa_lines',
              totalEntries: 1,
              entries: [_entry(1, 'carlos', 1500)],
            ),
          );

        // When
        await leaderboard.tapRetry();

        // Then
        expect(leaderboard.errorState, findsNothing);
        expect(find.text('carlos'), findsOneWidget);
      },
    );

    testWidgets('should_fetch_latest_ranking_when_pulled_to_refresh', (
      tester,
    ) async {
      // Given
      apiClient.seed(
        Leaderboard(
          gameId: 'hexa_lines',
          totalEntries: 1,
          entries: [_entry(1, 'carlos', 1500)],
        ),
      );
      final (_, leaderboard) = await pumpHome(tester);
      await leaderboard.openFromHome();
      apiClient.seed(
        Leaderboard(
          gameId: 'hexa_lines',
          totalEntries: 1,
          entries: [_entry(1, 'luis', 2000)],
        ),
      );

      // When
      await leaderboard.pullToRefresh();

      // Then
      expect(find.text('luis'), findsOneWidget);
      expect(find.text('carlos'), findsNothing);
    });

    testWidgets(
      'should_mark_own_row_with_you_badge_when_standing_is_in_the_list',
      (tester) async {
        // Given
        final alice = _entry(2, 'alice', 1200);
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 2,
            entries: [_entry(1, 'carlos', 1500), alice],
            playerStanding: alice,
          ),
        );
        final (_, leaderboard) = await pumpHome(
          tester,
          authSessionRepository: FakeAuthSessionRepository(
            initial: _aliceSession,
          ),
        );

        // When
        await leaderboard.openFromHome();

        // Then
        expect(leaderboard.youBadgeOn(2), findsOneWidget);
        expect(leaderboard.youBadgeOn(1), findsNothing);
        expect(leaderboard.pinnedStanding, findsNothing);
        expect(leaderboard.guestBanner, findsNothing);
      },
    );

    testWidgets(
      'should_pin_standing_below_list_when_player_is_outside_the_top_entries',
      (tester) async {
        // Given
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 120,
            entries: [_entry(1, 'carlos', 1500)],
            playerStanding: _entry(87, 'alice', 300),
          ),
        );
        final (_, leaderboard) = await pumpHome(
          tester,
          authSessionRepository: FakeAuthSessionRepository(
            initial: _aliceSession,
          ),
        );

        // When
        await leaderboard.openFromHome();

        // Then
        expect(leaderboard.pinnedStanding, findsOneWidget);
        expect(
          find.descendant(
            of: leaderboard.pinnedStanding,
            matching: find.text('87'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: leaderboard.pinnedStanding,
            matching: find.bySemanticsLabel('#87'),
          ),
          findsOneWidget,
        );
        expect(
          tester.getTopLeft(leaderboard.pinnedStanding).dy,
          greaterThan(tester.getBottomLeft(leaderboard.entry(1)).dy),
        );
        expect(leaderboard.standingSummary, findsOneWidget);
        expect(
          find.descendant(
            of: leaderboard.standingSummary,
            matching: find.text('1200 points behind the leader'),
          ),
          findsOneWidget,
        );
        expect(leaderboard.guestBanner, findsNothing);
      },
    );

    testWidgets(
      'should_show_neither_pinned_row_nor_banner_when_signed_in_player_has_no_standing',
      (tester) async {
        // Given
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 1,
            entries: [_entry(1, 'carlos', 1500)],
          ),
        );
        final (_, leaderboard) = await pumpHome(
          tester,
          authSessionRepository: FakeAuthSessionRepository(
            initial: _aliceSession,
          ),
        );

        // When
        await leaderboard.openFromHome();

        // Then
        expect(leaderboard.entry(1), findsOneWidget);
        expect(leaderboard.pinnedStanding, findsNothing);
        expect(leaderboard.standingSummary, findsNothing);
        expect(leaderboard.guestBanner, findsNothing);
      },
    );

    testWidgets(
      'should_reload_ranking_with_standing_when_guest_logs_in_from_banner',
      (tester) async {
        // Given
        final alice = _entry(2, 'alice', 1200);
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 2,
            entries: [_entry(1, 'carlos', 1500), alice],
            playerStanding: alice,
          ),
        );
        final (_, leaderboard) = await pumpHome(
          tester,
          authApiClient: FakeAuthApiClient(nextSession: _aliceSession),
        );
        await leaderboard.openFromHome();
        expect(leaderboard.guestBanner, findsOneWidget);
        expect(find.text('Log in to appear in the ranking'), findsOneWidget);
        expect(leaderboard.youBadgeOn(2), findsNothing);

        // When
        await leaderboard.tapGuestBanner();
        final auth = AuthRobot(tester);
        expect(auth.loginScreen, findsOneWidget);
        await auth.signIn(identifier: 'alice', password: 'secret-123');

        // Then
        expect(leaderboard.screen, findsOneWidget);
        expect(leaderboard.guestBanner, findsNothing);
        expect(leaderboard.youBadgeOn(2), findsOneWidget);
        expect(apiClient.lastRequest?.accessToken, 'jwt-alice');
      },
    );

    testWidgets(
      'should_reload_leaderboard_without_guest_banner_when_guest_registers_from_banner',
      (tester) async {
        // Given — a guest taps the login banner, switches to Create account
        // (`pushReplacement` to RegisterScreen), and creates an account
        final alice = _entry(2, 'alice', 1200);
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 2,
            entries: [_entry(1, 'carlos', 1500), alice],
            playerStanding: alice,
          ),
        );
        final (_, leaderboard) = await pumpHome(
          tester,
          authApiClient: FakeAuthApiClient(nextSession: _aliceSession),
        );
        await leaderboard.openFromHome();
        expect(leaderboard.guestBanner, findsOneWidget);

        // When
        await leaderboard.tapGuestBanner();
        final auth = AuthRobot(tester);
        expect(auth.loginScreen, findsOneWidget);
        await auth.tapCreateAccountFromLogin();
        expect(auth.registerScreen, findsOneWidget);
        await auth.register(
          username: 'alice',
          email: 'alice@example.com',
          password: 'secret-123',
        );

        // Then — Leaderboard reloads authenticated with Player Standing and
        // no guest banner (`UC-017 E1`)
        expect(leaderboard.screen, findsOneWidget);
        expect(leaderboard.guestBanner, findsNothing);
        expect(leaderboard.youBadgeOn(2), findsOneWidget);
        expect(apiClient.lastRequest?.accessToken, 'jwt-alice');
      },
    );

    testWidgets(
      'should_show_guest_banner_in_spanish_when_nobody_is_ranked_yet',
      (tester) async {
        // Given — a guest and an empty ranking
        final (_, leaderboard) = await pumpHome(
          tester,
          locale: const Locale('es'),
        );

        // When
        await leaderboard.openFromHome();

        // Then
        expect(leaderboard.emptyState, findsOneWidget);
        expect(leaderboard.guestBanner, findsOneWidget);
        expect(
          find.text('Inicia sesión para aparecer en la clasificación'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_show_guest_ranking_and_session_expired_prompt_when_server_rejects_session',
      (tester) async {
        // Given — a stored session the server answers with 401
        apiClient
          ..seed(
            Leaderboard(
              gameId: 'hexa_lines',
              totalEntries: 1,
              entries: [_entry(1, 'carlos', 1500)],
            ),
          )
          ..rejectedAccessTokens.add('jwt-alice');
        final sessions = FakeAuthSessionRepository(initial: _aliceSession);
        final (home, leaderboard) = await pumpHome(
          tester,
          authSessionRepository: sessions,
        );
        expect(home.sessionExpiredBanner, findsNothing);

        // When
        await leaderboard.openFromHome();

        // Then — the ranking still shows as a Guest, AND the session-expired
        // prompt appears directly on LeaderboardScreen (`Issue #80`)
        expect(leaderboard.entry(1), findsOneWidget);
        expect(leaderboard.errorState, findsNothing);
        expect(leaderboard.guestBanner, findsOneWidget);
        expect(leaderboard.sessionExpiredBanner, findsOneWidget);
        expect(sessions.current, isNull);
        expect(apiClient.requests.map((r) => r.accessToken), [
          'jwt-alice',
          null,
        ]);

        // And — dismissing hides the banner here and on Home
        await tester.tap(leaderboard.sessionExpiredDismissButton);
        await tester.pumpAndSettle();
        expect(leaderboard.sessionExpiredBanner, findsNothing);
        await leaderboard.tapBack();
        expect(home.sessionExpiredBanner, findsNothing);
      },
    );

    testWidgets(
      'should_keep_ranking_with_data_not_up_to_date_notice_when_refresh_fails_offline',
      (tester) async {
        // Given
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 1,
            entries: [_entry(1, 'carlos', 1500)],
          ),
        );
        final (_, leaderboard) = await pumpHome(tester);
        await leaderboard.openFromHome();
        expect(leaderboard.staleNotice, findsNothing);
        apiClient.fetchError = const NetworkUnavailableException('offline');

        // When
        await leaderboard.pullToRefresh();

        // Then
        expect(leaderboard.entry(1), findsOneWidget);
        expect(leaderboard.staleNotice, findsOneWidget);
        expect(find.text('Data not up to date'), findsOneWidget);
        expect(leaderboard.errorState, findsNothing);
      },
    );

    testWidgets(
      'should_show_cached_ranking_with_spanish_notice_when_reopened_offline',
      (tester) async {
        // Given — the ranking was fetched once, then the device went offline
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 1,
            entries: [_entry(1, 'carlos', 1500)],
          ),
        );
        final (_, leaderboard) = await pumpHome(
          tester,
          locale: const Locale('es'),
        );
        await leaderboard.openFromHome();
        await leaderboard.tapBack();
        apiClient.fetchError = const NetworkUnavailableException('offline');

        // When
        await leaderboard.openFromHome();

        // Then
        expect(leaderboard.entry(1), findsOneWidget);
        expect(find.text('Datos sin actualizar'), findsOneWidget);
      },
    );

    testWidgets(
      'should_apply_gold_silver_copper_and_neutral_rank_colors_and_keep_user_highlight_when_entries_are_rendered',
      (tester) async {
        // Given — 5 ranked players with the signed-in user in 2nd place
        final alice = _entry(2, 'alice', 91);
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 5,
            entries: [
              _entry(1, 'PlayerOne', 109),
              alice,
              _entry(3, 'bruno', 80),
              _entry(4, 'diana', 65),
              _entry(5, 'elena', 50),
            ],
            playerStanding: alice,
          ),
        );
        final (_, leaderboard) = await pumpHome(
          tester,
          themeMode: ThemeMode.dark,
          authSessionRepository: FakeAuthSessionRepository(
            initial: _aliceSession,
          ),
        );

        // When
        await leaderboard.openFromHome();

        // Then — 1st gold, 2nd silver, 3rd copper, 4th & 5th neutral
        final rankColors = HexaUiTokens.dark.leaderboardRankColors;
        Color rankTextColor(String text) =>
            tester.widget<Text>(find.text(text)).style!.color!;

        BoxDecoration cardDecoration(int rank) {
          final container = tester.widget<Container>(
            find
                .descendant(
                  of: leaderboard.entry(rank),
                  matching: find.byType(Container),
                )
                .first,
          );
          return container.decoration! as BoxDecoration;
        }

        final darkScheme = AppTheme.dark().colorScheme;
        expect(rankTextColor('01'), rankColors.gold);
        expect(rankTextColor('02'), rankColors.silver);
        expect(cardDecoration(1).color, darkScheme.surfaceContainerLow);
        expect(cardDecoration(2).color, darkScheme.primaryContainer);
        expect(
          (cardDecoration(2).border! as Border).top.color,
          rankColors.standingBorder,
        );

        await tester.dragUntilVisible(
          leaderboard.entry(3),
          leaderboard.list,
          const Offset(0, -100),
        );
        expect(rankTextColor('03'), rankColors.copper);

        await tester.dragUntilVisible(
          leaderboard.entry(4),
          leaderboard.list,
          const Offset(0, -100),
        );
        expect(rankTextColor('04'), rankColors.neutral);
        expect(cardDecoration(4).color, darkScheme.surfaceContainerLow);

        await tester.dragUntilVisible(
          leaderboard.entry(5),
          leaderboard.list,
          const Offset(0, -100),
        );
        expect(rankTextColor('05'), rankColors.neutral);
      },
    );

    testWidgets(
      'should_keep_gold_rank_and_user_highlight_with_leader_message_when_player_is_first',
      (tester) async {
        // Given — signed-in player holds 1st place ahead of 2nd
        final alice = _entry(1, 'alice', 250);
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 2,
            entries: [alice, _entry(2, 'carlos', 180)],
            playerStanding: alice,
          ),
        );
        final (_, leaderboard) = await pumpHome(
          tester,
          themeMode: ThemeMode.dark,
          authSessionRepository: FakeAuthSessionRepository(
            initial: _aliceSession,
          ),
        );

        // When
        await leaderboard.openFromHome();

        // Then — gold rank number, green user highlight, and custom 1st-place message
        final rankColors = HexaUiTokens.dark.leaderboardRankColors;
        expect(tester.widget<Text>(find.text('01')).style?.color, rankColors.gold);
        expect(leaderboard.youBadgeOn(1), findsOneWidget);
        expect(leaderboard.standingSummary, findsOneWidget);
        expect(
          find.descendant(
            of: leaderboard.standingSummary,
            matching: find.text("You're leading the standings!"),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_show_spanish_standing_messages_when_trailing_by_one_point_or_leading',
      (tester) async {
        // Given — signed-in player trails the leader by 1 point in Hexa Lines
        // and leads Hexa Merge in Spanish
        final aliceLines = _entry(2, 'alice', 108);
        final aliceMerge = _entry(1, 'alice', 512);
        apiClient
          ..seed(
            Leaderboard(
              gameId: 'hexa_lines',
              totalEntries: 2,
              entries: [_entry(1, 'carlos', 109), aliceLines],
              playerStanding: aliceLines,
            ),
          )
          ..seed(
            Leaderboard(
              gameId: 'hexa_merge',
              totalEntries: 2,
              entries: [aliceMerge, _entry(2, 'carlos', 256)],
              playerStanding: aliceMerge,
            ),
          );
        final (_, leaderboard) = await pumpHome(
          tester,
          locale: const Locale('es'),
          authSessionRepository: FakeAuthSessionRepository(
            initial: _aliceSession,
          ),
        );

        // When
        await leaderboard.openFromHome();

        // Then — singular Spanish behind-leader copy
        expect(find.text('A 1 punto del líder'), findsOneWidget);

        // When — switching to Hexa Merge where player is 1st
        await leaderboard.tapTab('hexa_merge');

        // Then — Spanish custom 1st-place message
        expect(find.text('¡Lideras la clasificación!'), findsOneWidget);
      },
    );

    testWidgets(
      'should_show_tied_with_leader_message_when_non_first_player_matches_leader_score',
      (tester) async {
        // Given — player is ranked 2nd with the same score as 1st
        final alice = _entry(2, 'alice', 109);
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 2,
            entries: [_entry(1, 'carlos', 109), alice],
            playerStanding: alice,
          ),
        );
        final (_, leaderboard) = await pumpHome(
          tester,
          authSessionRepository: FakeAuthSessionRepository(
            initial: _aliceSession,
          ),
        );

        // When
        await leaderboard.openFromHome();

        // Then
        expect(find.text('Tied with the leader'), findsOneWidget);
      },
    );

    testWidgets(
      'should_scroll_only_rankings_container_without_moving_header_or_standing_when_list_is_long',
      (tester) async {
        // Given — 20 ranked entries with signed-in player at rank 2
        final entries = [
          for (var rank = 1; rank <= 20; rank++)
            _entry(
              rank,
              rank == 2 ? 'alice' : 'player_$rank',
              2000 - rank * 50,
            ),
        ];
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 20,
            entries: entries,
            playerStanding: entries[1],
          ),
        );
        final (_, leaderboard) = await pumpHome(
          tester,
          authSessionRepository: FakeAuthSessionRepository(
            initial: _aliceSession,
          ),
        );
        await leaderboard.openFromHome();
        final headerBefore = tester.getTopLeft(find.text('The standings.'));
        final standingBefore = tester.getTopLeft(leaderboard.standingSummary);
        final entry1Before = tester.getTopLeft(leaderboard.entry(1));

        // When — scrolling inside the dedicated rankings container
        await tester.drag(leaderboard.rankingsContainer, const Offset(0, -300));
        await tester.pumpAndSettle();

        // Then — header and standing footer stayed fixed while the list scrolled
        expect(tester.getTopLeft(find.text('The standings.')), headerBefore);
        expect(tester.getTopLeft(leaderboard.standingSummary), standingBefore);
        expect(
          find.text('player_1').evaluate().isEmpty ||
              tester.getTopLeft(leaderboard.entry(1)).dy < entry1Before.dy,
          isTrue,
        );
      },
    );
  });
}
