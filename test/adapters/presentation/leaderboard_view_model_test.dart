import 'dart:async';

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_auth_session_repository.dart';
import '../../_support/fakes/fake_leaderboard_api_client.dart';
import '../../_support/fakes/row_backed_leaderboard_cache.dart';
import '../../_support/fakes/fake_level_catalog_repository.dart';

final class _StubVariant implements IGameVariant {
  @override
  final String gameId;

  @override
  final GameMode mode;

  const _StubVariant(this.gameId, this.mode);
}

const _aliceSession = AuthSession(
  accessToken: 'jwt-alice',
  account: Account(
    id: 'user-alice',
    username: 'alice',
    email: 'alice@example.com',
  ),
);

LeaderboardEntry _entry(int rank, String username, int score) =>
    LeaderboardEntry(
      rank: rank,
      userId: 'user-$username',
      username: username,
      score: score,
      achievedAt: DateTime.utc(2026, 12, 1, 10),
    );

void main() {
  group('LeaderboardViewModel', () {
    late FakeLeaderboardApiClient apiClient;
    late FakeAuthSessionRepository authSessions;
    late LeaderboardCacheTables cacheTables;
    late LeaderboardViewModel viewModel;

    LeaderboardViewModel buildViewModel(FakeLevelCatalogRepository catalog) {
      final registry = GameVariantRegistry()
        ..register(const _StubVariant('hexa_lines', GameMode.endless))
        ..register(const _StubVariant('hexa_fit', GameMode.levels));
      return LeaderboardViewModel(
        registry: registry,
        getLeaderboard: GetLeaderboardUseCase(
          authSessionRepository: authSessions,
          leaderboardApiClient: apiClient,
          leaderboardCache: RowBackedLeaderboardCache(cacheTables),
        ),
        listLevelNumbers: ListLevelNumbersUseCase(catalog: catalog),
      );
    }

    setUp(() {
      apiClient = FakeLeaderboardApiClient();
      authSessions = FakeAuthSessionRepository();
      cacheTables = LeaderboardCacheTables();
      viewModel = buildViewModel(
        FakeLevelCatalogRepository.numbered('hexa_fit', 3),
      );
    });

    test(
      'should_open_on_first_registered_variant_with_its_entries_when_loaded',
      () async {
        // Given
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 2,
            entries: [_entry(1, 'carlos', 1500), _entry(2, 'ana', 1000)],
          ),
        );

        // When
        final state = await viewModel.load();

        // Then
        expect(state.tabs, ['hexa_lines', 'hexa_fit']);
        expect(state.selectedGameId, 'hexa_lines');
        expect(state.status, LeaderboardStatus.loaded);
        expect(state.entries.map((e) => e.username), ['carlos', 'ana']);
        expect(apiClient.lastRequest?.levelNumber, isNull);
      },
    );

    test(
      'should_expose_loading_status_when_ranking_fetch_is_in_flight',
      () async {
        // Given
        final gate = Completer<void>();
        apiClient.fetchGate = gate;

        // When
        final pending = viewModel.load();

        // Then
        expect(viewModel.state.status, LeaderboardStatus.loading);
        gate.complete();
        await pending;
        expect(viewModel.state.status, isNot(LeaderboardStatus.loading));
      },
    );

    test('should_expose_catalog_level_numbers_and_query_level_one_when_level_based_tab_is_selected', () async {
      // Given
      apiClient.seed(
        Leaderboard(
          gameId: 'hexa_fit',
          levelNumber: 1,
          totalEntries: 1,
          entries: [_entry(1, 'maria', 450)],
        ),
      );
      await viewModel.load();

      // When
      final state = await viewModel.selectTab('hexa_fit');

      // Then
      expect(state.selectedGameId, 'hexa_fit');
      expect(state.levelNumbers, [1, 2, 3]);
      expect(state.selectedLevelNumber, 1);
      expect(apiClient.lastRequest?.gameId, 'hexa_fit');
      expect(apiClient.lastRequest?.levelNumber, 1);
      expect(state.entries.single.username, 'maria');
    });

    test(
      'should_reload_ranking_of_chosen_level_when_another_level_is_selected',
      () async {
        // Given
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_fit',
            levelNumber: 2,
            totalEntries: 1,
            entries: [_entry(1, 'pablo', 820)],
          ),
        );
        await viewModel.selectTab('hexa_fit');

        // When
        final state = await viewModel.selectLevel(2);

        // Then
        expect(state.selectedLevelNumber, 2);
        expect(apiClient.lastRequest?.levelNumber, 2);
        expect(state.entries.single.username, 'pablo');
      },
    );

    test(
      'should_keep_chosen_level_when_retrying_after_a_failed_fetch',
      () async {
        // Given
        await viewModel.selectTab('hexa_fit');
        apiClient.fetchError = const NetworkUnavailableException();
        final failed = await viewModel.selectLevel(3);
        apiClient
          ..fetchError = null
          ..seed(
            Leaderboard(
              gameId: 'hexa_fit',
              levelNumber: 3,
              totalEntries: 1,
              entries: [_entry(1, 'pablo', 820)],
            ),
          );

        // When
        final recovered = await viewModel.retry();

        // Then
        expect(failed.status, LeaderboardStatus.error);
        expect(recovered.selectedLevelNumber, 3);
        expect(apiClient.lastRequest?.levelNumber, 3);
        expect(recovered.entries.single.username, 'pablo');
      },
    );

    test('should_expose_no_level_numbers_and_never_send_level_when_endless_tab_is_selected', () async {
      // Given
      await viewModel.selectTab('hexa_fit');

      // When
      final state = await viewModel.selectTab('hexa_lines');

      // Then
      expect(state.levelNumbers, isEmpty);
      expect(state.selectedLevelNumber, isNull);
      expect(apiClient.lastRequest?.gameId, 'hexa_lines');
      expect(apiClient.lastRequest?.levelNumber, isNull);
    });

    test('should_show_empty_state_without_querying_backend_when_level_catalog_is_empty', () async {
      // Given
      viewModel = buildViewModel(FakeLevelCatalogRepository());
      await viewModel.load();
      final requestsBefore = apiClient.requests.length;

      // When
      final state = await viewModel.selectTab('hexa_fit');

      // Then
      expect(state.levelNumbers, isEmpty);
      expect(state.selectedLevelNumber, isNull);
      expect(state.status, LeaderboardStatus.empty);
      expect(apiClient.requests.length, requestsBefore);
    });

    test('should_offer_no_level_numbers_and_show_empty_state_when_level_catalog_cannot_be_read', () async {
      // Given
      viewModel = buildViewModel(
        FakeLevelCatalogRepository(readError: const FormatException('bad')),
      );

      // When
      final state = await viewModel.selectTab('hexa_fit');

      // Then
      expect(state.levelNumbers, isEmpty);
      expect(state.status, LeaderboardStatus.empty);
    });

    test('should_expose_empty_status_when_nobody_is_ranked_yet', () async {
      // Given — the fake server holds no ranking for hexa_lines

      // When
      final state = await viewModel.load();

      // Then
      expect(state.status, LeaderboardStatus.empty);
      expect(state.entries, isEmpty);
    });

    test('should_expose_error_status_and_recover_on_retry_when_backend_was_unreachable', () async {
      // Given
      apiClient.fetchError = const NetworkUnavailableException();
      final failed = await viewModel.load();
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
      final recovered = await viewModel.retry();

      // Then
      expect(failed.status, LeaderboardStatus.error);
      expect(recovered.status, LeaderboardStatus.loaded);
      expect(recovered.entries.single.username, 'carlos');
    });

    test(
      'should_keep_current_entries_visible_when_refresh_is_in_flight',
      () async {
        // Given
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 1,
            entries: [_entry(1, 'carlos', 1500)],
          ),
        );
        await viewModel.load();
        final gate = Completer<void>();
        apiClient.fetchGate = gate;

        // When
        final pending = viewModel.refresh();

        // Then
        expect(viewModel.state.status, LeaderboardStatus.loaded);
        expect(viewModel.state.entries.single.username, 'carlos');
        gate.complete();
        await pending;
      },
    );

    test(
      'should_ignore_stale_response_when_another_tab_was_selected_meanwhile',
      () async {
        // Given
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_fit',
            levelNumber: 1,
            totalEntries: 1,
            entries: [_entry(1, 'maria', 450)],
          ),
        );
        final gate = Completer<void>();
        apiClient.fetchGatesByGameId['hexa_lines'] = gate;
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 1,
            entries: [_entry(1, 'carlos', 1500)],
          ),
        );
        final slowLines = viewModel.load();

        // When
        await viewModel.selectTab('hexa_fit');
        gate.complete();
        await slowLines;

        // Then
        expect(viewModel.state.selectedGameId, 'hexa_fit');
        expect(viewModel.state.entries.single.username, 'maria');
      },
    );

    test(
      'should_highlight_own_entry_when_player_standing_is_inside_the_page',
      () async {
        // Given
        authSessions.seed(_aliceSession);
        final alice = _entry(2, 'alice', 1200);
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 3,
            entries: [_entry(1, 'carlos', 1500), alice, _entry(3, 'ana', 900)],
            playerStanding: alice,
          ),
        );

        // When
        final state = await viewModel.load();

        // Then
        expect(state.entries.where(state.isPlayerStanding).map((e) => e.rank), [
          2,
        ]);
        expect(state.pinnedStanding, isNull);
        expect(state.showsGuestCallToAction, isFalse);
      },
    );

    test(
      'should_pin_player_standing_below_list_when_it_is_outside_the_page',
      () async {
        // Given
        authSessions.seed(_aliceSession);
        final alice = _entry(87, 'alice', 300);
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 120,
            entries: [_entry(1, 'carlos', 1500), _entry(2, 'ana', 1000)],
            playerStanding: alice,
          ),
        );

        // When
        final state = await viewModel.load();

        // Then
        expect(state.pinnedStanding, alice);
        expect(state.entries.where(state.isPlayerStanding), isEmpty);
        expect(state.showsGuestCallToAction, isFalse);
      },
    );

    test('should_show_neither_standing_nor_guest_call_to_action_when_signed_in_player_has_no_standing', () async {
      // Given
      authSessions.seed(_aliceSession);
      apiClient.seed(
        Leaderboard(
          gameId: 'hexa_lines',
          totalEntries: 1,
          entries: [_entry(1, 'carlos', 1500)],
        ),
      );

      // When
      final state = await viewModel.load();

      // Then
      expect(state.entries.where(state.isPlayerStanding), isEmpty);
      expect(state.pinnedStanding, isNull);
      expect(state.showsGuestCallToAction, isFalse);
    });

    test('should_offer_guest_call_to_action_without_token_when_no_session_is_stored', () async {
      // Given
      apiClient.seed(
        Leaderboard(
          gameId: 'hexa_lines',
          totalEntries: 1,
          entries: [_entry(1, 'carlos', 1500)],
        ),
      );

      // When
      final state = await viewModel.load();

      // Then
      expect(state.showsGuestCallToAction, isTrue);
      expect(state.pinnedStanding, isNull);
      expect(apiClient.lastRequest?.accessToken, isNull);
    });

    test(
      'should_keep_last_ranking_with_stale_notice_when_refresh_fails_offline',
      () async {
        // Given
        apiClient.seed(
          Leaderboard(
            gameId: 'hexa_lines',
            totalEntries: 1,
            entries: [_entry(1, 'carlos', 1500)],
          ),
        );
        final fresh = await viewModel.load();
        apiClient.fetchError = const NetworkUnavailableException('offline');

        // When
        final state = await viewModel.refresh();

        // Then
        expect(fresh.showsStaleNotice, isFalse);
        expect(state.status, LeaderboardStatus.loaded);
        expect(state.showsStaleNotice, isTrue);
        expect(state.entries.single.username, 'carlos');
      },
    );

    test(
      'should_show_error_without_stale_notice_when_offline_and_nothing_is_cached',
      () async {
        // Given
        apiClient.fetchError = const NetworkUnavailableException('offline');

        // When
        final state = await viewModel.load();

        // Then
        expect(state.status, LeaderboardStatus.error);
        expect(state.showsStaleNotice, isFalse);
      },
    );
  });
}
