// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Hexa Suite';

  @override
  String get playerRoleLabel => 'PLAYER';

  @override
  String get guestNameLabel => 'Guest';

  @override
  String get statusOffline => 'Offline';

  @override
  String get statusOnline => 'Synced';

  @override
  String get homeFooterTagline => 'Three ways to play.';

  @override
  String get progressLoadWarning =>
      'Could not load saved progress. You can still play normally.';

  @override
  String get noRecord => 'No record yet';

  @override
  String bestScoreLabel(int score) {
    return 'Best score: $score';
  }

  @override
  String get modeEndless => 'Endless';

  @override
  String get modeLevels => 'Levels';

  @override
  String get playAction => 'Play';

  @override
  String get variantHexaLinesTitle => 'Hexa Lines';

  @override
  String get variantHexaLinesDescription =>
      'Complete hex lines across three axes.';

  @override
  String get variantHexaMergeTitle => 'Hexa Merge';

  @override
  String get variantHexaMergeDescription =>
      'Slide and merge tiles to reach 2048.';

  @override
  String get emptyVariantsMessage =>
      'No game variants are currently available.';

  @override
  String get scoreLabel => 'Score';

  @override
  String get bestLabel => 'Best';

  @override
  String get trayLabel => 'Pieces';

  @override
  String get backToHomeTooltip => 'Back to Home';

  @override
  String get undoTooltip => 'Undo';

  @override
  String get redoTooltip => 'Redo';

  @override
  String get pauseTooltip => 'Pause';

  @override
  String get pauseAction => 'Pause';

  @override
  String get pausedTitle => 'Paused';

  @override
  String get resumeAction => 'Resume';

  @override
  String get exitAction => 'Exit';

  @override
  String get variantUnavailableMessage =>
      'This game variant is not available yet.';

  @override
  String streakLabel(int count) {
    return 'Streak x$count';
  }

  @override
  String get hudStreakLabel => 'Streak';

  @override
  String hudStreakMultiplier(int count) {
    return '×$count';
  }

  @override
  String targetTileLabel(int value) {
    return 'Target: $value';
  }

  @override
  String get hudTargetLabel => 'Target';

  @override
  String highestTileLabel(int value) {
    return 'Highest tile: $value';
  }

  @override
  String get hudHighestTileLabel => 'Highest';

  @override
  String get rejectionInvalidMove => 'That move is not valid.';

  @override
  String get rejectionHexaLinesInvalidMove =>
      'That piece cannot be placed there.';

  @override
  String get rejectionHexaMergeBlockedSlide =>
      'No tiles can slide in that direction.';

  @override
  String get rejectionGameOver =>
      'The game has ended. No more moves can be made.';

  @override
  String get rejectionResolving =>
      'Please wait for the current move to finish.';

  @override
  String get unexpectedTurnError =>
      'Something went wrong while applying your move. Please try again.';

  @override
  String get progressSaveWarning =>
      'Could not save your progress. Your final score is shown below.';

  @override
  String get gameOverTitle => 'Game Over';

  @override
  String get victoryTitle => 'Victory!';

  @override
  String get newRecordBadge => 'New Record!';

  @override
  String get finalScoreLabel => 'Final Score';

  @override
  String get bestScoreTitle => 'Best Score';

  @override
  String get playAgainAction => 'Play Again';

  @override
  String get keepGoingAction => 'Keep going';

  @override
  String get homeAction => 'Home';

  @override
  String get resumeSessionTitle => 'Resume game?';

  @override
  String get resumeSessionMessage =>
      'You have an unfinished game. Continue where you left off or start a new game?';

  @override
  String get continueAction => 'Continue';

  @override
  String get newGameAction => 'New Game';

  @override
  String get sessionSaveWarning =>
      'Could not save your current game. You can keep playing normally.';

  @override
  String get slidePadLabel => 'Slide';

  @override
  String get slideDirectionEast => 'Slide east';

  @override
  String get slideDirectionSouthEast => 'Slide southeast';

  @override
  String get slideDirectionSouthWest => 'Slide southwest';

  @override
  String get slideDirectionWest => 'Slide west';

  @override
  String get slideDirectionNorthWest => 'Slide northwest';

  @override
  String get slideDirectionNorthEast => 'Slide northeast';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsBackTooltip => 'Back';

  @override
  String get settingsAppearanceTitle => 'Appearance';

  @override
  String get settingsThemeLabel => 'Theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get settingsLanguageTitle => 'Language';

  @override
  String get settingsLanguageLabel => 'App language';

  @override
  String get languageSystem => 'System';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSpanish => 'Español';

  @override
  String get settingsSaveWarning =>
      'Could not save your preferences. Changes still apply for this session.';

  @override
  String get settingsAudioTitle => 'Audio';

  @override
  String get settingsSfxLabel => 'Sound effects';

  @override
  String get settingsSfxVolumeLabel => 'Volume';

  @override
  String levelProgressLabel(int completed, int total, int stars, int maxStars) {
    return 'Levels $completed/$total · ★ $stars/$maxStars';
  }

  @override
  String levelNumberLabel(int number) {
    return 'Level $number';
  }

  @override
  String levelLockedMessage(int number) {
    return 'Complete level $number first';
  }

  @override
  String get levelUnavailableMessage => 'This level could not be loaded.';

  @override
  String get levelStatusLocked => 'Locked';

  @override
  String get levelStatusAvailable => 'Available';

  @override
  String get levelStatusCompleted => 'Completed';

  @override
  String get emptyLevelsMessage => 'No levels are available yet.';

  @override
  String get levelsLoadWarning => 'Could not load the levels. Try again later.';

  @override
  String get variantHexaFitTitle => 'Hexa Fit';

  @override
  String get variantHexaFitDescription =>
      'Rotate and fit pieces into the shape.';

  @override
  String get rotateLeftAction => 'Rotate left';

  @override
  String get rotateRightAction => 'Rotate right';

  @override
  String get rotateClockwiseTooltip => 'Rotate clockwise';

  @override
  String get rotateCounterClockwiseTooltip => 'Rotate counter-clockwise';

  @override
  String get rejectionHexaFitOutOfShape =>
      'That piece does not fit inside the shape.';

  @override
  String get rejectionHexaFitOverlap => 'That piece overlaps another piece.';

  @override
  String get hudTimeLabel => 'Time';

  @override
  String get hudMovesLabel => 'Moves';

  @override
  String get resultTimeTakenLabel => 'Time taken';

  @override
  String get resultMovesMadeLabel => 'Moves made';

  @override
  String get nextLevelAction => 'Next level';

  @override
  String get retryAction => 'Retry';

  @override
  String get levelsAction => 'Levels';

  @override
  String get allLevelsCompletedMessage => 'You completed every level!';

  @override
  String get nextLevelUnavailableMessage =>
      'The next level could not be loaded.';

  @override
  String levelStarsLabel(int stars, int maxStars) {
    return '$stars of $maxStars stars';
  }

  @override
  String hudRemainingStarsLabel(int stars, int maxStars) {
    return '$stars of $maxStars stars remaining';
  }

  @override
  String get titleEyebrow => 'The hexagonal puzzle collection';

  @override
  String get titleHeadline => 'HEXA';

  @override
  String get titleSubheadline => 'SUITE';

  @override
  String get titlePlayAction => 'Play game';

  @override
  String get titleFooterTagline => 'Your next puzzle starts here';

  @override
  String get signInTitle => 'Sign in';

  @override
  String get signInSubtitle =>
      'Sign in to back up and unify your progress across devices.';

  @override
  String get identifierLabel => 'Email or username';

  @override
  String get identifierHint => 'you@example.com or PlayerOne';

  @override
  String get passwordLabel => 'Password';

  @override
  String get showPasswordTooltip => 'Show password';

  @override
  String get hidePasswordTooltip => 'Hide password';

  @override
  String get signInAction => 'Sign in';

  @override
  String get continueAsGuestAction => 'Continue as Guest';

  @override
  String get noAccountPrompt => 'Don\'t have an account?';

  @override
  String get createAccountAction => 'Create account';

  @override
  String get validationIdentifierRequired => 'Enter your email or username.';

  @override
  String get validationPasswordRequired => 'Enter your password.';

  @override
  String get authLoginValidationError =>
      'Check your email, username, and password and try again.';

  @override
  String get authInvalidCredentialsError =>
      'Invalid credentials. Check your email, username, or password and try again.';

  @override
  String get authNetworkUnavailableMessage =>
      'Could not reach the server. You can continue playing as Guest without losing local progress.';

  @override
  String get authUnexpectedError =>
      'Could not sign in right now. Please try again.';

  @override
  String get authBackTooltip => 'Back';

  @override
  String get settingsAccountTitle => 'Account';

  @override
  String get settingsAccountGuestTitle => 'Playing as Guest';

  @override
  String get settingsAccountGuestDescription =>
      'Sign in to link your progress to your account.';

  @override
  String get homeIdentitySignInTooltip => 'Sign in';

  @override
  String get homeIdentityAccountTooltip => 'Account settings';

  @override
  String get createAccountTitle => 'Create account';

  @override
  String get createAccountSubtitle =>
      'Create an account to back up your progress and play across devices.';

  @override
  String get usernameLabel => 'Username';

  @override
  String get usernameHint => 'PlayerOne';

  @override
  String get emailLabel => 'Email';

  @override
  String get emailHint => 'you@example.com';

  @override
  String get passwordRegisterHelper => 'At least 8 characters';

  @override
  String get alreadyHaveAccountPrompt => 'Already have an account?';

  @override
  String get validationUsernameRequired => 'Enter a username.';

  @override
  String get validationEmailRequired => 'Enter your email address.';

  @override
  String get validationEmailInvalid => 'Enter a valid email address.';

  @override
  String get validationPasswordTooShort =>
      'Password must be at least 8 characters.';

  @override
  String get authDuplicateEmailError =>
      'That email address is already registered. Try another email or sign in.';

  @override
  String get authDuplicateUsernameError =>
      'That username is already taken. Choose a different username.';

  @override
  String get authDuplicateAccountError =>
      'An account with that email or username already exists.';

  @override
  String get authRegisterValidationError =>
      'Check your username, email, and password and try again.';

  @override
  String get authRegisterUnexpectedError =>
      'Could not create your account right now. Please try again.';

  @override
  String registerSuccessMessage(String username) {
    return 'Account created! Welcome, $username.';
  }

  @override
  String get sessionExpiredTitle => 'Session expired';

  @override
  String get sessionExpiredMessage =>
      'Your session expired. Your local progress is safe — sign in again to keep syncing.';

  @override
  String get dismissAction => 'Dismiss';

  @override
  String get syncNowAction => 'Sync now';

  @override
  String get syncStatusSynced => 'Cloud progress synced';

  @override
  String get syncStatusSyncing => 'Syncing progress...';

  @override
  String get syncStatusPending => 'Unsynced progress pending';

  @override
  String get syncStatusOfflinePending => 'Offline — unsynced progress pending';

  @override
  String get syncStatusOffline => 'Offline — could not reach server';

  @override
  String get syncStatusNotSynced => 'Ready to sync';

  @override
  String get signOutAction => 'Sign out';

  @override
  String get signOutUnsyncedTitle => 'Unsynced progress';

  @override
  String get signOutUnsyncedMessage =>
      'You have unsynced progress that could not be uploaded while offline. Sign out anyway? Your account\'s local progress will stay on this device until you sign back in.';

  @override
  String get cancelAction => 'Cancel';

  @override
  String get signOutAnywayAction => 'Sign out anyway';

  @override
  String get leaderboardTitle => 'Leaderboard';

  @override
  String get leaderboardEmptyMessage => 'Nobody is ranked yet. Be the first!';

  @override
  String get leaderboardErrorMessage =>
      'Couldn\'t load the leaderboard. Check your connection.';

  @override
  String leaderboardRank(int rank) {
    return '#$rank';
  }

  @override
  String get leaderboardYouBadge => 'You';

  @override
  String get leaderboardGuestCallToAction => 'Log in to appear in the ranking';

  @override
  String get leaderboardStaleNotice => 'Data not up to date';

  @override
  String get leaderboardHeading => 'The standings.';

  @override
  String get leaderboardSubtitle => 'See how you compare across games.';

  @override
  String get leaderboardGameVariantLabel => 'Game variant';

  @override
  String get leaderboardRankingsHeading => 'Rankings';

  @override
  String get leaderboardScoreColumn => 'Score';

  @override
  String get leaderboardLeaderTag => 'Leader';

  @override
  String get leaderboardYourPositionTag => 'Your position';

  @override
  String get leaderboardYourStandingTitle => 'Your standing';

  @override
  String leaderboardPointsBehindLeader(int points) {
    String _temp0 = intl.Intl.pluralLogic(
      points,
      locale: localeName,
      other: '$points points behind the leader',
      one: '1 point behind the leader',
    );
    return '$_temp0';
  }

  @override
  String get leaderboardTiedWithLeader => 'Tied with the leader';

  @override
  String get leaderboardLeadingStandings => 'You\'re leading the standings!';
}
