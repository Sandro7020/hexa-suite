import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/home/home_entry_screen.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Root Flutter application widget configuring Material 3 themes, English and
/// Spanish localization, lifecycle-driven background cloud sync retries
/// (`UC-015`, `UC-016 E1`), and the launch entry flow
/// ([TitleScreen] -> [HomeScreen]).
final class MainApp extends ConsumerStatefulWidget {
  static const Locale fallbackLocale = Locale('en');

  final Locale? locale;
  final ThemeMode? themeMode;

  const MainApp({super.key, this.locale, this.themeMode});

  @override
  ConsumerState<MainApp> createState() => _MainAppState();

  /// Resolves the device's preferred locale list against [supportedLocales],
  /// falling back to English (`en`) when no preferred locale is supported
  /// (`UC-018 A1`).
  static Locale resolveLocaleList(
    List<Locale>? locales,
    Iterable<Locale> supportedLocales,
  ) {
    if (locales != null) {
      for (final preferred in locales) {
        final match = _matchSupportedLocale(preferred, supportedLocales);
        if (match != null) {
          return match;
        }
      }
    }
    return fallbackLocale;
  }

  /// Resolves a single candidate [locale] against [supportedLocales], falling
  /// back to English (`en`) when unsupported (`UC-018 A1`).
  static Locale resolveSingleLocale(
    Locale? locale,
    Iterable<Locale> supportedLocales,
  ) {
    if (locale != null) {
      final match = _matchSupportedLocale(locale, supportedLocales);
      if (match != null) {
        return match;
      }
    }
    return fallbackLocale;
  }

  static Locale? _matchSupportedLocale(
    Locale candidate,
    Iterable<Locale> supportedLocales,
  ) {
    for (final supported in supportedLocales) {
      if (supported == candidate) {
        return supported;
      }
    }
    for (final supported in supportedLocales) {
      if (supported.languageCode == candidate.languageCode) {
        return supported;
      }
    }
    return null;
  }
}

final class _MainAppState extends ConsumerState<MainApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Download the Level Catalog in the background (RF-013, ADR-0013); the
    // UI reads the cached or bundled levels meanwhile and never waits.
    unawaited(ref.read(levelCatalogSyncCoordinatorProvider).onAppStarted());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(syncCoordinatorProvider).onAppResumed());
      unawaited(ref.read(levelCatalogSyncCoordinatorProvider).onAppResumed());
    }
  }

  @override
  Widget build(BuildContext context) {
    // Trigger startup AuthSession restoration (UC-015) and bind connectivity
    // monitoring eagerly without blocking TitleScreen rendering.
    ref.watch(authControllerProvider);
    ref.watch(syncCoordinatorProvider);
    final settingsState = ref.watch(settingsControllerProvider);
    final effectiveThemeMode =
        widget.themeMode ?? _toFlutterThemeMode(settingsState.preferences.theme);
    final effectiveLocale =
        widget.locale ?? _toFlutterLocale(settingsState.preferences.locale);

    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context)!.appTitle,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: effectiveThemeMode,
      locale: effectiveLocale,
      localeListResolutionCallback: MainApp.resolveLocaleList,
      localeResolutionCallback: MainApp.resolveSingleLocale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: const HomeEntryScreen(),
    );
  }

  ThemeMode _toFlutterThemeMode(ThemePreference preference) {
    return switch (preference) {
      ThemePreference.system => ThemeMode.system,
      ThemePreference.light => ThemeMode.light,
      ThemePreference.dark => ThemeMode.dark,
    };
  }

  Locale? _toFlutterLocale(LocalePreference preference) {
    return switch (preference) {
      LocalePreference.system => null,
      LocalePreference.en => const Locale('en'),
      LocalePreference.es => const Locale('es'),
    };
  }
}
