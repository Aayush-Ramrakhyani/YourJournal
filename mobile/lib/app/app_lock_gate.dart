import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../core/theme/app_spacing.dart';
import '../features/settings/application/settings_providers.dart';

/// Wraps the app in a biometric/device-credential gate when app lock is enabled.
/// Content stays hidden until the user authenticates.
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate> {
  final _auth = LocalAuthentication();
  bool _unlocked = false;
  bool _prompting = false;

  Future<void> _authenticate() async {
    if (_prompting) return;
    _prompting = true;
    try {
      final ok = await _auth.authenticate(
        localizedReason: 'Unlock YourJournal',
        options: const AuthenticationOptions(stickyAuth: true),
      );
      if (mounted && ok) setState(() => _unlocked = true);
    } catch (_) {
      // Leave locked on failure/cancel.
    } finally {
      _prompting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final lockEnabled = ref.watch(appLockProvider);
    if (!lockEnabled || _unlocked) return widget.child;

    // Trigger the prompt once the lock screen is shown.
    WidgetsBinding.instance.addPostFrameCallback((_) => _authenticate());

    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_rounded, size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: AppSpacing.lg),
            Text('YourJournal is locked', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xl),
            FilledButton.icon(
              onPressed: _authenticate,
              icon: const Icon(Icons.fingerprint_rounded),
              label: const Text('Unlock'),
            ),
          ],
        ),
      ),
    );
  }
}
