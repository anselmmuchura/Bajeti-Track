import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/app_lock.dart';
import '../widgets/picker_field.dart';
import 'passcode_screens.dart';

/// More → Security: turn the passcode lock on or off, change it, choose when
/// the app locks, and optionally unlock with fingerprint / face.
class SecurityScreen extends ConsumerWidget {
  const SecurityScreen({super.key});

  Future<bool> _push(BuildContext context, Widget screen) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => screen),
    );
    return result == true;
  }

  Future<void> _turnOn(BuildContext context) async {
    await _push(context, const PasscodeSetupScreen());
  }

  Future<void> _turnOff(BuildContext context, WidgetRef ref) async {
    final ok = await _push(
      context,
      const PasscodeVerifyScreen(title: 'Enter your passcode to turn it off'),
    );
    if (ok) await ref.read(appLockProvider.notifier).disable();
  }

  Future<void> _change(BuildContext context) async {
    final ok = await _push(
      context,
      const PasscodeVerifyScreen(title: 'Enter your current passcode'),
    );
    if (ok && context.mounted) {
      await _push(context, const PasscodeSetupScreen());
    }
  }

  Future<void> _setBiometrics(
    BuildContext context,
    WidgetRef ref,
    bool on,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ref.read(appLockProvider.notifier).setBiometrics(on);
    if (!ok) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not confirm your fingerprint or face.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lock = ref.watch(appLockProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Security')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Passcode lock'),
                  subtitle: const Text(
                    'Ask for a 4-digit passcode when the app is opened',
                  ),
                  value: lock.enabled,
                  onChanged: !lock.loaded
                      ? null
                      : (on) => on ? _turnOn(context) : _turnOff(context, ref),
                ),
                if (lock.enabled) ...[
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.password_outlined),
                    title: const Text('Change passcode'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _change(context),
                  ),
                  if (lock.biometricsAvailable) ...[
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(Icons.fingerprint),
                      title: const Text('Unlock with fingerprint or face'),
                      value: lock.biometrics,
                      onChanged: (on) => _setBiometrics(context, ref, on),
                    ),
                  ],
                ],
              ],
            ),
          ),
          if (lock.enabled) ...[
            const SizedBox(height: 16),
            PickerField<int>(
              label: 'Lock when I leave the app',
              options: const [
                PickOption(value: 0, label: 'Immediately'),
                PickOption(value: 60, label: 'After 1 minute'),
                PickOption(value: 300, label: 'After 5 minutes'),
                PickOption(value: 900, label: 'After 15 minutes'),
              ],
              value: lock.timeoutSeconds,
              onChanged: (v) {
                if (v != null) {
                  ref.read(appLockProvider.notifier).setTimeout(v);
                }
              },
            ),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              icon: const Icon(Icons.lock_outline),
              label: const Text('Lock now'),
              onPressed: () {
                ref.read(appLockProvider.notifier).lockNow();
              },
            ),
          ],
          const SizedBox(height: 24),
          Text(
            'The passcode is kept only on this phone, so you and your spouse '
            'each choose your own. After 5 wrong attempts the app makes you '
            'wait, and the wait gets longer with every further mistake. If you '
            'forget it, the lock screen lets you sign out, which turns the '
            'passcode off; your data stays in your account.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Text(
            'With "Immediately", opening the share sheet (for example when '
            'exporting) can lock the app when you come back.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
