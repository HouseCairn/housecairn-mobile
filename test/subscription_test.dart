// SPDX-License-Identifier: AGPL-3.0-only

// Lot 7: the subscription to Family sync, on the app's side
// (docs/adr/0006-subscription.md, docs/protocol.md section 3.5), against a
// fake store and the in-memory relay: the state the head reports and the
// notices it makes; the route of the purchase; a space the relay holds read
// only (402: nothing lost, the queue waits, reading goes on); the purchase,
// the restoring and the transactions finished only after the relay's 200; a
// database filled by a build without the subscription.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart'
    show InAppPurchasePlatform;
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/core/notifier.dart';
import 'package:housecairn_mobile/l10n/app_localizations_en.dart';
import 'package:housecairn_mobile/subscription/billing.dart';
import 'package:housecairn_mobile/subscription/in_app_billing.dart';
import 'package:housecairn_mobile/subscription/subscription.dart';
import 'package:housecairn_mobile/sync/crypto/wire.dart';
import 'package:housecairn_mobile/sync/family/entitlement.dart';
import 'package:housecairn_mobile/sync/family/family_space.dart';
import 'package:housecairn_mobile/sync/family/family_sync.dart';
import 'package:housecairn_mobile/sync/family/relay_transport.dart';
import 'package:housecairn_mobile/sync/family/space_relay.dart';
import 'package:housecairn_mobile/sync/server_http.dart';

import 'relay_transport_test.dart' show ScriptedRelay, address, error, json;
import 'support/family_fixture.dart';
import 'support/fake_store.dart';
import 'support/fixture.dart';
import 'support/memory_relay.dart';
import 'support/sync_fixture.dart';

/// The clock of the retries in the tests: keeps each wait asked for and
/// fires it only when the test says so (no real time passes).
class FakeClock {
  final waits = <Duration>[];
  final _timers = <_FakeTimer>[];

  Timer start(Duration wait, void Function() fire) {
    waits.add(wait);
    final timer = _FakeTimer(fire);
    _timers.add(timer);
    return timer;
  }

  /// Whether a wait is under way.
  bool get ticking => _timers.any((t) => t.isActive);

  /// The wait under way runs out.
  void fireNext() => _timers.firstWhere((t) => t.isActive).fire();
}

class _FakeTimer implements Timer {
  _FakeTimer(this._callback);

  final void Function() _callback;
  bool _active = true;

  void fire() {
    _active = false;
    _callback();
  }

  @override
  void cancel() => _active = false;

  @override
  bool get isActive => _active;

  @override
  int get tick => 0;
}

/// A notifier that keeps what is scheduled.
class RecordingNotifier implements Notifier {
  bool allowed = true;
  final scheduled = <int, ({String body, DateTime at})>{};

  @override
  Future<bool> permitted() async => allowed;

  @override
  Future<bool> requestPermission() async => allowed;

  @override
  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    required String channel,
    String? payload,
  }) async => scheduled[id] = (body: body, at: at);

  @override
  Future<void> cancel(int id) async => scheduled.remove(id);

  @override
  Future<void> cancelAll() async => scheduled.clear();

  @override
  Future<String?> launchPayload() async => null;

  @override
  Future<List<int>> pending() async => scheduled.keys.toList();
}

FamilySync serviceOf(Member m) =>
    FamilySync(m.phone.repo, m.transport, now: m.phone.clock.now);

Future<Member> founder(MemoryRelay relay, int seed) async {
  final a = await Member.open(seed);
  final (device, _) = await FamilyDevice.create(
    crypto,
    relay,
    id: a.id,
    keys: a.keys,
    now: now,
  );
  await a.attach(device);
  return a;
}

