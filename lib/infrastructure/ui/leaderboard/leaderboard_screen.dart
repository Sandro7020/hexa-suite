import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/auth/login_screen.dart';
import 'package:hexa/infrastructure/ui/l10n/variant_l10n.dart';
import 'package:hexa/infrastructure/ui/theme/app_theme.dart';
import 'package:hexa/infrastructure/ui/widgets/hexa_app_bar.dart';
import 'package:hexa/infrastructure/ui/widgets/session_expired_banner.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Generic **Leaderboard** screen (`UC-017`): one tab per registered
/// **GameVariant**, the top **Leaderboard Entries** of the selected one in an
/// independently scrollable container, a rank-tier visual hierarchy (gold,
/// silver, copper, neutral) with preserved user-position highlighting, and the
/// signed-in player's standing comparison or a Guest sign-in call to action.
/// Driven by the Flutter-free [LeaderboardViewModel] that
/// [leaderboardControllerProvider] owns.
final class LeaderboardScreen extends ConsumerWidget {
  static const double _maxContentWidth = 680.0;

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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final playerStanding = state.status == LeaderboardStatus.loaded
        ? state.leaderboard?.playerStanding
        : null;
    final leaderEntry =
        state.status == LeaderboardStatus.loaded && state.entries.isNotEmpty
        ? state.entries.first
        : null;

    final rankingsContainer = _RankingsContainer(
      child: RefreshIndicator(
        onRefresh: controller.refresh,
        child: _LeaderboardBody(state: state, onRetry: controller.retry),
      ),
    );

    return Scaffold(
      key: const Key('leaderboard_screen'),
      appBar: HexaAppBar(
        backButtonKey: const Key('leaderboard_back_button'),
        backTooltip: l10n.backToHomeTooltip,
        onBack: () {
          unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
          Navigator.of(context).maybePop();
        },
        title: Text(
          l10n.leaderboardTitle.toUpperCase(),
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.leaderboardHeading,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.leaderboardSubtitle,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (state.tabs.isNotEmpty) ...[
                    Text(
                      l10n.leaderboardGameVariantLabel.toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _VariantSegmentedBar(
                      tabs: state.tabs,
                      selectedGameId: state.selectedGameId,
                      labelFor: (gameId) =>
                          localizedVariantCopy(l10n, gameId, uiRegistry).title,
                      onSelect: (gameId) {
                        unawaited(
                          ref
                              .read(audioServiceProvider)
                              .playSafely(SoundCue.uiTap),
                        );
                        unawaited(controller.selectTab(gameId));
                      },
                    ),
                  ],
                  if (state.levelNumbers.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: _LevelSelectorPill(
                        levelNumbers: state.levelNumbers,
                        selectedLevelNumber: state.selectedLevelNumber,
                        onSelected: (levelNumber) {
                          unawaited(
                            ref
                                .read(audioServiceProvider)
                                .playSafely(SoundCue.uiTap),
                          );
                          unawaited(controller.selectLevel(levelNumber));
                        },
                      ),
                    ),
                  ],
                  if (sessionExpired) ...[
                    const SizedBox(height: 12),
                    SessionExpiredBanner(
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
                          ref
                              .read(audioServiceProvider)
                              .playSafely(SoundCue.uiTap),
                        );
                        ref
                            .read(authControllerProvider.notifier)
                            .acknowledgeSessionExpired();
                      },
                    ),
                  ],
                  if (state.showsStaleNotice) ...[
                    const SizedBox(height: 12),
                    _StaleNoticeBar(message: l10n.leaderboardStaleNotice),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          l10n.leaderboardRankingsHeading,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      Text(
                        l10n.leaderboardScoreColumn.toUpperCase(),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (state.status == LeaderboardStatus.loaded)
                    Flexible(fit: FlexFit.loose, child: rankingsContainer)
                  else
                    Expanded(child: rankingsContainer),
                  if (state.pinnedStanding case final standing?) ...[
                    const SizedBox(height: 12),
                    _EntryCard(
                      key: const Key('leaderboard_pinned_standing'),
                      entry: standing,
                      isPlayerStanding: true,
                    ),
                  ],
                  if (playerStanding != null && leaderEntry != null) ...[
                    const SizedBox(height: 18),
                    _StandingSummary(
                      leader: leaderEntry,
                      playerStanding: playerStanding,
                    ),
                  ] else if (state.showsGuestCallToAction) ...[
                    const SizedBox(height: 16),
                    _GuestSignInCard(
                      message: l10n.leaderboardGuestCallToAction,
                      onTap: () => unawaited(_openLogin(context, ref)),
                    ),
                  ],
                ],
              ),
            ),
          ),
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

