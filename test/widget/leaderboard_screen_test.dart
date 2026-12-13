import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_leaderboard_api_client.dart';
import '../_support/fakes/fake_level_catalog_repository.dart';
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

void main() {
  group('Leaderboard screen', () {
    late FakeLeaderboardApiClient apiClient;

    setUp(() {
      apiClient = FakeLeaderboardApiClient();
    });

    Future<(HomeRobot, LeaderboardRobot)> pumpHome(
      WidgetTester tester, {
      Locale locale = const Locale('en'),
      FakeLevelCatalogRepository? levelCatalog,
    }) async {
      final home = HomeRobot(tester);
      await home.pumpApp(
        locale: locale,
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
  });
}
