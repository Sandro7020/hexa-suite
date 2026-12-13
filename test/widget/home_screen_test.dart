import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/domain/variants/hexa_lines/hexa_lines.dart';
import 'package:hexa/infrastructure/ui/game/game_screen.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_progress_repository.dart';
import '../_support/fakes/fake_saved_session_repository.dart';
import '../_support/mothers/session_mother.dart';
import '../_support/robots/home_robot.dart';

final class _DynamicStubVariant implements IGameVariant {
  @override
  final String gameId;

  @override
  final GameMode mode;

  const _DynamicStubVariant({required this.gameId, required this.mode});
}

void main() {
  group('HomeScreen', () {
    testWidgets(
      'should_boot_offline_in_guest_mode_and_show_hexa_lines_with_no_record_when_first_run',
      (tester) async {
        // Given
        final progressRepo = FakeProgressRepository();
        final robot = HomeRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: progressRepo,
          locale: const Locale('en'),
        );

        // Then — Lowered header, rounded settings button, separated player & offline status, and footer
        expect(find.text('Hexa Suite'), findsOneWidget);
        expect(tester.getTopLeft(find.text('Hexa Suite')).dy, greaterThanOrEqualTo(16));
        final settingsBtn = tester.widget<IconButton>(robot.settingsButton);
        expect(settingsBtn.style?.backgroundColor, isNotNull);
        expect(
          settingsBtn.style?.shape?.resolve(<WidgetState>{}),
          isA<RoundedRectangleBorder>(),
        );
        expect(robot.playerIdentity, findsOneWidget);
        expect(
          find.descendant(of: robot.playerIdentity, matching: find.text('PLAYER')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: robot.playerIdentity, matching: find.text('Guest')),
          findsOneWidget,
        );
        expect(robot.connectionStatusPill, findsOneWidget);
        expect(
          find.descendant(
            of: robot.connectionStatusPill,
            matching: find.text('Offline'),
          ),
          findsOneWidget,
        );
        expect(
          tester.getTopLeft(robot.playerIdentity).dx,
          lessThan(tester.getTopLeft(robot.connectionStatusPill).dx),
        );

        final linesCard = robot.variantCard('hexa_lines');
        expect(linesCard, findsOneWidget);
        expect(find.text('Hexa Lines'), findsOneWidget);
        expect(
          find.descendant(
            of: linesCard,
            matching: find.text('Complete hex lines across three axes.'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: linesCard, matching: find.text('No record yet')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.variantActionButton('hexa_lines'),
            matching: find.text('Play'),
          ),
          findsOneWidget,
        );
        expect(robot.homeFooter, findsOneWidget);
        expect(find.text('THREE WAYS TO PLAY.'), findsOneWidget);
        expect(robot.warningBanner, findsNothing);
      },
    );

    testWidgets('should_display_best_score_when_variant_has_saved_progress', (
      tester,
    ) async {
      // Given
      final progressRepo = FakeProgressRepository(
        initial: <String, Progress>{
          'hexa_lines': Progress.highScore('hexa_lines', 2450),
        },
      );
      final robot = HomeRobot(tester);

      // When
      await robot.pumpApp(
        progressRepository: progressRepo,
        locale: const Locale('en'),
      );

      // Then
      final linesCard = robot.variantCard('hexa_lines');
      expect(linesCard, findsOneWidget);
      expect(
        find.descendant(of: linesCard, matching: find.text('Best score: 2450')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: linesCard, matching: find.text('No record yet')),
        findsNothing,
      );
    });

    testWidgets(
      'should_show_non_blocking_warning_and_keep_variants_selectable_when_progress_read_fails',
      (tester) async {
        // Given
        final progressRepo = FakeProgressRepository(
          readError: StateError('storage unavailable'),
        );
        final robot = HomeRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: progressRepo,
          locale: const Locale('en'),
        );

        // Then — Warning shown and card remains visible with fallback copy
        expect(robot.warningBanner, findsOneWidget);
        expect(
          find.text(
            'Could not load saved progress. You can still play normally.',
          ),
          findsOneWidget,
        );
        final linesCard = robot.variantCard('hexa_lines');
        expect(linesCard, findsOneWidget);
        expect(
          find.descendant(of: linesCard, matching: find.text('No record yet')),
          findsOneWidget,
        );

        // When — Tapping the card navigates cleanly into GameScreen
        await robot.tapVariant('hexa_lines');

        // Then
        expect(find.byType(GameScreen), findsOneWidget);
        expect(progressRepo.saveCount, 0);
      },
    );

    testWidgets(
      'should_navigate_to_game_screen_without_mutating_progress_when_variant_card_is_tapped',
      (tester) async {
        // Given
        final initial = Progress.highScore('hexa_lines', 900);
        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{'hexa_lines': initial},
        );
        final robot = HomeRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: progressRepo,
          locale: const Locale('en'),
        );
        await robot.tapVariant('hexa_lines');

        // Then — Real navigation to GameScreen with BR-001-2 zero progress mutation
        expect(find.byType(GameScreen), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('game_hud_best_score')),
            matching: find.text('900'),
          ),
          findsOneWidget,
        );
        expect(progressRepo.saveCount, 0);
        expect(progressRepo.snapshot, <String, Progress>{
          'hexa_lines': initial,
        });
      },
    );

    testWidgets(
      'should_render_all_variants_dynamically_from_registry_when_additional_variant_registered',
      (tester) async {
        // Given
        final registry = GameVariantRegistry()
          ..register(HexaLinesFactory())
          ..register(
            const _DynamicStubVariant(
              gameId: 'dynamic_variant',
              mode: GameMode.levels,
            ),
          );
        final progressRepo = FakeProgressRepository();
        final robot = HomeRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: progressRepo,
          registry: registry,
          locale: const Locale('en'),
        );

        // Then — All variants render with distinct cold accents, unique emblems, no mode tags, and fallback for unknown stub
        expect(robot.variantCard('hexa_lines'), findsOneWidget);
        expect(robot.variantCard('dynamic_variant'), findsOneWidget);
        expect(find.text('Endless'), findsNothing);
        expect(find.text('Levels'), findsNothing);
        expect(robot.variantModePill('hexa_lines'), findsNothing);
        expect(robot.variantModePill('dynamic_variant'), findsNothing);
        final linesIconBg =
            (tester.widget<Container>(robot.variantIconContainer('hexa_lines')).decoration!
                    as BoxDecoration)
                .color;
        final fallbackIconBg =
            (tester.widget<Container>(robot.variantIconContainer('dynamic_variant')).decoration!
                    as BoxDecoration)
                .color;
        expect(linesIconBg, isNot(fallbackIconBg));
        expect(
          find.byKey(const Key('variant_emblem_dynamic_variant')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_render_spanish_copy_for_all_visible_labels_when_locale_is_es',
      (tester) async {
        // Given
        final progressRepo = FakeProgressRepository(
          readError: StateError('disk error'),
        );
        final robot = HomeRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: progressRepo,
          locale: const Locale('es'),
        );

        // Then
        expect(find.text('Hexa Suite'), findsOneWidget);
        expect(
          find.descendant(of: robot.playerIdentity, matching: find.text('JUGADOR')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: robot.playerIdentity, matching: find.text('Invitado')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: robot.connectionStatusPill,
            matching: find.text('Sin conexión'),
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            'No se pudo cargar el progreso guardado. Puedes seguir jugando con normalidad.',
          ),
          findsOneWidget,
        );
        final linesCard = robot.variantCard('hexa_lines');
        expect(
          find.descendant(
            of: linesCard,
            matching: find.text('Completa líneas hexagonales en tres ejes.'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: linesCard, matching: find.text('Sin récord')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: linesCard, matching: find.text('Infinito')),
          findsNothing,
        );
        expect(
          find.descendant(of: linesCard, matching: find.text('Jugar')),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(robot.homeFooter, 100);
        expect(find.text('TRES FORMAS DE JUGAR.'), findsOneWidget);
      },
    );

    testWidgets(
      'should_apply_light_and_dark_material3_themes_when_theme_mode_switches',
      (tester) async {
        // Given
        final progressRepo = FakeProgressRepository();
        final robot = HomeRobot(tester);

        // When — Light theme
        await robot.pumpApp(
          progressRepository: progressRepo,
          locale: const Locale('en'),
          themeMode: ThemeMode.light,
        );
        final lightTheme = Theme.of(
          tester.element(robot.variantCard('hexa_lines')),
        );

        // Then — Light theme
        expect(lightTheme.brightness, Brightness.light);
        expect(lightTheme.extension<HexaPalette>(), isNotNull);
        expect(
          lightTheme.extension<HexaPalette>()!.tileColors.length,
          HexColor.values.length,
        );

        // When — Dark theme
        await robot.pumpApp(
          progressRepository: progressRepo,
          locale: const Locale('en'),
          themeMode: ThemeMode.dark,
        );
        final darkTheme = Theme.of(
          tester.element(robot.variantCard('hexa_lines')),
        );

        // Then — Dark theme
        expect(darkTheme.brightness, Brightness.dark);
        expect(darkTheme.extension<HexaPalette>(), isNotNull);
        expect(
          darkTheme.extension<HexaPalette>()!.tileColors.length,
          HexColor.values.length,
        );
      },
    );

    testWidgets(
      'should_render_distinct_cold_accents_and_hex_emblems_when_home_lists_all_variants',
      (tester) async {
        // Given
        final robot = HomeRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: FakeProgressRepository(),
          locale: const Locale('en'),
          themeMode: ThemeMode.dark,
        );
        final tokens = HexaUiTokens.of(
          tester.element(robot.variantCard('hexa_lines')),
        );

        // Then — Distinct cold accent colors on icon containers and no mode pills
        Color? bgOf(Finder finder) =>
            (tester.widget<Container>(finder).decoration! as BoxDecoration).color;

        expect(
          bgOf(robot.variantIconContainer('hexa_lines')),
          tokens.accentFor(VariantAccentRole.green).container,
        );
        expect(robot.variantModePill('hexa_lines'), findsNothing);
        expect(
          bgOf(robot.variantIconContainer('hexa_merge')),
          tokens.accentFor(VariantAccentRole.blue).container,
        );
        expect(robot.variantModePill('hexa_merge'), findsNothing);
        expect(
          bgOf(robot.variantIconContainer('hexa_fit')),
          tokens.accentFor(VariantAccentRole.purple).container,
        );
        expect(robot.variantModePill('hexa_fit'), findsNothing);

        // Distinct hexagonal emblems per variant
        expect(
          find.byKey(const Key('variant_emblem_hexa_lines')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('variant_emblem_hexa_merge')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('variant_emblem_hexa_fit')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'should_fit_spanish_record_and_resume_button_with_standardized_accent_when_viewport_is_narrow',
      (tester) async {
        // Given — Narrow 360dp phone viewport in Spanish dark mode with a saved session
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final progressRepo = FakeProgressRepository(
          initial: <String, Progress>{
            'hexa_lines': Progress.highScore('hexa_lines', 2750),
          },
        );
        final savedSessionRepo = FakeSavedSessionRepository();
        await savedSessionRepo.save<LinesState>(
          SessionMother.hexaLines(score: 120, moveCount: 3, seed: 7),
        );
        final robot = HomeRobot(tester);

        // When
        await robot.pumpApp(
          progressRepository: progressRepo,
          savedSessionRepository: savedSessionRepo,
          locale: const Locale('es'),
          themeMode: ThemeMode.dark,
        );

        // Then — Shortened Spanish score fits cleanly alongside Reanudar with no overflow
        expect(tester.takeException(), isNull);
        final linesCard = robot.variantCard('hexa_lines');
        final recordFinder = robot.variantRecord('hexa_lines');
        final resumeBtnFinder = robot.variantActionButton('hexa_lines');
        expect(
          find.descendant(of: linesCard, matching: find.text('Récord: 2750')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: resumeBtnFinder, matching: find.text('Reanudar')),
          findsOneWidget,
        );

        // Score label and Reanudar sit cleanly on the same row without overflow
        final recordRect = tester.getRect(recordFinder);
        final resumeRect = tester.getRect(resumeBtnFinder);
        expect(recordRect.right, lessThan(resumeRect.left));
        expect(recordRect.center.dy, closeTo(resumeRect.center.dy, 4.0));

        // Resume button uses compact padding, rounded rectangle, and dark primary (#A7F3D0);
        // Play (tonal) button on Hexa Merge keeps secondaryContainer with rounded rectangle
        final resumeMaterial = tester.widget<Material>(
          find.descendant(of: resumeBtnFinder, matching: find.byType(Material)),
        );
        expect(resumeMaterial.shape, isA<RoundedRectangleBorder>());
        expect(resumeMaterial.color, AppTheme.dark().colorScheme.primary);

        final playBtnFinder = robot.variantActionButton('hexa_merge');
        final playMaterial = tester.widget<Material>(
          find.descendant(of: playBtnFinder, matching: find.byType(Material)),
        );
        expect(playMaterial.shape, isA<RoundedRectangleBorder>());
        expect(
          playMaterial.color,
          AppTheme.dark().colorScheme.secondaryContainer,
        );
      },
    );
  });
}
