// SPDX-License-Identifier: AGPL-3.0-only

// The UnifiedPush registration (docs/adr/0019): one request to the
// distributor, a second one when it says nothing, none after an answer.

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/sync/push/push_wake.dart';
import 'package:housecairn_mobile/sync/push/system_push.dart';
import 'package:unifiedpush_platform_interface/data/failed_reason.dart';
import 'package:unifiedpush_platform_interface/data/public_key_set.dart';
import 'package:unifiedpush_platform_interface/data/push_endpoint.dart';
import 'package:unifiedpush_platform_interface/data/push_message.dart';
import 'package:unifiedpush_platform_interface/unifiedpush_platform_interface.dart';

/// A distributor that answers the n-th request (1-based) in [answerAt], by
/// an endpoint, or by a refusal when [refuse]; the other requests are lost.
class _Distributor extends UnifiedPushPlatform {
  _Distributor({this.answerAt = const {}, this.refuse = false});

  final Set<int> answerAt;
  final bool refuse;
  int requests = 0;
  String? saved;
  void Function(PushEndpoint endpoint, String instance)? _onNewEndpoint;
  void Function(FailedReason reason, String instance)? _onFailed;

  @override
  Future<void> initializeCallback({
    void Function(PushEndpoint endpoint, String instance)? onNewEndpoint,
    void Function(FailedReason reason, String instance)? onRegistrationFailed,
    void Function(String instance)? onUnregistered,
    void Function(PushMessage message, String instance)? onMessage,
  }) async {
    _onNewEndpoint = onNewEndpoint;
    _onFailed = onRegistrationFailed;
  }

  @override
  Future<void> register(
    String instance,
    List<String> features,
    String? messageForDistributor,
    String? vapid,
  ) async {
    requests++;
    if (!answerAt.contains(requests)) return;
    // The answer comes after the call returns, as a broadcast does.
    Future<void>.delayed(const Duration(milliseconds: 5), () {
      if (refuse) {
        _onFailed?.call(FailedReason.internalError, instance);
      } else {
        _onNewEndpoint?.call(
          PushEndpoint('https://push.example.com/up', PublicKeySet('BA', 'YQ')),
          instance,
        );
      }
    });
  }

  @override
  Future<void> saveDistributor(String distributor) async => saved = distributor;

  @override
  Future<List<String>> getDistributors(List<String> features) async => [
    'org.example.distributor',
  ];

  @override
  Future<String?> getDistributor() async => saved;

  @override
  Future<void> initializeOnTempUnavailable(
    void Function(String instance)? onTempUnavailable,
  ) async {}

  @override
  void setLinuxOptions(LinuxOptions options) {}

  @override
  Future<bool> tryUseCurrentOrDefaultDistributor() async => true;

  @override
  Future<void> unregister(String instance) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(UnifiedPushSource, _Distributor)> source(_Distributor up) async {
    UnifiedPushPlatform.instance = up;
    final source = await UnifiedPushSource.initialize(
      onRenewed: (_) {},
      onWake: () async => true,
      registerWait: const Duration(milliseconds: 100),
    );
    return (source, up);
  }

  Future<PushTarget?> register(UnifiedPushSource source) => source.register(
    PushChannel.unifiedPush,
    distributor: 'org.example.distributor',
    vapid: 'v',
  );

  test('an answer to the first request ends the registration', () async {
    final (s, up) = await source(_Distributor(answerAt: {1}));
    final target = await register(s);
    expect(target, isA<UnifiedPushTarget>());
    expect(up.requests, 1);
    expect(up.saved, 'org.example.distributor');
  });

  test('a request lost on its way is asked again, once', () async {
    final (s, up) = await source(_Distributor(answerAt: {2}));
    final target = await register(s);
    expect(target, isA<UnifiedPushTarget>(), reason: 'the second one answers');
    expect(up.requests, 2);
  });

  test('a distributor that stays silent gets two requests, no more', () async {
    final (s, up) = await source(_Distributor());
    expect(await register(s), isNull);
    expect(up.requests, pushRegisterAttempts);
  });

  test('a refusal is final: no second request', () async {
    final (s, up) = await source(_Distributor(answerAt: {1}, refuse: true));
    expect(await register(s), isNull);
    expect(up.requests, 1);
  });

  test('another channel, or no distributor, asks nothing', () async {
    final (s, up) = await source(_Distributor(answerAt: {1}));
    expect(await s.register(PushChannel.fcm, distributor: 'x'), isNull);
    expect(await s.register(PushChannel.unifiedPush), isNull);
    expect(up.requests, 0);
  });
}
