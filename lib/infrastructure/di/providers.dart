import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_fit/hexa_fit.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/domain/variants/hexa_merge/hexa_merge.dart';

import '../audio/audioplayers_audio_service.dart';
import '../audio/sound_asset_registry.dart';
import '../levels/bundled_level_document_source.dart';
import '../logging/developer_logger.dart';
import '../network/api_config.dart';
import '../network/connectivity_plus_monitor.dart';
import '../network/http_auth_api_client.dart';
import '../network/http_leaderboard_api_client.dart';
import '../network/http_level_catalog_api_client.dart';
import '../network/http_progress_sync_api_client.dart';
import '../network/manual_connectivity_monitor.dart';
import '../network/unconfigured_auth_api_client.dart';
import '../network/unconfigured_leaderboard_api_client.dart';
import '../network/unconfigured_level_catalog_api_client.dart';
import '../network/unconfigured_progress_sync_api_client.dart';
import '../persistence/app_database.dart';
import '../persistence/in_memory_auth_session_repository.dart';
import '../persistence/in_memory_downloaded_level_store.dart';
import '../persistence/in_memory_leaderboard_cache_repository.dart';
import '../persistence/in_memory_preferences_repository.dart';
import '../persistence/in_memory_progress_repository.dart';
import '../persistence/in_memory_saved_session_repository.dart';
import '../persistence/sqlite_auth_session_repository.dart';
import '../persistence/sqlite_downloaded_level_store.dart';
import '../persistence/sqlite_leaderboard_cache_repository.dart';
import '../persistence/sqlite_preferences_repository.dart';
import '../persistence/sqlite_progress_repository.dart';
import '../persistence/sqlite_saved_session_repository.dart';
import '../random/system_seed_generator.dart';
import '../time/stopwatch_clock.dart';
import '../ui/game/hexa_fit_ui_adapter.dart';
import '../ui/game/hexa_lines_ui_adapter.dart';
import '../ui/game/hexa_merge_ui_adapter.dart';
import '../ui/game/variant_ui_registry.dart';

/// Source of the bundled level catalog document (`ADR-0011`). Override in
/// tests with an in-memory document.
final levelDocumentSourceProvider = Provider<ILevelDocumentSource>((ref) {
  return BundledLevelDocumentSource();
});

/// Level catalog loaded from the single per-`gameId` document (`ADR-0011`).
/// Loading starts eagerly so synchronous **Par** lookups are ready before a
/// level ends; a failed read is retried on the next catalog call.
final catalogLevelRepositoryProvider = Provider<CatalogLevelRepository>((ref) {
  final repository = CatalogLevelRepository(
    source: ref.watch(levelDocumentSourceProvider),
    mappers: const [HexaFitLevelMapper()],
  );
  repository.load().ignore();
  return repository;
});

/// Downloaded-level mappers, one per level-based variant whose **Level
/// Catalog** is synced from the backend (`ADR-0013`).
final downloadedLevelMappersProvider = Provider<List<IDownloadedLevelMapper>>((
  ref,
) {
  return const [HexaFitDownloadedLevelMapper()];
});

/// Local cache of **Downloaded Level**s for offline play (`RNF-15`,
/// `ADR-0013`). Uses SQLite on mobile/desktop and falls back to volatile
/// memory on Flutter Web (`ADR-0001`, `ADR-0009`). Override in tests.
final downloadedLevelStoreProvider = Provider<IDownloadedLevelStore>((ref) {
  if (kIsWeb) {
    return InMemoryDownloadedLevelStore();
  }
  return SqliteDownloadedLevelStore(database: ref.watch(appDatabaseProvider));
});

/// **Level Catalog**: **Bundled Level**s overlaid by cached **Downloaded
/// Level**s with the same **Level Number** (`ADR-0013`).
final mergedLevelCatalogRepositoryProvider =
    Provider<MergedLevelCatalogRepository>((ref) {
      return MergedLevelCatalogRepository(
        bundled: ref.watch(catalogLevelRepositoryProvider),
        store: ref.watch(downloadedLevelStoreProvider),
        mappers: ref.watch(downloadedLevelMappersProvider),
      );
    });

/// Generic level catalog port keyed by `gameId` (`ADR-0011`, `ADR-0013`).
final levelCatalogRepositoryProvider = Provider<ILevelCatalogRepository>((ref) {
  return ref.watch(mergedLevelCatalogRepositoryProvider);
});

/// Composition-root registry of enabled [IGameVariant] factories.
final gameVariantRegistryProvider = Provider<GameVariantRegistry>((ref) {
  final registry = GameVariantRegistry()
    ..register(HexaLinesFactory())
    ..register(HexaMergeFactory())
    ..register(
      HexaFitFactory(
        catalog: CatalogFitLevelCatalog(
          repository: ref.watch(mergedLevelCatalogRepositoryProvider),
        ),
      ),
    );
  return registry;
});

/// Shared lazy-initialized SQLite database lifecycle helper (`ADR-0009`).
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(() {
    unawaited(database.close());
  });
  return database;
});

/// Composition-root registry of [ISessionStateCodec]s keyed by `gameId`
/// (`ADR-0009`).
final sessionStateCodecRegistryProvider = Provider<SessionStateCodecRegistry>((
  ref,
) {
  return SessionStateCodecRegistry()
    ..register(const HexaLinesSessionStateCodec())
    ..register(const HexaMergeSessionStateCodec());
});

