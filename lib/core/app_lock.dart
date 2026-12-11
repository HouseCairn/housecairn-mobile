// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:local_auth/local_auth.dart';

import 'store.dart';

// The optional lock of the app (lot 8, docs/adr/0020-app-lock.md). The app
// holds no secret of its own to unlock with: it asks the system, which checks
// a fingerprint, a face or the code of the phone. Off unless the person turns
// it on.

/// What the system can do for the lock: nothing the app implements.
abstract interface class SystemAuth {
  /// Whether the phone has a biometric or a code to ask. Without one, the
  /// lock cannot be turned on.
  Future<bool> available();

  /// Asks the system to check the person. `true` only when it did; a
  /// refusal, a cancel and any error are `false`.
  Future<bool> authenticate(String reason);
}

/// [SystemAuth] through `local_auth`: Face ID or Touch ID or the passcode on
/// iOS, BiometricPrompt on Android (biometrics or the screen lock).
class LocalAuthSystemAuth implements SystemAuth {
  LocalAuthSystemAuth([LocalAuthentication? auth])
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> available() async {
    try {
      return await _auth.isDeviceSupported();
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      // Biometrics or the code of the phone, never a code of the app.
      return await _auth.authenticate(localizedReason: reason);
    } on Object {
      return false;
    }
  }
}

/// What the app hides from the system while the lock is on.
abstract interface class ScreenPrivacy {
  /// Hides (or stops hiding) the content of the app in the list of recent
  /// apps and in screenshots. Android only: `FLAG_SECURE` on the window.
  /// iOS covers the content from Dart ([AppLock.covered]).
  Future<void> secure(bool on);
}

/// [ScreenPrivacy] through the platform channel of `MainActivity`.
class ChannelScreenPrivacy implements ScreenPrivacy {
  const ChannelScreenPrivacy();

  static const _channel = MethodChannel('app.housecairn.mobile/screen_privacy');

  @override
  Future<void> secure(bool on) async {
    try {
      await _channel.invokeMethod<void>('secure', on);
    } on MissingPluginException {
      // iOS and the tests: nothing to flag.
    } on PlatformException {
      // A window that cannot be flagged is not worth stopping the app for.
    }
  }
}

/// How long the app may stay in the background before it asks again.
enum LockDelay {
  immediately(Duration.zero),
  oneMinute(Duration(minutes: 1)),
  fiveMinutes(Duration(minutes: 5));

  const LockDelay(this.duration);

  final Duration duration;

  /// The delay when the person turns the lock on.
  static const standard = LockDelay.oneMinute;
}

