import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum VerifyStatus { ok, wrong, lockedOut }

class VerifyResult {
  const VerifyResult(this.status, {this.attemptsLeft, this.wait});

  final VerifyStatus status;

  /// Wrong passcode only: attempts left before a temporary lockout starts.
  final int? attemptsLeft;

  /// Locked out only: how long until the next attempt is allowed.
  final Duration? wait;
}

/// Keeps the app passcode on THIS phone only (it is never sent to Firebase,
/// so each spouse has their own). Only a salted hash is stored, inside the
/// platform's secure storage (Android Keystore / iOS Keychain), together with
/// the failed-attempt counter so restarting the app does not reset a lockout.
class PasscodeStore {
  PasscodeStore({FlutterSecureStorage? storage})
      : _s = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _s;

  static const int pinLength = 4;

  /// Wrong attempts allowed before a lockout starts. The lockout then lasts
  /// 30 s, doubling with every further wrong attempt, up to one hour.
  static const int freeAttempts = 5;
  static const int defaultTimeoutSeconds = 60;

  static const int _rounds = 20000;

  static const _kHash = 'mm_pin_hash';
  static const _kSalt = 'mm_pin_salt';
  static const _kFails = 'mm_pin_fails';
  static const _kUntil = 'mm_pin_until';
  static const _kTimeout = 'mm_lock_timeout';
  static const _kBio = 'mm_lock_bio';

  /// Salted, iterated SHA-256 (the iterations only slow guessing down a bit;
  /// the real protection is the secure storage plus the lockout).
  String _hash(String pin, String salt) {
    List<int> bytes = utf8.encode('$salt:$pin');
    for (var i = 0; i < _rounds; i++) {
      bytes = sha256.convert(bytes).bytes;
    }
    return base64Encode(bytes);
  }

  bool _same(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  /// Whether a passcode is set. If the stored data cannot be read (for
  /// example Android restored a backup it cannot decrypt) it is wiped and the
  /// lock is treated as off, rather than locking the person out for good.
  Future<bool> hasPin() async {
    try {
      final hash = await _s.read(key: _kHash);
      final salt = await _s.read(key: _kSalt);
      return hash != null && salt != null;
    } catch (_) {
      await clear();
      return false;
    }
  }

  Future<void> setPin(String pin) async {
    final rnd = Random.secure();
    final salt = base64Encode(List<int>.generate(16, (_) => rnd.nextInt(256)));
    await _s.write(key: _kSalt, value: salt);
    await _s.write(key: _kHash, value: _hash(pin, salt));
    await _resetFails();
  }

  Future<VerifyResult> verify(String pin) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final until = int.tryParse(await _s.read(key: _kUntil) ?? '') ?? 0;
    if (until > now) {
      return VerifyResult(
        VerifyStatus.lockedOut,
        wait: Duration(milliseconds: until - now),
      );
    }

    final salt = await _s.read(key: _kSalt);
    final hash = await _s.read(key: _kHash);
    if (salt != null && hash != null && _same(_hash(pin, salt), hash)) {
      await _resetFails();
      return const VerifyResult(VerifyStatus.ok);
    }

    final fails = (int.tryParse(await _s.read(key: _kFails) ?? '') ?? 0) + 1;
    await _s.write(key: _kFails, value: '$fails');
    if (fails >= freeAttempts) {
      final doublings = min(fails - freeAttempts, 7);
      final seconds = min(3600, 30 * (1 << doublings));
      await _s.write(
        key: _kUntil,
        value: '${now + seconds * 1000}',
      );
      return VerifyResult(
        VerifyStatus.lockedOut,
        wait: Duration(seconds: seconds),
      );
    }
    return VerifyResult(
      VerifyStatus.wrong,
      attemptsLeft: freeAttempts - fails,
    );
  }

  Future<void> _resetFails() async {
    await _s.delete(key: _kFails);
    await _s.delete(key: _kUntil);
  }

  Future<int> timeoutSeconds() async {
    try {
      return int.tryParse(await _s.read(key: _kTimeout) ?? '') ??
          defaultTimeoutSeconds;
    } catch (_) {
      return defaultTimeoutSeconds;
    }
  }

  Future<void> setTimeoutSeconds(int seconds) =>
      _s.write(key: _kTimeout, value: '$seconds');

  Future<bool> biometricsEnabled() async {
    try {
      return (await _s.read(key: _kBio)) == '1';
    } catch (_) {
      return false;
    }
  }

  Future<void> setBiometricsEnabled(bool on) =>
      _s.write(key: _kBio, value: on ? '1' : '0');

  /// Removes the passcode and every lock setting.
  Future<void> clear() async {
    for (final key in [_kHash, _kSalt, _kFails, _kUntil, _kTimeout, _kBio]) {
      try {
        await _s.delete(key: key);
      } catch (_) {
        // Nothing more can be done; the lock is treated as off anyway.
      }
    }
  }
}