/// Root persistence port for the device's single active [AuthSession]
/// (`UC-015`, `ADR-0012`). Uses SQLite on mobile/desktop and falls back to
/// volatile memory on Flutter Web (`ADR-0001`). Override in tests.
final authSessionRepositoryProvider = Provider<IAuthSessionRepository>((ref) {
  if (kIsWeb) {
    return InMemoryAuthSessionRepository();
  }
  return SqliteAuthSessionRepository(database: ref.watch(appDatabaseProvider));
});

/// Compile-time backend base URL supplied via `--dart-define=API_BASE_URL`
/// (`ADR-0012`). Override in tests when exercising base-URL selection.
final apiBaseUrlProvider = Provider<String>((ref) => apiBaseUrl);

/// Shared helper wiring an HTTP API client when `API_BASE_URL` is a valid
/// HTTP(S) URL, or an explicit offline fallback when unset (`BR-G1`).
T _apiClientOrUnconfigured<T, THttp extends T>(
  Ref ref, {
  required T Function() unconfigured,
  required THttp Function(Uri baseUrl) http,
  required void Function(THttp client) close,
}) {
  final parsedBaseUrl = parseApiBaseUrl(ref.watch(apiBaseUrlProvider));
  if (parsedBaseUrl == null) {
    return unconfigured();
  }
  final client = http(parsedBaseUrl);
  ref.onDispose(() => close(client));
  return client;
}

/// Outbound authentication API port (`UC-013`, `ADR-0012`).
///
/// Activates [HttpAuthApiClient] when `API_BASE_URL` is a valid HTTP(S) URL;
/// otherwise falls back to [UnconfiguredAuthApiClient] so offline guest flows
/// work safely without touching the network (`BR-G1`).
final authApiClientProvider = Provider<IAuthApiClient>(
  (ref) => _apiClientOrUnconfigured<IAuthApiClient, HttpAuthApiClient>(
    ref,
    unconfigured: () => const UnconfiguredAuthApiClient(),
    http: (baseUrl) => HttpAuthApiClient(baseUrl: baseUrl),
    close: (client) => client.close(),
  ),
);

/// Outbound cloud **Progress** synchronization API port (`UC-016`, `RF-011`,
/// `ADR-0012`).
///
/// Activates [HttpProgressSyncApiClient] when `API_BASE_URL` is a valid
/// HTTP(S) URL; otherwise falls back to [UnconfiguredProgressSyncApiClient] so
/// offline play and pending-sync tracking stay safe (`BR-G1`).
final progressSyncApiClientProvider = Provider<IProgressSyncApiClient>(
  (ref) =>
      _apiClientOrUnconfigured<
        IProgressSyncApiClient,
        HttpProgressSyncApiClient
      >(
        ref,
        unconfigured: () => const UnconfiguredProgressSyncApiClient(),
        http: (baseUrl) => HttpProgressSyncApiClient(baseUrl: baseUrl),
        close: (client) => client.close(),
      ),
);

/// Outbound **Leaderboard** query API port (`UC-017`, `RF-012`).
///
/// Activates [HttpLeaderboardApiClient] when `API_BASE_URL` is a valid
/// HTTP(S) URL; otherwise falls back to [UnconfiguredLeaderboardApiClient] so
/// the Leaderboard screen shows its offline state (`BR-G1`).
final leaderboardApiClientProvider = Provider<ILeaderboardApiClient>(
  (ref) =>
      _apiClientOrUnconfigured<ILeaderboardApiClient, HttpLeaderboardApiClient>(
        ref,
        unconfigured: () => const UnconfiguredLeaderboardApiClient(),
        http: (baseUrl) => HttpLeaderboardApiClient(baseUrl: baseUrl),
        close: (client) => client.close(),
      ),
);

/// Last **Leaderboard** fetched per **Profile**, `gameId` and **Level Number**,
/// shown when offline (`UC-017 E2`). Uses SQLite on mobile/desktop and falls
/// back to volatile memory on Flutter Web (`ADR-0001`, `ADR-0009`). Override
/// in tests.
final leaderboardCacheRepositoryProvider =
    Provider<ILeaderboardCacheRepository>((ref) {
      if (kIsWeb) {
        return InMemoryLeaderboardCacheRepository();
      }
      return SqliteLeaderboardCacheRepository(
        database: ref.watch(appDatabaseProvider),
      );
    });

/// Generic **Leaderboard** query (`UC-017`): composes
/// [GuestFallbackUseCaseDecorator] around the unchanged
/// [AuthenticatedUseCaseDecorator] over [GetLeaderboardUseCase] so an expired
/// session runs the usual expiry flow and still yields the Guest ranking
/// (`UC-014 A2`, `ADR-0012`).
final getLeaderboardUseCaseProvider =
    Provider<IUseCase<LeaderboardQuery, Leaderboard>>((ref) {
      final authSessionRepository = ref.watch(authSessionRepositoryProvider);
      final leaderboardApiClient = ref.watch(leaderboardApiClientProvider);
      final leaderboardCache = ref.watch(leaderboardCacheRepositoryProvider);
      return GuestFallbackUseCaseDecorator<LeaderboardQuery, Leaderboard>(
        authenticated:
            AuthenticatedUseCaseDecorator<LeaderboardQuery, Leaderboard>(
              inner: GetLeaderboardUseCase(
                authSessionRepository: authSessionRepository,
                leaderboardApiClient: leaderboardApiClient,
                leaderboardCache: leaderboardCache,
              ),
              authSessionRepository: authSessionRepository,
              onSessionExpired: () {
                ref
                    .read(authControllerProvider.notifier)
                    .clearSession(sessionExpired: true);
              },
            ),
        anonymous: GetLeaderboardUseCase.anonymous(
          leaderboardApiClient: leaderboardApiClient,
          leaderboardCache: leaderboardCache,
        ),
        authSessionRepository: authSessionRepository,
      );
    });

