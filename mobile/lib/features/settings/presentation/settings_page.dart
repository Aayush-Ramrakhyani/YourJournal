import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:local_auth/local_auth.dart';

import '../../../core/config/env.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../auth/application/auth_providers.dart';
import '../../sync/application/sync_providers.dart';
import '../application/settings_providers.dart';

/// Settings: appearance, privacy (app lock), and the optional cloud account.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final appLock = ref.watch(appLockProvider);
    final auth = ref.watch(authControllerProvider);
    final sync = ref.watch(syncControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        children: [
          _SectionHeader('Appearance'),
          RadioGroup<ThemeMode>(
            groupValue: themeMode,
            onChanged: (m) =>
                ref.read(themeModeProvider.notifier).set(m ?? ThemeMode.system),
            child: const Column(
              children: [
                _ThemeTile(mode: ThemeMode.system, label: 'System default'),
                _ThemeTile(mode: ThemeMode.light, label: 'Light'),
                _ThemeTile(mode: ThemeMode.dark, label: 'Dark'),
              ],
            ),
          ),
          const Divider(),
          _SectionHeader('Privacy'),
          SwitchListTile(
            title: const Text('App lock'),
            subtitle: const Text('Require biometrics / device passcode to open'),
            value: appLock,
            onChanged: (v) => _toggleAppLock(context, ref, v),
          ),
          ListTile(
            leading: const Icon(Icons.lock_outline_rounded),
            title: const Text('Your entries are encrypted'),
            subtitle: const Text(
                'Stored in app-private storage with SQLCipher. The key lives in your device keystore.'),
          ),
          const Divider(),
          _SectionHeader('Cloud account'),
          if (!Env.cloudEnabled)
            const ListTile(
              leading: Icon(Icons.cloud_off_rounded),
              title: Text('Cloud sync not configured'),
              subtitle: Text(
                  'This build has no backend URL. The app works fully offline.'),
            )
          else if (auth.isAuthenticated) ...[
            ListTile(
              leading: const Icon(Icons.account_circle_rounded),
              title: Text(auth.user!.displayName.isEmpty
                  ? auth.user!.email
                  : auth.user!.displayName),
              subtitle: Text(auth.user!.email),
            ),
            ListTile(
              leading: sync.running
                  ? const SizedBox(
                      width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.sync_rounded),
              title: const Text('Sync now'),
              subtitle: Text(_syncSubtitle(sync)),
              onTap: sync.running
                  ? null
                  : () => ref.read(syncControllerProvider.notifier).syncNow(),
            ),
            ListTile(
              leading: const Icon(Icons.logout_rounded),
              title: const Text('Sign out'),
              onTap: () => ref.read(authControllerProvider.notifier).logout(),
            ),
            ListTile(
              leading: Icon(Icons.delete_forever_rounded,
                  color: Theme.of(context).colorScheme.error),
              title: const Text('Delete cloud account'),
              subtitle: const Text('Removes your server data. Local entries remain.'),
              onTap: () => _deleteAccount(context, ref),
            ),
          ] else
            ListTile(
              leading: const Icon(Icons.login_rounded),
              title: const Text('Sign in to sync & back up'),
              subtitle: const Text('Optional — keep entries across devices.'),
              onTap: () => context.push('/login'),
            ),
        ],
      ),
    );
  }

  String _syncSubtitle(SyncUiState sync) {
    if (sync.error != null) return sync.error!;
    final r = sync.lastResult;
    if (r != null) {
      return 'Synced — ${r.pulled} updated'
          '${r.conflicts > 0 ? ', ${r.conflicts} conflict(s) resolved' : ''}';
    }
    return 'Push & pull your entries';
  }

  Future<void> _toggleAppLock(BuildContext context, WidgetRef ref, bool value) async {
    if (!value) {
      await ref.read(appLockProvider.notifier).set(false);
      return;
    }
    final auth = LocalAuthentication();
    final supported = await auth.isDeviceSupported();
    if (!supported) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This device cannot use app lock.')),
        );
      }
      return;
    }
    await ref.read(appLockProvider.notifier).set(true);
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete cloud account?',
      message:
          'Your account and server-side data will be permanently deleted. This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final deleted = await ref.read(authControllerProvider.notifier).deleteAccount();
    messenger.showSnackBar(SnackBar(
      content: Text(deleted ? 'Account deleted.' : 'Could not delete account.'),
    ));
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter, AppSpacing.lg, AppSpacing.gutter, AppSpacing.sm),
      child: Text(title.toUpperCase(),
          style: Theme.of(context).textTheme.labelSmall),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({required this.mode, required this.label});
  final ThemeMode mode;
  final String label;

  @override
  Widget build(BuildContext context) {
    return RadioListTile<ThemeMode>(value: mode, title: Text(label));
  }
}
