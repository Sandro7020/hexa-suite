import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/l10n/variant_l10n.dart';
import 'package:hexa/infrastructure/ui/widgets/hexa_app_bar.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Generic **Leaderboard** screen (`UC-017`): one tab per registered
/// **GameVariant** and the top **Leaderboard Entries** of the selected one.
/// Driven by the Flutter-free [LeaderboardViewModel] that
/// [leaderboardControllerProvider] owns.
final class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(leaderboardControllerProvider);
    final controller = ref.read(leaderboardControllerProvider.notifier);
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
            Expanded(
              child: RefreshIndicator(
                onRefresh: controller.refresh,
                child: _LeaderboardBody(
                  state: state,
                  onRetry: controller.retry,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _LeaderboardBody extends StatelessWidget {
  final LeaderboardViewState state;
  final Future<void> Function() onRetry;

  const _LeaderboardBody({required this.state, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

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
            return Card(
              key: Key('leaderboard_entry_${entry.rank}'),
              margin: EdgeInsets.zero,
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
                title: Text(entry.username),
                trailing: Text(
                  '${entry.score}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            );
          },
        );
    }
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
