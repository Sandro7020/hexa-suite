import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_audio_service.dart';
import '../_support/fakes/fake_auth_session_repository.dart';
import '../_support/fakes/fake_preferences_repository.dart';
import '../_support/robots/settings_robot.dart';

void main() {
  group('SettingsScreen', () {
    testWidgets(
      'should_open_settings_from_home_and_return_cleanly_when_back_is_tapped',
      (tester) async {
        // Given
        final robot = SettingsRobot(tester);
        await robot.pumpApp(locale: const Locale('en'));
        expect(robot.home.settingsButton, findsOneWidget);

        // When
        await robot.openFromHome();

        // Then
        expect(robot.settingsScreen, findsOneWidget);
        expect(robot.appearanceSection, findsOneWidget);
        expect(robot.themeSelector, findsOneWidget);
        expect(robot.languageSection, findsOneWidget);
        expect(robot.languageSelector, findsOneWidget);
        expect(robot.selectedLanguage(), equals(LocalePreference.system));
        expect(robot.saveWarningBanner, findsNothing);

        // When
        await robot.tapBack();

        // Then
        expect(robot.settingsScreen, findsNothing);
        expect(robot.home.variantCard('hexa_lines'), findsOneWidget);
      },
    );

    testWidgets(
      'should_render_home_immediately_and_hydrate_saved_theme_when_startup_load_completes',
      (tester) async {
        // Given — Delayed preferences load simulating async SQLite read (`UC-015`)
        final loadGate = Completer<void>();
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(theme: ThemePreference.dark),
          loadGate: loadGate,
        );
        final robot = SettingsRobot(tester);

        // When — Pump initial frame before loadGate resolves
        await robot.pumpApp(
          preferencesRepository: prefsRepo,
          locale: const Locale('en'),
          settle: false,
        );

        // Then — Home is not blocked and starts with default System theme mode
        expect(robot.home.settingsButton, findsOneWidget);
        expect(robot.currentAppThemeMode(), equals(ThemeMode.system));

        // When — Async startup hydration finishes
        loadGate.complete();
        await tester.pumpAndSettle();

        // Then — Hydrated dark theme applies live without restart
        expect(robot.currentAppThemeMode(), equals(ThemeMode.dark));
        expect(
          robot.currentBrightness(robot.home.settingsButton),
          equals(Brightness.dark),
        );
      },
    );

    testWidgets(
      'should_update_theme_immediately_across_settings_and_home_and_persist_when_theme_is_selected',
      (tester) async {
        // Given
        final prefsRepo = FakePreferencesRepository();
        final robot = SettingsRobot(tester);
        await robot.pumpApp(
          preferencesRepository: prefsRepo,
          locale: const Locale('en'),
        );
        await robot.openFromHome();

        // When — Switch to Light
        await robot.selectThemeLabel('Light');

        // Then
        expect(robot.currentAppThemeMode(), equals(ThemeMode.light));
        expect(
          robot.currentBrightness(robot.settingsScreen),
          equals(Brightness.light),
        );
        expect(prefsRepo.current.theme, equals(ThemePreference.light));

        // When — Switch to Dark
        await robot.selectThemeLabel('Dark');

        // Then
        expect(robot.currentAppThemeMode(), equals(ThemeMode.dark));
        expect(
          robot.currentBrightness(robot.settingsScreen),
          equals(Brightness.dark),
        );
        expect(prefsRepo.current.theme, equals(ThemePreference.dark));

        // When — Navigate back to Home without restarting
        await robot.tapBack();

        // Then — Home reflects the live Dark theme
        expect(
          robot.currentBrightness(robot.home.settingsButton),
          equals(Brightness.dark),
        );

        // When — Re-open Settings and switch back to System
        await robot.openFromHome();
        await robot.selectThemeLabel('System');

        // Then
        expect(robot.currentAppThemeMode(), equals(ThemeMode.system));
        expect(prefsRepo.current.theme, equals(ThemePreference.system));
      },
    );

    testWidgets(
      'should_apply_theme_for_session_and_show_warning_banner_when_saving_preferences_fails',
      (tester) async {
        // Given (`UC-018 E1`)
        final prefsRepo = FakePreferencesRepository(throwOnSave: true);
        final robot = SettingsRobot(tester);
        await robot.pumpApp(
          preferencesRepository: prefsRepo,
          locale: const Locale('en'),
        );
        await robot.openFromHome();

        // When
        await robot.selectThemeLabel('Dark');

        // Then — Theme changes in-session and non-blocking warning appears
        expect(robot.currentAppThemeMode(), equals(ThemeMode.dark));
        expect(
          robot.currentBrightness(robot.settingsScreen),
          equals(Brightness.dark),
        );
        expect(robot.saveWarningBanner, findsOneWidget);
        expect(
          find.text(
            'Could not save your preferences. Changes still apply for this session.',
          ),
          findsOneWidget,
        );

        // When — Return to Home
        await robot.tapBack();

        // Then — In-session theme still holds on Home
        expect(
          robot.currentBrightness(robot.home.settingsButton),
          equals(Brightness.dark),
        );
      },
    );

    testWidgets(
      'should_render_localized_spanish_copy_when_locale_is_es',
      (tester) async {
        // Given
        final prefsRepo = FakePreferencesRepository(throwOnSave: true);
        final robot = SettingsRobot(tester);
        await robot.pumpApp(
          preferencesRepository: prefsRepo,
          locale: const Locale('es'),
        );

        // When
        await robot.openFromHome();
        await robot.selectThemeLabel('Oscuro');

        // Then
        expect(find.text('Ajustes'), findsOneWidget);
        expect(find.text('Apariencia'), findsOneWidget);
        expect(find.text('Tema'), findsOneWidget);
        expect(
          find.descendant(of: robot.themeSelector, matching: find.text('Sistema')),
          findsOneWidget,
        );
        expect(find.text('Claro'), findsOneWidget);
        expect(find.text('Oscuro'), findsOneWidget);
        expect(find.text('Idioma'), findsOneWidget);
        expect(find.text('Idioma de la aplicación'), findsOneWidget);
        expect(
          find.descendant(
            of: robot.languageSelector,
            matching: find.text('Sistema'),
          ),
          findsOneWidget,
        );
        expect(find.text('English'), findsOneWidget);
        expect(find.text('Español'), findsOneWidget);
        expect(
          find.text(
            'No se pudieron guardar tus preferencias. Los cambios seguirán aplicándose en esta sesión.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_render_without_overflow_on_narrow_phone_when_locale_is_spanish',
      (tester) async {
        // Given
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final robot = SettingsRobot(tester);

        // When
        await robot.pumpApp(locale: const Locale('es'));
        await robot.openFromHome();

        // Then
        expect(robot.settingsScreen, findsOneWidget);
        expect(robot.audioSection, findsOneWidget);
        expect(robot.themeSelector, findsOneWidget);
        expect(robot.languageSelector, findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'should_render_home_immediately_and_hydrate_saved_locale_when_startup_load_completes',
      (tester) async {
        // Given — Delayed preferences load simulating async SQLite read (`UC-015`)
        final loadGate = Completer<void>();
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(locale: LocalePreference.es),
          loadGate: loadGate,
        );
        final robot = SettingsRobot(tester);

        // When — Pump initial frame before loadGate resolves
        await robot.pumpApp(
          preferencesRepository: prefsRepo,
          settle: false,
        );

        // Then — Home is not blocked and starts in English default locale
        expect(find.text('Offline'), findsOneWidget);
        expect(
          robot.currentLocale(robot.home.settingsButton),
          equals(const Locale('en')),
        );

        // When — Async startup hydration finishes
        loadGate.complete();
        await tester.pumpAndSettle();

        // Then — Hydrated Spanish locale applies live across Home without restart
        expect(
          robot.currentLocale(robot.home.settingsButton),
          equals(const Locale('es')),
        );
        expect(find.text('Invitado'), findsOneWidget);
        expect(find.text('Sin conexión'), findsOneWidget);
      },
    );

    testWidgets(
      'should_switch_language_live_across_settings_and_home_and_persist_when_locale_is_selected',
      (tester) async {
        // Given
        final prefsRepo = FakePreferencesRepository();
        final robot = SettingsRobot(tester);
        await robot.pumpApp(preferencesRepository: prefsRepo);
        await robot.openFromHome();
        expect(robot.selectedLanguage(), equals(LocalePreference.system));
        expect(
          robot.currentLocale(robot.settingsScreen),
          equals(const Locale('en')),
        );

        // When — Switch to Español
        await robot.selectLanguageLabel('Español');

        // Then — Settings re-localizes immediately without restart
        expect(robot.selectedLanguage(), equals(LocalePreference.es));
        expect(
          robot.currentLocale(robot.settingsScreen),
          equals(const Locale('es')),
        );
        expect(find.text('Ajustes'), findsOneWidget);
        expect(find.text('Apariencia'), findsOneWidget);
        expect(find.text('Idioma'), findsOneWidget);
        expect(prefsRepo.current.locale, equals(LocalePreference.es));

        // When — Navigate back to Home without restarting
        await robot.tapBack();

        // Then — Home reflects live Spanish localization
        expect(
          robot.currentLocale(robot.home.settingsButton),
          equals(const Locale('es')),
        );
        expect(find.text('Invitado'), findsOneWidget);
        expect(find.text('Sin conexión'), findsOneWidget);

        // When — Re-open Settings and switch back to English
        await robot.openFromHome();
        await robot.selectLanguageLabel('English');

        // Then — Settings re-localizes immediately to English
        expect(robot.selectedLanguage(), equals(LocalePreference.en));
        expect(
          robot.currentLocale(robot.settingsScreen),
          equals(const Locale('en')),
        );
        expect(find.text('Settings'), findsOneWidget);
        expect(find.text('Appearance'), findsOneWidget);
        expect(find.text('Language'), findsOneWidget);
        expect(prefsRepo.current.locale, equals(LocalePreference.en));

        // When — Navigate back to Home
        await robot.tapBack();

        // Then — Home reflects live English localization
        expect(find.text('Guest'), findsOneWidget);
        expect(find.text('Offline'), findsOneWidget);

        // When — Re-open Settings and switch back to System
        await robot.openFromHome();
        await robot.selectLanguageLabel('System');

        // Then
        expect(robot.selectedLanguage(), equals(LocalePreference.system));
        expect(prefsRepo.current.locale, equals(LocalePreference.system));
      },
    );

    testWidgets(
      'should_apply_locale_for_session_and_show_warning_banner_when_saving_locale_fails',
      (tester) async {
        // Given (`UC-018 E1`)
        final prefsRepo = FakePreferencesRepository(throwOnSave: true);
        final robot = SettingsRobot(tester);
        await robot.pumpApp(preferencesRepository: prefsRepo);
        await robot.openFromHome();

        // When
        await robot.selectLanguageLabel('Español');

        // Then — Language changes in-session and non-blocking warning appears in Spanish
        expect(robot.selectedLanguage(), equals(LocalePreference.es));
        expect(
          robot.currentLocale(robot.settingsScreen),
          equals(const Locale('es')),
        );
        expect(robot.saveWarningBanner, findsOneWidget);
        expect(
          find.text(
            'No se pudieron guardar tus preferencias. Los cambios seguirán aplicándose en esta sesión.',
          ),
          findsOneWidget,
        );
        expect(prefsRepo.current.locale, equals(LocalePreference.system));

        // When — Return to Home
        await robot.tapBack();

        // Then — In-session Spanish locale holds on Home
        expect(find.text('Sin conexión'), findsOneWidget);
      },
    );

    testWidgets(
      'should_fallback_to_english_when_language_is_system_and_device_locale_is_unsupported',
      (tester) async {
        // Given (`UC-018 A1`) — Unsupported French and German device locales
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        for (final unsupported in const <List<Locale>>[
          <Locale>[Locale('fr', 'FR')],
          <Locale>[Locale('de', 'DE')],
        ]) {
          await tester.pumpWidget(const SizedBox.shrink());
          tester.platformDispatcher.localesTestValue = unsupported;
          final robot = SettingsRobot(tester);

          // When
          await robot.pumpApp(
            preferencesRepository: FakePreferencesRepository(),
          );

          // Then — Home falls back cleanly to English
          expect(
            robot.currentLocale(robot.home.settingsButton),
            equals(const Locale('en')),
          );
          expect(find.text('Guest'), findsOneWidget);
          expect(find.text('Offline'), findsOneWidget);

          // When — Open Settings
          await robot.openFromHome();

          // Then — Settings also displays complete English copy with rounded back button and Home-aligned AppBar margins
          final backBtn = tester.widget<IconButton>(robot.backButton);
          expect(backBtn.style?.backgroundColor, isNotNull);
          expect(
            backBtn.style?.shape?.resolve(<WidgetState>{}),
            isA<RoundedRectangleBorder>(),
          );
          final appBarRect = tester.getRect(find.byType(AppBar));
          final backRect = tester.getRect(robot.backButton);
          expect(appBarRect.height, closeTo(80.0, 0.5));
          expect(backRect.left, closeTo(20.0, 0.5));
          expect(backRect.top, closeTo(21.0, 0.5));
          expect(robot.selectedLanguage(), equals(LocalePreference.system));
          expect(find.text('Settings'), findsOneWidget);
          expect(find.text('Language'), findsOneWidget);
        }
      },
    );

    testWidgets(
      'should_resolve_supported_secondary_locale_and_fallback_null_to_english_when_callbacks_invoked',
      (tester) async {
        // Given
        final robot = SettingsRobot(tester);
        await robot.pumpApp(preferencesRepository: FakePreferencesRepository());
        final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
        const supported = <Locale>[Locale('en'), Locale('es')];

        // When / Then — Mixed preferred list picks first supported match ('es')
        expect(
          app.localeListResolutionCallback!(
            const <Locale>[Locale('fr', 'FR'), Locale('es', 'MX')],
            supported,
          ),
          equals(const Locale('es')),
        );

        // When / Then — Null or empty list falls back to English
        expect(
          app.localeListResolutionCallback!(null, supported),
          equals(const Locale('en')),
        );
        expect(
          app.localeListResolutionCallback!(const <Locale>[], supported),
          equals(const Locale('en')),
        );

        // When / Then — Single-locale callback matches supported and falls back on null/unsupported
        expect(
          app.localeResolutionCallback!(const Locale('es', 'ES'), supported),
          equals(const Locale('es')),
        );
        expect(
          app.localeResolutionCallback!(const Locale('fr'), supported),
          equals(const Locale('en')),
        );
        expect(
          app.localeResolutionCallback!(null, supported),
          equals(const Locale('en')),
        );
      },
    );

    testWidgets(
      'should_render_localized_audio_section_without_bgm_toggle_when_opened',
      (tester) async {
        // Given
        final robot = SettingsRobot(tester);
        await robot.pumpApp(locale: const Locale('en'));

        // When
        await robot.openFromHome();

        // Then
        expect(robot.audioSection, findsOneWidget);
        expect(robot.sfxSwitch, findsOneWidget);
        expect(robot.sfxSlider, findsOneWidget);
        expect(find.byType(Switch), findsOneWidget);
        expect(find.text('Audio'), findsOneWidget);
        expect(find.text('Sound effects'), findsOneWidget);
        expect(find.text('Volume'), findsOneWidget);
        expect(find.text('80%'), findsOneWidget);
        expect(robot.readSfxSwitch().value, isTrue);
        expect(robot.readSfxSlider().value, closeTo(0.8, 0.001));
        expect(robot.readSfxSlider().onChanged, isNotNull);

        // When — Return to Home and re-open in Spanish
        await robot.tapBack();
        await robot.pumpApp(locale: const Locale('es'));
        await robot.openFromHome();

        // Then
        expect(find.text('Audio'), findsOneWidget);
        expect(find.text('Efectos de sonido'), findsOneWidget);
        expect(find.text('Volumen'), findsOneWidget);
      },
    );

    testWidgets(
      'should_hydrate_and_sync_audio_preferences_on_startup_when_load_completes',
      (tester) async {
        // Given
        final loadGate = Completer<void>();
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(sfxEnabled: false, sfxVolume: 0.35),
          loadGate: loadGate,
        );
        final audio = FakeAudioService();
        final robot = SettingsRobot(tester);

        // When
        await robot.pumpApp(
          preferencesRepository: prefsRepo,
          audioService: audio,
          locale: const Locale('en'),
          settle: false,
        );

        // Then — Home is unblocked
        expect(robot.home.settingsButton, findsOneWidget);

        // When — Startup hydration completes
        loadGate.complete();
        await tester.pumpAndSettle();

        // Then — Audio service is synced and Settings reflects hydrated state
        expect(audio.sfxEnabled, isFalse);
        expect(audio.sfxVolume, closeTo(0.35, 0.001));

        await robot.openFromHome();
        expect(robot.readSfxSwitch().value, isFalse);
        expect(robot.readSfxSlider().value, closeTo(0.35, 0.001));
        expect(robot.readSfxSlider().onChanged, isNull);
      },
    );

    testWidgets(
      'should_mute_preserve_volume_disable_slider_and_restore_when_switch_toggled',
      (tester) async {
        // Given
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(sfxEnabled: true, sfxVolume: 0.65),
        );
        final audio = FakeAudioService();
        final robot = SettingsRobot(tester);
        await robot.pumpApp(
          preferencesRepository: prefsRepo,
          audioService: audio,
          locale: const Locale('en'),
        );
        await robot.openFromHome();
        audio.clear();

        // When — Mute SFX
        await robot.toggleSfxSwitch();

        // Then — Volume preserved, slider disabled, audio muted
        expect(robot.readSfxSwitch().value, isFalse);
        expect(robot.readSfxSlider().value, closeTo(0.65, 0.001));
        expect(robot.readSfxSlider().onChanged, isNull);
        expect(audio.sfxEnabled, isFalse);
        expect(audio.sfxVolume, closeTo(0.65, 0.001));
        expect(prefsRepo.current.sfxEnabled, isFalse);
        expect(prefsRepo.current.sfxVolume, closeTo(0.65, 0.001));
        expect(audio.playedCues, isEmpty);

        // When — Unmute SFX
        await robot.toggleSfxSwitch();

        // Then — Preserved volume restored and slider re-enabled
        expect(robot.readSfxSwitch().value, isTrue);
        expect(robot.readSfxSlider().value, closeTo(0.65, 0.001));
        expect(robot.readSfxSlider().onChanged, isNotNull);
        expect(audio.sfxEnabled, isTrue);
        expect(audio.sfxVolume, closeTo(0.65, 0.001));
        expect(prefsRepo.current.sfxEnabled, isTrue);
        expect(prefsRepo.current.sfxVolume, closeTo(0.65, 0.001));
      },
    );

    testWidgets(
      'should_auto_mute_at_zero_and_restore_half_volume_on_unmute_when_slider_dragged_to_zero',
      (tester) async {
        // Given
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(sfxEnabled: true, sfxVolume: 0.8),
        );
        final audio = FakeAudioService();
        final robot = SettingsRobot(tester);
        await robot.pumpApp(
          preferencesRepository: prefsRepo,
          audioService: audio,
          locale: const Locale('en'),
        );
        await robot.openFromHome();
        audio.clear();

        // When — Drag slider all the way to the left edge (0%)
        final sliderBox = tester.getRect(robot.sfxSlider);
        await tester.dragFrom(
          sliderBox.center,
          Offset(-(sliderBox.width + 20.0), 0.0),
        );
        await tester.pumpAndSettle();

        // Then — Auto-muted at 0% without playing preview sound
        expect(robot.readSfxSwitch().value, isFalse);
        expect(robot.readSfxSlider().value, closeTo(0.0, 0.001));
        expect(robot.readSfxSlider().onChanged, isNull);
        expect(audio.sfxEnabled, isFalse);
        expect(audio.sfxVolume, closeTo(0.0, 0.001));
        expect(audio.playedCues, isEmpty);

        // When — Toggle SFX back on
        await robot.toggleSfxSwitch();

        // Then — Restores 50% volume and re-enables slider
        expect(robot.readSfxSwitch().value, isTrue);
        expect(robot.readSfxSlider().value, closeTo(0.5, 0.001));
        expect(robot.readSfxSlider().onChanged, isNotNull);
        expect(audio.sfxEnabled, isTrue);
        expect(audio.sfxVolume, closeTo(0.5, 0.001));
        expect(prefsRepo.current.sfxVolume, closeTo(0.5, 0.001));
      },
    );

    testWidgets(
      'should_play_preview_sound_at_updated_volume_when_slider_adjustment_ends',
      (tester) async {
        // Given
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(sfxEnabled: true, sfxVolume: 0.8),
        );
        final audio = FakeAudioService();
        final robot = SettingsRobot(tester);
        await robot.pumpApp(
          preferencesRepository: prefsRepo,
          audioService: audio,
          locale: const Locale('en'),
        );
        await robot.openFromHome();
        audio.clear();

        // When — Drag slider slightly left and release (onChangeEnd)
        final sliderBox = tester.getRect(robot.sfxSlider);
        await tester.dragFrom(sliderBox.center, const Offset(-60.0, 0.0));
        await tester.pumpAndSettle();

        // Then — Volume changed and preview cue played at the updated volume
        expect(audio.sfxEnabled, isTrue);
        expect(audio.sfxVolume, lessThan(0.8));
        expect(audio.sfxVolume, greaterThan(0.0));
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.uiTap]));
      },
    );

    testWidgets(
      'should_keep_slider_enabled_and_commit_final_volume_when_dragged_to_zero_and_back_up_before_release',
      (tester) async {
        // Given
        final prefsRepo = FakePreferencesRepository(
          initial: const AppPreferences(sfxEnabled: true, sfxVolume: 0.8),
        );
        final audio = FakeAudioService();
        final robot = SettingsRobot(tester);
        await robot.pumpApp(
          preferencesRepository: prefsRepo,
          audioService: audio,
          locale: const Locale('en'),
        );
        await robot.openFromHome();
        audio.clear();

        // When — Drag momentarily down to 0% without releasing
        final sliderBox = tester.getRect(robot.sfxSlider);
        final gesture = await tester.startGesture(sliderBox.center);
        await gesture.moveTo(Offset(sliderBox.left - 20.0, sliderBox.center.dy));
        await tester.pump();

        // Then — Slider stays enabled mid-drag and does not auto-mute before release
        expect(robot.readSfxSwitch().value, isTrue);
        expect(robot.readSfxSlider().onChanged, isNotNull);
        expect(robot.readSfxSlider().value, closeTo(0.0, 0.001));
        expect(find.text('0%'), findsOneWidget);
        expect(prefsRepo.current.sfxEnabled, isTrue);
        expect(audio.playedCues, isEmpty);

        // When — Continue the same gesture back up to ~60% and release
        await gesture.moveTo(
          Offset(sliderBox.left + sliderBox.width * 0.6, sliderBox.center.dy),
        );
        await tester.pump();
        expect(robot.readSfxSlider().value, greaterThan(0.3));

        await gesture.up();
        await tester.pumpAndSettle();

        // Then — Final non-zero volume is committed with preview chime
        expect(robot.readSfxSwitch().value, isTrue);
        expect(robot.readSfxSlider().onChanged, isNotNull);
        expect(robot.readSfxSlider().value, greaterThan(0.3));
        expect(prefsRepo.current.sfxEnabled, isTrue);
        expect(prefsRepo.current.sfxVolume, greaterThan(0.3));
        expect(audio.sfxEnabled, isTrue);
        expect(audio.sfxVolume, equals(prefsRepo.current.sfxVolume));
        expect(audio.playedCues, equals(const <SoundCue>[SoundCue.uiTap]));
      },
    );

    testWidgets(
      'should_layout_spanish_guest_account_buttons_side_by_side_with_equal_width_when_viewport_is_narrow',
      (tester) async {
        // Given — Narrow 360dp Spanish viewport as Guest
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final robot = SettingsRobot(tester);
        await robot.pumpApp(locale: const Locale('es'));

        // When
        await robot.openFromHome();

        // Then — Iniciar sesión and Crear cuenta sit on one row with equal widths and rounded corners
        expect(tester.takeException(), isNull);
        final signInRect = tester.getRect(robot.signInButton);
        final createRect = tester.getRect(robot.createAccountButton);
        expect(signInRect.top, closeTo(createRect.top, 1.0));
        expect(signInRect.width, closeTo(createRect.width, 1.0));
        expect(signInRect.right, lessThan(createRect.left));

        final signInMaterial = tester.widget<Material>(
          find.descendant(of: robot.signInButton, matching: find.byType(Material)),
        );
        final createMaterial = tester.widget<Material>(
          find.descendant(
            of: robot.createAccountButton,
            matching: find.byType(Material),
          ),
        );
        expect(signInMaterial.shape, isA<RoundedRectangleBorder>());
        expect(createMaterial.shape, isA<RoundedRectangleBorder>());
      },
    );

    testWidgets(
      'should_layout_spanish_signed_in_account_buttons_side_by_side_with_equal_width_when_viewport_is_narrow',
      (tester) async {
        // Given — Narrow 360dp Spanish viewport with an authenticated Account
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final authRepo = FakeAuthSessionRepository(
          initial: const AuthSession(
            accessToken: 'tok_123',
            account: Account(
              id: 'acc_1',
              username: 'JugadorUno',
              email: 'jugador@example.com',
            ),
          ),
        );
        final robot = SettingsRobot(tester);
        await robot.pumpApp(
          authSessionRepository: authRepo,
          locale: const Locale('es'),
        );

        // When
        await robot.openFromHome();

        // Then — Sincronizar and Cerrar sesión sit on one row with equal widths
        expect(tester.takeException(), isNull);
        expect(
          find.descendant(
            of: robot.syncNowButton,
            matching: find.text('Sincronizar'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.signOutButton,
            matching: find.text('Cerrar sesión'),
          ),
          findsOneWidget,
        );

        final syncRect = tester.getRect(robot.syncNowButton);
        final signOutRect = tester.getRect(robot.signOutButton);
        expect(syncRect.top, closeTo(signOutRect.top, 1.0));
        expect(syncRect.width, closeTo(signOutRect.width, 1.0));
        expect(syncRect.right, lessThan(signOutRect.left));
      },
    );
  });
}
