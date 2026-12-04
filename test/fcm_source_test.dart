// SPDX-License-Identifier: AGPL-3.0-only

// FCM in the Android builds (docs/adr/0019): the `foss` build has no handler
// on the channel and offers no FCM; the `play` build answers on it.

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/sync/push/push_wake.dart';
import 'package:housecairn_mobile/sync/push/system_push.dart';

class _Up extends NoPushSource {
  _Up(this.distributors);

  final List<String> distributors;
  final registered = <PushChannel>[];

  @override
  Future<PushOffer> offer() async =>
      PushOffer(ios: false, distributors: distributors);

  @override
  Future<PushTarget?> register(
    PushChannel channel, {
    String? distributor,
    String? vapid,
  }) async {
    registered.add(channel);
    return const UnifiedPushTarget(
      'https://push.example.com/up',
      p256dh: 'k',
      auth: 'a',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(fcmChannel, null));

  FcmSource source({List<PushTarget>? renewed, List<int>? wakes}) => FcmSource(
    onRenewed: (t) => renewed?.add(t),
    onWake: () async {
      wakes?.add(1);
      return true;
    },
  );

  test('the foss build: no handler, no FCM, no token, no failure', () async {
    final fcm = source();
    expect(await fcm.available(), isFalse);
    expect(await fcm.register(PushChannel.fcm), isNull);
    await fcm.unregister(PushChannel.fcm);
    final android = AndroidPushSource(_Up(const []), fcm);
    final offer = await android.offer();
    expect(offer.fcmAvailable, isFalse);
    expect(
      choosePushChannel(
        offer,
        const RelayPush(fcm: true, apns: true, unifiedPush: true, vapid: 'v'),
      ),
      PushChannel.none,
    );
  });

  test('the play build: FCM when no distributor, UnifiedPush first', () async {
    final calls = <String>[];
    messenger.setMockMethodCallHandler(fcmChannel, (call) async {
      calls.add(call.method);
      return switch (call.method) {
        'available' => true,
        'token' => 'fcm-token',
        _ => null,
      };
    });
    final fcm = source();
    const relay = RelayPush(
      fcm: true,
      apns: false,
      unifiedPush: true,
      vapid: 'v',
    );

    final alone = AndroidPushSource(_Up(const []), fcm);
    expect(choosePushChannel(await alone.offer(), relay), PushChannel.fcm);
    final target = await alone.register(PushChannel.fcm);
    expect(target, isA<FcmTarget>());
    expect((target! as FcmTarget).token, 'fcm-token');
    await alone.unregister(PushChannel.fcm);
    expect(calls, ['available', 'token', 'deleteToken']);

    final up = _Up(const ['io.heckel.ntfy']);
    final withDistributor = AndroidPushSource(up, fcm);
    expect(
      choosePushChannel(await withDistributor.offer(), relay),
      PushChannel.unifiedPush,
    );
    await withDistributor.register(
      PushChannel.unifiedPush,
      distributor: 'io.heckel.ntfy',
    );
    expect(up.registered, [PushChannel.unifiedPush]);
  });

  test('a token and a wake-up from the play build reach the app', () async {
    final renewed = <PushTarget>[];
    final wakes = <int>[];
    source(renewed: renewed, wakes: wakes);
    const codec = StandardMethodCodec();
    Future<void> send(String method, [Object? arguments]) =>
        messenger.handlePlatformMessage(
          fcmChannel.name,
          codec.encodeMethodCall(MethodCall(method, arguments)),
          (_) {},
        );
    await send('token', 'new-token');
    await send('wake');
    expect(renewed.single, isA<FcmTarget>());
    expect((renewed.single as FcmTarget).token, 'new-token');
    expect(wakes, [1]);
  });
}