/// **Level Number**s offered by a variant's **Level Catalog** (`UC-017`).
final listLevelNumbersUseCaseProvider = Provider<ListLevelNumbersUseCase>((ref) {
  return ListLevelNumbersUseCase(
    catalog: ref.watch(levelCatalogRepositoryProvider),
  );
});

/// Outbound public **Level Catalog** API port (`RF-013`, `ADR-0013`).
///
/// Activates [HttpLevelCatalogApiClient] when `API_BASE_URL` is a valid
/// HTTP(S) URL; otherwise falls back to [UnconfiguredLevelCatalogApiClient]
/// so the **Bundled Level**s stay the whole catalog (`BR-G1`).
final levelCatalogApiClientProvider = Provider<ILevelCatalogApiClient>(
  (ref) =>
      _apiClientOrUnconfigured<
        ILevelCatalogApiClient,
        HttpLevelCatalogApiClient
      >(
        ref,
        unconfigured: () => const UnconfiguredLevelCatalogApiClient(),
        http: (baseUrl) => HttpLevelCatalogApiClient(baseUrl: baseUrl),
        close: (client) => client.close(),
      ),
);

/// Developer log for AOP decorators (`RNF-08`); players never see it.
final loggerProvider = Provider<ILogger>((ref) => DeveloperLogger());

/// Generic **Level Catalog** sync use case (`RF-013`, `ADR-0013`), wrapped
/// by the logging decorator. A changed catalog invalidates the merged
/// catalog memo, so it applies on next read.
final syncLevelCatalogUseCaseProvider = Provider<ISyncLevelCatalog>((ref) {
  final catalog = ref.watch(mergedLevelCatalogRepositoryProvider);
  return LevelCatalogSyncLoggingDecorator(
    inner: SyncLevelCatalogUseCase(
      apiClient: ref.watch(levelCatalogApiClientProvider),
      store: ref.watch(downloadedLevelStoreProvider),
      mappers: ref.watch(downloadedLevelMappersProvider),
      onCatalogChanged: catalog.invalidate,
    ),
    logger: ref.watch(loggerProvider),
  );
});

/// Background **Level Catalog** sync, independent of authentication so
/// guests get new levels too. Runs on app start, on resume and when the
/// connectivity monitor reports a regain (`RF-013`, `ADR-0013`). Disposed
/// with the provider.
final levelCatalogSyncCoordinatorProvider =
    Provider<LevelCatalogSyncCoordinator>((ref) {
      final coordinator = LevelCatalogSyncCoordinator(
        syncLevelCatalog: ref.watch(syncLevelCatalogUseCaseProvider),
        connectivityMonitor: ref.watch(connectivityMonitorProvider),
      );
      ref.onDispose(coordinator.dispose);
      return coordinator;
    });

/// Device connectivity monitor port (`UC-016 E1`, `AC-016-3`, `ADR-0012`,
/// `ADR-0013`). Uses [ConnectivityPlusMonitor] on Android and web, where the
/// progress and level syncs re-run on reconnect, and the idle
/// [ManualConnectivityMonitor] elsewhere. Disposed with the provider.
final connectivityMonitorProvider = Provider<IConnectivityMonitor>((ref) {
  final IConnectivityMonitor monitor =
      kIsWeb || defaultTargetPlatform == TargetPlatform.android
      ? ConnectivityPlusMonitor.platform()
      : ManualConnectivityMonitor();
  ref.onDispose(() {
    unawaited(monitor.dispose());
  });
  return monitor;
});

/// Cloud **Progress** synchronization use case wrapped in the library-free AOP
/// [AuthenticatedUseCaseDecorator] (`UC-016`, `RNF-08`, `UC-014 A2`,
/// `UC-016 E2`, `ADR-0012`).
final syncProgressUseCaseProvider =
    Provider<IUseCase<NoParams, SyncProgressOutput>>((ref) {
      final authSessionRepository = ref.watch(authSessionRepositoryProvider);
      final inner = SyncProgressUseCase(
        authSessionRepository: authSessionRepository,
        profileProgressStore: ref.watch(profileProgressStoreProvider),
        progressSyncApiClient: ref.watch(progressSyncApiClientProvider),
      );
      return AuthenticatedUseCaseDecorator<NoParams, SyncProgressOutput>(
        inner: inner,
        authSessionRepository: authSessionRepository,
        onSessionExpired: () {
          ref
              .read(authControllerProvider.notifier)
              .clearSession(sessionExpired: true);
        },
      );
    });

/// App-lifetime coordinator serializing and coalescing automatic and manual
/// cloud **Progress** sync triggers across registration, sign-in, gameplay
/// results, startup, foreground resume, and connectivity regain (`UC-012`,
/// `UC-013`, `UC-015`, `UC-016`, `AC-016-3`, `ADR-0012`).
final syncCoordinatorProvider = Provider<SyncCoordinator>((ref) {
  final coordinator = SyncCoordinator(
    syncProgressUseCase: ref.watch(syncProgressUseCaseProvider),
    authSessionRepository: ref.watch(authSessionRepositoryProvider),
    profileProgressStore: ref.watch(profileProgressStoreProvider),
    connectivityMonitor: ref.watch(connectivityMonitorProvider),
    onSyncStarted: (profileId) {
      ref.read(authControllerProvider.notifier).markSyncStarted(profileId);
    },
    onSyncCompleted: (profileId, output) {
      ref
          .read(authControllerProvider.notifier)
          .recordSyncResult(output, profileId: profileId);
    },
    onSyncFailed: (profileId) {
      ref.read(authControllerProvider.notifier).markSyncFailed(profileId);
    },
  );
  ref.onDispose(coordinator.dispose);
  return coordinator;
});

