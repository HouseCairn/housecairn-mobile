// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform, kDebugMode;
import 'package:flutter/services.dart';
import 'package:unifiedpush_platform_interface/data/push_endpoint.dart';
import 'package:unifiedpush_platform_interface/unifiedpush_platform_interface.dart';

import 'push_wake.dart';

UnifiedPushPlatform get _up => UnifiedPushPlatform.instance;

/// The instance of this app with its distributor: one, the family sync.
const unifiedPushInstance = 'familySync';

/// How long a registration waits for the system to give a target.
const pushRegisterWait = Duration(seconds: 20);

/// The argument the UnifiedPush connector gives to `main` when it starts the
/// app's engine for a message, the app closed (`UnifiedPushService`).
const unifiedPushBackgroundArgument = '--unifiedpush-bg';

/// The push of this phone's system: UnifiedPush on Android (no Google; FCM
/// is not in this build, docs/adr/0019), APNs on iOS, nothing elsewhere.
/// [onRenewed] gets a target the system gives on its own; [onWake] runs for
/// each wake-up, whose content is never read.
Future<PushSource> systemPushSource({
  required void Function(PushTarget target) onRenewed,
  required Future<bool> Function() onWake,
}) async {
  if (defaultTargetPlatform == TargetPlatform.android) {
    return UnifiedPushSource.initialize(onRenewed: onRenewed, onWake: onWake);
  }
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    return ApnsSource(onRenewed: onRenewed, onWake: onWake);
  }
  return const NoPushSource();
}

/// UnifiedPush through the Android connector of the UnifiedPush project
/// (`unifiedpush_android` and its platform interface, Apache-2.0; not the
/// `unifiedpush` facade, whose Linux part would bring BoringSSL into the
/// app): the distributor the person chose registers the app with the
/// relay's VAPID key and gives an endpoint with the keys of a Web Push
/// subscription; a message decrypted by the connector is a wake-up.
class UnifiedPushSource implements PushSource {
  UnifiedPushSource._(this._onRenewed, this._onWake);

  final void Function(PushTarget target) _onRenewed;
  final Future<bool> Function() _onWake;
  Completer<PushTarget?>? _waiting;

  static Future<UnifiedPushSource> initialize({
    required void Function(PushTarget target) onRenewed,
    required Future<bool> Function() onWake,
  }) async {
    final source = UnifiedPushSource._(onRenewed, onWake);
    await _up.initializeCallback(
      onNewEndpoint: source._endpoint,
      onRegistrationFailed: (reason, _) => source._give(null),
      onUnregistered: (_) => source._give(null),
      // Nothing of the message is read: it only starts a round.
      onMessage: (_, _) => unawaited(source._wake()),
    );
    return source;
  }

  Future<void> _wake() async {
    try {
      await _onWake();
    } on Object catch (e) {
      debugPrint('wake-up: ${e.runtimeType}');
    }
  }

  void _give(PushTarget? target) {
    final waiting = _waiting;
    if (waiting != null && !waiting.isCompleted) {
      waiting.complete(target);
    } else if (target != null) {
      _onRenewed(target);
    }
  }

  void _endpoint(PushEndpoint endpoint, String instance) {
    if (instance != unifiedPushInstance) return;
    final keys = endpoint.pubKeySet;
    if (keys == null) {
      // Without the keys the relay cannot encrypt for the phone.
      _give(null);
      return;
    }
    try {
      _give(
        UnifiedPushTarget(
          endpoint.url,
          p256dh: unpaddedB64Url(keys.pubKey),
          auth: unpaddedB64Url(keys.auth),
        ),
      );
    } on FormatException {
      _give(null);
    }
  }

  @override
  Future<PushOffer> offer() async {
    final distributors = await _up.getDistributors(const []);
    return PushOffer(
      ios: false,
      distributors: distributors,
      distributor: await _up.getDistributor(),
    );
  }

  @override
  Future<PushTarget?> register(
    PushChannel channel, {
    String? distributor,
    String? vapid,
  }) async {
    if (channel != PushChannel.unifiedPush || distributor == null) return null;
    await _up.saveDistributor(distributor);
    final waiting = _waiting = Completer<PushTarget?>();
    await _up.register(unifiedPushInstance, const [], null, vapid);
    return waiting.future.timeout(pushRegisterWait, onTimeout: () => null);
  }

  @override
  Future<void> unregister(PushChannel channel) async {
    if (channel == PushChannel.unifiedPush) {
      await _up.unregister(unifiedPushInstance);
    }
  }
}

/// The channel of `ios/Runner/AppDelegate.swift`.
const pushChannel = MethodChannel('app.housecairn.mobile/push');

/// APNs, through the app delegate: `register` asks the system for a device
/// token; the delegate calls `token` when the system gives a new one and
/// `wake` for a background notification, whose answer ends its fetch.
class ApnsSource implements PushSource {
  ApnsSource({
    required this.onRenewed,
    required Future<bool> Function() onWake,
  }) {
    pushChannel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'token':
          final token = call.arguments;
          if (token is String) _give(_target(token));
          return null;
        case 'wake':
          try {
            return await onWake();
          } on Object {
            return false;
          }
      }
      return null;
    });
  }

  final void Function(PushTarget target) onRenewed;
  Completer<PushTarget?>? _waiting;

  /// A debug build is signed for development and gets tokens of the APNs
  /// sandbox; TestFlight and the App Store are production
  /// (`aps-environment` of `ios/Runner/Runner.entitlements`).
  static PushTarget _target(String token) =>
      ApnsTarget(token, sandbox: kDebugMode);

  void _give(PushTarget? target) {
    final waiting = _waiting;
    if (waiting != null && !waiting.isCompleted) {
      waiting.complete(target);
    } else if (target != null) {
      onRenewed(target);
    }
  }

  @override
  Future<PushOffer> offer() async => const PushOffer(ios: true);

  @override
  Future<PushTarget?> register(
    PushChannel channel, {
    String? distributor,
    String? vapid,
  }) async {
    if (channel != PushChannel.apns) return null;
    final waiting = _waiting = Completer<PushTarget?>();
    final token = await pushChannel.invokeMethod<String>('register');
    if (token != null) _give(_target(token));
    return waiting.future.timeout(pushRegisterWait, onTimeout: () => null);
  }

  @override
  Future<void> unregister(PushChannel channel) async {
    if (channel == PushChannel.apns) {
      await pushChannel.invokeMethod<void>('unregister');
    }
  }
}
