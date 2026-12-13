import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Thin Widget Robot for driving and asserting the Leaderboard screen
/// (`ADR-0004`, `UC-017`).
final class LeaderboardRobot {
  final WidgetTester tester;

  const LeaderboardRobot(this.tester);

  Finder get trophyButton => find.byKey(const Key('home_leaderboard_button'));

  Finder get screen => find.byKey(const Key('leaderboard_screen'));

  Finder tab(String gameId) => find.byKey(Key('leaderboard_tab_$gameId'));

  Finder entry(int rank) => find.byKey(Key('leaderboard_entry_$rank'));

  Finder get emptyState => find.byKey(const Key('leaderboard_empty'));

  Finder get errorState => find.byKey(const Key('leaderboard_error'));

  Finder get retryButton => find.byKey(const Key('leaderboard_retry_button'));

  Finder get list => find.byKey(const Key('leaderboard_list'));

  Future<void> openFromHome() async {
    await tester.tap(trophyButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapTab(String gameId) async {
    await tester.tap(tab(gameId));
    await tester.pumpAndSettle();
  }

  Future<void> tapRetry() async {
    await tester.tap(retryButton);
    await tester.pumpAndSettle();
  }

  Future<void> pullToRefresh() async {
    await tester.fling(list, const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
  }
}
