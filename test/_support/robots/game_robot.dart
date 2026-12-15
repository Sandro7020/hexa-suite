import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexa/application/ports/audio_service.dart';
import 'package:hexa/application/ports/auth_api_client.dart';
import 'package:hexa/application/ports/auth_session_repository.dart';
import 'package:hexa/application/ports/connectivity_monitor.dart';
import 'package:hexa/application/ports/preferences_repository.dart';
import 'package:hexa/application/ports/profile_progress_store.dart';
import 'package:hexa/application/ports/progress_sync_api_client.dart';
import 'package:hexa/application/ports/saved_session_repository.dart';
import 'package:hexa/application/ports/seed_generator.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/app.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/persistence/in_memory_downloaded_level_store.dart';
import 'package:hexa/infrastructure/persistence/in_memory_leaderboard_cache_repository.dart';
import 'package:hexa/infrastructure/persistence/in_memory_progress_repository.dart';
import 'package:hexa/infrastructure/ui/game/game_screen.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_board.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_geometry.dart';
import 'package:hexa/infrastructure/ui/widgets/hex_piece_preview.dart';
import 'package:material_ui/material_ui.dart';

import '../fakes/fake_audio_service.dart';
import '../fakes/fake_auth_session_repository.dart';
import '../fakes/fake_connectivity_monitor.dart';
import '../fakes/fake_preferences_repository.dart';
import '../fakes/fake_progress_repository.dart';
import '../fakes/fake_saved_session_repository.dart';
import '../fakes/fake_seed_generator.dart';
import 'home_robot.dart';

/// Thin Widget Robot for driving and asserting the shared [GameScreen] flow
/// (`ADR-0004`).
final class GameRobot {
  final WidgetTester tester;
  final HomeRobot home;

  GameRobot(this.tester) : home = HomeRobot(tester);

