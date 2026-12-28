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

/// How many times a UnifiedPush registration asks its distributor when the
/// distributor says nothing. A registration is idempotent (the distributor
/// answers an instance it knows with the same endpoint), and the request
/// can be lost on its way: in the CI, an opening of the app that overlapped
/// the end of a background task registered without a request ever reaching
/// ntfy, and the wake-up stayed off until the next opening.
const pushRegisterAttempts = 2;

/// The argument the UnifiedPush connector gives to `main` when it starts the
/// app's engine for a message, the app closed (`UnifiedPushService`).
const unifiedPushBackgroundArgument = '--unifiedpush-bg';

/// The push of this phone's system: on Android UnifiedPush, and FCM in the
/// `play` build (docs/adr/0019); APNs on iOS; nothing elsewhere.
/// [onRenewed] gets a target the system gives on its own; [onWake] runs for
/// each wake-up, whose content is never read.
Future<PushSource> systemPushSource({
  required void Function(PushTarget target) onRenewed,
  required Future<bool> Function() onWake,
}) async {
  if (defaultTargetPlatform == TargetPlatform.android) {
    return AndroidPushSource(
      await UnifiedPushSource.initialize(onRenewed: onRenewed, onWake: onWake),
      FcmSource(onRenewed: onRenewed, onWake: onWake),
    );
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
  UnifiedPushSource._(this._onRenewed, this._onWake, this._registerWait);

  final void Function(PushTarget target) _onRenewed;
  final Future<bool> Function() _onWake;
  final Duration _registerWait;
  Completer<PushTarget?>? _waiting;

  static Future<UnifiedPushSource> initialize({
    required void Function(PushTarget target) onRenewed,
    required Future<bool> Function() onWake,
    Duration registerWait = pushRegisterWait,
  }) async {
    final source = UnifiedPushSource._(onRenewed, onWake, registerWait);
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
    // An answer (an endpoint, or the distributor's refusal) ends the
    // registration; only silence asks again.
    for (var attempt = 1; attempt <= pushRegisterAttempts; attempt++) {
      final waiting = _waiting = Completer<PushTarget?>();
      await _up.register(unifiedPushInstance, const [], null, vapid);
      try {
        return await waiting.future.timeout(_registerWait);
      } on TimeoutException catch (e) {
        // The type only, as everywhere in the logs of the app.
        debugPrint('push registration: ${e.runtimeType}');
      }
    }
    return null;
  }

  @override
  Future<void> unregister(PushChannel channel) async {
    if (channel == PushChannel.unifiedPush) {
      await _up.unregister(unifiedPushInstance);
    }
  }
}

/// Android: UnifiedPush, and FCM when this build has it. The offer joins
/// both; each channel registers and unregisters on its own source.
class AndroidPushSource implements PushSource {
  AndroidPushSource(this.unifiedPush, this.fcm);

  final PushSource unifiedPush;
  final FcmSource fcm;

  @override
  Future<PushOffer> offer() async {
    final up = await unifiedPush.offer();
    return PushOffer(
      ios: false,
      distributors: up.distributors,
      distributor: up.distributor,
      fcmAvailable: await fcm.available(),
    );
  }

  @override
  Future<PushTarget?> register(
    PushChannel channel, {
    String? distributor,
    String? vapid,
  }) => channel == PushChannel.fcm
      ? fcm.register(channel)
      : unifiedPush.register(channel, distributor: distributor, vapid: vapid);

  @override
  Future<void> unregister(PushChannel channel) => channel == PushChannel.fcm
      ? fcm.unregister(channel)
      : unifiedPush.unregister(channel);
}

/// The channel of the `play` build's Android code
/// (`android/app/src/play/.../PushFlavor.kt`). The `foss` build has no
/// handler for it: every call then fails with [MissingPluginException],
/// which means "no FCM here".
const fcmChannel = MethodChannel('app.housecairn.mobile/fcm');

/// FCM, the fallback of a phone without a UnifiedPush distributor, in the
/// `play` build only (docs/adr/0019). The `foss` build has no code of
/// Google: [available] answers false there.
class FcmSource implements PushSource {
  FcmSource({
    required void Function(PushTarget target) onRenewed,
    required Future<bool> Function() onWake,
  }) {
    fcmChannel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'token':
          final token = call.arguments;
          if (token is String && token.isNotEmpty) onRenewed(FcmTarget(token));
          return null;
        case 'wake':
          try {
            return await onWake();
          } on Object catch (e) {
            debugPrint('wake-up: ${e.runtimeType}');
            return false;
          }
      }
      return null;
    });
  }

  /// Whether this build has FCM, a Firebase project and Play services.
  Future<bool> available() async {
    try {
      return await fcmChannel.invokeMethod<bool>('available') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<PushOffer> offer() async =>
      PushOffer(ios: false, fcmAvailable: await available());

  @override
  Future<PushTarget?> register(
    PushChannel channel, {
    String? distributor,
    String? vapid,
  }) async {
    if (channel != PushChannel.fcm) return null;
    try {
      final token = await fcmChannel
          .invokeMethod<String>('token')
          .timeout(pushRegisterWait, onTimeout: () => null);
      return token == null || token.isEmpty ? null : FcmTarget(token);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> unregister(PushChannel channel) async {
    if (channel != PushChannel.fcm) return;
    try {
      await fcmChannel.invokeMethod<void>('deleteToken');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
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