/// Generic use case restoring any persisted [AuthSession] on app startup
/// (`UC-015`, `ADR-0012`).
final restoreAuthSessionUseCaseProvider = Provider<RestoreAuthSessionUseCase>((
  ref,
) {
  return RestoreAuthSessionUseCase(
    authSessionRepository: ref.watch(authSessionRepositoryProvider),
  );
});

/// Generic use case authenticating an existing **Account** and migrating local
/// Guest **Progress** (`UC-013`, `BR-G3`, `BR-G5`, `ADR-0012`).
final loginUseCaseProvider = Provider<LoginUseCase>((ref) {
  return LoginUseCase(
    authApiClient: ref.watch(authApiClientProvider),
    authSessionRepository: ref.watch(authSessionRepositoryProvider),
    profileProgressStore: ref.watch(profileProgressStoreProvider),
  );
});

/// Generic use case creating a new **Account**, persisting its initial
/// [AuthSession], and migrating local Guest **Progress** (`UC-012`, `RF-002`,
/// `BR-G3`, `BR-G5`, `ADR-0012`).
final registerUseCaseProvider = Provider<RegisterUseCase>((ref) {
  return RegisterUseCase(
    authApiClient: ref.watch(authApiClientProvider),
    authSessionRepository: ref.watch(authSessionRepositoryProvider),
    profileProgressStore: ref.watch(profileProgressStoreProvider),
  );
});

/// Generic use case signing out the active **Account** with pre-logout cloud
/// sync and offline unsynced confirmation (`UC-014`, `BR-G5`, `ADR-0012`).
final logoutUseCaseProvider = Provider<LogoutUseCase>((ref) {
  return LogoutUseCase(
    authSessionRepository: ref.watch(authSessionRepositoryProvider),
    profileProgressStore: ref.watch(profileProgressStoreProvider),
    syncProgressUseCase: ref.watch(syncCoordinatorProvider).asSyncUseCase(),
    authApiClient: ref.watch(authApiClientProvider),
  );
});

/// Screen-scoped Riverpod 3.x adapter bridging the Flutter-free
/// [LoginViewModel] (`UC-013`, `ADR-0003`, `ADR-0012`).
final loginControllerProvider =
    NotifierProvider.autoDispose<LoginNotifier, LoginViewState>(
      LoginNotifier.new,
    );

/// Screen-scoped Riverpod 3.x adapter bridging the Flutter-free
/// [RegisterViewModel] (`UC-012`, `ADR-0003`, `ADR-0012`).
final registerControllerProvider =
    NotifierProvider.autoDispose<RegisterNotifier, RegisterViewState>(
      RegisterNotifier.new,
    );

/// App-lifetime Riverpod 3.x adapter bridging the Flutter-free [AuthViewModel]
/// (`ADR-0003`, `ADR-0012`, `UC-015`).
final authControllerProvider = NotifierProvider<AuthNotifier, AuthViewState>(
  AuthNotifier.new,
);

/// Multi-**Profile** persistence store for [Progress] used by authentication
/// and cloud-sync use cases (`ADR-0012`, `BR-G5`). Uses SQLite on
/// mobile/desktop and falls back to volatile memory on Flutter Web. Override in
/// tests.
final profileProgressStoreProvider = Provider<IProfileProgressStore>((ref) {
  String activeProfileId() => ref.read(authControllerProvider).activeProfileId;
  if (kIsWeb) {
    return InMemoryProgressRepository(activeProfileId: activeProfileId);
  }
  return SqliteProgressRepository(
    database: ref.watch(appDatabaseProvider),
    activeProfileId: activeProfileId,
  );
});

/// Root persistence port for player [Progress], dynamically scoped to the
/// active **Profile** (`account.id` when signed in, `'guest'` otherwise)
/// (`ADR-0001`, `ADR-0009`, `ADR-0012`). Override in tests.
final progressRepositoryProvider = Provider<IProgressRepository>((ref) {
  return ProfileScopedProgressRepository(
    store: ref.watch(profileProgressStoreProvider),
    activeProfileId: () => ref.read(authControllerProvider).activeProfileId,
  );
});

/// Root persistence port for mid-session [SavedSession]s (`UC-003 A1`),
/// dynamically scoped to the active **Profile** (`ADR-0001`, `ADR-0009`,
/// `ADR-0012`). Override in tests.
final savedSessionRepositoryProvider = Provider<ISavedSessionRepository>((ref) {
  String activeProfileId() => ref.read(authControllerProvider).activeProfileId;
  if (kIsWeb) {
    return InMemorySavedSessionRepository(activeProfileId: activeProfileId);
  }
  return SqliteSavedSessionRepository(
    database: ref.watch(appDatabaseProvider),
    codecs: ref.watch(sessionStateCodecRegistryProvider),
    activeProfileId: activeProfileId,
  );
});

/// Root seed generator port for deterministic endless sessions. Override in
/// tests.
final seedGeneratorProvider = Provider<ISeedGenerator>((ref) {
  return SystemSeedGenerator();
});

