import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/domain/domain.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/auth/login_screen.dart';
import 'package:hexa/infrastructure/ui/game/game_screen.dart';
import 'package:hexa/infrastructure/ui/game/variant_ui_registry.dart';
import 'package:hexa/infrastructure/ui/l10n/variant_l10n.dart';
import 'package:hexa/infrastructure/ui/leaderboard/leaderboard_screen.dart';
import 'package:hexa/infrastructure/ui/levels/level_list_screen.dart';
import 'package:hexa/infrastructure/ui/settings/settings_screen.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/connection_status_pill.dart';
import 'package:hexa/infrastructure/ui/widgets/rounded_chrome_button.dart';
import 'package:hexa/infrastructure/ui/widgets/session_expired_banner.dart';
import 'package:hexa/infrastructure/ui/widgets/variant_hex_emblem.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Responsive offline Home screen dynamically listing all variants registered
/// in [GameVariantRegistry] (`UC-015`, `UC-001`).
final class HomeScreen extends ConsumerWidget {
  static const double _maxContentWidth = 840.0;
  static const double _wideBreakpoint = 600.0;

  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(homeControllerProvider);
    final authState = ref.watch(authControllerProvider);
    final activeUsername = authState.activeUsername;
    final isAuthenticated = authState.isAuthenticated;
    final isOnline = authState.isOnline;
    final sessionExpired = authState.sessionExpired;
    final uiRegistry = ref.watch(variantUiRegistryProvider);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (state.isLoading && state.variants.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }

