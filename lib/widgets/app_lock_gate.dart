import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import '../screens/lock_screen.dart';
import '../services/app_lock.dart';

/// Wraps the whole app (used as `MaterialApp.builder`), ABOVE the Navigator,
/// so the lock also covers every pushed screen and dialog.
///
/// - while locked, the app underneath is hidden and the [LockScreen] shows;
/// - while the app is not in the foreground (and the passcode is on) a plain
///   cover hides the content, so the phone's app switcher does not show
///   balances;
/// - the lock only applies while someone is signed in.
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  bool _covered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _cover() {
    if (ref.read(appLockProvider).enabled && !_covered) {
      setState(() => _covered = true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final lock = ref.read(appLockProvider.notifier);
    switch (state) {
      case AppLifecycleState.resumed:
        lock.appReturned();
        if (_covered) setState(() => _covered = false);
      case AppLifecycleState.inactive:
        // Also happens for system prompts (Face ID, permission dialogs), so
        // this only hides the content; it does not start the lock timer.
        _cover();
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        lock.appLeft();
        _cover();
    }
  }

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(appLockProvider);
    final auth = ref.watch(authStateProvider);

    final authPending = auth.isLoading && !auth.hasValue;
    final signedIn = auth.hasValue && auth.dataOrNull != null;

    // A passcode only makes sense while signed in. After signing out (or on a
    // reinstall that left an old passcode in the keychain) it is removed.
    if (auth.hasValue && !signedIn && lock.enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(appLockProvider.notifier).disable();
      });
    }

    final waiting = !lock.loaded || authPending;
    final showLock = lock.loaded && lock.enabled && lock.locked && signedIn;
    final showCover = !showLock && (waiting || (_covered && lock.enabled));

    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(offstage: showLock || waiting, child: widget.child),
        if (showLock)
          const Positioned.fill(child: LockScreen())
        else if (showCover)
          Positioned.fill(
            child: ColoredBox(
              color: Theme.of(context).colorScheme.surface,
              child: Center(
                child: Icon(
                  Icons.lock_outline,
                  size: 48,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
