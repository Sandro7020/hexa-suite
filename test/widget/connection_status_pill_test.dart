import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/connection_status_pill.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap({
  required Widget child,
  required ThemeData theme,
  Locale locale = const Locale('en'),
}) => MaterialApp(
  theme: theme,
  locale: locale,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('AppTheme & HexaUiTokens', () {
    test(
      'should_provide_forest_green_dark_scheme_and_semantic_tokens_when_building_themes',
      () {
        // Given / When
        final lightTheme = AppTheme.light();
        final darkTheme = AppTheme.dark();
        final lightTokens = lightTheme.extension<HexaUiTokens>();
        final darkTokens = darkTheme.extension<HexaUiTokens>();

        // Then — Both themes attach HexaUiTokens
        expect(lightTokens, isNotNull);
        expect(darkTokens, isNotNull);

        // Dark mode: deep forest-green surface (green channel > red and blue) & mint primary
        final darkSurface = darkTheme.colorScheme.surface;
        expect(darkSurface.computeLuminance(), lessThan(0.05));
        expect(darkSurface.g, greaterThan(darkSurface.r));
        expect(darkSurface.g, greaterThan(darkSurface.b));

        final darkPrimary = darkTheme.colorScheme.primary;
        expect(darkPrimary.g, greaterThan(darkPrimary.r));

        // Offline badge is warm orange/brownish (red > blue) in both modes
        expect(
          lightTokens!.offlineBadge.foreground.r,
          greaterThan(lightTokens.offlineBadge.foreground.b),
        );
        expect(
          darkTokens!.offlineBadge.foreground.r,
          greaterThan(darkTokens.offlineBadge.foreground.b),
        );

        // Online badge is cool blueish (blue > red) in both modes
        expect(
          lightTokens.onlineBadge.foreground.b,
          greaterThan(lightTokens.onlineBadge.foreground.r),
        );
        expect(
          darkTokens.onlineBadge.foreground.b,
          greaterThan(darkTokens.onlineBadge.foreground.r),
        );

        // Per-variant cold accents are distinct across green, blue, purple
        final lightGreen = lightTokens.accentFor(VariantAccentRole.green);
        final lightBlue = lightTokens.accentFor(VariantAccentRole.blue);
        final lightPurple = lightTokens.accentFor(VariantAccentRole.purple);
        expect(lightGreen.foreground, isNot(lightBlue.foreground));
        expect(lightBlue.foreground, isNot(lightPurple.foreground));
        expect(lightGreen.foreground, isNot(lightPurple.foreground));

        // Hexa Fit Shape empty fill pops darker on light surface and lighter on dark surface
        expect(
          lightTokens.fitShapeEmptyFill.computeLuminance(),
          lessThan(lightTheme.colorScheme.surface.computeLuminance()),
        );
        expect(
          darkTokens.fitShapeEmptyFill.computeLuminance(),
          greaterThan(darkTheme.colorScheme.surface.computeLuminance()),
        );

        // Leaderboard rank tiers assign distinct colors for 1st, 2nd, 3rd, and 4th+
        for (final rankColors in [
          lightTokens.leaderboardRankColors,
          darkTokens.leaderboardRankColors,
        ]) {
          final tiers = <Color>{
            rankColors.colorForRank(1),
            rankColors.colorForRank(2),
            rankColors.colorForRank(3),
            rankColors.colorForRank(4),
          };
          expect(tiers, hasLength(4));
          expect(rankColors.colorForRank(5), rankColors.colorForRank(4));
          expect(rankColors.colorForRank(1), rankColors.gold);
          expect(rankColors.colorForRank(2), rankColors.silver);
          expect(rankColors.colorForRank(3), rankColors.copper);
          expect(rankColors.colorForRank(4), rankColors.neutral);
        }

        // Active streak is warm yellow-orange (r > b) and distinct from inactive streak
        expect(lightTokens.streakActive.r, greaterThan(lightTokens.streakActive.b));
        expect(darkTokens.streakActive.r, greaterThan(darkTokens.streakActive.b));
        expect(lightTokens.streakActive, isNot(lightTokens.streakInactive));
        expect(darkTokens.streakActive, isNot(darkTokens.streakInactive));

        // Target highlight pops with strong contrast against each surface
        expect(
          lightTokens.targetHighlight.computeLuminance(),
          lessThan(lightTheme.colorScheme.surface.computeLuminance()),
        );
        expect(
          darkTokens.targetHighlight.computeLuminance(),
          greaterThan(darkTheme.colorScheme.surface.computeLuminance()),
        );
      },
    );

    test(
      'should_standardize_dark_accent_and_rounded_rectangle_button_shapes_when_building_themes',
      () {
        // Given / When
        final lightTheme = AppTheme.light();
        final darkTheme = AppTheme.dark();

        // Then — Dark primary matches TitleScreen emerald accent (#A7F3D0)
        expect(darkTheme.colorScheme.primary, const Color(0xFFA7F3D0));
        expect(
          darkTheme.colorScheme.primary,
          equals(darkTheme.colorScheme.onPrimaryContainer),
        );
        expect(lightTheme.colorScheme.primary, const Color(0xFF0F7659));

        // Standard buttons share rounded-rectangle shape in both themes
        for (final theme in <ThemeData>[lightTheme, darkTheme]) {
          final buttonStyles = <ButtonStyle?>[
            theme.filledButtonTheme.style,
            theme.outlinedButtonTheme.style,
            theme.textButtonTheme.style,
            theme.elevatedButtonTheme.style,
          ];
          for (final style in buttonStyles) {
            final shape = style?.shape?.resolve(<WidgetState>{});
            expect(shape, isA<RoundedRectangleBorder>());
            expect(
              (shape! as RoundedRectangleBorder).borderRadius,
              BorderRadius.circular(AppTheme.buttonBorderRadius),
            );
          }
          // Theme/language SegmentedButton keeps its default Material 3 shape
          expect(theme.segmentedButtonTheme.style, isNull);
        }
      },
    );
  });

  group('ConnectionStatusPill', () {
    for (final (modeName, theme) in <(String, ThemeData)>[
      ('light', AppTheme.light()),
      ('dark', AppTheme.dark()),
    ]) {
      testWidgets(
        modeName == 'light'
            ? 'should_render_offline_warm_badge_in_light_theme_when_is_online_is_false'
            : 'should_render_offline_warm_badge_in_dark_theme_when_is_online_is_false',
        (tester) async {
          // Given
          final tokens = theme.extension<HexaUiTokens>()!;

          // When
          await tester.pumpWidget(
            _wrap(
              theme: theme,
              child: const ConnectionStatusPill(
                key: Key('status_pill'),
                isOnline: false,
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Then
          expect(find.text('Offline'), findsOneWidget);
          final text = tester.widget<Text>(find.text('Offline'));
          expect(text.style?.color, tokens.offlineBadge.foreground);
          final container = tester.widget<Container>(
            find.descendant(
              of: find.byKey(const Key('status_pill')),
              matching: find.byType(Container),
            ),
          );
          final decoration = container.decoration! as BoxDecoration;
          expect(decoration.color, tokens.offlineBadge.background);
        },
      );

      testWidgets(
        modeName == 'light'
            ? 'should_render_online_blue_badge_in_light_theme_when_is_online_is_true'
            : 'should_render_online_blue_badge_in_dark_theme_when_is_online_is_true',
        (tester) async {
          // Given
          final tokens = theme.extension<HexaUiTokens>()!;

          // When
          await tester.pumpWidget(
            _wrap(
              theme: theme,
              child: const ConnectionStatusPill(
                key: Key('status_pill'),
                isOnline: true,
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Then
          expect(find.text('Synced'), findsOneWidget);
          final text = tester.widget<Text>(find.text('Synced'));
          expect(text.style?.color, tokens.onlineBadge.foreground);
          final container = tester.widget<Container>(
            find.descendant(
              of: find.byKey(const Key('status_pill')),
              matching: find.byType(Container),
            ),
          );
          final decoration = container.decoration! as BoxDecoration;
          expect(decoration.color, tokens.onlineBadge.background);
        },
      );
    }

    testWidgets(
      'should_render_spanish_offline_and_online_labels_when_locale_is_es',
      (tester) async {
        // Given / When — Offline in Spanish
        await tester.pumpWidget(
          _wrap(
            theme: AppTheme.dark(),
            locale: const Locale('es'),
            child: const ConnectionStatusPill(isOnline: false),
          ),
        );
        await tester.pumpAndSettle();

        // Then
        expect(find.text('Sin conexión'), findsOneWidget);

        // When — Online in Spanish
        await tester.pumpWidget(
          _wrap(
            theme: AppTheme.dark(),
            locale: const Locale('es'),
            child: const ConnectionStatusPill(isOnline: true),
          ),
        );
        await tester.pumpAndSettle();

        // Then
        expect(find.text('Sincronizado'), findsOneWidget);
      },
    );
  });
}
