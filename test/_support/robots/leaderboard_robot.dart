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

  Finder get rankingsContainer =>
      find.byKey(const Key('leaderboard_rankings_container'));

  Finder rankBadge(int rank) => find.byKey(Key('leaderboard_rank_$rank'));

  Finder get standingSummary =>
      find.byKey(const Key('leaderboard_standing_summary'));

  Finder get standingMessage =>
      find.byKey(const Key('leaderboard_standing_message'));

  Finder get levelSelector =>
      find.byKey(const Key('leaderboard_level_selector'));

  Finder levelOption(int levelNumber) =>
      find.byKey(Key('leaderboard_level_option_$levelNumber'));

  /// "You" badge shown on the highlighted **Player Standing** row.
  Finder youBadgeOn(int rank) => find.descendant(
    of: entry(rank),
    matching: find.byKey(const Key('leaderboard_you_badge')),
  );

  Finder get pinnedStanding =>
      find.byKey(const Key('leaderboard_pinned_standing'));

  Finder get staleNotice => find.byKey(const Key('leaderboard_stale_notice'));

  Finder get guestBanner => find.byKey(const Key('leaderboard_guest_banner'));

  Finder get sessionExpiredBanner =>
      find.byKey(const Key('leaderboard_session_expired_banner'));

  Finder get sessionExpiredSignInButton =>
      find.byKey(const Key('leaderboard_session_expired_sign_in_button'));

  Finder get sessionExpiredDismissButton =>
      find.byKey(const Key('leaderboard_session_expired_dismiss_button'));

  Future<void> openFromHome() async {
    await tester.tap(trophyButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapTab(String gameId) async {
    await tester.tap(tab(gameId));
    await tester.pumpAndSettle();
  }

  Future<void> pickLevel(int levelNumber) async {
    await tester.tap(levelSelector);
    await tester.pumpAndSettle();
    await tester.tap(levelOption(levelNumber).last);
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

  Future<void> tapGuestBanner() async {
    await tester.tap(guestBanner);
    await tester.pumpAndSettle();
  }

  Future<void> tapBack() async {
    await tester.tap(find.byKey(const Key('leaderboard_back_button')));
    await tester.pumpAndSettle();
  }
}
