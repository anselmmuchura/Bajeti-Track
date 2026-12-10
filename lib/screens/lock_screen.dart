import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/wait_text.dart';
import '../providers.dart';
import '../services/app_lock.dart';
import '../services/passcode_store.dart';
import '../widgets/pin_pad.dart';

/// Full-screen passcode prompt shown by the AppLockGate. It sits ABOVE the
/// app's Navigator, so it cannot open dialogs or snack bars: everything it
/// needs (errors, "forgot passcode") is drawn inline.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  String? _message;
  DateTime? _lockedUntil;
  Timer? _ticker;
  bool _confirmForgot = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(appLockProvider).biometrics) _tryBiometrics();
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _tryBiometrics() async {
    await ref.read(appLockProvider.notifier).unlockWithBiometrics();
    // On success the gate removes this screen; on failure the person simply
    // types the passcode.
  }

  Future<void> _submit(String pin) async {
    final result = await ref.read(appLockProvider.notifier).unlock(pin);
    if (!mounted) return;
    switch (result.status) {
      case VerifyStatus.ok:
        break; // the gate removes this screen
      case VerifyStatus.wrong:
        final left = result.attemptsLeft ?? 0;
        setState(() {
          _message = 'Wrong passcode. $left '
              '${left == 1 ? 'attempt' : 'attempts'} left before a '
              'temporary lockout.';
        });
      case VerifyStatus.lockedOut:
        _startLockout(result.wait ?? const Duration(seconds: 30));
    }
  }

  void _startLockout(Duration wait) {
    _ticker?.cancel();
    _lockedUntil = DateTime.now().add(wait);
    _updateLockoutMessage();
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _updateLockoutMessage(),
    );
  }

  void _updateLockoutMessage() {
    final until = _lockedUntil;
    if (until == null || !mounted) return;
    final left = until.difference(DateTime.now());
    if (left <= Duration.zero) {
      _ticker?.cancel();
      setState(() {
        _lockedUntil = null;
        _message = null;
      });
      return;
    }
    setState(() {
      _message = 'Too many wrong attempts. Try again in ${waitText(left)}.';
    });
  }

  Future<void> _signOutAndTurnOff() async {
    await ref.read(appLockProvider.notifier).disable();
    await ref.read(authServiceProvider).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final biometrics = ref.watch(appLockProvider.select((s) => s.biometrics));

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: _confirmForgot
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Forgot your passcode?',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'You can sign out of this phone, which also turns '
                          'the passcode off. Nothing is lost: your data stays '
                          'in your account, and you can sign back in with '
                          'your email and password.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: _signOutAndTurnOff,
                          child: const Text('Sign out and turn off passcode'),
                        ),
                        TextButton(
                          onPressed: () =>
                              setState(() => _confirmForgot = false),
                          child: const Text('Back'),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lock_outline,
                          size: 48,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Enter your passcode',
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 48,
                          child: Center(
                            child: Text(
                              _message ?? '',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        PinPad(
                          onCompleted: _submit,
                          bottomLeft: biometrics
                              ? IconButton(
                                  tooltip: 'Use fingerprint or face',
                                  icon: const Icon(Icons.fingerprint, size: 32),
                                  onPressed: _tryBiometrics,
                                )
                              : null,
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () =>
                              setState(() => _confirmForgot = true),
                          child: const Text('Forgot passcode?'),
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