  Future<void> pumpApp({
    FakeProgressRepository? progressRepository,
    IProfileProgressStore? profileProgressStore,
    IAuthSessionRepository? authSessionRepository,
    IAuthApiClient? authApiClient,
    IProgressSyncApiClient? progressSyncApiClient,
    IConnectivityMonitor? connectivityMonitor,
    ISavedSessionRepository? savedSessionRepository,
    IPreferencesRepository? preferencesRepository,
    IAudioService? audioService,
    ISeedGenerator? seedGenerator,
    GameVariantRegistry? registry,
    VariantUiRegistry? uiRegistry,
    Locale? locale,
    ThemeMode? themeMode,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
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
          savedSessionRepositoryProvider.overrideWithValue(
            savedSessionRepository ?? FakeSavedSessionRepository(),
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
          seedGeneratorProvider.overrideWithValue(
            seedGenerator ?? FakeSeedGenerator(const [42]),
          ),
          if (registry != null)
            gameVariantRegistryProvider.overrideWithValue(registry),
          if (uiRegistry != null)
            variantUiRegistryProvider.overrideWithValue(uiRegistry),
        ],
        child: MainApp(locale: locale, themeMode: themeMode),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openVariantFromHome(String gameId) async {
    await home.tapVariant(gameId);
  }

  Future<void> tapBackToHome() async {
    await tester.tap(backButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapTraySlot(int index) async {
    await tester.tap(traySlot(index));
    await tester.pump();
  }

  Future<void> tapBoardCell(Coord coord) async {
    final board = readHexBoard();
    final rect = tester.getRect(hexBoard);
    final geometry = HexGeometry.fitRadius(
      radius: board.radius,
      viewportSize: rect.size,
      padding: board.padding,
    );
    final target = rect.topLeft + geometry.axialToPixel(coord);
    await tester.tapAt(target);
    await tester.pump();
  }

  Future<void> placePieceByTap(int slotIndex, Coord coord) async {
    await tapTraySlot(slotIndex);
    await tapBoardCell(coord);
  }

  Finder get gameScreen => find.byType(GameScreen);

  Finder get backButton => find.byKey(const Key('game_back_button'));

  Finder get actionBar => find.byKey(const Key('game_action_bar'));

  Finder get undoButton => find.byKey(const Key('game_undo_button'));

  Finder get settingsButton => find.byKey(const Key('game_settings_button'));

  Future<void> tapUndo() async {
    await tester.tap(undoButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapSettings() async {
    await tester.tap(settingsButton);
    await tester.pumpAndSettle();
  }

  Finder get redoButton => find.byKey(const Key('game_redo_button'));

  Future<void> tapRedo() async {
    await tester.tap(redoButton);
    await tester.pumpAndSettle();
  }

  Finder get pauseButton => find.byKey(const Key('game_pause_button'));

  Finder get pauseMenu => find.byKey(const Key('game_pause_menu'));

  Finder get pauseResumeButton =>
      find.byKey(const Key('game_pause_resume_button'));

  Finder get pauseExitButton => find.byKey(const Key('game_pause_exit_button'));

  Future<void> tapPause() async {
    await tester.tap(pauseButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapPauseResume() async {
    await tester.tap(pauseResumeButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapPauseExit() async {
    await tester.tap(pauseExitButton);
    await tester.pumpAndSettle();
  }

  /// Walks the app lifecycle to the background as the platform does.
  Future<void> sendAppToBackground() async {
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  }

  /// Walks the app lifecycle back to the foreground as the platform does.
  Future<void> bringAppToForeground() async {
    for (final state in const [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  }

  Finder get scoreValue => find.byKey(const Key('game_hud_score'));

  Finder get bestScoreValue => find.byKey(const Key('game_hud_best_score'));

  Finder get warningBanner => find.byKey(const Key('game_warning_banner'));

  Finder get rejectionBanner => find.byKey(const Key('game_rejection_banner'));

  Finder get errorBanner => find.byKey(const Key('game_error_banner'));

  Finder get streakBadge => find.byKey(const Key('hexa_lines_streak_badge'));

  Finder get targetTileBadge =>
      find.byKey(const Key('hexa_merge_target_badge'));

  Finder get directionPad => find.byKey(const Key('hexa_merge_direction_pad'));

  Finder directionButton(HexDirection direction) =>
      find.byKey(ValueKey<String>('hexa-merge-dir-${direction.name}'));

  Future<void> tapDirection(HexDirection direction) async {
    await tester.tap(directionButton(direction));
    await tester.pumpAndSettle();
  }

  Future<void> swipeBoard(
    Offset delta, {
    PointerDeviceKind kind = PointerDeviceKind.touch,
  }) async {
    final center = tester.getCenter(hexBoard);
    final gesture = await tester.startGesture(center, kind: kind);
    await tester.pump();
    await gesture.moveBy(delta / 2.0);
    await tester.pump();
    await gesture.moveBy(delta / 2.0);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
  }

  Future<void> swipeBoardInDirection(
    HexDirection direction, {
    double distance = 80.0,
    double angleOffsetDeg = 0.0,
    PointerDeviceKind kind = PointerDeviceKind.touch,
  }) async {
    final angleRad =
        (direction.index * 60.0 + angleOffsetDeg) * math.pi / 180.0;
    await swipeBoard(
      Offset(math.cos(angleRad) * distance, math.sin(angleRad) * distance),
      kind: kind,
    );
  }

  Future<void> pressKey(LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  Future<void> pressUndoShortcut({bool useMeta = false}) async {
    final modifier = useMeta
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(modifier);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(modifier);
    await tester.pumpAndSettle();
  }

  Finder get hexBoard => find.byType(HexBoardWidget);

  Finder traySlot(int index) => find.byKey(Key('tray_slot_$index'));

  Finder get linesRotateCounterClockwiseButton =>
      find.byKey(const Key('hexa_lines_rotate_ccw_button'));

  Finder get linesRotateClockwiseButton =>
      find.byKey(const Key('hexa_lines_rotate_cw_button'));

  bool isButtonEnabled(Finder finder) =>
      tester.widget<ButtonStyleButton>(finder).onPressed != null;

  Future<void> tapLinesRotateCounterClockwise() async {
    await tester.tap(linesRotateCounterClockwiseButton);
    await tester.pump();
  }

  Future<void> tapLinesRotateClockwise() async {
    await tester.tap(linesRotateClockwiseButton);
    await tester.pump();
  }

  Finder trayPiecePreview(int index) => find.descendant(
    of: traySlot(index),
    matching: find.byType(HexPiecePreview),
  );

  HexBoardWidget readHexBoard() => tester.widget<HexBoardWidget>(hexBoard);

  List<Map<Coord, Color>> readTrayPieceCells() {
    return <Map<Coord, Color>>[
      for (var i = 0; i < 3; i++)
        tester.widget<HexPiecePreview>(trayPiecePreview(i)).cells,
    ];
  }

  Finder get gameOverOverlay => find.byKey(const Key('game_over_overlay'));

  Finder get gameOverTitle => find.byKey(const Key('game_over_title'));

  Finder get newRecordBadge =>
      find.byKey(const Key('game_over_new_record_badge'));

  Finder get gameOverFinalScore =>
      find.byKey(const Key('game_over_final_score'));

  Finder get gameOverBestScore => find.byKey(const Key('game_over_best_score'));

  Finder get keepGoingButton =>
      find.byKey(const Key('game_over_keep_going_button'));

  Finder get playAgainButton =>
      find.byKey(const Key('game_over_play_again_button'));

  Finder get overlayHomeButton =>
      find.byKey(const Key('game_over_home_button'));

  Future<void> tapKeepGoing() async {
    await tester.tap(keepGoingButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapPlayAgain() async {
    await tester.tap(playAgainButton);
    await tester.pumpAndSettle();
  }

  Future<void> tapOverlayHome() async {
    await tester.tap(overlayHomeButton);
    await tester.pumpAndSettle();
  }
}