/// Capsule-style segmented variant switcher supporting any number of
/// registered variants.
final class _VariantSegmentedBar extends StatelessWidget {
  final List<String> tabs;
  final String? selectedGameId;
  final String Function(String gameId) labelFor;
  final ValueChanged<String> onSelect;

  const _VariantSegmentedBar({
    required this.tabs,
    required this.selectedGameId,
    required this.labelFor,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final useEqualSlots = tabs.length <= 3;

    Widget buildSegment(String gameId) {
      final selected = gameId == selectedGameId;
      final segment = Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: Key('leaderboard_tab_$gameId'),
          borderRadius: BorderRadius.circular(999),
          onTap: () => onSelect(gameId),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: selected
                  ? colors.surfaceContainerHighest
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                labelFor(gameId),
                maxLines: 1,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? colors.onSurface : colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      );
      return useEqualSlots ? Expanded(child: segment) : segment;
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: useEqualSlots
          ? Row(children: [for (final gameId in tabs) buildSegment(gameId)])
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [for (final gameId in tabs) buildSegment(gameId)],
              ),
            ),
    );
  }
}

/// Compact pill-framed level dropdown shown for level-based variants.
final class _LevelSelectorPill extends StatelessWidget {
  final List<int> levelNumbers;
  final int? selectedLevelNumber;
  final ValueChanged<int> onSelected;

  const _LevelSelectorPill({
    required this.levelNumbers,
    required this.selectedLevelNumber,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          key: const Key('leaderboard_level_selector'),
          value: selectedLevelNumber,
          isDense: true,
          borderRadius: BorderRadius.circular(14),
          dropdownColor: colors.surfaceContainerHigh,
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 20,
            color: colors.onSurfaceVariant,
          ),
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
            color: colors.onSurface,
          ),
          items: [
            for (final levelNumber in levelNumbers)
              DropdownMenuItem<int>(
                key: Key('leaderboard_level_option_$levelNumber'),
                value: levelNumber,
                child: Text(l10n.levelNumberLabel(levelNumber)),
              ),
          ],
          onChanged: (levelNumber) {
            if (levelNumber != null) {
              onSelected(levelNumber);
            }
          },
        ),
      ),
    );
  }
}

/// Compact notice strip displayed when showing cached offline data.
final class _StaleNoticeBar extends StatelessWidget {
  final String message;

