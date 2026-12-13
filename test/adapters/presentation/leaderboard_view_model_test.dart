import 'dart:async';

import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:test/test.dart';

import '../../_support/fakes/fake_auth_session_repository.dart';
import '../../_support/fakes/fake_leaderboard_api_client.dart';

final class _StubVariant implements IGameVariant {
  @override
  final String gameId;

  @override
  final GameMode mode;

  const _StubVariant(this.gameId, this.mode);
}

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
    late LeaderboardViewModel viewModel;

    setUp(() {
      apiClient = FakeLeaderboardApiClient();
      final registry = GameVariantRegistry()
        ..register(const _StubVariant('hexa_lines', GameMode.endless))
        ..register(const _StubVariant('hexa_fit', GameMode.levels));
      viewModel = LeaderboardViewModel(
        registry: registry,
        getLeaderboard: GetLeaderboardUseCase(
          authSessionRepository: FakeAuthSessionRepository(),
          leaderboardApiClient: apiClient,
        ),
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

    test(
      'should_request_level_one_when_level_based_variant_tab_is_selected',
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
        await viewModel.load();

        // When
        final state = await viewModel.selectTab('hexa_fit');

        // Then
        expect(state.selectedGameId, 'hexa_fit');
        expect(apiClient.lastRequest?.gameId, 'hexa_fit');
        expect(apiClient.lastRequest?.levelNumber, 1);
        expect(state.entries.single.username, 'maria');
      },
    );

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
  });
}
