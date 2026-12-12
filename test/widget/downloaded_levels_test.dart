import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/application.dart';
import 'package:material_ui/material_ui.dart';

import '../_support/fakes/fake_level_catalog_api_client.dart';
import '../_support/fixtures/downloaded_fit_levels.dart';
import '../_support/fixtures/fit_level_document.dart';
import '../_support/robots/home_robot.dart';

const _fit = 'hexa_fit';

String _bundledDocument(int count) => fitLevelDocument([
  for (var n = 1; n <= count; n++)
    fitLevelEntry('hexa_fit_${n.toString().padLeft(2, '0')}', n),
]);

void main() {
  group('Downloaded levels (RF-013, ADR-0013)', () {
    testWidgets(
      'should_list_bundled_levels_first_and_the_new_level_on_next_open_when_download_is_slow',
      (tester) async {
        // Given — 3 Bundled Levels; the server publishes level 4 but has not
        // answered yet
        final api = FakeLevelCatalogApiClient(
          levelsByGameId: {
            _fit: [for (var n = 1; n <= 4; n++) downloadedFitLevel(n)],
          },
          holdResponses: true,
        );
        final robot = HomeRobot(tester);
        await robot.pumpApp(
          levelDocument: _bundledDocument(3),
          levelCatalogApiClient: api,
          locale: const Locale('en'),
        );

        // When — the player opens the level list while the download is
        // still in flight
        await robot.tapVariant(_fit);

        // Then — the Bundled Levels are listed without waiting
        expect(api.requestedGameIds, [_fit]);
        expect(robot.levelList, findsOneWidget);
        expect(robot.levelTile('hexa_fit_03'), findsOneWidget);
        expect(robot.levelTile('hexa_fit_04'), findsNothing);

        // When — the download completes and the list is opened again
        api.release();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('level_list_back_button')));
        await tester.pumpAndSettle();
        await robot.tapVariant(_fit);

        // Then — the new level is appended, locked behind level 3
        expect(
          robot.levelStatus('hexa_fit_04', LevelStatus.locked),
          findsOneWidget,
        );
      },
    );
  });
}