/// Monotonic clock measuring play time of timed variants (`ADR-0006`).
/// Override in tests with a manual clock.
final clockProvider = Provider<IClock>((ref) {
  return StopwatchClock();
});

/// Composition-root registry of Flutter [IVariantUiAdapter]s keyed by
/// `gameId` (`ADR-0008`).
final variantUiRegistryProvider = Provider<VariantUiRegistry>((ref) {
  final registry = VariantUiRegistry()
    ..register(HexaLinesUiAdapter())
    ..register(HexaMergeUiAdapter())
    ..register(const HexaFitUiAdapter());
  return registry;
});

/// Generic use case for loading Home summaries.
final loadHomeUseCaseProvider = Provider<LoadHomeUseCase>((ref) {
  return LoadHomeUseCase(
    registry: ref.watch(gameVariantRegistryProvider),
    progressRepository: ref.watch(progressRepositoryProvider),
    savedSessionRepository: ref.watch(savedSessionRepositoryProvider),
    levelCatalogRepository: ref.watch(levelCatalogRepositoryProvider),
  );
});

/// Generic use case listing a level-based variant's **Level**s with their
/// derived **Level Status** (`UC-002`, `ADR-0011`).
final loadLevelListUseCaseProvider = Provider<LoadLevelListUseCase>((ref) {
  return LoadLevelListUseCase(
    catalogRepository: ref.watch(levelCatalogRepositoryProvider),
    progressRepository: ref.watch(progressRepositoryProvider),
  );
});

/// Generic use case resolving the config that starts a **Level**
/// (`UC-002`, `ADR-0011`).
final findLevelUseCaseProvider = Provider<FindLevelUseCase>((ref) {
  return FindLevelUseCase(
    catalogRepository: ref.watch(levelCatalogRepositoryProvider),
  );
});

/// Generic use case locating a **Level** in its catalog (order and next
/// level) for the level HUD and Next level (`UC-011`, `ADR-0011`).
final locateLevelUseCaseProvider = Provider<LocateLevelUseCase>((ref) {
  return LocateLevelUseCase(
    catalogRepository: ref.watch(levelCatalogRepositoryProvider),
  );
});

/// Generic single-responsibility use case managing the [SavedSession]
/// checkpoint/discard lifecycle (`UC-003 A1`, `ADR-0008`).
final persistSessionUseCaseProvider = Provider<PersistSessionUseCase>((ref) {
  return PersistSessionUseCase(
    savedSessionRepository: ref.watch(savedSessionRepositoryProvider),
  );
});

/// Generic single-responsibility use case recording terminal [Progress]
/// monotonically (`BR-G3`, `ADR-0008`), wrapped with [PostResultSyncDecorator]
/// so signed-in completions and abandon-with-new-record events trigger a
/// non-blocking background cloud sync (`UC-004`, `UC-009`, `UC-016`,
/// `ADR-0012`).
final recordGameResultUseCaseProvider =
    Provider<IUseCase<RecordGameResultInput, RecordGameResultOutput>>((ref) {
      final inner = RecordGameResultUseCase(
        progressRepository: ref.watch(progressRepositoryProvider),
      );
      return PostResultSyncDecorator(
        inner: inner,
        onGameResultRecorded: () =>
            ref.read(syncCoordinatorProvider).onGameResultRecorded(),
      );
    });

/// Root persistence port for device-global [AppPreferences] (`UC-015`, `UC-018`,
/// `ADR-0010`). Uses SQLite on mobile/desktop and falls back to volatile
/// memory on Flutter Web (`ADR-0001`, `ADR-0009`). Override in tests.
final preferencesRepositoryProvider = Provider<IPreferencesRepository>((ref) {
  if (kIsWeb) {
    return InMemoryPreferencesRepository();
  }
  return SqlitePreferencesRepository(database: ref.watch(appDatabaseProvider));
});

/// Generic use case for loading persisted [AppPreferences] (`UC-015`).
final loadPreferencesUseCaseProvider = Provider<LoadPreferencesUseCase>((ref) {
  return LoadPreferencesUseCase(
    preferencesRepository: ref.watch(preferencesRepositoryProvider),
  );
});

/// Generic use case for updating persisted [AppPreferences] (`UC-018`).
final updatePreferencesUseCaseProvider = Provider<UpdatePreferencesUseCase>((
  ref,
) {
  return UpdatePreferencesUseCase(
    preferencesRepository: ref.watch(preferencesRepositoryProvider),
  );
});

/// Composition-root registry mapping canonical `gameId`s to variant
/// [ISoundEventMapper] implementations (`ADR-0010`, `RNF-01`).
final soundEventMapperRegistryProvider = Provider<SoundEventMapperRegistry>((
  ref,
) {
  return SoundEventMapperRegistry()
    ..register(HexaLinesFactory.defaultGameId, const HexaLinesSoundMapper())
    ..register(HexaMergeFactory.defaultGameId, const HexaMergeSoundMapper())
    ..register(HexaFitFactory.defaultGameId, const HexaFitSoundMapper());
});