  const _StaleNoticeBar({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      key: const Key('leaderboard_stale_notice'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(
            Icons.cloud_off_outlined,
            size: 16,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dedicated rounded container framing the scrollable rank listing so only
/// the rankings scroll while header and standing controls stay fixed.
final class _RankingsContainer extends StatelessWidget {
  final Widget child;

  const _RankingsContainer({required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      key: const Key('leaderboard_rankings_container'),
      constraints: const BoxConstraints(minHeight: 112),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isDark
            ? colors.surfaceContainerLowest.withValues(alpha: 0.65)
            : colors.surfaceContainerLow.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.8)),
      ),
      child: child,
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
          shrinkWrap: true,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(10),
          itemCount: state.entries.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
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

/// One **Leaderboard Entry** card: 1st/2nd/3rd use gold/silver/copper rank
/// accents and 4th+ use neutral, while the signed-in player's own standing
/// always keeps its highlighted card surface, border, and "YOU" pill badge.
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
    final colors = theme.colorScheme;
    final rankColors = HexaUiTokens.of(context).leaderboardRankColors;
    final rankColor = rankColors.colorForRank(entry.rank);
    final isDark = theme.brightness == Brightness.dark;

    final backgroundColor = isPlayerStanding
        ? colors.primaryContainer
        : colors.surfaceContainerLow;
    final borderColor = isPlayerStanding
        ? rankColors.standingBorder
        : entry.rank <= 3
        ? Color.lerp(colors.outlineVariant, rankColor, 0.32)!
        : colors.outlineVariant;
    final primaryTextColor = isPlayerStanding && !isDark
        ? colors.onPrimaryContainer
        : colors.onSurface;

    final String? roleTag;
    final Color? roleTagColor;
    if (isPlayerStanding) {
      roleTag = l10n.leaderboardYourPositionTag.toUpperCase();
      roleTagColor = rankColors.standingSubtitle;
    } else if (entry.rank == 1) {
      roleTag = l10n.leaderboardLeaderTag.toUpperCase();
      roleTagColor = rankColors.gold;
    } else {
      roleTag = null;
      roleTagColor = null;
    }

    final formattedRank = entry.rank.toString().padLeft(2, '0');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: borderColor,
          width: isPlayerStanding ? 1.4 : 1.0,
        ),
      ),
      child: Row(
        children: [
          Semantics(
            label: l10n.leaderboardRank(entry.rank),
            excludeSemantics: true,
            child: SizedBox(
              key: Key('leaderboard_rank_${entry.rank}'),
              width: 44,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '#',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: rankColor.withValues(alpha: 0.85),
                      fontWeight: FontWeight.w700,
                      height: 1.0,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formattedRank,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: rankColor,
                      fontWeight: FontWeight.w800,
                      height: 1.05,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        entry.username,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: primaryTextColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (isPlayerStanding) ...[
                      const SizedBox(width: 8),
                      Container(
                        key: const Key('leaderboard_you_badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: rankColors.standingBadgeBackground,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          l10n.leaderboardYouBadge.toUpperCase(),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: rankColors.standingBadgeForeground,
                            fontWeight: FontWeight.w700,
                            fontSize: 10,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (roleTag != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    roleTag,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: roleTagColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 10,
                      letterSpacing: 0.9,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '${entry.score}',
            style: theme.textTheme.titleLarge?.copyWith(
              color: primaryTextColor,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact standing comparison below the rankings container comparing the
/// signed-in player's score against the leader (or celebrating 1st place).
final class _StandingSummary extends StatelessWidget {
  final LeaderboardEntry leader;
  final LeaderboardEntry playerStanding;

  const _StandingSummary({required this.leader, required this.playerStanding});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final message = _comparisonMessage(l10n);

    return Column(
      key: const Key('leaderboard_standing_summary'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: colors.primary,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              l10n.leaderboardYourStandingTitle,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          message,
          key: const Key('leaderboard_standing_message'),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  String _comparisonMessage(AppLocalizations l10n) {
    if (playerStanding.rank == 1 || playerStanding.userId == leader.userId) {
      return l10n.leaderboardLeadingStandings;
    }
    final pointsBehind = leader.score - playerStanding.score;
    if (pointsBehind > 0) {
      return l10n.leaderboardPointsBehindLeader(pointsBehind);
    }
    return l10n.leaderboardTiedWithLeader;
  }
}

/// Styled Guest call-to-action card opening the sign-in flow.
final class _GuestSignInCard extends StatelessWidget {
  final String message;
  final VoidCallback onTap;

  const _GuestSignInCard({required this.message, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      key: const Key('leaderboard_guest_banner'),
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.login_rounded,
                  size: 18,
                  color: colors.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: colors.onSurfaceVariant,
              ),
            ],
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
