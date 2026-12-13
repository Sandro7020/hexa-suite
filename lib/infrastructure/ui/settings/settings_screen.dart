import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hexa/adapters/adapters.dart';
import 'package:hexa/application/application.dart';
import 'package:hexa/infrastructure/di/providers.dart';
import 'package:hexa/infrastructure/ui/auth/login_screen.dart';
import 'package:hexa/infrastructure/ui/auth/register_screen.dart';
import 'package:hexa/infrastructure/ui/widgets/hexa_app_bar.dart';
import 'package:hexa/infrastructure/ui/widgets/session_expired_banner.dart';
import 'package:hexa/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Shared Material 3 Settings screen reachable from Home and Game (`UC-018`).
final class SettingsScreen extends ConsumerWidget {
  static const double _maxContentWidth = 720.0;

  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(settingsControllerProvider);
    final sessionExpired = ref.watch(
      authControllerProvider.select((auth) => auth.sessionExpired),
    );
    final prefs = state.preferences;

    return Scaffold(
      appBar: HexaAppBar(
        backButtonKey: const Key('settings_back_button'),
        backTooltip: l10n.settingsBackTooltip,
        onBack: () {
          unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
          Navigator.of(context).maybePop();
        },
        title: Text(l10n.settingsTitle),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (state.saveFailed) ...[
                    _SettingsWarningBanner(
                      key: const Key('settings_save_warning_banner'),
                      message: l10n.settingsSaveWarning,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (sessionExpired) ...[
                    SessionExpiredBanner(
                      key: const Key('settings_session_expired_banner'),
                      signInButtonKey: const Key(
                        'settings_session_expired_sign_in_button',
                      ),
                      dismissButtonKey: const Key(
                        'settings_session_expired_dismiss_button',
                      ),
                      onSignIn: () {
                        unawaited(
                          ref
                              .read(audioServiceProvider)
                              .playSafely(SoundCue.uiTap),
                        );
                        ref
                            .read(authControllerProvider.notifier)
                            .acknowledgeSessionExpired();
                        Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => const LoginScreen(),
                          ),
                        );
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
                    const SizedBox(height: 16),
                  ],
                  const _AccountSettingsCard(
                    key: Key('settings_account_section'),
                  ),
                  const SizedBox(height: 16),
                  _SfxAudioCard(
                    key: const Key('settings_audio_section'),
                    sfxEnabled: prefs.sfxEnabled,
                    sfxVolume: prefs.sfxVolume,
                  ),
                  const SizedBox(height: 16),
                  _SettingsChoiceCard<ThemePreference>(
                    key: const Key('settings_appearance_section'),
                    selectorKey: const Key('settings_theme_selector'),
                    icon: Icons.palette_outlined,
                    title: l10n.settingsAppearanceTitle,
                    label: l10n.settingsThemeLabel,
                    selected: prefs.theme,
                    options: <({ThemePreference value, String label})>[
                      (value: ThemePreference.system, label: l10n.themeSystem),
                      (value: ThemePreference.light, label: l10n.themeLight),
                      (value: ThemePreference.dark, label: l10n.themeDark),
                    ],
                    onSelected: (selectedTheme) {
                      unawaited(
                        ref.read(audioServiceProvider).playSafely(SoundCue.uiTap),
                      );
                      unawaited(
                        ref
                            .read(settingsControllerProvider.notifier)
                            .setTheme(selectedTheme),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  _SettingsChoiceCard<LocalePreference>(
                    key: const Key('settings_language_section'),
                    selectorKey: const Key('settings_language_selector'),
                    icon: Icons.language_outlined,
                    title: l10n.settingsLanguageTitle,
                    label: l10n.settingsLanguageLabel,
                    selected: prefs.locale,
                    options: <({LocalePreference value, String label})>[
                      (
                        value: LocalePreference.system,
                        label: l10n.languageSystem,
                      ),
                      (
                        value: LocalePreference.en,
                        label: l10n.languageEnglish,
                      ),
                      (
                        value: LocalePreference.es,
                        label: l10n.languageSpanish,
                      ),
                    ],
                    onSelected: (selectedLocale) {
                      unawaited(
                        ref.read(audioServiceProvider).playSafely(SoundCue.uiTap),
                      );
                      unawaited(
                        ref
                            .read(settingsControllerProvider.notifier)
                            .setLocale(selectedLocale),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _AccountSettingsCard extends ConsumerWidget {
  const _AccountSettingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final authState = ref.watch(authControllerProvider);
    final account = authState.account;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  account == null
                      ? Icons.person_outline_rounded
                      : Icons.account_circle_outlined,
                  color: colors.primary,
                ),
                const SizedBox(width: 12),
                Text(
                  l10n.settingsAccountTitle,
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (account == null) ...[
              Text(
                l10n.settingsAccountGuestTitle,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.settingsAccountGuestDescription,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('settings_sign_in_button'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 12,
                        ),
                      ),
                      onPressed: () {
                        unawaited(
                          ref
                              .read(audioServiceProvider)
                              .playSafely(SoundCue.uiTap),
                        );
                        Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => const LoginScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.login_rounded, size: 18),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(l10n.signInAction, maxLines: 1),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('settings_create_account_button'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 12,
                        ),
                      ),
                      onPressed: () {
                        unawaited(
                          ref
                              .read(audioServiceProvider)
                              .playSafely(SoundCue.uiTap),
                        );
                        Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => const RegisterScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(l10n.createAccountAction, maxLines: 1),
                      ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              Text(
                account.username,
                key: const Key('settings_account_username'),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                account.email,
                key: const Key('settings_account_email'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              _SignedInAccountSyncControls(
                authState: authState,
                onSignedOut: () {
                  if (context.mounted) {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  }
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

final class _SignedInAccountSyncControls extends ConsumerStatefulWidget {
  final AuthViewState authState;
  final VoidCallback onSignedOut;

  const _SignedInAccountSyncControls({
    required this.authState,
    required this.onSignedOut,
  });

  @override
  ConsumerState<_SignedInAccountSyncControls> createState() =>
      _SignedInAccountSyncControlsState();
}

final class _SignedInAccountSyncControlsState
    extends ConsumerState<_SignedInAccountSyncControls> {
  @override
  void initState() {
    super.initState();
    unawaited(
      Future<void>.microtask(() {
        if (mounted) {
          return ref
              .read(authControllerProvider.notifier)
              .refreshPendingSyncCount();
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final authState = widget.authState;

    final String statusLabel;
    final IconData statusIcon;
    final Color statusColor;
    if (authState.isSyncing) {
      statusLabel = l10n.syncStatusSyncing;
      statusIcon = Icons.sync_rounded;
      statusColor = colors.primary;
    } else if (authState.hasPendingSync &&
        authState.syncStatus == AuthSyncStatus.offline) {
      statusLabel = l10n.syncStatusOfflinePending;
      statusIcon = Icons.cloud_off_outlined;
      statusColor = colors.error;
    } else if (authState.hasPendingSync) {
      statusLabel = l10n.syncStatusPending;
      statusIcon = Icons.cloud_upload_outlined;
      statusColor = colors.tertiary;
    } else if (authState.syncStatus == AuthSyncStatus.synced) {
      statusLabel = l10n.syncStatusSynced;
      statusIcon = Icons.cloud_done_outlined;
      statusColor = colors.primary;
    } else if (authState.syncStatus == AuthSyncStatus.offline) {
      statusLabel = l10n.syncStatusOffline;
      statusIcon = Icons.cloud_off_outlined;
      statusColor = colors.error;
    } else {
      statusLabel = l10n.syncStatusNotSynced;
      statusIcon = Icons.cloud_queue_outlined;
      statusColor = colors.onSurfaceVariant;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          key: const Key('settings_sync_status'),
          children: [
            if (authState.isSyncing)
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: statusColor,
                ),
              )
            else
              Icon(statusIcon, size: 18, color: statusColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                statusLabel,
                style: theme.textTheme.bodyMedium?.copyWith(color: statusColor),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                key: const Key('settings_sync_now_button'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 12,
                  ),
                ),
                onPressed: authState.isSyncing || authState.isSigningOut
                    ? null
                    : () {
                        unawaited(
                          ref
                              .read(audioServiceProvider)
                              .playSafely(SoundCue.uiTap),
                        );
                        unawaited(
                          ref
                              .read(authControllerProvider.notifier)
                              .syncProgress(),
                        );
                      },
                icon: const Icon(Icons.sync_rounded, size: 18),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(l10n.syncNowAction, maxLines: 1),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('settings_sign_out_button'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 12,
                  ),
                ),
                onPressed: authState.isSyncing || authState.isSigningOut
                    ? null
                    : () => _handleSignOut(context),
                icon: authState.isSigningOut
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colors.primary,
                        ),
                      )
                    : const Icon(Icons.logout_rounded, size: 18),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(l10n.signOutAction, maxLines: 1),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _handleSignOut(BuildContext context) async {
    unawaited(ref.read(audioServiceProvider).playSafely(SoundCue.uiTap));
    final notifier = ref.read(authControllerProvider.notifier);
    final onSignedOut = widget.onSignedOut;
    final outcome = await notifier.logout();
    if (outcome == null) {
      return;
    }

    if (outcome.isSignedOut) {
      onSignedOut();
      return;
    }

    if (outcome.requiresConfirmation && mounted && context.mounted) {
      final confirmed = await _showUnsyncedSignOutDialog(context);
      if (confirmed != true || !mounted) {
        return;
      }
      final forced = await notifier.logout(force: true);
      if (forced != null && forced.isSignedOut) {
        onSignedOut();
      }
    }
  }

  Future<bool?> _showUnsyncedSignOutDialog(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('sign_out_unsynced_dialog'),
        title: Text(l10n.signOutUnsyncedTitle),
        content: Text(l10n.signOutUnsyncedMessage),
        actions: [
          OutlinedButton(
            key: const Key('sign_out_cancel_button'),
            onPressed: () {
              unawaited(
                ref.read(audioServiceProvider).playSafely(SoundCue.uiTap),
              );
              Navigator.of(dialogContext).pop(false);
            },
            child: Text(l10n.cancelAction),
          ),
          FilledButton(
            key: const Key('sign_out_confirm_button'),
            onPressed: () {
              unawaited(
                ref.read(audioServiceProvider).playSafely(SoundCue.uiTap),
              );
              Navigator.of(dialogContext).pop(true);
            },
            child: Text(l10n.signOutAnywayAction),
          ),
        ],
      ),
    );
  }
}

final class _SfxAudioCard extends ConsumerStatefulWidget {
  final bool sfxEnabled;
  final double sfxVolume;

  const _SfxAudioCard({
    super.key,
    required this.sfxEnabled,
    required this.sfxVolume,
  });

  @override
  ConsumerState<_SfxAudioCard> createState() => _SfxAudioCardState();
}

final class _SfxAudioCardState extends ConsumerState<_SfxAudioCard> {
  double? _draggingVolume;

  @override
  void didUpdateWidget(covariant _SfxAudioCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.sfxEnabled && _draggingVolume != null) {
      _draggingVolume = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final displayVolume = (_draggingVolume ?? widget.sfxVolume)
        .clamp(0.0, 1.0)
        .toDouble();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  widget.sfxEnabled
                      ? Icons.volume_up_outlined
                      : Icons.volume_off_outlined,
                  color: colors.primary,
                ),
                const SizedBox(width: 12),
                Text(
                  l10n.settingsAudioTitle,
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.settingsSfxLabel,
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
                Switch(
                  key: const Key('settings_sfx_switch'),
                  value: widget.sfxEnabled,
                  onChanged: (enabled) {
                    unawaited(
                      ref
                          .read(settingsControllerProvider.notifier)
                          .setSfxEnabled(enabled)
                          .then((_) {
                            if (enabled) {
                              unawaited(
                                ref
                                    .read(audioServiceProvider)
                                    .playSafely(SoundCue.uiTap),
                              );
                            }
                          }),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.settingsSfxVolumeLabel,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: widget.sfxEnabled
                          ? colors.onSurfaceVariant
                          : colors.onSurfaceVariant.withValues(alpha: 0.5),
                    ),
                  ),
                ),
                Text(
                  '${(displayVolume * 100).round()}%',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: widget.sfxEnabled
                        ? colors.onSurface
                        : colors.onSurfaceVariant.withValues(alpha: 0.5),
                  ),
                ),
              ],
            ),
            Slider(
              key: const Key('settings_sfx_slider'),
              value: displayVolume,
              onChangeStart: widget.sfxEnabled
                  ? (value) => setState(() => _draggingVolume = value)
                  : null,
              onChanged: widget.sfxEnabled
                  ? (value) {
                      setState(() => _draggingVolume = value);
                      ref.read(audioServiceProvider).setSfxVolume(value);
                    }
                  : null,
              onChangeEnd: widget.sfxEnabled
                  ? (value) {
                      setState(() => _draggingVolume = null);
                      final notifier = ref.read(
                        settingsControllerProvider.notifier,
                      );
                      unawaited(
                        notifier
                            .setSfxVolume(value)
                            .then((_) => notifier.previewSfxVolume()),
                      );
                    }
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

final class _SettingsChoiceCard<T> extends StatelessWidget {
  final Key selectorKey;
  final IconData icon;
  final String title;
  final String label;
  final T selected;
  final List<({T value, String label})> options;
  final ValueChanged<T> onSelected;

  const _SettingsChoiceCard({
    super.key,
    required this.selectorKey,
    required this.icon,
    required this.title,
    required this.label,
    required this.selected,
    required this.options,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: colors.primary),
                const SizedBox(width: 12),
                Text(title, style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<T>(
                key: selectorKey,
                showSelectedIcon: false,
                segments: [
                  for (final option in options)
                    ButtonSegment<T>(
                      value: option.value,
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(option.label),
                      ),
                    ),
                ],
                selected: <T>{selected},
                onSelectionChanged: (selection) {
                  if (selection.isEmpty) return;
                  onSelected(selection.first);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _SettingsWarningBanner extends StatelessWidget {
  final String message;

  const _SettingsWarningBanner({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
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
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: colors.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