/// Composition-root registry mapping logical [SoundCue] IDs to bundled offline
/// audio assets (`ADR-0010`).
final soundAssetRegistryProvider = Provider<SoundAssetRegistry>((ref) {
  return SoundAssetRegistry()
    ..register(SoundCue.uiTap, 'audio/ui_tap.wav')
    ..register(SoundCue.undo, 'audio/undo.wav')
    ..register(SoundCue.redo, 'audio/redo.wav')
    ..register(SoundCue.invalidMove, 'audio/invalid_move.wav')
    ..register(SoundCue.victory, 'audio/victory.wav')
    ..register(SoundCue.gameOver, 'audio/game_over.wav')
    ..register(HexaLinesSoundCues.piecePlace, 'audio/piece_place.wav')
    ..register(HexaLinesSoundCues.pieceRotate, 'audio/fit_piece_rotate.wav')
    ..register(HexaLinesSoundCues.lineClear, 'audio/line_clear.wav')
    ..register(HexaLinesSoundCues.comboClear, 'audio/combo_clear.wav')
    ..register(HexaLinesSoundCues.piecePickup, 'audio/piece_pickup.wav')
    ..register(HexaLinesSoundCues.pieceSnapBack, 'audio/piece_snap_back.wav')
    ..register(HexaMergeSoundCues.tileSlide, 'audio/tile_slide.wav')
    ..register(HexaMergeSoundCues.tileMerge, 'audio/tile_merge.wav')
    ..register(HexaFitSoundCues.piecePickup, 'audio/piece_pickup.wav')
    ..register(HexaFitSoundCues.piecePlace, 'audio/piece_place.wav')
    ..register(HexaFitSoundCues.pieceRotate, 'audio/fit_piece_rotate.wav')
    ..register(HexaFitSoundCues.pieceRemove, 'audio/fit_piece_remove.wav')
    ..register(HexaFitSoundCues.pieceSnapBack, 'audio/piece_snap_back.wav');
});

/// Root offline SFX playback port (`ADR-0010`). Override with [FakeAudioService]
/// in widget tests.
final audioServiceProvider = Provider<IAudioService>((ref) {
  final service = AudioplayersAudioService(
    assetRegistry: ref.watch(soundAssetRegistryProvider),
  );
  ref.onDispose(() {
    unawaited(service.dispose());
  });
  return service;
});

/// App-lifetime Riverpod 3.x adapter bridging the Flutter-free
/// [SettingsViewModel] (`ADR-0003`, `ADR-0010`).
final settingsControllerProvider =
    NotifierProvider<SettingsNotifier, SettingsViewState>(SettingsNotifier.new);

/// In-memory app-lifetime flag tracking whether the launch title screen has
/// been dismissed. Stays `true` until the app process restarts; override in
/// widget tests that start directly on [HomeScreen].
final titleScreenDismissedProvider =
    NotifierProvider<TitleScreenDismissedNotifier, bool>(
      TitleScreenDismissedNotifier.new,
    );

final class TitleScreenDismissedNotifier extends Notifier<bool> {
  final bool initialValue;

  TitleScreenDismissedNotifier({this.initialValue = false});

  @override
  bool build() => initialValue;

  /// Marks the launch title screen as dismissed for the remainder of the app
  /// process lifetime.
  void dismiss() {
    state = true;
  }
}

final class AuthNotifier extends Notifier<AuthViewState> {
  late AuthViewModel _viewModel;

  @override
  AuthViewState build() {
    _viewModel = AuthViewModel(
      restoreAuthSessionUseCase: ref.watch(restoreAuthSessionUseCaseProvider),
      logoutUseCase: _LazyUseCase<LogoutInput, LogoutOutput>(
        () => ref.read(logoutUseCaseProvider),
      ),
      profileProgressStore: _LazyProfileProgressStore(
        () => ref.read(profileProgressStoreProvider),
      ),
      onSessionRestored: () =>
          ref.read(syncCoordinatorProvider).onSessionRestored(),
      onSyncRequested: () => ref.read(syncCoordinatorProvider).syncNow(),
    );

    void onStateChanged(AuthViewState next) {
      if (ref.mounted) {
        state = next;
      }
    }

    _viewModel.addListener(onStateChanged);
    ref.onDispose(() {
      _viewModel.removeListener(onStateChanged);
      _viewModel.dispose();
    });

    unawaited(Future<void>.microtask(_viewModel.restore));
    return _viewModel.state;
  }

  /// Restores any persisted [AuthSession] from storage.
  Future<void> restore() => _viewModel.restore();

  /// Sets [session] as the active authenticated session.
  void setAuthenticatedSession(AuthSession session) {
    _viewModel.setAuthenticatedSession(session);
  }

  /// Clears the active session and returns to Guest mode.
  void clearSession({bool sessionExpired = false}) {
    _viewModel.clearSession(sessionExpired: sessionExpired);
  }

  /// Clears the session-expired notification flag after UI acknowledgement.
  void acknowledgeSessionExpired() {
    _viewModel.acknowledgeSessionExpired();
  }

  /// Refreshes the count of pending unsynced games for the signed-in account.
  Future<void> refreshPendingSyncCount() =>
      _viewModel.refreshPendingSyncCount();

  /// Marks an in-flight cloud sync pass for [profileId].
  void markSyncStarted(String profileId) {
    _viewModel.markSyncStarted(profileId);
  }

  /// Applies a completed [SyncProgressOutput] for [profileId].
  void recordSyncResult(SyncProgressOutput output, {String? profileId}) {
    _viewModel.recordSyncResult(output, profileId: profileId);
  }

  /// Records an unexpected non-auth sync failure for [profileId].
  void markSyncFailed(String profileId) {
    _viewModel.markSyncFailed(profileId);
  }

  /// Runs manual or reactive cloud **Progress** synchronization (`UC-016`).
  Future<SyncProgressOutput?> syncProgress() => _viewModel.syncProgress();

  /// Signs out the active **Account**, syncing pending **Progress** first when
  /// [force] is `false` (`UC-014`, `AC-014-1`, `UC-014 A1`).
  Future<LogoutOutput?> logout({bool force = false}) =>
      _viewModel.logout(force: force);
}

