import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/auth/login_screen.dart';
import 'package:hexa/infrastructure/ui/l10n/variant_l10n.dart';
import 'package:hexa/infrastructure/ui/widgets/hexa_app_bar.dart';
import 'package:hexa/infrastructure/ui/widgets/session_expired_banner.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Generic **Leaderboard** screen (`UC-017`): one tab per registered
/// **GameVariant**, the top **Leaderboard Entries** of the selected one, and
/// the player's **Player Standing** or, for a Guest, a call to log in, and a
/// "Data not up to date" notice over a cached ranking shown offline.
/// Driven by the Flutter-free [LeaderboardViewModel] that
/// [leaderboardControllerProvider] owns.
final class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(leaderboardControllerProvider);
    final controller = ref.read(leaderboardControllerProvider.notifier);
    final sessionExpired = ref.watch(
      authControllerProvider.select((auth) => auth.sessionExpired),
    );
    final uiRegistry = ref.watch(variantUiRegistryProvider);

    return Scaffold(
      key: const Key('leaderboard_screen'),
      appBar: HexaAppBar(
        backButtonKey: const Key('leaderboard_back_button'),
        backTooltip: l10n.backToHomeTooltip,
        onBack: () {
          unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
          Navigator.of(context).maybePop();
        },
        title: Text(l10n.leaderboardTitle),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  for (final gameId in state.tabs)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        key: Key('leaderboard_tab_$gameId'),
                        label: Text(
                          localizedVariantCopy(l10n, gameId, uiRegistry).title,
                        ),
                        selected: gameId == state.selectedGameId,
                        onSelected: (_) {
                          unawaited(
                            ref
                                .read(audioServiceProvider)
                                .playSafely(SoundCue.uiTap),
                          );
                          unawaited(controller.selectTab(gameId));
                        },
                      ),
                    ),
                ],
              ),
            ),
            if (sessionExpired)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: SessionExpiredBanner(
                  key: const Key('leaderboard_session_expired_banner'),
                  signInButtonKey: const Key(
                    'leaderboard_session_expired_sign_in_button',
                  ),
                  dismissButtonKey: const Key(
                    'leaderboard_session_expired_dismiss_button',
                  ),
                  onSignIn: () {
                    ref
                        .read(authControllerProvider.notifier)
                        .acknowledgeSessionExpired();
                    unawaited(_openLogin(context, ref));
                  },
                  onDismiss: () {
                    unawaited(
                      ref.read(audioServiceProvider).playSafely(SoundCue.uiTap),
                    );
                    ref
                        .read(authControllerProvider.notifier)
                        .acknowledgeSessionExpired();
                  },
                ),
              ),
            if (state.levelNumbers.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: DropdownButton<int>(
                    key: const Key('leaderboard_level_selector'),
                    value: state.selectedLevelNumber,
                    items: [
                      for (final levelNumber in state.levelNumbers)
                        DropdownMenuItem<int>(
                          key: Key('leaderboard_level_option_$levelNumber'),
                          value: levelNumber,
                          child: Text(l10n.levelNumberLabel(levelNumber)),
                        ),
                    ],
                    onChanged: (levelNumber) {
                      if (levelNumber == null) return;
                      unawaited(
                        ref
                            .read(audioServiceProvider)
                            .playSafely(SoundCue.uiTap),
                      );
                      unawaited(controller.selectLevel(levelNumber));
                    },
                  ),
                ),
              ),
            if (state.showsStaleNotice)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  key: const Key('leaderboard_stale_notice'),
                  children: [
                    Icon(
                      Icons.cloud_off_outlined,
                      size: 18,
                      color: Theme.of(context).colorScheme.outline,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.leaderboardStaleNotice,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: controller.refresh,
                child: _LeaderboardBody(
                  state: state,
                  onRetry: controller.retry,
                ),
              ),
            ),
            if (state.pinnedStanding case final standing?)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: _EntryCard(
                  key: const Key('leaderboard_pinned_standing'),
                  entry: standing,
                  isPlayerStanding: true,
                ),
              )
            else if (state.showsGuestCallToAction)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Card(
                  key: const Key('leaderboard_guest_banner'),
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    leading: const Icon(Icons.login),
                    title: Text(l10n.leaderboardGuestCallToAction),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => unawaited(_openLogin(context, ref)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Opens the login screen (`UC-017 E1`, `UC-013`). Reloading after sign-in
  /// or account registration is driven by [LeaderboardNotifier]'s auth
  /// listener so both `LoginScreen` and `LoginScreen -> RegisterScreen`
  /// refresh the ranking once.
  Future<void> _openLogin(BuildContext context, WidgetRef ref) async {
    unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute<void>(builder: (_) => const LoginScreen()));
  }
}

final class _LeaderboardBody extends StatelessWidget {
  final LeaderboardViewState state;
  final Future<void> Function() onRetry;

  const _LeaderboardBody({required this.state, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    switch (state.status) {
      case LeaderboardStatus.loading:
        return const Center(child: CircularProgressIndicator());
      case LeaderboardStatus.empty:
        return _ScrollableMessage(
          key: const Key('leaderboard_empty'),
          icon: Icons.emoji_events_outlined,
          message: l10n.leaderboardEmptyMessage,
        );
      case LeaderboardStatus.error:
        return _ScrollableMessage(
          key: const Key('leaderboard_error'),
          icon: Icons.cloud_off_outlined,
          message: l10n.leaderboardErrorMessage,
          action: FilledButton(
            key: const Key('leaderboard_retry_button'),
            onPressed: () => unawaited(onRetry()),
            child: Text(l10n.retryAction),
          ),
        );
      case LeaderboardStatus.loaded:
        return ListView.separated(
          key: const Key('leaderboard_list'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          itemCount: state.entries.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final entry = state.entries[index];
            return _EntryCard(
              key: Key('leaderboard_entry_${entry.rank}'),
              entry: entry,
              isPlayerStanding: state.isPlayerStanding(entry),
            );
          },
        );
    }
  }
}

/// One **Leaderboard Entry** row; the player's own **Player Standing** is
/// tinted and carries a "You" badge.
final class _EntryCard extends StatelessWidget {
  final LeaderboardEntry entry;
  final bool isPlayerStanding;

  const _EntryCard({
    super.key,
    required this.entry,
    required this.isPlayerStanding,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      color: isPlayerStanding ? theme.colorScheme.primaryContainer : null,
      child: ListTile(
        leading: SizedBox(
          width: 48,
          child: Text(
            l10n.leaderboardRank(entry.rank),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(entry.username, overflow: TextOverflow.ellipsis),
            ),
            if (isPlayerStanding) ...[
              const SizedBox(width: 8),
              Chip(
                key: const Key('leaderboard_you_badge'),
                label: Text(l10n.leaderboardYouBadge),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ],
          ],
        ),
        trailing: Text(
          '${entry.score}',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// Centered message that still scrolls, so pull-to-refresh works on it.
final class _ScrollableMessage extends StatelessWidget {
  final IconData icon;
  final String message;
  final Widget? action;

  const _ScrollableMessage({
    super.key,
    required this.icon,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        key: const Key('leaderboard_list'),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 48, color: theme.colorScheme.outline),
                  const SizedBox(height: 16),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge,
                  ),
                  if (action != null) ...[const SizedBox(height: 16), action!],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
