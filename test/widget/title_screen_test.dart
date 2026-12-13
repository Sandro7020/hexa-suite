import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/app.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/persistence/in_memory_downloaded_level_store.dart';
import 'package:hexa/infrastructure/persistence/in_memory_leaderboard_cache_repository.dart';
import 'package:hexa/infrastructure/persistence/in_memory_progress_repository.dart';
import 'package:hexa/infrastructure/ui/home/home_screen.dart';
import 'package:hexa/infrastructure/ui/home/title_screen.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_audio_service.dart';
import '../_support/fakes/fake_auth_session_repository.dart';
import '../_support/fakes/fake_connectivity_monitor.dart';
import '../_support/fakes/fake_preferences_repository.dart';
import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
import '../_support/robots/home_robot.dart';

final class _DynamicStubVariant implements IGameVariant {
  @override
  final String gameId;

  @override
  final GameMode mode;

  const _DynamicStubVariant({required this.gameId, required this.mode});
}

void main() {
  group('TitleScreen launch entry flow', () {
    testWidgets(
      'should_show_title_screen_and_dynamic_variant_strip_when_launched_cold',
      (tester) async {
        // Given
        final robot = HomeRobot(tester);
        final progressRepo = FakeProgressRepository();
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(
            theme: ThemePreference.dark,
            locale: LocalePreference.en,
          ),
        );

        // When
        await robot.pumpApp(
          progressRepository: progressRepo,
          preferencesRepository: prefsRepo,
          skipTitleScreen: false,
        );

        // Then
        expect(find.byType(TitleScreen), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);
        expect(find.byKey(const Key('title_hero_board')), findsOneWidget);
        expect(find.text('THE HEXAGONAL PUZZLE COLLECTION'), findsOneWidget);
        expect(find.text('HEXA'), findsOneWidget);
        expect(find.text('SUITE'), findsOneWidget);
        expect(find.text('LINES  ·  MERGE  ·  FIT'), findsOneWidget);
        expect(find.text('Play game'), findsOneWidget);
        expect(find.text('Your next puzzle starts here'), findsOneWidget);

        final playButton = tester.widget<FilledButton>(
          find.byKey(const Key('title_play_button')),
        );
        final resolvedBg = playButton.style?.backgroundColor?.resolve(
          <WidgetState>{},
        );
        final darkScheme = AppTheme.dark().colorScheme;
        expect(resolvedBg, equals(darkScheme.onPrimaryContainer));
      },
    );

    testWidgets(
      'should_wait_for_persisted_preferences_and_apply_spanish_and_dark_theme_when_loaded',
      (tester) async {
        // Given
        final loadGate = Completer<void>();
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(
            theme: ThemePreference.dark,
            locale: LocalePreference.es,
          ),
          loadGate: loadGate,
        );
        final robot = HomeRobot(tester);

        // When — before SQLite preferences load completes
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          preferencesRepository: prefsRepo,
          skipTitleScreen: false,
          settle: false,
        );
        await tester.pump();

        // Then — loading gate holds off TitleScreen so there is no theme/locale flash
        expect(find.byKey(const Key('title_loading_gate')), findsOneWidget);
        expect(find.byType(TitleScreen), findsNothing);

        // When — preferences finish loading
        loadGate.complete();
        await tester.pumpAndSettle();

        // Then — Spanish copy and dark theme are active immediately
        expect(find.byType(TitleScreen), findsOneWidget);
        expect(
          find.text('LA COLECCIÓN DE PUZLES HEXAGONALES'),
          findsOneWidget,
        );
        expect(find.text('HEXA'), findsOneWidget);
        expect(find.text('SUITE'), findsOneWidget);
        expect(find.text('Jugar'), findsOneWidget);
        expect(find.text('Tu próximo puzle empieza aquí'), findsOneWidget);

        final theme = Theme.of(
          tester.element(find.byKey(const Key('title_screen'))),
        );
        expect(theme.brightness, equals(Brightness.dark));
      },
    );

    testWidgets(
      'should_apply_light_theme_cta_colors_when_persisted_theme_is_light',
      (tester) async {
        // Given
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(
            theme: ThemePreference.light,
            locale: LocalePreference.en,
          ),
        );
        final robot = HomeRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          preferencesRepository: prefsRepo,
          skipTitleScreen: false,
        );

        // Then
        final theme = Theme.of(
          tester.element(find.byKey(const Key('title_screen'))),
        );
        expect(theme.brightness, equals(Brightness.light));

        final playButton = tester.widget<FilledButton>(
          find.byKey(const Key('title_play_button')),
        );
        final resolvedBg = playButton.style?.backgroundColor?.resolve(
          <WidgetState>{},
        );
        final resolvedFg = playButton.style?.foregroundColor?.resolve(
          <WidgetState>{},
        );
        final lightScheme = AppTheme.light().colorScheme;
        expect(resolvedBg, equals(lightScheme.primary));
        expect(resolvedFg, equals(lightScheme.onPrimary));
      },
    );

    testWidgets(
      'should_play_ui_tap_and_transition_to_home_screen_when_play_pressed',
      (tester) async {
        // Given
        final audio = FakeAudioService();
        final robot = HomeRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          audioService: audio,
          locale: const Locale('en'),
          skipTitleScreen: false,
        );

        // When
        await tester.tap(find.byKey(const Key('title_play_button')));
        await tester.pumpAndSettle();

        // Then
        expect(audio.playedCues, contains(SoundCue.uiTap));
        expect(find.byType(TitleScreen), findsNothing);
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(robot.variantCard('hexa_lines'), findsOneWidget);
      },
    );

    testWidgets(
      'should_not_show_title_screen_again_after_dismissal_when_settings_change_in_session',
      (tester) async {
        // Given
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(
            theme: ThemePreference.dark,
            locale: LocalePreference.en,
          ),
        );
        final robot = HomeRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          preferencesRepository: prefsRepo,
          skipTitleScreen: false,
        );

        // When — enter Home, open Settings, switch theme & locale, return to Home
        await tester.tap(find.byKey(const Key('title_play_button')));
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);

        await robot.tapSettings();
        await tester.ensureVisible(find.text('Light'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Light'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Español'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Español'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('settings_back_button')));
        await tester.pumpAndSettle();

        // Then — remains on HomeScreen in Light + Spanish, never reverts to TitleScreen
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(TitleScreen), findsNothing);
        expect(find.text('Invitado'), findsOneWidget);
        final theme = Theme.of(tester.element(find.byType(HomeScreen)));
        expect(theme.brightness, equals(Brightness.light));
      },
    );

    testWidgets(
      'should_reappear_on_fresh_app_launch_when_memory_state_is_reset',
      (tester) async {
        // Given — first app process dismisses the title screen
        final progressRepo = FakeProgressRepository();
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(locale: LocalePreference.en),
        );

        Future<void> mountFreshApp(Key scopeKey) async {
          await tester.pumpWidget(
            ProviderScope(
              key: scopeKey,
              overrides: [
                authSessionRepositoryProvider.overrideWithValue(
                  FakeAuthSessionRepository(),
                ),
                connectivityMonitorProvider.overrideWith((ref) {
                  final monitor = FakeConnectivityMonitor();
                  ref.onDispose(monitor.dispose);
                  return monitor;
                }),
                profileProgressStoreProvider.overrideWithValue(
                  InMemoryProgressRepository(),
                ),
                progressRepositoryProvider.overrideWithValue(progressRepo),
                savedSessionRepositoryProvider.overrideWithValue(
                  FakeSavedSessionRepository(),
                ),
                downloadedLevelStoreProvider.overrideWith(
                  (ref) => InMemoryDownloadedLevelStore(),
                ),
                leaderboardCacheRepositoryProvider.overrideWith(
                  (ref) => InMemoryLeaderboardCacheRepository(),
                ),
                preferencesRepositoryProvider.overrideWithValue(prefsRepo),
                audioServiceProvider.overrideWithValue(FakeAudioService()),
              ],
              child: const MainApp(),
            ),
          );
          await tester.pumpAndSettle();
        }

        await mountFreshApp(const ValueKey('process_1'));
        await tester.tap(find.byKey(const Key('title_play_button')));
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);

        // When — app restarts with a fresh ProviderScope (cleared from memory)
        await mountFreshApp(const ValueKey('process_2'));

        // Then — title screen appears again
        expect(find.byType(TitleScreen), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);
      },
    );

    testWidgets(
      'should_allow_tapping_play_immediately_when_entrance_animation_is_running',
      (tester) async {
        // Given
        final robot = HomeRobot(tester);
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          locale: const Locale('en'),
          skipTitleScreen: false,
          settle: false,
        );
        // Pump just enough for preferences microtask + first frame of animation
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byType(TitleScreen), findsOneWidget);

        // When — tap Play while the 850ms wave animation is still mid-flight
        await tester.tap(find.byKey(const Key('title_play_button')));
        await tester.pumpAndSettle();

        // Then
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(TitleScreen), findsNothing);
      },
    );

    testWidgets(
      'should_skip_entrance_animation_when_reduced_motion_is_enabled',
      (tester) async {
        // Given
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(locale: LocalePreference.en),
        );

        // When
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: ProviderScope(
              overrides: [
                authSessionRepositoryProvider.overrideWithValue(
                  FakeAuthSessionRepository(),
                ),
                connectivityMonitorProvider.overrideWith((ref) {
                  final monitor = FakeConnectivityMonitor();
                  ref.onDispose(monitor.dispose);
                  return monitor;
                }),
                profileProgressStoreProvider.overrideWithValue(
                  InMemoryProgressRepository(),
                ),
                progressRepositoryProvider.overrideWithValue(
                  FakeProgressRepository(),
                ),
                savedSessionRepositoryProvider.overrideWithValue(
                  FakeSavedSessionRepository(),
                ),
                downloadedLevelStoreProvider.overrideWith(
                  (ref) => InMemoryDownloadedLevelStore(),
                ),
                leaderboardCacheRepositoryProvider.overrideWith(
                  (ref) => InMemoryLeaderboardCacheRepository(),
                ),
                preferencesRepositoryProvider.overrideWithValue(prefsRepo),
                audioServiceProvider.overrideWithValue(FakeAudioService()),
              ],
              child: const MainApp(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        // Then — title screen renders immediately at full opacity without waiting
        expect(find.byType(TitleScreen), findsOneWidget);
        final fadeWidgets = tester.widgetList<FadeTransition>(
          find.descendant(
            of: find.byType(TitleScreen),
            matching: find.byType(FadeTransition),
          ),
        );
        expect(fadeWidgets, isNotEmpty);
        for (final fade in fadeWidgets) {
          expect(fade.opacity.value, equals(1.0));
        }
      },
    );

    testWidgets(
      'should_reflect_custom_registered_variants_when_variant_registry_is_customized',
      (tester) async {
        // Given
        final customRegistry = GameVariantRegistry()
          ..register(
            const _DynamicStubVariant(
              gameId: 'hexa_lines',
              mode: GameMode.endless,
            ),
          )
          ..register(
            const _DynamicStubVariant(
              gameId: 'hexa_custom',
              mode: GameMode.levels,
            ),
          );
        final robot = HomeRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          registry: customRegistry,
          locale: const Locale('en'),
          skipTitleScreen: false,
        );

        // Then
        expect(find.text('LINES  ·  HEXA_CUSTOM'), findsOneWidget);
      },
    );

    testWidgets(
      'should_render_without_overflow_when_viewport_is_compact_landscape_or_wide',
      (tester) async {
        // Given — compact landscape viewport
        tester.view.physicalSize = const Size(640, 320);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final robot = HomeRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          locale: const Locale('en'),
          skipTitleScreen: false,
        );

        // Then — renders cleanly with zero layout overflow exceptions
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('title_play_button')), findsOneWidget);

        // When — resize to wide desktop viewport
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpAndSettle();

        // Then
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('title_play_button')), findsOneWidget);
      },
    );

    testWidgets(
      'should_provide_generous_vertical_margins_around_title_when_rendered_on_phone_viewport',
      (tester) async {
        // Given — portrait mobile viewport
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final robot = HomeRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          locale: const Locale('en'),
          skipTitleScreen: false,
        );

        // Then — generous spacing above title (from board) and below title (to variant strip)
        final boardBottom = tester
            .getBottomLeft(find.byKey(const Key('title_hero_board')))
            .dy;
        final titleTop = tester
            .getTopLeft(find.byKey(const Key('title_headline')))
            .dy;
        final subtitleBottom = tester
            .getBottomLeft(find.byKey(const Key('title_subheadline')))
            .dy;
        final variantStripTop = tester
            .getTopLeft(find.byKey(const Key('title_variant_strip')))
            .dy;

        expect(titleTop - boardBottom, greaterThanOrEqualTo(44.0));
        expect(variantStripTop - subtitleBottom, greaterThanOrEqualTo(48.0));
      },
    );
  });
}