final class _LazyUseCase<TInput, TOutput>
    implements IUseCase<TInput, TOutput> {
  final IUseCase<TInput, TOutput> Function() _resolve;

  const _LazyUseCase(this._resolve);

  @override
  Future<TOutput> call(TInput input) => _resolve()(input);
}

final class _LazyProfileProgressStore implements IProfileProgressStore {
  final IProfileProgressStore Function() _resolve;

  const _LazyProfileProgressStore(this._resolve);

  @override
  Future<Map<String, Progress>> getAllForProfile(String profileId) =>
      _resolve().getAllForProfile(profileId);

  @override
  Future<void> saveForProfile(
    String profileId,
    Progress progress, {
    required bool pendingSync,
  }) => _resolve().saveForProfile(profileId, progress, pendingSync: pendingSync);

  @override
  Future<void> clearProfile(String profileId) =>
      _resolve().clearProfile(profileId);

  @override
  Future<Map<String, Progress>> getPendingSync(String profileId) =>
      _resolve().getPendingSync(profileId);

  @override
  Future<void> markSynced(String profileId, String gameId) =>
      _resolve().markSynced(profileId, gameId);
}

final class LoginNotifier extends Notifier<LoginViewState> {
  late LoginViewModel _viewModel;

  @override
  LoginViewState build() {
    _viewModel = LoginViewModel(
      loginUseCase: ref.watch(loginUseCaseProvider),
      onAuthenticated: (session) {
        ref
            .read(authControllerProvider.notifier)
            .setAuthenticatedSession(session);
        unawaited(ref.read(syncCoordinatorProvider).onLoggedIn());
      },
      hasActiveSession: () => ref.read(authControllerProvider).isAuthenticated,
    );

    void onStateChanged(LoginViewState next) {
      if (ref.mounted) {
        state = next;
      }
    }

    _viewModel.addListener(onStateChanged);
    ref.onDispose(() {
      _viewModel.removeListener(onStateChanged);
      _viewModel.dispose();
    });

    return _viewModel.state;
  }

  /// Updates the email/username input value.
  void setIdentifier(String value) => _viewModel.setIdentifier(value);

  /// Updates the password input value.
  void setPassword(String value) => _viewModel.setPassword(value);

  /// Checks whether an active session already exists (`UC-013 A1`).
  bool checkAlreadyAuthenticated() => _viewModel.checkAlreadyAuthenticated();

  /// Validates inputs and attempts sign-in.
  Future<bool> submit() => _viewModel.submit();
}

final class RegisterNotifier extends Notifier<RegisterViewState> {
  late RegisterViewModel _viewModel;

  @override
  RegisterViewState build() {
    _viewModel = RegisterViewModel(
      registerUseCase: ref.watch(registerUseCaseProvider),
      onAuthenticated: (session) {
        ref
            .read(authControllerProvider.notifier)
            .setAuthenticatedSession(session);
        unawaited(ref.read(syncCoordinatorProvider).onRegistered());
      },
    );

    void onStateChanged(RegisterViewState next) {
      if (ref.mounted) {
        state = next;
      }
    }

    _viewModel.addListener(onStateChanged);
    ref.onDispose(() {
      _viewModel.removeListener(onStateChanged);
      _viewModel.dispose();
    });

    return _viewModel.state;
  }

  /// Updates the username input value.
  void setUsername(String value) => _viewModel.setUsername(value);

  /// Updates the email input value.
  void setEmail(String value) => _viewModel.setEmail(value);

  /// Updates the password input value.
  void setPassword(String value) => _viewModel.setPassword(value);

  /// Validates inputs and attempts account registration.
  Future<bool> submit() => _viewModel.submit();
}

final class SettingsNotifier extends Notifier<SettingsViewState> {
  late SettingsViewModel _viewModel;

  @override
  SettingsViewState build() {
    final loadUseCase = ref.watch(loadPreferencesUseCaseProvider);
    final updateUseCase = ref.watch(updatePreferencesUseCaseProvider);
    final audioService = ref.watch(audioServiceProvider);
    _viewModel = SettingsViewModel(
      loadPreferencesUseCase: loadUseCase,
      updatePreferencesUseCase: updateUseCase,
      audioService: audioService,
    );

    void onStateChanged(SettingsViewState next) {
      if (ref.mounted) {
        state = next;
      }
    }

    _viewModel.addListener(onStateChanged);
    ref.onDispose(() {
      _viewModel.removeListener(onStateChanged);
      _viewModel.dispose();
    });

    unawaited(Future<void>.microtask(_viewModel.load));
    return _viewModel.state;
  }

  /// Reloads persisted preferences from storage.
  Future<void> refresh() => _viewModel.load();

  /// Updates the active theme immediately and persists it asynchronously.
  Future<void> setTheme(ThemePreference theme) => _viewModel.setTheme(theme);

  /// Updates the active locale immediately and persists it asynchronously.
  Future<void> setLocale(LocalePreference locale) =>
      _viewModel.setLocale(locale);

  /// Toggles SFX enabled state, preserving stored volume on mute and restoring
  /// `50%` when unmuting from `0%`.
  Future<void> setSfxEnabled(bool enabled) =>
      _viewModel.setSfxEnabled(enabled);

  /// Updates SFX volume clamped to `0.0..1.0`, auto-muting at `0.0`.
  Future<void> setSfxVolume(double volume) => _viewModel.setSfxVolume(volume);