/// The lock of the app: whether it is on, the delay, and whether the app is
/// locked now. Kept in the secure store of the phone, not in the database:
/// a backup or a move to another phone must not carry a lock the new phone
/// may not be able to open, and a phone that never had the lock reads
/// nothing, which is off.
class AppLock extends ChangeNotifier {
  AppLock({
    required this.store,
    required this.auth,
    this.privacy = const ChannelScreenPrivacy(),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final Store store;
  final SystemAuth auth;
  final ScreenPrivacy privacy;
  final DateTime Function() _now;

  /// The key in the secure store.
  static const storeKey = 'app_lock';

  bool _loaded = false;
  bool _enabled = false;
  LockDelay _delay = LockDelay.standard;
  bool _available = false;
  bool _locked = false;
  bool _covered = false;
  bool _asking = false;
  bool _away = false;
  DateTime? _leftAt;

  /// Whether the setting is read.
  bool get loaded => _loaded;

  /// What the person chose.
  bool get enabled => _enabled;

  /// What the lock is worth now: on, and the phone can still check the
  /// person. A phone that lost its biometrics and code stops asking rather
  /// than lock the person out of their own homes.
  bool get active => _enabled && _available;

  /// Whether the phone can check the person (a biometric or a code).
  bool get available => _available;

  LockDelay get delay => _delay;

  /// The app shows nothing but the lock screen.
  bool get locked => active && _locked;

  /// The app is not in front: a cover replaces its content, so that the
  /// list of recent apps shows nothing (iOS; Android also flags the window).
  bool get covered => active && _covered;

  /// Reads the setting and what the phone offers. At the opening of the app
  /// a lock that is on starts locked.
  Future<void> load() async {
    _available = await auth.available();
    _enabled = false;
    _delay = LockDelay.standard;
    try {
      final bytes = await store.read(storeKey);
      if (bytes != null) {
        final parts = utf8.decode(bytes).split(';');
        _enabled = parts.first == '1';
        if (parts.length > 1) {
          _delay = LockDelay.values.firstWhere(
            (d) => d.name == parts[1],
            orElse: () => LockDelay.standard,
          );
        }
      }
    } on Object {
      // A store that cannot be read, or a value that is not ours: off.
      _enabled = false;
    }
    _locked = _enabled;
    _loaded = true;
    await privacy.secure(active);
    notifyListeners();
  }

  /// Reads again what the phone offers (the person may have set a code in
  /// the system settings while the app waited).
  Future<void> refreshAvailability() async {
    final now = await auth.available();
    if (now == _available) return;
    _available = now;
    await privacy.secure(active);
    notifyListeners();
  }

  Future<void> _save() => store.write(
    storeKey,
    Uint8List.fromList(utf8.encode('${_enabled ? 1 : 0};${_delay.name}')),
  );

  /// Turns the lock on or off. Turning it on asks the system once, which
  /// proves the phone can open it; turning it off asks too, so that whoever
  /// holds an unlocked phone cannot remove it. `false` when the system said
  /// no or the phone has nothing to ask.
  Future<bool> setEnabled(bool on, String reason) async {
    if (on == _enabled) return true;
    if (on && !await auth.available()) {
      _available = false;
      notifyListeners();
      return false;
    }
    if (_available || on) {
      if (!await _ask(reason)) return false;
    }
    _enabled = on;
    _available = on ? true : _available;
    _locked = false;
    await _save();
    await privacy.secure(active);
    notifyListeners();
    return true;
  }

  Future<void> setDelay(LockDelay delay) async {
    if (delay == _delay) return;
    _delay = delay;
    await _save();
    notifyListeners();
  }

  /// Asks the system, once at a time: the prompt itself sends the app to the
  /// background on some phones, which must not count as leaving it. But the
  /// person may really leave while the prompt is up, and the system then
  /// cancels it: the app is still away when the prompt ends, and the time of
  /// that departure is kept, not forgotten.
  Future<bool> _ask(String reason) async {
    if (_asking) return false;
    _asking = true;
    try {
      return await auth.authenticate(reason);
    } finally {
      _asking = false;
      if (!_away) {
        _leftAt = null;
      } else {
        _leftAt ??= _now();
      }
    }
  }

  /// "Unlock": the lock screen asks the system.
  Future<bool> unlock(String reason) async {
    if (!locked) return true;
    final ok = await _ask(reason);
    if (ok) {
      _locked = false;
      notifyListeners();
    }
    return ok;
  }

  /// A check before something the lock protects (the recovery code): `true`
  /// at once when the lock is off, else the system decides.
  Future<bool> confirm(String reason) async {
    if (!active) return true;
    return _ask(reason);
  }

  /// What the app does when its place in the system changes: it leaves the
  /// front (covered at once, the time noted), and comes back (locked when it
  /// stayed away for at least the delay).
  void lifecycle(AppLifecycleState state) {
    if (!_loaded) return;
    final front = state == AppLifecycleState.resumed;
    // Away is the background (paused or hidden). Inactive alone is not: the
    // system prompt (Face ID) passes through it, then the app resumes.
    if (front) {
      _away = false;
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _away = true;
    }
    final covered = !front;
    var changed = covered != _covered;
    _covered = covered;
    if (_asking) {
      if (changed) notifyListeners();
      return;
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _leftAt ??= _now();
    } else if (front) {
      final left = _leftAt;
      _leftAt = null;
      if (_enabled && left != null && !_locked) {
        if (_now().difference(left) >= _delay.duration) {
          _locked = true;
          changed = true;
        }
      }
    }
    if (changed) notifyListeners();
  }
}
