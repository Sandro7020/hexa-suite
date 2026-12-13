import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/app.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/persistence/in_memory_downloaded_level_store.dart';
import 'package:hexa/infrastructure/persistence/in_memory_leaderboard_cache_repository.dart';
import 'package:hexa/infrastructure/persistence/in_memory_progress_repository.dart';
import 'package:hexa/infrastructure/persistence/in_memory_saved_session_repository.dart';
import 'package:material_ui/material_ui.dart';

import '../fakes/fake_audio_service.dart';
import '../fakes/fake_auth_session_repository.dart';
import '../fakes/fake_connectivity_monitor.dart';
import '../fakes/fake_preferences_repository.dart';
import '../fakes/fake_progress_repository.dart';
import '../fakes/in_memory_level_document_source.dart';

/// Thin Widget Robot for driving and asserting the Home screen (`ADR-0004`).
final class HomeRobot {
  final WidgetTester tester;

  const HomeRobot(this.tester);

  Future<void> pumpApp({
    FakeProgressRepository? progressRepository,
    IProfileProgressStore? profileProgressStore,
    IAuthSessionRepository? authSessionRepository,
    IAuthApiClient? authApiClient,
    IProgressSyncApiClient? progressSyncApiClient,
    ILevelCatalogApiClient? levelCatalogApiClient,
    IConnectivityMonitor? connectivityMonitor,
    ISavedSessionRepository? savedSessionRepository,
    Map<String, Map<String, SavedSession<Object?>>>?
    initialSavedSessionsByProfile,
    IPreferencesRepository? preferencesRepository,
    IAudioService? audioService,
    GameVariantRegistry? registry,
    String? levelDocument,
    Object? levelDocumentError,
    ILevelCatalogRepository Function(ILevelCatalogRepository bundled)?
    wrapLevelCatalog,
    IClock? clock,
    Locale? locale,
    ThemeMode? themeMode,
    bool settle = true,
    bool skipTitleScreen = true,
    List<Override> extraOverrides = const <Override>[],
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          if (skipTitleScreen)
            titleScreenDismissedProvider.overrideWith(
              () => TitleScreenDismissedNotifier(initialValue: true),
            ),
          authSessionRepositoryProvider.overrideWithValue(
            authSessionRepository ?? FakeAuthSessionRepository(),
          ),
          if (authApiClient != null)
            authApiClientProvider.overrideWithValue(authApiClient),
          if (progressSyncApiClient != null)
            progressSyncApiClientProvider.overrideWithValue(
              progressSyncApiClient,
            ),
          if (levelCatalogApiClient != null)
            levelCatalogApiClientProvider.overrideWithValue(
              levelCatalogApiClient,
            ),
          if (connectivityMonitor != null)
            connectivityMonitorProvider.overrideWithValue(connectivityMonitor)
          else
            connectivityMonitorProvider.overrideWith((ref) {
              final monitor = FakeConnectivityMonitor();
              ref.onDispose(monitor.dispose);
              return monitor;
            }),
          profileProgressStoreProvider.overrideWithValue(
            profileProgressStore ?? InMemoryProgressRepository(),
          ),
          if (progressRepository != null)
            progressRepositoryProvider.overrideWithValue(progressRepository),
          if (savedSessionRepository != null)
            savedSessionRepositoryProvider.overrideWithValue(
              savedSessionRepository,
            )
          else
            savedSessionRepositoryProvider.overrideWith(
              (ref) => InMemorySavedSessionRepository(
                initialByProfile: initialSavedSessionsByProfile,
                activeProfileId: () =>
                    ref.read(authControllerProvider).activeProfileId,
              ),
            ),
          downloadedLevelStoreProvider.overrideWith(
            (ref) => InMemoryDownloadedLevelStore(),
          ),
          leaderboardCacheRepositoryProvider.overrideWith(
            (ref) => InMemoryLeaderboardCacheRepository(),
          ),
          preferencesRepositoryProvider.overrideWithValue(
            preferencesRepository ?? FakePreferencesRepository(),
          ),
          audioServiceProvider.overrideWithValue(
            audioService ?? FakeAudioService(),
          ),
          if (registry != null)
            gameVariantRegistryProvider.overrideWithValue(registry),
          if (levelDocument != null)
            levelDocumentSourceProvider.overrideWithValue(
              InMemoryLevelDocumentSource(
                levelDocument,
                readError: levelDocumentError,
              ),
            ),
          if (wrapLevelCatalog != null)
            levelCatalogRepositoryProvider.overrideWith(
              (ref) => wrapLevelCatalog(
                ref.watch(mergedLevelCatalogRepositoryProvider),
              ),
            ),
          if (clock != null) clockProvider.overrideWithValue(clock),
          ...extraOverrides,
        ],
        child: MainApp(locale: locale, themeMode: themeMode),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  Finder get playerIdentity => find.byKey(const Key('home_player_identity'));

  Finder get connectionStatusPill =>
      find.byKey(const Key('home_connection_status_pill'));

  Finder get homeFooter => find.byKey(const Key('home_footer'));

  Finder get settingsButton => find.byKey(const Key('home_settings_button'));

  Finder get warningBanner =>
      find.byKey(const Key('home_progress_warning_banner'));

  Finder get sessionExpiredBanner =>
      find.byKey(const Key('home_session_expired_banner'));

  Finder get sessionExpiredSignInButton =>
      find.byKey(const Key('home_session_expired_sign_in_button'));

  Finder get sessionExpiredDismissButton =>
      find.byKey(const Key('home_session_expired_dismiss_button'));

  Finder variantCard(String gameId) => find.byKey(Key('variant_card_$gameId'));

  Finder variantRecord(String gameId) =>
      find.byKey(Key('variant_record_$gameId'));

  Finder variantActionButton(String gameId) =>
      find.byKey(Key('variant_action_$gameId'));

  Finder variantIconContainer(String gameId) =>
      find.byKey(Key('variant_icon_$gameId'));

  Finder variantModePill(String gameId) =>
      find.byKey(Key('variant_mode_pill_$gameId'));

  Finder variantResumeBadge(String gameId) =>
      find.byKey(Key('variant_resume_badge_$gameId'));

  Finder get resumeDialog => find.byKey(const Key('resume_session_dialog'));

  Finder get continueButton => find.byKey(const Key('resume_continue_button'));

  Finder get newGameButton => find.byKey(const Key('resume_new_game_button'));

  Finder get levelList => find.byKey(const Key('level_list_screen'));

  Finder get levelListProgress => find.byKey(const Key('level_list_progress'));

  Finder levelTile(String levelId) => find.byKey(Key('level_tile_$levelId'));

  Finder levelStatus(String levelId, LevelStatus status) =>
      find.byKey(Key('level_status_${levelId}_${status.name}'));

  Finder levelStars(String levelId) => find.byKey(Key('level_stars_$levelId'));

  Future<void> tapSettings() async {
    await tester.tap(settingsButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapPlayerIdentity() async {
    await tester.tap(playerIdentity);
    await tester.pumpAndSettle();
  }

  Future<void> tapSessionExpiredSignIn() async {
    await tester.tap(sessionExpiredSignInButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapSessionExpiredDismiss() async {
    await tester.tap(sessionExpiredDismissButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapLevel(String levelId) async {
    await tester.tap(levelTile(levelId));
    await tester.pumpAndSettle();
  }

  Future<void> tapVariant(String gameId) async {
    final card = variantCard(gameId);
    if (card.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        card,
        150,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();
  }

  Future<void> tapContinue() async {
    await tester.tap(continueButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapNewGame() async {
    await tester.tap(newGameButton);
    await tester.pumpAndSettle();
  }
}