  /// Plays a short preview cue at the current volume when SFX is enabled.
  Future<void> previewSfxVolume() => _viewModel.previewSfxVolume();
}

/// Thin Riverpod 3.x adapter bridging the Flutter-free [HomeViewModel]
/// (`ADR-0003`).
final homeControllerProvider =
    NotifierProvider.autoDispose<HomeNotifier, HomeViewState>(HomeNotifier.new);

final class HomeNotifier extends Notifier<HomeViewState> {
  late HomeViewModel _viewModel;

  @override
  HomeViewState build() {
    final useCase = ref.watch(loadHomeUseCaseProvider);
    _viewModel = HomeViewModel(loadHomeUseCase: useCase);

    void onStateChanged(HomeViewState next) {
      if (ref.mounted) {
        state = next;
      }
    }

    _viewModel.addListener(onStateChanged);
    ref.listen<(String, int)>(
      authControllerProvider.select(
        (state) => (state.activeProfileId, state.progressSyncRevision),
      ),
      (previous, next) {
        if (previous != next) {
          unawaited(_viewModel.load());
        }
      },
    );
    ref.onDispose(() {
      _viewModel.removeListener(onStateChanged);
      _viewModel.dispose();
    });

    unawaited(Future<void>.microtask(_viewModel.load));
    return _viewModel.state;
  }

  /// Reloads registered variants and local [Progress] summaries.
  Future<void> refresh() async {
    await _viewModel.load();
  }

  /// Resolves a variant selection without mutating stored [Progress] (`BR-001-2`).
  VariantSummaryView? selectVariant(String gameId) =>
      _viewModel.selectVariant(gameId);
}

/// Screen-scoped Riverpod adapter bridging the Flutter-free
/// [LeaderboardViewModel] (`UC-017`, `ADR-0003`).
final leaderboardControllerProvider =
    NotifierProvider.autoDispose<LeaderboardNotifier, LeaderboardViewState>(
      LeaderboardNotifier.new,
    );

final class LeaderboardNotifier extends Notifier<LeaderboardViewState> {
  late LeaderboardViewModel _viewModel;

  @override
  LeaderboardViewState build() {
    _viewModel = LeaderboardViewModel(
      registry: ref.watch(gameVariantRegistryProvider),
      getLeaderboard: ref.watch(getLeaderboardUseCaseProvider),
      listLevelNumbers: ref.watch(listLevelNumbersUseCaseProvider),
    );

    void onStateChanged(LeaderboardViewState next) {
      if (ref.mounted) {
        state = next;
      }
    }

    _viewModel.addListener(onStateChanged);
    // Reload when a Guest completes sign-in or registration (`UC-017 E1`),
    // including the `LoginScreen -> pushReplacement(RegisterScreen)` path.
    // Ignore `true -> false` transitions so session expiry never triggers a
    // second anonymous request beyond `GuestFallbackUseCaseDecorator`.
    ref.listen<bool>(
      authControllerProvider.select((auth) => auth.isAuthenticated),
      (previous, isAuthenticated) {
        if (previous == false && isAuthenticated) {
          unawaited(_viewModel.refresh());
        }
      },
    );
    ref.onDispose(() {
      _viewModel.removeListener(onStateChanged);
      _viewModel.dispose();
    });

    unawaited(Future<void>.microtask(_viewModel.load));
    return _viewModel.state;
  }

  /// Switches to the tab of [gameId] and loads its ranking.
  Future<void> selectTab(String gameId) => _viewModel.selectTab(gameId);

  /// Switches the selected level-based tab to [levelNumber] and reloads.
  Future<void> selectLevel(int levelNumber) =>
      _viewModel.selectLevel(levelNumber);

  /// Retries after a failed fetch.
  Future<void> retry() => _viewModel.retry();

  /// Re-fetches the ranking for pull-to-refresh.
  Future<void> refresh() => _viewModel.refresh();
}

/// Thin Riverpod 3.x adapter owning the Flutter-free [LevelListViewModel] of
/// one level-based variant, keyed by `gameId` (`ADR-0003`, `ADR-0011`).
final levelListControllerProvider = NotifierProvider.autoDispose
    .family<LevelListNotifier, LevelListViewState, String>(
      LevelListNotifier.new,
    );

final class LevelListNotifier extends Notifier<LevelListViewState> {
  final String gameId;
  late LevelListViewModel _viewModel;

  LevelListNotifier(this.gameId);

  @override
  LevelListViewState build() {
    _viewModel = LevelListViewModel(
      gameId: gameId,
      loadLevelList: ref.watch(loadLevelListUseCaseProvider),
      findLevel: ref.watch(findLevelUseCaseProvider),
    );

    void onStateChanged(LevelListViewState next) {
      if (ref.mounted) {
        state = next;
      }
    }

    _viewModel.addListener(onStateChanged);
    ref.listen<(String, int)>(
      authControllerProvider.select(
        (state) => (state.activeProfileId, state.progressSyncRevision),
      ),
      (previous, next) {
        if (previous != next) {
          unawaited(_viewModel.load());
        }
      },
    );
    ref.onDispose(() {
      _viewModel.removeListener(onStateChanged);
      _viewModel.dispose();
    });

    unawaited(Future<void>.microtask(_viewModel.load));
    return _viewModel.state;
  }

  /// Reloads the level list, e.g. after returning from a played level.
  Future<void> refresh() async {
    await _viewModel.load();
  }

  /// Resolves a tap on [levelId] without starting anything itself.
  Future<LevelSelection> selectLevel(String levelId) =>
      _viewModel.selectLevel(levelId);
}