                final isWide = constraints.maxWidth > _wideBreakpoint;
                return CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 14),
                      sliver: SliverToBoxAdapter(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                l10n.appTitle,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                            RoundedChromeIconButton(
                              buttonKey: const Key('home_leaderboard_button'),
                              icon: Icons.emoji_events_outlined,
                              tooltip: l10n.leaderboardTitle,
                              onPressed: () {
                                unawaited(
                                  ref
                                      .read(audioServiceProvider)
                                      .playSafely(SoundCue.uiTap),
                                );
                                Navigator.of(context).push<void>(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const LeaderboardScreen(),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(width: 8),
                            RoundedChromeIconButton(
                              buttonKey: const Key('home_settings_button'),
                              icon: Icons.settings_outlined,
                              tooltip: l10n.settingsTitle,
                              onPressed: () {
                                unawaited(
                                  ref
                                      .read(audioServiceProvider)
                                      .playSafely(SoundCue.uiTap),
                                );
                                Navigator.of(context).push<void>(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const SettingsScreen(),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                      sliver: SliverToBoxAdapter(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: _PlayerIdentityBlock(
                                key: const Key('home_player_identity'),
                                roleLabel: l10n.playerRoleLabel,
                                playerName:
                                    activeUsername ?? l10n.guestNameLabel,
                                tooltip: isAuthenticated
                                    ? l10n.homeIdentityAccountTooltip
                                    : l10n.homeIdentitySignInTooltip,
                                onTap: () => _handleIdentityTap(
                                  context,
                                  ref,
                                  isAuthenticated: isAuthenticated,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            ConnectionStatusPill(
                              key: const Key('home_connection_status_pill'),
                              isOnline: isOnline,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (sessionExpired)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                        sliver: SliverToBoxAdapter(
                          child: SessionExpiredBanner(
                            key: const Key('home_session_expired_banner'),
                            signInButtonKey: const Key(
                              'home_session_expired_sign_in_button',
                            ),
                            dismissButtonKey: const Key(
                              'home_session_expired_dismiss_button',
                            ),
                            onSignIn: () => _handleSessionExpiredSignIn(
                              context,
                              ref,
                            ),
                            onDismiss: () {
                              unawaited(
                                ref
                                    .read(audioServiceProvider)
                                    .playSafely(SoundCue.uiTap),
                              );
                              ref
                                  .read(authControllerProvider.notifier)
                                  .acknowledgeSessionExpired();
                            },
                          ),
                        ),
                      ),
                    if (state.progressLoadFailed)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                        sliver: SliverToBoxAdapter(
                          child: _ProgressWarningBanner(
                            message: l10n.progressLoadWarning,
                          ),
                        ),
                      ),
                    if (state.variants.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Column(
                          children: [
                            Expanded(
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Text(
                                    l10n.emptyVariantsMessage,
                                    style: theme.textTheme.bodyLarge,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                              child: Text(
                                l10n.homeFooterTagline.toUpperCase(),
                                key: const Key('home_footer'),
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.onSurfaceVariant.withValues(
                                    alpha: 0.72,
                                  ),
                                  letterSpacing: 1.6,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                        sliver: isWide && state.variants.length > 1
                            ? SliverGrid.builder(
                                gridDelegate:
                                    const SliverGridDelegateWithMaxCrossAxisExtent(
                                      maxCrossAxisExtent: 420,
                                      mainAxisSpacing: 14,
                                      crossAxisSpacing: 16,
                                      mainAxisExtent: 176,
                                    ),
                                itemCount: state.variants.length,
                                itemBuilder: (context, index) => _VariantCard(
                                  variant: state.variants[index],
                                  uiRegistry: uiRegistry,
                                  onTap: () => _handleVariantTap(
                                    context,
                                    ref,
                                    state.variants[index].gameId,
                                  ),
                                ),
                              )
                            : SliverList.separated(
                                itemCount: state.variants.length,
                                separatorBuilder: (context, index) =>
                                    const SizedBox(height: 14),
                                itemBuilder: (context, index) => _VariantCard(
                                  variant: state.variants[index],
                                  uiRegistry: uiRegistry,
                                  onTap: () => _handleVariantTap(
                                    context,
                                    ref,
                                    state.variants[index].gameId,
                                  ),
                                ),
                              ),
                      ),
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                            child: Text(
                              l10n.homeFooterTagline.toUpperCase(),
                              key: const Key('home_footer'),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant.withValues(
                                  alpha: 0.72,
                                ),
                                letterSpacing: 1.6,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleIdentityTap(
    BuildContext context,
    WidgetRef ref, {
    required bool isAuthenticated,
  }) async {
    unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            isAuthenticated ? const SettingsScreen() : const LoginScreen(),
      ),
    );
    if (context.mounted) {
      await ref.read(homeControllerProvider.notifier).refresh();
    }
  }

  Future<void> _handleSessionExpiredSignIn(
    BuildContext context,
    WidgetRef ref,
  ) async {
    unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
    ref.read(authControllerProvider.notifier).acknowledgeSessionExpired();
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
    );
    if (context.mounted) {
      await ref.read(homeControllerProvider.notifier).refresh();
    }
  }

  Future<void> _handleVariantTap(
    BuildContext context,
    WidgetRef ref,
    String gameId,
  ) async {
    unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
    final selected = ref
        .read(homeControllerProvider.notifier)
        .selectVariant(gameId);
    if (selected == null) return;

    if (selected.mode == GameMode.levels) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => LevelListScreen(
            gameId: selected.gameId,
            onPlayLevel: (context, level) => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) =>
                    GameScreen(gameId: selected.gameId, config: level.config),
              ),
            ),
          ),
        ),
      );
      if (context.mounted) {
        await ref.read(homeControllerProvider.notifier).refresh();
      }
      return;
    }

    var resume = false;
    if (selected.hasSavedSession) {
      final choice = await _showResumeSessionDialog(context, ref);
      if (choice == null || !context.mounted) {
        return;
      }
      resume = choice;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(gameId: selected.gameId, resume: resume),
      ),
    );
    if (context.mounted) {
      await ref.read(homeControllerProvider.notifier).refresh();
    }
  }

  Future<bool?> _showResumeSessionDialog(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('resume_session_dialog'),
        title: Text(l10n.resumeSessionTitle),
        content: Text(l10n.resumeSessionMessage),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          SizedBox(
            width: double.infinity,
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('resume_new_game_button'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                    onPressed: () {
                      unawaited(
                        ref.read(audioServiceProvider).playSafely(SoundCue.uiTap),
                      );
                      Navigator.of(dialogContext).pop(false);
                    },
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(l10n.newGameAction, maxLines: 1),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    key: const Key('resume_continue_button'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                    onPressed: () {
                      unawaited(
                        ref.read(audioServiceProvider).playSafely(SoundCue.uiTap),
                      );
                      Navigator.of(dialogContext).pop(true);
                    },
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(l10n.continueAction, maxLines: 1),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

final class _PlayerIdentityBlock extends StatelessWidget {
  final String roleLabel;
  final String playerName;
  final String tooltip;
  final VoidCallback onTap;

  const _PlayerIdentityBlock({
    super.key,
    required this.roleLabel,
    required this.playerName,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Icon(
                    Icons.person_outline_rounded,
                    size: 18,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        roleLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          letterSpacing: 1.1,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        playerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final class _ProgressWarningBanner extends StatelessWidget {
  final String message;

  const _ProgressWarningBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      key: const Key('home_progress_warning_banner'),
      color: colors.errorContainer,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: colors.onErrorContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onErrorContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _VariantCard extends StatelessWidget {
  final VariantSummaryView variant;
  final VariantUiRegistry uiRegistry;
  final VoidCallback onTap;

  const _VariantCard({
    required this.variant,
    required this.uiRegistry,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final uiTokens = HexaUiTokens.of(context);
    final adapter = uiRegistry.tryGet(variant.gameId);
    final accent = uiTokens.accentFor(
      adapter?.menuAccentRole ?? VariantAccentRole.neutral,
    );
    final emblem =
        adapter?.buildMenuEmblem(context, accent.foreground) ??
        VariantHexEmblem(
          key: Key('variant_emblem_${variant.gameId}'),
          color: accent.foreground,
          glyph: VariantHexEmblemGlyph.outline,
        );
    final copy = localizedVariantCopy(l10n, variant.gameId, uiRegistry);
    final levelProgress = variant.levelProgress;
    final recordLabel = levelProgress != null
        ? l10n.levelProgressLabel(
            levelProgress.completedCount,
            levelProgress.levelCount,
            levelProgress.earnedStars,
            levelProgress.maxStars,
          )
        : variant.hasRecord
        ? l10n.bestScoreLabel(variant.bestScore)
        : l10n.noRecord;

    final hasSavedSession = variant.hasSavedSession;

    return Card(
      key: Key('variant_card_${variant.gameId}'),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant, width: 1.0),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    key: Key('variant_icon_${variant.gameId}'),
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: accent.container,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: accent.border),
                    ),
                    child: emblem,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      copy.title,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (copy.description.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  copy.description,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(
                    Icons.emoji_events_outlined,
                    size: 18,
                    color: colors.tertiary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      recordLabel,
                      key: Key('variant_record_${variant.gameId}'),
                      style: theme.textTheme.labelLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (hasSavedSession)
                    FilledButton.icon(
                      key: Key('variant_action_${variant.gameId}'),
                      onPressed: onTap,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          12,
                          10,
                          16,
                          10,
                        ),
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: Text(l10n.resumeAction),
                    )
                  else
                    FilledButton.tonalIcon(
                      key: Key('variant_action_${variant.gameId}'),
                      onPressed: onTap,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          12,
                          10,
                          16,
                          10,
                        ),
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: Text(l10n.playAction),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