void main() {
  final day = DateTime.utc(2026, 12, 10, 12);

  group('the entitlement of the head', () {
    test('the object of the protocol, every state', () {
      final seen = Entitlement.fromJson({
        'required': true,
        'state': 'expired',
        'expires': '2026-12-01T10:00:00Z',
        'delete_after': '2026-12-31T10:00:00Z',
      });
      expect(seen.required, isTrue);
      expect(seen.state, EntitlementState.expired);
      expect(seen.expires, DateTime.utc(2026, 12, 1, 10));
      expect(seen.deleteAfter, DateTime.utc(2026, 12, 31, 10));
      expect(seen.readOnly, isTrue);
      expect(seen.paid, isFalse);
      for (final state in ['active', 'grace']) {
        final paid = Entitlement.fromJson({'required': true, 'state': state});
        expect(paid.paid, isTrue, reason: state);
        expect(paid.readOnly, isFalse, reason: state);
      }
      for (final state in ['expired', 'refunded', 'none']) {
        expect(
          Entitlement.fromJson({'required': true, 'state': state}).readOnly,
          isTrue,
          reason: state,
        );
      }
    });

    test('a relay that asks for nothing, or says nothing, is never read '
        'only: no screen of purchase', () {
      for (final json in <Object?>[
        null,
        'x',
        <String, Object?>{},
        {'required': false, 'state': 'none'},
        {'required': false, 'state': 'expired'},
      ]) {
        final seen = Entitlement.fromJson(json);
        expect(seen.required, isFalse, reason: '$json');
        expect(seen.readOnly, isFalse, reason: '$json');
        expect(seen.notice(day), EntitlementNotice.none, reason: '$json');
      }
    });

    test('a state this app does not know reads as read only, not as paid', () {
      final seen = Entitlement.fromJson({'required': true, 'state': 'paused'});
      expect(seen.state, EntitlementState.none);
      expect(seen.readOnly, isTrue);
    });

    test('the notices come at seven days and at one day before the '
        'deletion, whatever the state that led to read only', () {
      Entitlement ends(Duration left) => Entitlement(
        required: true,
        state: EntitlementState.expired,
        deleteAfter: day.add(left),
      );
      expect(
        ends(const Duration(days: 30)).notice(day),
        EntitlementNotice.readOnly,
      );
      expect(
        ends(const Duration(days: 8)).notice(day),
        EntitlementNotice.readOnly,
      );
      expect(
        ends(const Duration(days: 7)).notice(day),
        EntitlementNotice.sevenDays,
      );
      expect(
        ends(const Duration(days: 2)).notice(day),
        EntitlementNotice.sevenDays,
      );
      expect(
        ends(const Duration(days: 1)).notice(day),
        EntitlementNotice.oneDay,
      );
      expect(
        ends(const Duration(hours: 3)).notice(day),
        EntitlementNotice.oneDay,
      );
      expect(ends(const Duration(days: 30)).daysLeft(day), 30);
      expect(ends(const Duration(hours: 3)).daysLeft(day), 1);
      expect(ends(const Duration(days: -1)).daysLeft(day), 0);
      // Paid: nothing to tell, even with a date.
      final paid = Entitlement(
        required: true,
        state: EntitlementState.active,
        deleteAfter: day.add(const Duration(days: 1)),
      );
      expect(paid.notice(day), EntitlementNotice.none);
      // No date (a space never paid for, before its first delay).
      expect(
        const Entitlement(
          required: true,
          state: EntitlementState.none,
        ).notice(day),
        EntitlementNotice.readOnly,
      );
    });

    test('kept as text and read back the same', () {
      final seen = Entitlement(
        required: true,
        state: EntitlementState.refunded,
        expires: DateTime.utc(2026, 12, 1),
        deleteAfter: DateTime.utc(2026, 12, 31),
      );
      expect(Entitlement.fromJson(jsonDecode(jsonEncode(seen.toJson()))), seen);
    });

    test('the head carries it; a head without one asks for nothing', () {
      final base = {
        'pos': 1,
        'log': 1,
        'epoch': 1,
        'snapshot_covers': 0,
        'oldest_pos': 0,
        'usage': {'bytes': 1, 'limit': 2},
      };
      final with_ = RelayHead.fromJson({
        ...base,
        'entitlement': {'required': true, 'state': 'grace'},
      });
      expect(with_.entitlement.state, EntitlementState.grace);
      expect(RelayHead.fromJson(base).entitlement, Entitlement.notRequired);
    });
  });

  group('the route of the purchase (docs/protocol.md section 3.5)', () {
    final space = Uint8List.fromList(List.filled(16, 7));
    final keys = newKeys();
    final device = Uint8List.fromList(List.filled(16, 3));
    late ScriptedRelay relay;
    late RelayTransport client;

    setUp(() {
      relay = ScriptedRelay();
      client = RelayTransport(
        crypto,
        relay,
        address('https://relay.example.com'),
        device: device,
        signSecretKey: keys.sign.secretKey,
        now: () => DateTime.utc(2026, 12, 1, 10),
      );
    });

    test(
      'Apple: the signed transaction, nothing else; the answer is read',
      () async {
        relay.replies.add(
          (m, u) =>
              json(200, {'state': 'active', 'expires': '2027-01-10T10:00:00Z'}),
        );
        final answer = await client.sendEntitlement(
          space,
          const AppleProof('a.b.c'),
        );
        expect(answer.state, EntitlementState.active);
        expect(answer.expires, DateTime.utc(2027, 1, 10, 10));
        expect(relay.sent.last.method, 'POST');
        expect(
          relay.sent.last.url.path,
          '/v1/spaces/${b64(space)}/entitlement',
        );
        expect(jsonDecode(relay.bodies.last), {
          'store': 'apple',
          'jws': 'a.b.c',
        });
      },
    );

    test('Google: the product and the token, nothing else', () async {
      relay.replies.add(
        (m, u) => json(200, {'state': 'grace', 'expires': null}),
      );
      await client.sendEntitlement(
        space,
        const GoogleProof(product: 'familysync', token: 'tok'),
      );
      expect(jsonDecode(relay.bodies.last), {
        'store': 'google',
        'product': 'familysync',
        'token': 'tok',
      });
    });

    test('400 is a purchase the relay refuses, 409 one that belongs to '
        'another space; neither is a failure of the app', () async {
      relay.replies.addAll([
        (m, u) => error(400, 'bad_request'),
        (m, u) => error(409, 'conflict'),
      ]);
      await expectLater(
        client.sendEntitlement(space, const AppleProof('a.b.c')),
        throwsA(
          isA<RelayRefused>().having((e) => e.code, 'code', 'bad_request'),
        ),
      );
      await expectLater(
        client.sendEntitlement(space, const AppleProof('a.b.c')),
        throwsA(isA<RelayRefused>().having((e) => e.code, 'code', 'conflict')),
      );
    });

    test('an answer with no state of a purchase is not taken', () async {
      relay.replies.add((m, u) => json(200, {'state': 'none'}));
      await expectLater(
        client.sendEntitlement(space, const AppleProof('a.b.c')),
        throwsA(
          isA<RelayRefused>().having((e) => e.code, 'code', 'bad_answer'),
        ),
      );
    });

    test('402 on a send is a typed error', () async {
      relay.replies.add((m, u) => error(402, 'payment_required'));
      await expectLater(
        client.putSnapshot(space, Uint8List(3)),
        throwsA(isA<RelayPaymentRequired>()),
      );
    });
  });

  group('a space the relay holds read only (402)', () {
    test('what the phone sends waits in the queue, what it reads goes on, '
        'and it goes out unchanged once the space is paid', () async {
      final relay = MemoryRelay(crypto, now: () => testNow);
      final a = await founder(relay, 801);
      final homes = await TwoHomes.create(a.phone.repo);
      await serviceOf(a).syncNow();
      final b = await Member.open(802);
      await invite(relay, a, b);
      await serviceOf(b).syncNow();

      // The relay now asks for payment and the space is not paid.
      relay.entitlement = Entitlement(
        required: true,
        state: EntitlementState.expired,
        deleteAfter: testNow.add(const Duration(days: 30)),
      );
      // A changes something; B had changed something before the end.
      await a.phone.repo.createRoom(homes.main, name: 'Attic');
      final readOnly = await serviceOf(a).syncNow();
      expect(readOnly.paymentRequired, isTrue);
      expect(readOnly.entitlement!.state, EntitlementState.expired);
      expect(readOnly.snapshotSent, isFalse);
      // Nothing was lost: the change is still in the queue, nothing is set
      // aside as refused, no photo failed.
      expect(await a.phone.repo.outgoing(), isNotEmpty);
      expect(await a.phone.repo.refusedChanges(), isEmpty);
      // Reading still works (the 402 did not stop the pull): B's round gets
      // what was sent before and finds nothing new.
      final read = await serviceOf(b).syncNow();
      expect(read.report!.received, 0);

      // Again and again, still held, still no error.
      final again = await serviceOf(a).syncNow();
      expect(again.paymentRequired, isTrue);
      expect(await a.phone.repo.outgoing(), isNotEmpty);

      // The space is paid: the same change goes, B gets it.
      relay.entitlement = Entitlement(
        required: true,
        state: EntitlementState.active,
        expires: testNow.add(const Duration(days: 30)),
      );
      final paid = await serviceOf(a).syncNow();
      expect(paid.paymentRequired, isFalse);
      expect(await a.phone.repo.outgoing(), isEmpty);
      await serviceOf(b).syncNow();
      expect(await dumpOf(b.phone.repo), await dumpOf(a.phone.repo));
    });

    test('a relay that asks for no payment answers as before', () async {
      final relay = MemoryRelay(crypto, now: () => testNow);
      final a = await founder(relay, 804);
      await TwoHomes.create(a.phone.repo);
      final result = await serviceOf(a).syncNow();
      expect(result.paymentRequired, isFalse);
      expect(result.entitlement, Entitlement.notRequired);
      expect(await a.phone.repo.outgoing(), isEmpty);
    });
  });

  group('the purchase, the restoring, the notices', () {
    late MemoryRelay relay;
    late Member a;
    late FakeStore store;
    late RecordingNotifier notifier;
    late DateTime clock;
    var rounds = 0;

    SubscriptionController make({
      StoreBilling? billing,
      bool inFamily = true,
      Duration settle = const Duration(milliseconds: 150),
      FakeClock? retries,
    }) => SubscriptionController(
      repository: a.phone.repo,
      billing: billing ?? store,
      notifier: notifier,
      words: () => AppLocalizationsEn(),
      now: () => clock,
      settle: settle,
      clock: retries?.start ?? Timer.new,
      syncNow: () async => rounds++,
      target: () async => inFamily
          ? (space: a.family.space, relay: relay as EntitlementRelay)
          : null,
    );

    setUp(() async {
      relay = MemoryRelay(crypto, now: () => testNow);
      a = await founder(relay, 811);
      store = FakeStore();
      notifier = RecordingNotifier();
      clock = day;
      rounds = 0;
      relay.entitlement = const Entitlement(
        required: true,
        state: EntitlementState.none,
      );
    });

    tearDown(() => store.close());

    SubscriptionOffer monthly() => store.listed.first;

    Future<void> settled() async {
      for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
    }

    test('buying: the proof goes to the relay, the transaction is finished '
        'only after its 200, the state is shown, the queue is sent', () async {
      final sub = make();
      var relayHadItFirst = false;
      store.beforeComplete = () =>
          relayHadItFirst = relay.calls.contains('entitlement');
      await sub.load();
      await sub.buy(monthly());
      await settled();
      expect(store.calls, containsAllInOrder(['buy:${monthly().id}']));
      // The relay's call comes before the store is told it is done.
      expect(relay.calls, contains('entitlement'));
      expect(relayHadItFirst, isTrue);
      expect(store.completed, hasLength(1));
      expect(sub.entitlement!.state, EntitlementState.active);
      expect(sub.entitlement!.required, isTrue);
      expect(sub.message, SubscriptionMessage.subscribed);
      expect(sub.busy, isFalse);
      expect(rounds, 1);
      // Kept for the next opening.
      expect(
        (await a.phone.repo.entitlementSeen())!.state,
        EntitlementState.active,
      );
    });

    test(
      'the transaction is not finished while the relay has not said 200',
      () async {
        final sub = make();
        await sub.load();
        // The relay is out of reach.
        relay.entitlementAnswers.add(const RelayRefused('unavailable'));
        await sub.buy(monthly());
        await settled();
        expect(store.completed, isEmpty);
        expect(sub.message, SubscriptionMessage.offline);
        expect(sub.entitlement?.paid ?? false, isFalse);
        expect(sub.busy, isFalse);
      },
    );

    test(
      'and an unreachable relay (no answer at all) leaves it unfinished too',
      () async {
        final sub = make();
        await sub.load();
        relay.entitlementAnswers.add(
          const ServerHttpException(ServerHttpFailure.unreachable),
        );
        // A scripted answer that is not a refusal is thrown as it is.
        await sub.buy(monthly());
        await settled();
        expect(store.completed, isEmpty);
        expect(sub.message, SubscriptionMessage.offline);
      },
    );

    test('taken up again at the next opening: what the store left '
        'unfinished goes to the relay, then is finished', () async {
      store.unfinished = [FakeStore.apple('left-over')];
      final sub = make();
      await sub.load();
      await settled();
      expect(store.calls, contains('resume'));
      expect(store.completed, hasLength(1));
      expect(sub.entitlement!.paid, isTrue);
    });

    test('a space already paid does not ask the store to resume', () async {
      await a.phone.repo.setEntitlementSeen(
        Entitlement(required: true, state: EntitlementState.active),
      );
      final sub = make();
      await sub.load();
      expect(store.calls, isNot(contains('resume')));
    });

    test(
      'a purchase taken up at the opening and refused again is said (the '
      'offers are hidden, the person must know why), and not finished',
      () async {
        store.unfinished = [FakeStore.apple('bad')];
        final sub = make();
        await sub.load();
        await settled();
        expect(sub.message, SubscriptionMessage.rejected);
        expect(sub.unsettled, isTrue);
        expect(store.completed, isEmpty);
      },
    );

    test(
      'a purchase taken up at the opening and refused by a code this app does '
      'not know is said, held, not finished, and not sent again by the clock',
      () async {
        store.unfinished = [FakeStore.apple('odd')];
        relay.entitlementAnswers.add(const RelayRefused('teapot'));
        final retries = FakeClock();
        final sub = make(retries: retries);
        addTearDown(sub.dispose);
        await sub.load();
        await settled();
        expect(sub.message, SubscriptionMessage.failed);
        expect(sub.unsettled, isTrue);
        expect(sub.activating, isFalse);
        expect(store.completed, isEmpty);
        expect(retries.ticking, isFalse);
        final calls = relay.calls.length;
        await sub.retryWaiting(foreground: true);
        expect(relay.calls, hasLength(calls));
      },
    );

    // A relay that restarts answers a page of its proxy, not its JSON: the
    // purchase waits and is sent again, it is not refused.
    for (final status in [500, 502, 504]) {
      test('$status without JSON: a purchase that waits, sent again by the '
          'clock, then activated', () async {
        final retries = FakeClock();
        final scripted = ScriptedRelay();
        final wire = RelayTransport(
          crypto,
          scripted,
          address('https://relay.example.com'),
          device: a.id,
          signSecretKey: a.keys.sign.secretKey,
          now: () => DateTime.utc(2026, 12, 1, 10),
        );
        final own = SubscriptionController(
          repository: a.phone.repo,
          billing: store,
          now: () => day,
          clock: retries.start,
          syncNow: () async {},
          target: () async => (space: a.family.space, relay: wire),
        );
        addTearDown(own.dispose);
        store.onBuy = (_) => [FakeStore.apple('mine')];
        scripted.replies.addAll([
          (_, _) =>
              ServerReply(status, Uint8List.fromList(utf8.encode('<html>'))),
          (_, _) =>
              json(200, {'state': 'active', 'expires': '2027-01-10T10:00:00Z'}),
        ]);
        await own.buy(monthly());
        await settled();
        expect(own.message, SubscriptionMessage.offline);
        expect(own.activating, isTrue);
        expect(own.unsettled, isTrue);
        expect(store.completed, isEmpty);
        expect(retries.ticking, isTrue);
        retries.fireNext();
        await settled();
        expect(own.message, SubscriptionMessage.subscribed);
        expect(own.activating, isFalse);
        expect(store.completed, hasLength(1));
        expect(retries.ticking, isFalse);
      });
    }

    test('cancelled: said, nothing sent, transaction cleared', () async {
      store.onBuy = (_) => [FakeStore.without(PurchaseState.canceled)];
      final sub = make();
      await sub.load();
      await sub.buy(monthly());
      await settled();
      expect(sub.message, SubscriptionMessage.canceled);
      expect(relay.calls, isNot(contains('entitlement')));
      expect(sub.busy, isFalse);
    });

    test(
      'pending (the store holds it): said, not finished, nothing sent',
      () async {
        store.onBuy = (_) => [FakeStore.without(PurchaseState.pending)];
        final sub = make();
        await sub.load();
        await sub.buy(monthly());
        await settled();
        expect(sub.message, SubscriptionMessage.pending);
        expect(store.completed, isEmpty);
        expect(relay.calls, isNot(contains('entitlement')));
        expect(sub.busy, isFalse);
      },
    );

    test('a failure of the store is said', () async {
      store.onBuy = (_) => [FakeStore.without(PurchaseState.error)];
      final sub = make();
      await sub.load();
      await sub.buy(monthly());
      await settled();
      expect(sub.message, SubscriptionMessage.failed);
    });

    test(
      '400: the relay does not accept the purchase; it is not finished',
      () async {
        store.onBuy = (_) => [FakeStore.apple('bad')];
        final sub = make();
        await sub.load();
        await sub.buy(monthly());
        await settled();
        expect(sub.message, SubscriptionMessage.rejected);
        expect(store.completed, isEmpty);
        expect(sub.entitlement?.paid ?? false, isFalse);
      },
    );

    test('409: a purchase attached to another space is said clearly, and '
        'nothing of this space is changed', () async {
      relay.proofSpaces['apple:header.other.signature'] = 'another-space';
      store.onBuy = (_) => [FakeStore.apple('other')];
      final sub = make();
      await sub.load();
      await sub.buy(monthly());
      await settled();
      expect(sub.message, SubscriptionMessage.conflict);
      expect(store.completed, isEmpty);
      expect(relay.entitlement.state, EntitlementState.none);
      // The app still works: it can buy something else.
      store.onBuy = (_) => [FakeStore.apple('mine')];
      await sub.buy(monthly());
      await settled();
      expect(sub.message, SubscriptionMessage.subscribed);
    });

    group('a purchase the relay did not activate yet', () {
      late FakeClock clock;
      late SubscriptionController sub;

      setUp(() async {
        clock = FakeClock();
        // A long wait for the store, so that a restoring is still busy when
        // a slow relay answers.
        sub = make(retries: clock, settle: const Duration(milliseconds: 600));
        await sub.load();
      });

      tearDown(() => sub.dispose());

      test('waits: said in simple words, offers hidden, sent again by the '
          'clock with growing waits, until it is activated', () async {
        // Unreachable, busy, rate limited: each leaves it waiting.
        relay.entitlementAnswers.addAll([
          const RelayRefused('unavailable'),
          const RelayRefused('unavailable'),
          const RelayRefused('unavailable'),
          const RelayRefused('unavailable'),
          const RelayRefused('unavailable'),
        ]);
        await sub.buy(monthly());
        await settled();
        expect(sub.message, SubscriptionMessage.offline);
        expect(sub.activating, isTrue);
        expect(sub.unsettled, isTrue);
        expect(store.completed, isEmpty);
        expect(clock.waits, [const Duration(seconds: 30)]);
        // Each wait that runs out sends it again; the next wait grows, then
        // stays at five minutes.
        for (var i = 0; i < 4; i++) {
          clock.fireNext();
          await settled();
          expect(sub.activating, isTrue);
        }
        expect(clock.waits, [
          const Duration(seconds: 30),
          const Duration(minutes: 1),
          const Duration(minutes: 2),
          const Duration(minutes: 5),
          const Duration(minutes: 5),
        ]);
        expect(relay.calls.where((c) => c == 'entitlement'), hasLength(5));
        // The relay answers: activated, finished at the store, no more waits.
        clock.fireNext();
        await settled();
        expect(sub.message, SubscriptionMessage.subscribed);
        expect(sub.activating, isFalse);
        expect(sub.unsettled, isFalse);
        expect(sub.entitlement!.paid, isTrue);
        expect(store.completed, hasLength(1));
        expect(clock.ticking, isFalse);
        expect(clock.waits, hasLength(5));
        expect(rounds, 1);
      });

      test('a limit of rate and a failed network wait the same way', () async {
        relay.entitlementAnswers.addAll([
          const RelayRateLimited(retryAfter: 30),
          const ServerHttpException(ServerHttpFailure.unreachable),
        ]);
        await sub.buy(monthly());
        await settled();
        expect(sub.message, SubscriptionMessage.offline);
        expect(sub.activating, isTrue);
        clock.fireNext();
        await settled();
        expect(sub.activating, isTrue);
        expect(sub.message, SubscriptionMessage.offline);
        expect(clock.waits, hasLength(2));
      });

      test('coming back to the front sends it at once, and starts the '
          'waits again', () async {
        relay.entitlementAnswers.addAll([
          const RelayRefused('unavailable'),
          const RelayRefused('unavailable'),
          const RelayRefused('unavailable'),
        ]);
        await sub.buy(monthly());
        await settled();
        clock.fireNext();
        await settled();
        expect(clock.waits.last, const Duration(minutes: 1));
        // Back to the front: now, not at the end of the wait; the waits
        // start from the first again.
        await sub.retryWaiting(foreground: true);
        expect(relay.calls.where((c) => c == 'entitlement'), hasLength(3));
        expect(clock.waits.last, const Duration(seconds: 30));
        // The relay answers at the next turn of the clock.
        clock.fireNext();
        await settled();
        expect(sub.message, SubscriptionMessage.subscribed);
        expect(clock.ticking, isFalse);
        // Nothing waits any more: coming back to the front sends nothing.
        final calls = relay.calls.length;
        await sub.retryWaiting(foreground: true);
        expect(relay.calls, hasLength(calls));
      });

      for (final code in ['forbidden', 'not_found', 'server_error']) {
        test('$code: a purchase that waits and is then refused is said, held '
            'and no longer sent again by the clock', () async {
          store.onBuy = (_) => [FakeStore.apple('mine')];
          relay.entitlementAnswers.addAll([
            const RelayRefused('unavailable'),
            RelayRefused(code),
          ]);
          await sub.buy(monthly());
          await settled();
          expect(sub.activating, isTrue);
          clock.fireNext();
          await settled();
          expect(
            sub.message,
            code == 'forbidden'
                ? SubscriptionMessage.rejected
                : SubscriptionMessage.failed,
          );
          expect(sub.activating, isFalse);
          expect(sub.unsettled, isTrue);
          expect(clock.ticking, isFalse);
          expect(store.completed, isEmpty);
          final calls = relay.calls.length;
          await sub.retryWaiting(foreground: true);
          expect(relay.calls, hasLength(calls));
        });
      }

      test('one sending at a time for one purchase: a restoring that meets '
          'the sending of the clock waits for it, and the transaction is '
          'finished once', () async {
        store.onBuy = (_) => [FakeStore.apple('mine')];
        store.restored = [
          FakeStore.apple('mine', state: PurchaseState.restored),
        ];
        relay.entitlementAnswers.add(const RelayRefused('unavailable'));
        await sub.buy(monthly());
        await settled();
        expect(sub.activating, isTrue);
        // The relay is slow: the sending of the clock is under way.
        relay.entitlementGate = Completer<void>();
        clock.fireNext();
        await settled();
        expect(relay.entitlementInFlight, 1);
        // The person taps Restore on the same purchase.
        final restoring = sub.restore();
        await settled();
        expect(relay.entitlementInFlight, 1);
        expect(relay.calls.where((c) => c == 'entitlement'), hasLength(2));
        expect(sub.busy, isTrue);
        relay.entitlementGate!.complete();
        await restoring;
        await settled();
        expect(relay.entitlementMostInFlight, 1);
        expect(relay.calls.where((c) => c == 'entitlement'), hasLength(2));
        expect(store.completed, hasLength(1));
        expect(sub.message, SubscriptionMessage.subscribed);
        expect(sub.busy, isFalse);
        expect(sub.activating, isFalse);
      });

      test('a sending of the clock that ends during a restoring leaves '
          'the restoring busy', () async {
        store.onBuy = (_) => [FakeStore.apple('mine')];
        relay.entitlementAnswers.add(const RelayRefused('unavailable'));
        await sub.buy(monthly());
        await settled();
        relay.entitlementGate = Completer<void>();
        clock.fireNext();
        await settled();
        // Nothing to restore: the restoring waits for the store to answer.
        final restoring = sub.restore();
        await settled();
        expect(sub.busy, isTrue);
        relay.entitlementGate!.complete();
        await settled();
        // The sending of the clock ended; the restoring did not.
        expect(sub.activating, isFalse);
        expect(sub.busy, isTrue);
        await restoring;
        expect(sub.busy, isFalse);
      });

      test('400: refused, said as such, offers stay hidden, and it is not '
          'sent again by the clock', () async {
        store.onBuy = (_) => [FakeStore.apple('bad')];
        await sub.buy(monthly());
        await settled();
        expect(sub.message, SubscriptionMessage.rejected);
        expect(sub.activating, isFalse);
        expect(sub.unsettled, isTrue);
        expect(store.completed, isEmpty);
        expect(clock.waits, isEmpty);
      });

      test('409: refused, said as such, offers stay hidden, and it is not '
          'sent again by the clock', () async {
        relay.proofSpaces['apple:header.other.signature'] = 'another-space';
        store.onBuy = (_) => [FakeStore.apple('other')];
        await sub.buy(monthly());
        await settled();
        expect(sub.message, SubscriptionMessage.conflict);
        expect(sub.unsettled, isTrue);
        expect(clock.waits, isEmpty);
      });

      test(
        'a purchase that waits and is then refused stops the clock',
        () async {
          store.onBuy = (_) => [FakeStore.apple('bad')];
          relay.entitlementAnswers.add(const RelayRefused('unavailable'));
          await sub.buy(monthly());
          await settled();
          expect(sub.message, SubscriptionMessage.offline);
          expect(clock.ticking, isTrue);
          clock.fireNext();
          await settled();
          expect(sub.message, SubscriptionMessage.rejected);
          expect(sub.activating, isFalse);
          expect(clock.ticking, isFalse);
        },
      );
    });

    test('left at an opening, a purchase that waits is said without a '
        'tap, and the clock starts', () async {
      store.unfinished = [FakeStore.apple('left-over')];
      relay.entitlementAnswers.add(const RelayRefused('unavailable'));
      final clock = FakeClock();
      final next = make(retries: clock);
      addTearDown(next.dispose);
      await next.load();
      await settled();
      expect(next.message, SubscriptionMessage.offline);
      expect(next.unsettled, isTrue);
      expect(clock.ticking, isTrue);
    });

    test('restoring: the purchase of the account is sent again, the relay '
        'takes the same one twice (idempotent)', () async {
      store.restored = [FakeStore.apple('mine', state: PurchaseState.restored)];
      final sub = make();
      await sub.load();
      await sub.restore();
      expect(sub.message, SubscriptionMessage.subscribed);
      expect(sub.entitlement!.paid, isTrue);
      expect(sub.busy, isFalse);
      // Again, on a new phone: the same proof, the same space, a 200.
      await sub.restore();
      expect(sub.message, SubscriptionMessage.subscribed);
      expect(relay.calls.where((c) => c == 'entitlement'), hasLength(2));
      expect(store.completed, hasLength(2));
    });

    test(
      'restoring with nothing to restore says so, and leaves the screen usable',
      () async {
        final sub = make();
        await sub.load();
        await sub.restore();
        expect(sub.message, SubscriptionMessage.nothingToRestore);
        expect(sub.busy, isFalse);
      },
    );

    test('Google: the purchase token goes with its product', () async {
      final play = FakeStore(kind: StoreKind.google);
      addTearDown(play.close);
      play.onBuy = (_) => [FakeStore.google('google-token')];
      final sub = make(billing: play);
      await sub.load();
      await sub.buy(monthly());
      await settled();
      expect(relay.proofSpaces.keys, contains('google:google-token'));
      expect(sub.entitlement!.paid, isTrue);
    });

    test('no family on this phone: the purchase waits at the store', () async {
      final sub = make(inFamily: false);
      await sub.load();
      await sub.buy(monthly());
      await settled();
      expect(sub.message, SubscriptionMessage.needsFamily);
      expect(store.completed, isEmpty);
    });

    test('a store that refuses to finish after the 200 leaves the state '
        'shown: the relay takes the same purchase again next time', () async {
      store.failComplete = true;
      final sub = make();
      await sub.load();
      await sub.buy(monthly());
      await settled();
      expect(sub.entitlement!.paid, isTrue);
      expect(sub.message, SubscriptionMessage.subscribed);
    });

    test('a build without a store shows the state and buys nothing', () async {
      final sub = SubscriptionController(
        repository: a.phone.repo,
        notifier: notifier,
        now: () => clock,
        syncNow: () async {},
        target: () async => null,
      );
      expect(sub.canBuy, isFalse);
      await sub.load();
      await sub.note(
        const Entitlement(required: true, state: EntitlementState.expired),
      );
      expect(sub.asked, isTrue);
      await sub.buy(monthly());
      expect(sub.busy, isFalse);
    });

    test('the offers are the store\'s words: price, period, trial', () async {
      final sub = make();
      await sub.loadOffers();
      expect(sub.storeAvailable, isTrue);
      expect(sub.offers.map((o) => o.price), ['0,99 €', '9,99 €']);
      expect(sub.offers.first.monthly, isTrue);
      expect(sub.offers.last.yearly, isTrue);
      expect(sub.offers.first.trial, const StorePeriod(14, PeriodUnit.day));
      store.isAvailable = false;
      await sub.loadOffers();
      expect(sub.storeAvailable, isFalse);
      expect(sub.offers, isEmpty);
    });

    test('active, then expired, then the days before the deletion: the '
        'state, the banner\'s notice and the two notifications follow, '
        'and a renewal cancels them', () async {
      final sub = make();
      await sub.load();
      FamilySyncResult round(Entitlement e) => FamilySyncResult(entitlement: e);

      await sub.noteRound(
        round(
          Entitlement(
            required: true,
            state: EntitlementState.active,
            expires: day.add(const Duration(days: 20)),
          ),
        ),
      );
      expect(sub.notice, EntitlementNotice.none);
      expect(notifier.scheduled, isEmpty);

      // Ended: read only, deletion 30 days after.
      final end = day.add(const Duration(days: 30));
      await sub.noteRound(
        round(
          Entitlement(
            required: true,
            state: EntitlementState.expired,
            expires: day,
            deleteAfter: end,
          ),
        ),
      );
      expect(sub.notice, EntitlementNotice.readOnly);
      expect(
        notifier.scheduled.keys,
        unorderedEquals([
          SubscriptionController.sevenDaysId,
          SubscriptionController.oneDayId,
        ]),
      );
      expect(
        notifier.scheduled[SubscriptionController.sevenDaysId]!.at.toUtc(),
        end.subtract(const Duration(days: 7)),
      );
      expect(
        notifier.scheduled[SubscriptionController.oneDayId]!.at.toUtc(),
        end.subtract(const Duration(days: 1)),
      );

      // Seven days left: the banner says so; only the one-day notice is
      // still ahead.
      clock = end.subtract(const Duration(days: 6));
      await sub.rescheduleNotices();
      expect(sub.notice, EntitlementNotice.sevenDays);
      expect(notifier.scheduled.keys, [SubscriptionController.oneDayId]);

      clock = end.subtract(const Duration(hours: 20));
      await sub.rescheduleNotices();
      expect(sub.notice, EntitlementNotice.oneDay);
      expect(notifier.scheduled, isEmpty);

      // Renewed at the store: paid again, nothing left to tell.
      clock = day;
      await sub.noteRound(
        round(
          Entitlement(
            required: true,
            state: EntitlementState.active,
            expires: day.add(const Duration(days: 30)),
          ),
        ),
      );
      expect(sub.notice, EntitlementNotice.none);
      expect(notifier.scheduled, isEmpty);
    });

    test('no notification without the permission; the banner stays', () async {
      notifier.allowed = false;
      final sub = make();
      await sub.load();
      await sub.note(
        Entitlement(
          required: true,
          state: EntitlementState.expired,
          deleteAfter: day.add(const Duration(days: 30)),
        ),
      );
      expect(notifier.scheduled, isEmpty);
      expect(sub.notice, EntitlementNotice.readOnly);
    });

    test('leaving the family forgets the state and the notices', () async {
      final sub = make();
      await sub.load();
      await sub.note(
        Entitlement(
          required: true,
          state: EntitlementState.expired,
          deleteAfter: day.add(const Duration(days: 30)),
        ),
      );
      expect(notifier.scheduled, isNotEmpty);
      await a.phone.repo.forgetFamily();
      await sub.forget();
      expect(sub.entitlement, isNull);
      expect(sub.asked, isFalse);
      expect(notifier.scheduled, isEmpty);
      expect(await a.phone.repo.entitlementSeen(), isNull);
    });
  });

  group('a database filled by a build without the subscription', () {
    test('opens with nothing seen, the family and its data untouched, and '
        'a relay that says nothing asks for nothing', () async {
      final relay = MemoryRelay(crypto, now: () => testNow);
      final a = await founder(relay, 821);
      final homes = await TwoHomes.create(a.phone.repo);
      await a.phone.repo.createRoom(homes.main, name: 'Kitchen');
      await serviceOf(a).syncNow();
      final before = await dumpOf(a.phone.repo);

      // What an older build left: no key of the subscription.
      expect(await a.phone.repo.entitlementSeen(), isNull);

      final sub = SubscriptionController(
        repository: a.phone.repo,
        now: () => day,
        syncNow: () async {},
        target: () async => null,
      );
      await sub.load();
      expect(sub.entitlement, isNull);
      expect(sub.asked, isFalse);
      expect(sub.notice, EntitlementNotice.none);

      // The first round of the new build: the relay says nothing of a
      // subscription (an older relay, or a self-hosted one).
      final result = await serviceOf(a).syncNow();
      await sub.noteRound(result);
      expect(sub.asked, isFalse);
      expect(await dumpOf(a.phone.repo), before);

      // The update added no table and no column: the schema is the one the
      // build before it had (the subscription lives in `local_settings`).
      final steps =
          Directory('drift_schemas/housecairn')
              .listSync()
              .map((f) => f.path.split('/').last)
              .where((n) => n.startsWith('drift_schema_v'))
              .map((n) => int.parse(n.replaceAll(RegExp(r'[^0-9]'), '')))
              .toList()
            ..sort();
      expect(a.phone.repo.db.schemaVersion, steps.last);
    });

    test('a text this build cannot read is no state', () async {
      final relay = MemoryRelay(crypto, now: () => testNow);
      final a = await founder(relay, 822);
      await a.phone.repo.db.customStatement(
        'INSERT OR REPLACE INTO local_settings(key, value) '
        "VALUES ('family_entitlement', 'not json')",
      );
      expect(await a.phone.repo.entitlementSeen(), isNull);
    });
  });

  group('no name for the person\'s account (ADR 0006)', () {
    test('the purchase param of the store carries none: no '
        'appAccountToken (Apple), no obfuscatedAccountId (Google)', () async {
      // A platform of neither store, so that the package registers none of
      // its own; ours stands under it.
      debugDefaultTargetPlatformOverride = TargetPlatform.fuchsia;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final platform = _RecordingPlatform();
      InAppPurchasePlatform.instance = platform;
      final billing = InAppBilling(
        store: InAppPurchase.instance,
        platform: TargetPlatform.iOS,
      );
      final details = ProductDetails(
        id: FamilySyncProducts.appleMonthly,
        title: 't',
        description: 'd',
        price: '0,99 €',
        rawPrice: 0.99,
        currencyCode: 'EUR',
      );
      await billing.buy(
        SubscriptionOffer(
          id: details.id,
          store: StoreKind.apple,
          period: const StorePeriod(1, PeriodUnit.month),
          price: details.price,
          handle: details,
        ),
      );
      expect(platform.params, hasLength(1));
      expect(platform.params.single.applicationUserName, isNull);
      expect(InAppBilling.purchaseParamOf(details).applicationUserName, isNull);
    });

    test('and nothing in the code of the subscription sets one', () {
      final forbidden = RegExp(
        r'appAccountToken|obfuscatedAccountId|obfuscatedProfileId|applicationUserName\s*:',
      );
      for (final path in [
        'lib/subscription/billing.dart',
        'lib/subscription/in_app_billing.dart',
        'lib/subscription/subscription.dart',
        'lib/sync/family/entitlement.dart',
      ]) {
        for (final line in File(path).readAsLinesSync()) {
          final code = line.split('//').first;
          expect(forbidden.hasMatch(code), isFalse, reason: '$path: $line');
        }
      }
    });

    test('the proof sent says the store, the transaction and nothing about '
        'the person or the space', () {
      expect(const AppleProof('a.b.c').toJson().keys, ['store', 'jws']);
      expect(
        const GoogleProof(product: 'familysync', token: 't').toJson().keys,
        ['store', 'product', 'token'],
      );
    });
  });

  group('the products of the contract', () {
    test('the identifiers are written as the maintainer creates them', () {
      expect(FamilySyncProducts.apple, {
        'app.housecairn.mobile.familysync.monthly',
        'app.housecairn.mobile.familysync.yearly',
      });
      expect(FamilySyncProducts.google, 'familysync');
      expect(FamilySyncProducts.googleMonthly, 'monthly');
      expect(FamilySyncProducts.googleYearly, 'yearly');
    });

    test('a period as a store writes it', () {
      expect(StorePeriod.parse('P1M'), const StorePeriod(1, PeriodUnit.month));
      expect(StorePeriod.parse('P1Y'), const StorePeriod(1, PeriodUnit.year));
      expect(StorePeriod.parse('P14D'), const StorePeriod(14, PeriodUnit.day));
      expect(
        StorePeriod.parse('P2W')!.normalized,
        const StorePeriod(14, PeriodUnit.day),
      );
      expect(StorePeriod.parse('P1Y6M'), isNull);
      expect(StorePeriod.parse('P0D'), isNull);
      expect(StorePeriod.parse(null), isNull);
    });

    test('no price, no duration and no trial in the code of the app', () {
      // The numbers of the maintainer's decision live in the stores and in
      // the docs, never in `lib/` (docs/adr/0006-subscription.md).
      final numbers = RegExp(r'0[.,]99|9[.,]99');
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        if (entity.path.contains('/l10n/')) continue;
        for (final line in entity.readAsLinesSync()) {
          final code = line.split('//').first;
          expect(
            numbers.hasMatch(code),
            isFalse,
            reason: '${entity.path}: $line',
          );
        }
      }
    });
  });
}

/// A platform of the store that keeps the params of the purchases.
class _RecordingPlatform extends InAppPurchasePlatform {
  final params = <PurchaseParam>[];

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => const Stream.empty();

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<ProductDetailsResponse> queryProductDetails(
    Set<String> identifiers,
  ) async =>
      ProductDetailsResponse(productDetails: const [], notFoundIDs: const []);

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    params.add(purchaseParam);
    return true;
  }

  @override
  Future<bool> buyConsumable({
    required PurchaseParam purchaseParam,
    bool autoConsume = true,
  }) async => true;

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {}

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {}

  @override
  Future<String> countryCode() async => 'FR';
}
