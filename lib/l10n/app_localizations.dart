// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
  ];

  /// Application title shown in the app bar and window title.
  ///
  /// In en, this message translates to:
  /// **'Hexa Suite'**
  String get appTitle;

  /// Uppercase role caption shown above or beside the player name on the Home screen.
  ///
  /// In en, this message translates to:
  /// **'PLAYER'**
  String get playerRoleLabel;

  /// Default player display name on the Home screen when playing as a guest.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get guestNameLabel;

  /// Connectivity status pill label when the app is offline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get statusOffline;

  /// Connectivity status pill label when the app is online and synced.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get statusOnline;

  /// Subtle centered footer tagline displayed at the bottom of the Home screen.
  ///
  /// In en, this message translates to:
  /// **'Three ways to play.'**
  String get homeFooterTagline;

  /// Non-blocking warning shown on Home when local progress fails to read.
  ///
  /// In en, this message translates to:
  /// **'Could not load saved progress. You can still play normally.'**
  String get progressLoadWarning;

  /// Shown on a variant card when the player has no recorded progress yet.
  ///
  /// In en, this message translates to:
  /// **'No record yet'**
  String get noRecord;

  /// Shown on a variant card when the player has a recorded high score.
  ///
  /// In en, this message translates to:
  /// **'Best score: {score}'**
  String bestScoreLabel(int score);

  /// Label for an endless game mode.
  ///
  /// In en, this message translates to:
  /// **'Endless'**
  String get modeEndless;

  /// Label for a level-based game mode.
  ///
  /// In en, this message translates to:
  /// **'Levels'**
  String get modeLevels;

  /// Action label inviting the player to start a variant.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get playAction;

  /// Display title for the Hexa Lines variant.
  ///
  /// In en, this message translates to:
  /// **'Hexa Lines'**
  String get variantHexaLinesTitle;

  /// Short one-line description for the Hexa Lines variant.
  ///
  /// In en, this message translates to:
  /// **'Complete hex lines across three axes.'**
  String get variantHexaLinesDescription;

  /// Display title for the Hexa Merge variant.
  ///
  /// In en, this message translates to:
  /// **'Hexa Merge'**
  String get variantHexaMergeTitle;

  /// Short one-line description for the Hexa Merge variant.
  ///
  /// In en, this message translates to:
  /// **'Slide and merge tiles to reach 2048.'**
  String get variantHexaMergeDescription;

  /// Message shown if the variant registry has no registered variants.
  ///
  /// In en, this message translates to:
  /// **'No game variants are currently available.'**
  String get emptyVariantsMessage;

  /// Label for the current session score in the game HUD.
  ///
  /// In en, this message translates to:
  /// **'Score'**
  String get scoreLabel;

  /// Label for the player's best score in the game HUD.
  ///
  /// In en, this message translates to:
  /// **'Best'**
  String get bestLabel;

  /// Label above the 3-slot piece tray.
  ///
  /// In en, this message translates to:
  /// **'Pieces'**
  String get trayLabel;

  /// Tooltip for the back navigation button on the Game screen.
  ///
  /// In en, this message translates to:
  /// **'Back to Home'**
  String get backToHomeTooltip;

  /// Tooltip for the generic undo button on the Game screen when supported by the active variant.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undoTooltip;

  /// Tooltip for the generic redo button on the Game screen when supported by the active variant.
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get redoTooltip;

  /// Tooltip for the pause button on the Game screen, shown during active play.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pauseTooltip;

  /// Visible label on the rounded Pause pill button in the shared game action bar.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pauseAction;

  /// Title of the pause menu that covers the board while the game is paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get pausedTitle;

  /// Pause menu button that resumes play.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resumeAction;

  /// Pause menu button that leaves the game like the back action.
  ///
  /// In en, this message translates to:
  /// **'Exit'**
  String get exitAction;

  /// Fallback message shown if a variant has no registered UI adapter.
  ///
  /// In en, this message translates to:
  /// **'This game variant is not available yet.'**
  String get variantUnavailableMessage;

  /// Accessibility label displaying the consecutive line-clear streak multiplier.
  ///
  /// In en, this message translates to:
  /// **'Streak x{count}'**
  String streakLabel(int count);

  /// Short caption above the Hexa Lines streak multiplier in the game HUD.
  ///
  /// In en, this message translates to:
  /// **'Streak'**
  String get hudStreakLabel;

  /// Formatted multiplier value displayed in the Hexa Lines streak HUD column.
  ///
  /// In en, this message translates to:
  /// **'×{count}'**
  String hudStreakMultiplier(int count);

  /// Accessibility label displaying the Hexa Merge target tile value.
  ///
  /// In en, this message translates to:
  /// **'Target: {value}'**
  String targetTileLabel(int value);

  /// Short caption above the Hexa Merge target tile value in the game HUD.
  ///
  /// In en, this message translates to:
  /// **'Target'**
  String get hudTargetLabel;

  /// Accessibility label displaying the live highest tile on the Hexa Merge board during continued play.
  ///
  /// In en, this message translates to:
  /// **'Highest tile: {value}'**
  String highestTileLabel(int value);

  /// Short caption above the live highest tile value in the Hexa Merge HUD during continued play.
  ///
  /// In en, this message translates to:
  /// **'Highest'**
  String get hudHighestTileLabel;

  /// Variant-neutral localized fallback message shown when a move is rejected by game rules.
  ///
  /// In en, this message translates to:
  /// **'That move is not valid.'**
  String get rejectionInvalidMove;

  /// Hexa Lines localized message shown when a piece placement is rejected by game rules.
  ///
  /// In en, this message translates to:
  /// **'That piece cannot be placed there.'**
  String get rejectionHexaLinesInvalidMove;

  /// Hexa Merge localized message shown when a slide direction moves or merges no tiles.
  ///
  /// In en, this message translates to:
  /// **'No tiles can slide in that direction.'**
  String get rejectionHexaMergeBlockedSlide;

  /// Localized rejection message when attempting a move after game over or victory.
  ///
  /// In en, this message translates to:
  /// **'The game has ended. No more moves can be made.'**
  String get rejectionGameOver;

  /// Localized rejection message when attempting a move while resolving.
  ///
  /// In en, this message translates to:
  /// **'Please wait for the current move to finish.'**
  String get rejectionResolving;

  /// Generic localized error message shown when an unexpected exception occurs during turn execution.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong while applying your move. Please try again.'**
  String get unexpectedTurnError;

  /// Non-blocking warning shown on the Game screen when saving terminal progress fails.
  ///
  /// In en, this message translates to:
  /// **'Could not save your progress. Your final score is shown below.'**
  String get progressSaveWarning;

  /// Headline displayed in the terminal overlay when the player loses.
  ///
  /// In en, this message translates to:
  /// **'Game Over'**
  String get gameOverTitle;

  /// Headline displayed in the terminal overlay when the player wins.
  ///
  /// In en, this message translates to:
  /// **'Victory!'**
  String get victoryTitle;

  /// Badge displayed in the terminal overlay when the player beats their prior best score.
  ///
  /// In en, this message translates to:
  /// **'New Record!'**
  String get newRecordBadge;

  /// Label for the final score shown in the terminal game overlay.
  ///
  /// In en, this message translates to:
  /// **'Final Score'**
  String get finalScoreLabel;

  /// Label for the player's best score shown in the terminal game overlay.
  ///
  /// In en, this message translates to:
  /// **'Best Score'**
  String get bestScoreTitle;

  /// Primary button label in the terminal overlay to start a fresh game session.
  ///
  /// In en, this message translates to:
  /// **'Play Again'**
  String get playAgainAction;

  /// Primary button label on a continuable victory overlay to enter continued play.
  ///
  /// In en, this message translates to:
  /// **'Keep going'**
  String get keepGoingAction;

  /// Secondary button label in the terminal overlay to return to the Home screen.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get homeAction;

  /// Dialog title asking whether to continue a saved session or start a new game.
  ///
  /// In en, this message translates to:
  /// **'Resume game?'**
  String get resumeSessionTitle;

  /// Dialog message explaining the Continue vs. New Game choice.
  ///
  /// In en, this message translates to:
  /// **'You have an unfinished game. Continue where you left off or start a new game?'**
  String get resumeSessionMessage;

  /// Primary action button to resume a saved game session.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueAction;

  /// Secondary action button to discard the saved session and start fresh.
  ///
  /// In en, this message translates to:
  /// **'New Game'**
  String get newGameAction;

  /// Non-blocking warning shown on the Game screen when auto-saving a mid-session checkpoint fails.
  ///
  /// In en, this message translates to:
  /// **'Could not save your current game. You can keep playing normally.'**
  String get sessionSaveWarning;

  /// Header and semantic group label for the Hexa Merge 6-direction control pad.
  ///
  /// In en, this message translates to:
  /// **'Slide'**
  String get slidePadLabel;

  /// Tooltip and accessibility label for sliding Hexa Merge tiles east.
  ///
  /// In en, this message translates to:
  /// **'Slide east'**
  String get slideDirectionEast;

  /// Tooltip and accessibility label for sliding Hexa Merge tiles southeast.
  ///
  /// In en, this message translates to:
  /// **'Slide southeast'**
  String get slideDirectionSouthEast;

  /// Tooltip and accessibility label for sliding Hexa Merge tiles southwest.
  ///
  /// In en, this message translates to:
  /// **'Slide southwest'**
  String get slideDirectionSouthWest;

  /// Tooltip and accessibility label for sliding Hexa Merge tiles west.
  ///
  /// In en, this message translates to:
  /// **'Slide west'**
  String get slideDirectionWest;

  /// Tooltip and accessibility label for sliding Hexa Merge tiles northwest.
  ///
  /// In en, this message translates to:
  /// **'Slide northwest'**
  String get slideDirectionNorthWest;

  /// Tooltip and accessibility label for sliding Hexa Merge tiles northeast.
  ///
  /// In en, this message translates to:
  /// **'Slide northeast'**
  String get slideDirectionNorthEast;

  /// Title of the shared Settings screen and tooltip for Settings navigation buttons.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// Tooltip for the back navigation button on the Settings screen.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get settingsBackTooltip;

  /// Section title for theme appearance preferences in Settings.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearanceTitle;

  /// Label describing the theme selector in Settings.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsThemeLabel;

  /// Option label for following the system theme.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// Option label for the light theme.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// Option label for the dark theme.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// Section title for language preferences in Settings.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguageTitle;

  /// Label describing the language selector in Settings.
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get settingsLanguageLabel;

  /// Option label for following the device system language.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get languageSystem;

  /// Option label for English localization.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// Option label for Spanish localization.
  ///
  /// In en, this message translates to:
  /// **'Español'**
  String get languageSpanish;

  /// Non-blocking warning shown in Settings when saving preferences to local storage fails.
  ///
  /// In en, this message translates to:
  /// **'Could not save your preferences. Changes still apply for this session.'**
  String get settingsSaveWarning;

  /// Section title for audio preferences in Settings.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get settingsAudioTitle;

  /// Label for the sound effects mute toggle in Settings.
  ///
  /// In en, this message translates to:
  /// **'Sound effects'**
  String get settingsSfxLabel;

  /// Label for the sound effects volume slider in Settings.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get settingsSfxVolumeLabel;

  /// Level catalog progress: completed levels and earned stars out of the total.
  ///
  /// In en, this message translates to:
  /// **'Levels {completed}/{total} · ★ {stars}/{maxStars}'**
  String levelProgressLabel(int completed, int total, int stars, int maxStars);

  /// Display name of a level in the level list.
  ///
  /// In en, this message translates to:
  /// **'Level {number}'**
  String levelNumberLabel(int number);

  /// Shown when the player taps a locked level.
  ///
  /// In en, this message translates to:
  /// **'Complete level {number} first'**
  String levelLockedMessage(int number);

  /// Shown when a selected level cannot be loaded.
  ///
  /// In en, this message translates to:
  /// **'This level could not be loaded.'**
  String get levelUnavailableMessage;

  /// Accessibility label for a locked level.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get levelStatusLocked;

  /// Accessibility label for an available level.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get levelStatusAvailable;

  /// Accessibility label for a completed level.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get levelStatusCompleted;

  /// Shown when a level-based variant has no valid levels.
  ///
  /// In en, this message translates to:
  /// **'No levels are available yet.'**
  String get emptyLevelsMessage;

  /// Shown on the level list when the level catalog cannot be read.
  ///
  /// In en, this message translates to:
  /// **'Could not load the levels. Try again later.'**
  String get levelsLoadWarning;

  /// Display title for the Hexa Fit variant.
  ///
  /// In en, this message translates to:
  /// **'Hexa Fit'**
  String get variantHexaFitTitle;

  /// Short one-line description for the Hexa Fit variant.
  ///
  /// In en, this message translates to:
  /// **'Rotate and fit pieces into the shape.'**
  String get variantHexaFitDescription;

  /// Visible button label for rotating the selected Hexa Fit piece 60° counter-clockwise.
  ///
  /// In en, this message translates to:
  /// **'Rotate left'**
  String get rotateLeftAction;

  /// Visible button label for rotating the selected Hexa Fit piece 60° clockwise.
  ///
  /// In en, this message translates to:
  /// **'Rotate right'**
  String get rotateRightAction;

  /// Tooltip for the button rotating the selected Hexa Fit pool piece 60° clockwise.
  ///
  /// In en, this message translates to:
  /// **'Rotate clockwise'**
  String get rotateClockwiseTooltip;

  /// Tooltip for the button rotating the selected Hexa Fit pool piece 60° counter-clockwise.
  ///
  /// In en, this message translates to:
  /// **'Rotate counter-clockwise'**
  String get rotateCounterClockwiseTooltip;

  /// Rejection shown when a Hexa Fit piece is dropped partly outside the Shape.
  ///
  /// In en, this message translates to:
  /// **'That piece does not fit inside the shape.'**
  String get rejectionHexaFitOutOfShape;

  /// Rejection shown when a Hexa Fit piece is dropped over a placed piece.
  ///
  /// In en, this message translates to:
  /// **'That piece overlaps another piece.'**
  String get rejectionHexaFitOverlap;

  /// HUD and result label for elapsed play time against par time.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get hudTimeLabel;

  /// HUD and result label for the move count against par moves.
  ///
  /// In en, this message translates to:
  /// **'Moves'**
  String get hudMovesLabel;

  /// Caption above elapsed play time on the level result modal.
  ///
  /// In en, this message translates to:
  /// **'Time taken'**
  String get resultTimeTakenLabel;

  /// Caption above the move count on the level result modal.
  ///
  /// In en, this message translates to:
  /// **'Moves made'**
  String get resultMovesMadeLabel;

  /// Victory screen button starting the following level.
  ///
  /// In en, this message translates to:
  /// **'Next level'**
  String get nextLevelAction;

  /// Victory screen button restarting the same level from a clean state.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retryAction;

  /// Victory screen button returning to the level list.
  ///
  /// In en, this message translates to:
  /// **'Levels'**
  String get levelsAction;

  /// Shown on the victory screen of the last level instead of the Next level button.
  ///
  /// In en, this message translates to:
  /// **'You completed every level!'**
  String get allLevelsCompletedMessage;

  /// Shown on the level list when the next level fails to load from the victory screen.
  ///
  /// In en, this message translates to:
  /// **'The next level could not be loaded.'**
  String get nextLevelUnavailableMessage;

  /// Accessibility label for the stars earned on the victory screen.
  ///
  /// In en, this message translates to:
  /// **'{stars} of {maxStars} stars'**
  String levelStarsLabel(int stars, int maxStars);

  /// Accessibility summary for the live dynamic stars indicator in the level HUD.
  ///
  /// In en, this message translates to:
  /// **'{stars} of {maxStars} stars remaining'**
  String hudRemainingStarsLabel(int stars, int maxStars);

  /// Small uppercase eyebrow tagline shown at the top of the app title screen.
  ///
  /// In en, this message translates to:
  /// **'The hexagonal puzzle collection'**
  String get titleEyebrow;

  /// Primary large wordmark line shown on the app title screen.
  ///
  /// In en, this message translates to:
  /// **'HEXA'**
  String get titleHeadline;

  /// Secondary tracked-out wordmark line shown below the title headline on the app title screen.
  ///
  /// In en, this message translates to:
  /// **'SUITE'**
  String get titleSubheadline;

  /// Primary call-to-action button label on the app title screen.
  ///
  /// In en, this message translates to:
  /// **'Play game'**
  String get titlePlayAction;

  /// Subtle caption shown below the Play button on the app title screen.
  ///
  /// In en, this message translates to:
  /// **'Your next puzzle starts here'**
  String get titleFooterTagline;

  /// Screen title for the Sign In screen.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInTitle;

  /// Introductory subtitle shown above the Sign In form.
  ///
  /// In en, this message translates to:
  /// **'Sign in to back up and unify your progress across devices.'**
  String get signInSubtitle;

  /// Input field label for email address or username on Sign In.
  ///
  /// In en, this message translates to:
  /// **'Email or username'**
  String get identifierLabel;

  /// Placeholder hint for the email or username field on Sign In.
  ///
  /// In en, this message translates to:
  /// **'you@example.com or PlayerOne'**
  String get identifierHint;

  /// Input field label for the account password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordLabel;

  /// Tooltip for revealing masked password text.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPasswordTooltip;

  /// Tooltip for masking visible password text.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePasswordTooltip;

  /// Primary button label to submit Sign In or open Sign In from Settings.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInAction;

  /// Secondary button label allowing players to exit authentication and play offline as Guest.
  ///
  /// In en, this message translates to:
  /// **'Continue as Guest'**
  String get continueAsGuestAction;

  /// Prompt shown next to the Create Account link on the Sign In screen.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account?'**
  String get noAccountPrompt;

  /// Button label navigating from Sign In to account registration.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccountAction;

  /// Validation error shown when the Sign In identifier field is empty.
  ///
  /// In en, this message translates to:
  /// **'Enter your email or username.'**
  String get validationIdentifierRequired;

  /// Validation error shown when the password field is empty.
  ///
  /// In en, this message translates to:
  /// **'Enter your password.'**
  String get validationPasswordRequired;

  /// Validation error shown when the backend rejects a Sign In request with HTTP 400 or 422.
  ///
  /// In en, this message translates to:
  /// **'Check your email, username, and password and try again.'**
  String get authLoginValidationError;

  /// Generic localized error shown on HTTP 401 without revealing whether the identifier exists.
  ///
  /// In en, this message translates to:
  /// **'Invalid credentials. Check your email, username, or password and try again.'**
  String get authInvalidCredentialsError;

  /// Non-blocking connectivity notice shown when signing in while offline or when the backend is unavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the server. You can continue playing as Guest without losing local progress.'**
  String get authNetworkUnavailableMessage;

  /// Generic fallback error message for unexpected authentication failures.
  ///
  /// In en, this message translates to:
  /// **'Could not sign in right now. Please try again.'**
  String get authUnexpectedError;

  /// Tooltip for the back navigation button on authentication screens.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get authBackTooltip;

  /// Section title for the Account card in Settings.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsAccountTitle;

  /// Headline shown in the Settings Account card when not signed in.
  ///
  /// In en, this message translates to:
  /// **'Playing as Guest'**
  String get settingsAccountGuestTitle;

  /// Helper description in the Settings Account card when playing as Guest.
  ///
  /// In en, this message translates to:
  /// **'Sign in to link your progress to your account.'**
  String get settingsAccountGuestDescription;

  /// Accessibility tooltip for tapping Home's player identity block while playing as Guest.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get homeIdentitySignInTooltip;

  /// Accessibility tooltip for tapping Home's player identity block while signed in.
  ///
  /// In en, this message translates to:
  /// **'Account settings'**
  String get homeIdentityAccountTooltip;

  /// Screen title for the Create Account registration screen.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccountTitle;

  /// Introductory subtitle shown above the Create Account registration form.
  ///
  /// In en, this message translates to:
  /// **'Create an account to back up your progress and play across devices.'**
  String get createAccountSubtitle;

  /// Input field label for the player's public username on Create Account.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get usernameLabel;

  /// Placeholder hint for the username field on Create Account.
  ///
  /// In en, this message translates to:
  /// **'PlayerOne'**
  String get usernameHint;

  /// Input field label for the player's email address on Create Account.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get emailLabel;

  /// Placeholder hint for the email field on Create Account.
  ///
  /// In en, this message translates to:
  /// **'you@example.com'**
  String get emailHint;

  /// Helper hint explaining the minimum password length on Create Account.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters'**
  String get passwordRegisterHelper;

  /// Prompt shown next to the Sign In link on the Create Account screen.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get alreadyHaveAccountPrompt;

  /// Validation error shown when the username field is empty on Create Account.
  ///
  /// In en, this message translates to:
  /// **'Enter a username.'**
  String get validationUsernameRequired;

  /// Validation error shown when the email field is empty on Create Account.
  ///
  /// In en, this message translates to:
  /// **'Enter your email address.'**
  String get validationEmailRequired;

  /// Validation error shown when the email field does not match a valid email format.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get validationEmailInvalid;

  /// Validation error shown when the registration password is shorter than 8 characters.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters.'**
  String get validationPasswordTooShort;

  /// Localized conflict message shown on HTTP 409 when the email is already registered.
  ///
  /// In en, this message translates to:
  /// **'That email address is already registered. Try another email or sign in.'**
  String get authDuplicateEmailError;

  /// Localized conflict message shown on HTTP 409 when the username is already taken.
  ///
  /// In en, this message translates to:
  /// **'That username is already taken. Choose a different username.'**
  String get authDuplicateUsernameError;

  /// Localized conflict message shown on HTTP 409 when the server does not specify which field conflicted.
  ///
  /// In en, this message translates to:
  /// **'An account with that email or username already exists.'**
  String get authDuplicateAccountError;

  /// Localized validation notice shown when the server rejects registration input with HTTP 400.
  ///
  /// In en, this message translates to:
  /// **'Check your username, email, and password and try again.'**
  String get authRegisterValidationError;

  /// Generic fallback error message for unexpected account registration failures.
  ///
  /// In en, this message translates to:
  /// **'Could not create your account right now. Please try again.'**
  String get authRegisterUnexpectedError;

  /// Confirmation message shown after successfully creating a new account.
  ///
  /// In en, this message translates to:
  /// **'Account created! Welcome, {username}.'**
  String registerSuccessMessage(String username);

  /// Heading of the prompt shown when the user's authentication session expires.
  ///
  /// In en, this message translates to:
  /// **'Session expired'**
  String get sessionExpiredTitle;

  /// Body message of the session-expired prompt explaining local progress is preserved.
  ///
  /// In en, this message translates to:
  /// **'Your session expired. Your local progress is safe — sign in again to keep syncing.'**
  String get sessionExpiredMessage;

  /// Button label dismissing a non-blocking notification banner.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get dismissAction;

  /// Button label triggering manual cloud progress synchronization in Settings.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNowAction;

  /// Settings status label shown when progress is up to date with the cloud.
  ///
  /// In en, this message translates to:
  /// **'Cloud progress synced'**
  String get syncStatusSynced;

  /// Settings status label shown while cloud progress synchronization is running.
  ///
  /// In en, this message translates to:
  /// **'Syncing progress...'**
  String get syncStatusSyncing;

  /// Settings status label shown when local progress changes are waiting to sync.
  ///
  /// In en, this message translates to:
  /// **'Unsynced progress pending'**
  String get syncStatusPending;

  /// Settings status label shown when sync failed offline and local changes remain pending.
  ///
  /// In en, this message translates to:
  /// **'Offline — unsynced progress pending'**
  String get syncStatusOfflinePending;

  /// Settings status label shown when the last sync attempt could not reach the backend.
  ///
  /// In en, this message translates to:
  /// **'Offline — could not reach server'**
  String get syncStatusOffline;

  /// Settings status label shown for a signed-in account before its first sync in this session.
  ///
  /// In en, this message translates to:
  /// **'Ready to sync'**
  String get syncStatusNotSynced;

  /// Button label signing out the active account from the Settings Account card.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOutAction;

  /// Dialog title warning that unsynced progress could not be uploaded before signing out offline.
  ///
  /// In en, this message translates to:
  /// **'Unsynced progress'**
  String get signOutUnsyncedTitle;

  /// Dialog message asking the player to confirm offline sign-out when unsynced progress remains.
  ///
  /// In en, this message translates to:
  /// **'You have unsynced progress that could not be uploaded while offline. Sign out anyway? Your account\'s local progress will stay on this device until you sign back in.'**
  String get signOutUnsyncedMessage;

  /// Secondary dialog button label canceling an action.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelAction;

  /// Primary dialog button label confirming offline sign-out despite unsynced progress.
  ///
  /// In en, this message translates to:
  /// **'Sign out anyway'**
  String get signOutAnywayAction;

  /// Title of the Leaderboard screen and tooltip of the trophy button on the Home screen.
  ///
  /// In en, this message translates to:
  /// **'Leaderboard'**
  String get leaderboardTitle;

  /// Empty state shown when a Leaderboard has no ranked players (UC-017 A1).
  ///
  /// In en, this message translates to:
  /// **'Nobody is ranked yet. Be the first!'**
  String get leaderboardEmptyMessage;

  /// Error state shown when the Leaderboard cannot be fetched and nothing is cached (UC-017 E2).
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the leaderboard. Check your connection.'**
  String get leaderboardErrorMessage;

  /// Rank position of a Leaderboard Entry.
  ///
  /// In en, this message translates to:
  /// **'#{rank}'**
  String leaderboardRank(int rank);

  /// Badge on the signed-in player's own Leaderboard row (Player Standing).
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get leaderboardYouBadge;

  /// Guest banner on the Leaderboard that opens the login screen.
  ///
  /// In en, this message translates to:
  /// **'Log in to appear in the ranking'**
  String get leaderboardGuestCallToAction;

  /// Notice above a cached Leaderboard shown because the server could not be reached.
  ///
  /// In en, this message translates to:
  /// **'Data not up to date'**
  String get leaderboardStaleNotice;

  /// Primary editorial headline at the top of the Leaderboard screen.
  ///
  /// In en, this message translates to:
  /// **'The standings.'**
  String get leaderboardHeading;

  /// Subtitle beneath the Leaderboard screen headline.
  ///
  /// In en, this message translates to:
  /// **'See how you compare across games.'**
  String get leaderboardSubtitle;

  /// Section caption above the game variant selector on the Leaderboard screen.
  ///
  /// In en, this message translates to:
  /// **'Game variant'**
  String get leaderboardGameVariantLabel;

  /// Section title above the ranked entries list on the Leaderboard screen.
  ///
  /// In en, this message translates to:
  /// **'Rankings'**
  String get leaderboardRankingsHeading;

  /// Right-aligned column label for scores on the Leaderboard screen.
  ///
  /// In en, this message translates to:
  /// **'Score'**
  String get leaderboardScoreColumn;

  /// Caption below the #1 player's username on the Leaderboard screen.
  ///
  /// In en, this message translates to:
  /// **'Leader'**
  String get leaderboardLeaderTag;

  /// Caption below the signed-in player's own username on the Leaderboard screen.
  ///
  /// In en, this message translates to:
  /// **'Your position'**
  String get leaderboardYourPositionTag;

  /// Title of the standing comparison summary below the Leaderboard list.
  ///
  /// In en, this message translates to:
  /// **'Your standing'**
  String get leaderboardYourStandingTitle;

  /// Comparison message showing how many points the signed-in player trails the #1 player.
  ///
  /// In en, this message translates to:
  /// **'{points, plural, =1{1 point behind the leader} other{{points} points behind the leader}}'**
  String leaderboardPointsBehindLeader(int points);

  /// Comparison message shown when a non-#1 player has the same score as the #1 player.
  ///
  /// In en, this message translates to:
  /// **'Tied with the leader'**
  String get leaderboardTiedWithLeader;

  /// Custom standing message shown when the signed-in player holds 1st place.
  ///
  /// In en, this message translates to:
  /// **'You\'re leading the standings!'**
  String get leaderboardLeadingStandings;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
