import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'biometric_service.dart';
import 'passcode_store.dart';

class AppLockState {
  const AppLockState({
    this.loaded = false,
    this.enabled = false,
    this.locked = false,
    this.timeoutSeconds = PasscodeStore.defaultTimeoutSeconds,
    this.biometrics = false,
    this.biometricsAvailable = false,
  });

  /// False until the settings have been read from secure storage.
  final bool loaded;

  /// A passcode is set.
  final bool enabled;

  /// The lock screen must be shown right now.
  final bool locked;

  /// How long the app can be left before it asks for the passcode again.
  final int timeoutSeconds;

  /// Fingerprint / face unlock is turned on (and available).
  final bool biometrics;

  /// This phone can do fingerprint / face unlock.
  final bool biometricsAvailable;

  AppLockState copyWith({
    bool? loaded,
    bool? enabled,
    bool? locked,
    int? timeoutSeconds,
    bool? biometrics,
    bool? biometricsAvailable,
  }) {
    return AppLockState(
      loaded: loaded ?? this.loaded,
      enabled: enabled ?? this.enabled,
      locked: locked ?? this.locked,
      timeoutSeconds: timeoutSeconds ?? this.timeoutSeconds,
      biometrics: biometrics ?? this.biometrics,
      biometricsAvailable: biometricsAvailable ?? this.biometricsAvailable,
    );
  }
}

final passcodeStoreProvider = Provider<PasscodeStore>((ref) => PasscodeStore());

final biometricServiceProvider =
    Provider<BiometricService>((ref) => BiometricService());

final appLockProvider =
    NotifierProvider<AppLockController, AppLockState>(AppLockController.new);

/// Owns the lock state: when it locks, how it unlocks, and the settings.
class AppLockController extends Notifier<AppLockState> {
  DateTime? _leftAt;

  PasscodeStore get _store => ref.read(passcodeStoreProvider);
  BiometricService get _bio => ref.read(biometricServiceProvider);

  @override
  AppLockState build() {
    Future.microtask(_load);
    return const AppLockState();
  }

  Future<void> _load() async {
    final enabled = await _store.hasPin();
    final timeout = await _store.timeoutSeconds();
    final wantsBio = enabled && await _store.biometricsEnabled();
    final bioAvailable = await _bio.isAvailable();
    state = AppLockState(
      loaded: true,
      enabled: enabled,
      // Locked from the first frame when a passcode is set.
      locked: enabled,
      timeoutSeconds: timeout,
      biometrics: wantsBio && bioAvailable,
      biometricsAvailable: bioAvailable,
    );
  }

  /// Tries [pin] on the lock screen; unlocks the app when it is right.
  Future<VerifyResult> unlock(String pin) async {
    final result = await _store.verify(pin);
    if (result.status == VerifyStatus.ok) {
      state = state.copyWith(locked: false);
    }
    return result;
  }

  /// Checks [pin] without unlocking anything (used before changing settings).
  /// Counts towards the same failed-attempt limit as the lock screen.
  Future<VerifyResult> verify(String pin) => _store.verify(pin);

  Future<bool> unlockWithBiometrics() async {
    if (!state.enabled || !state.biometrics) return false;
    final ok = await _bio.authenticate('Unlock Money Manager');
    if (ok) state = state.copyWith(locked: false);
    return ok;
  }

  /// Turns the lock on, or changes the passcode when it is already on.
  Future<void> setPin(String pin) async {
    await _store.setPin(pin);
    state = state.copyWith(enabled: true, locked: false);
  }

  /// Removes the passcode. The state is updated first so the lock screen can
  /// never get stuck waiting for storage.
  Future<void> disable() async {
    state = state.copyWith(enabled: false, locked: false, biometrics: false);
    await _store.clear();
  }

  Future<void> setTimeout(int seconds) async {
    state = state.copyWith(timeoutSeconds: seconds);
    await _store.setTimeoutSeconds(seconds);
  }

  /// Turning it on asks for a fingerprint / face first, to prove it works.
  /// Returns false when that confirmation fails.
  Future<bool> setBiometrics(bool on) async {
    if (on) {
      final ok = await _bio.authenticate('Confirm to turn on biometric unlock');
      if (!ok) return false;
    }
    await _store.setBiometricsEnabled(on);
    state = state.copyWith(biometrics: on);
    return true;
  }

  void lockNow() {
    if (!state.enabled) return;
    // Do not leave the keyboard open behind the lock screen.
    FocusManager.instance.primaryFocus?.unfocus();
    state = state.copyWith(locked: true);
  }

  /// The app went to the background.
  void appLeft() {
    _leftAt ??= DateTime.now();
  }

  /// The app came back; locks it if it was away for the chosen time or more.
  void appReturned() {
    final left = _leftAt;
    _leftAt = null;
    if (left == null || !state.enabled || state.locked) return;
    if (DateTime.now().difference(left).inSeconds >= state.timeoutSeconds) {
      lockNow();
    }
  }
}
