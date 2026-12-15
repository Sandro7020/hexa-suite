import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/ui/game/hexa_merge_board_surface.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_board.dart';
import 'package:material_ui/material_ui.dart';

double _contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('HexaMergePalette', () {
    testWidgets(
      'should_provide_distinct_high_contrast_tile_styles_for_all_power_of_two_tiers_when_light_or_dark_theme_active',
      (tester) async {
        // Given
        final lightTheme = AppTheme.light();
        final darkTheme = AppTheme.dark();

        // When
        final lightPalette = lightTheme.extension<HexaMergePalette>();
        final darkPalette = darkTheme.extension<HexaMergePalette>();

        // Then
        expect(lightPalette, isNotNull);
        expect(darkPalette, isNotNull);

        final tiers = <int>[2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048];
        for (final palette in <HexaMergePalette>[lightPalette!, darkPalette!]) {
          final seenBackgrounds = <Color>{};
          for (final tier in tiers) {
            final style = palette.styleFor(tier);
            seenBackgrounds.add(style.background);
            expect(
              _contrastRatio(style.background, style.foreground),
              greaterThanOrEqualTo(4.5),
              reason: 'Tier $tier should maintain WCAG AA contrast',
            );
          }
          expect(seenBackgrounds, hasLength(tiers.length));

          final overflowStyle = palette.styleFor(4096);
          expect(overflowStyle, equals(palette.overflowStyle));
          expect(
            _contrastRatio(overflowStyle.background, overflowStyle.foreground),
            greaterThanOrEqualTo(4.5),
          );
        }

        // Verify lerp produces valid interpolated palette
        final lerped = lightPalette.lerp(darkPalette, 0.5);
        expect(lerped.styleFor(2).background, isNotNull);
        expect(lerped.styleFor(2048).foreground, isNotNull);
      },
    );
  });

  group('HexBoardWidget cell labels', () {
    testWidgets(
      'should_render_numbered_cell_labels_and_colors_when_provided_without_affecting_unlabeled_boards',
      (tester) async {
        // Given
        final palette = HexaMergePalette.light;
        final labels = <Coord, String>{
          const Coord(0, 0): '2',
          const Coord(1, 0): '64',
          const Coord(-1, 1): '512',
          const Coord(0, -1): '2048',
        };
        final colors = <Coord, Color>{
          const Coord(0, 0): palette.styleFor(2).background,
          const Coord(1, 0): palette.styleFor(64).background,
          const Coord(-1, 1): palette.styleFor(512).background,
          const Coord(0, -1): palette.styleFor(2048).background,
        };
        final labelColors = <Coord, Color>{
          const Coord(0, 0): palette.styleFor(2).foreground,
          const Coord(1, 0): palette.styleFor(64).foreground,
          const Coord(-1, 1): palette.styleFor(512).foreground,
          const Coord(0, -1): palette.styleFor(2048).foreground,
        };

        // When
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 320,
                child: HexBoardWidget(
                  radius: 2,
                  cellColors: colors,
                  cellLabels: labels,
                  cellLabelColors: labelColors,
                ),
              ),
            ),
          ),
        );

        // Then
        final board = tester.widget<HexBoardWidget>(
          find.byType(HexBoardWidget),
        );
        expect(board.coords, hasLength(19));
        expect(board.cellLabels, labels);
        expect(board.cellLabelColors, labelColors);
        expect(tester.takeException(), isNull);

        // When — Unlabeled board (Hexa Lines default) still builds cleanly
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 320,
                child: HexBoardWidget(
                  radius: 2,
                  cellColors: const <Coord, Color>{},
                ),
              ),
            ),
          ),
        );

        // Then
        final unlabeled = tester.widget<HexBoardWidget>(
          find.byType(HexBoardWidget),
        );
        expect(unlabeled.cellLabels, isEmpty);
        expect(unlabeled.cellLabelColors, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('HexaMergeBoardSurface compact tile labels', () {
    testWidgets(
      'should_display_exact_labels_up_to_65536_and_compact_labels_above_when_rendering_hexa_merge_board_surface',
      (tester) async {
        // Given — Resting board spanning exact-digit and 6-7 digit compact tiers
        final boardView = HexaMergeBoardView(
          boardRadius: 2,
          boardCoords: HexagonShape(2).cells(),
          tiles: <Coord, int>{
            const Coord(-2, 0): 2,
            const Coord(-1, 0): 2048,
            const Coord(0, 0): 65536,
            const Coord(1, 0): 131072,
            const Coord(2, 0): 262144,
            const Coord(0, -1): 524288,
            const Coord(0, 1): 1048576,
          },
          targetValue: 2048,
        );

        // When
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: SizedBox(
                width: 320,
                height: 320,
                child: HexaMergeBoardSurface(boardView: boardView),
              ),
            ),
          ),
        );

        // Then
        final board = tester.widget<HexBoardWidget>(
          find.byType(HexBoardWidget),
        );
        expect(
          board.cellLabels,
          equals(<Coord, String>{
            const Coord(-2, 0): '2',
            const Coord(-1, 0): '2048',
            const Coord(0, 0): '65536',
            const Coord(1, 0): '131K',
            const Coord(2, 0): '262K',
            const Coord(0, -1): '524K',
            const Coord(0, 1): '1M',
          }),
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
