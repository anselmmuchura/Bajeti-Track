import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/wait_text.dart';
import '../services/app_lock.dart';
import '../services/passcode_store.dart';
import '../widgets/pin_pad.dart';

/// Asks for the CURRENT passcode (before turning the lock off or changing it).
/// Pops `true` when it is right.
class PasscodeVerifyScreen extends ConsumerStatefulWidget {
  const PasscodeVerifyScreen({super.key, required this.title});

  final String title;

  @override
  ConsumerState<PasscodeVerifyScreen> createState() =>
      _PasscodeVerifyScreenState();
}

class _PasscodeVerifyScreenState extends ConsumerState<PasscodeVerifyScreen> {
  String? _message;

  Future<void> _submit(String pin) async {
    final navigator = Navigator.of(context);
    final result = await ref.read(appLockProvider.notifier).verify(pin);
    if (!mounted) return;
    switch (result.status) {
      case VerifyStatus.ok:
        navigator.pop(true);
      case VerifyStatus.wrong:
        final left = result.attemptsLeft ?? 0;
        setState(() {
          _message = 'Wrong passcode. $left '
              '${left == 1 ? 'attempt' : 'attempts'} left before a '
              'temporary lockout.';
        });
      case VerifyStatus.lockedOut:
        setState(() {
          _message = 'Too many wrong attempts. Try again in '
              '${waitText(result.wait ?? const Duration(seconds: 30))}.';
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Passcode')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge,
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
                PinPad(onCompleted: _submit),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Choose a new passcode (twice, to catch typos). Used both to turn the lock
/// on and to change the passcode. Pops `true` once it is saved.
class PasscodeSetupScreen extends ConsumerStatefulWidget {
  const PasscodeSetupScreen({super.key});

  @override
  ConsumerState<PasscodeSetupScreen> createState() =>
      _PasscodeSetupScreenState();
}

class _PasscodeSetupScreenState extends ConsumerState<PasscodeSetupScreen> {
  String? _first;
  String? _message;

  Future<void> _submit(String pin) async {
    final navigator = Navigator.of(context);
    final first = _first;
    if (first == null) {
      setState(() {
        _first = pin;
        _message = null;
      });
      return;
    }
    if (pin != first) {
      setState(() {
        _first = null;
        _message = "Those didn't match. Start again.";
      });
      return;
    }
    await ref.read(appLockProvider.notifier).setPin(pin);
    navigator.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Passcode')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _first == null
                      ? 'Choose a ${PasscodeStore.pinLength}-digit passcode'
                      : 'Enter it again to confirm',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge,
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
                // A new key makes the pad start empty for the second entry.
                PinPad(key: ValueKey(_first == null), onCompleted: _submit),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
