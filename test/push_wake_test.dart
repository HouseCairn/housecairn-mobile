// SPDX-License-Identifier: AGPL-3.0-only

// The wake-up push of the family sync (lot 6e4b, docs/adr/0019): the
// channel chosen (UnifiedPush first, FCM otherwise, APNs on iOS), one target
// per device replaced when it changes, removed when the phone leaves its
// family, and a wake-up that runs one round of the sync, with the lease and
// the guard of the background task.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/sync/background_sync.dart';
import 'package:housecairn_mobile/sync/crypto/wire.dart';
import 'package:housecairn_mobile/sync/family/family_space.dart';
import 'package:housecairn_mobile/sync/family/invitation.dart';
import 'package:housecairn_mobile/sync/family/relay_transport.dart';
import 'package:housecairn_mobile/sync/mode.dart';
import 'package:housecairn_mobile/sync/push/push_store.dart';
import 'package:housecairn_mobile/sync/push/push_wake.dart';
import 'package:housecairn_mobile/sync/server_address.dart';
import 'package:housecairn_mobile/ui/state.dart';

import 'support/family_fixture.dart';
import 'support/fixture.dart';
import 'support/memory_relay.dart';
import 'support/relay_clients.dart';
import 'support/server_fake.dart' show MemoryStore;

const address = 'https://relay.example.com';

ServerAddress get relayAddress => ServerAddress.parse(address).$1!;

/// A VAPID public key of the right form (87 characters of base64url).
final vapid = 'B${'A' * 86}';

const wakesAll = RelayPush(apns: true, fcm: true, unifiedPush: true);

RelayPush get relayWakes =>
    RelayPush(apns: true, fcm: true, unifiedPush: true, vapid: vapid);

/// A system with distributors installed: each registration gives an
/// endpoint of the distributor chosen.
class FakePushSource implements PushSource {
  FakePushSource({
    this.ios = false,
    List<String> distributors = const [],
    this.fcmAvailable = false,
  }) : distributors = [...distributors];

  final bool ios;
  List<String> distributors;
  String? saved;
  bool fcmAvailable;
  final registered = <(PushChannel, String?, String?)>[];
  final unregistered = <PushChannel>[];

  /// A new endpoint at each registration (a distributor that rotates it).
  bool rotate = false;
  int _n = 0;

  @override
  Future<PushOffer> offer() async => PushOffer(
    ios: ios,
    distributors: distributors,
    distributor: saved,
    fcmAvailable: fcmAvailable,
  );

  @override
  Future<PushTarget?> register(
    PushChannel channel, {
    String? distributor,
    String? vapid,
  }) async {
    registered.add((channel, distributor, vapid));
    if (rotate) _n++;
    return switch (channel) {
      PushChannel.unifiedPush => (() {
        saved = distributor;
        return UnifiedPushTarget(
          'https://push.example.net/$distributor/$_n',
          p256dh: 'B${'p' * 86}',
          auth: 'a' * 22,
        );
      })(),
      PushChannel.fcm => FcmTarget('fcm-token-${'f' * 20}'),
      PushChannel.apns => ApnsTarget('ab12' * 16, sandbox: true),
      PushChannel.none => null,
    };
  }

  @override
  Future<void> unregister(PushChannel channel) async =>
      unregistered.add(channel);
}

/// A relay that records what it was sent.
class RecordingPushRelay implements PushRelay {
  final calls = <String>[];
  PushTarget? target;

  @override
  Future<void> setPush(Uint8List space, PushTarget target) async {
    calls.add('set ${target.channel.wire}');
    this.target = target;
  }

  @override
  Future<void> clearPush(Uint8List space) async {
    calls.add('clear');
    target = null;
  }
}

/// [PushStore] in memory, whose entry token the test can change.
class MemoryPushStore implements PushStore {
  PushRecord? record;
  String entry = 'entry-1';

  @override
  Future<bool> holdsFamilyEntry(String e) async => e == entry;

  @override
  Future<PushRecord?> pushRecord() async => record;

  @override
  Future<bool> setPushRecord(PushRecord? r, {String? entry}) async {
    if (entry != null && entry != this.entry) return false;
    record = r;
    return true;
  }
}

void main() {
  group('the channel', () {
    test('Android: UnifiedPush when a distributor is installed and the relay '
        'wakes it, FCM otherwise, nothing without either', () {
      final relay = relayWakes;
      expect(
        choosePushChannel(
          const PushOffer(ios: false, distributors: ['org.example.up']),
          relay,
        ),
        PushChannel.unifiedPush,
      );
      expect(
        choosePushChannel(
          const PushOffer(
            ios: false,
            distributors: ['org.example.up'],
            fcmAvailable: true,
          ),
          relay,
        ),
        PushChannel.unifiedPush,
        reason: 'UnifiedPush first, even with Google present',
      );
      expect(
        choosePushChannel(
          const PushOffer(ios: false, fcmAvailable: true),
          relay,
        ),
        PushChannel.fcm,
      );
      expect(
        choosePushChannel(const PushOffer(ios: false), relay),
        PushChannel.none,
      );
      // A relay without a VAPID key cannot wake UnifiedPush.
      expect(
        choosePushChannel(
          const PushOffer(
            ios: false,
            distributors: ['org.example.up'],
            fcmAvailable: true,
          ),
          wakesAll,
        ),
        PushChannel.fcm,
      );
      expect(
        choosePushChannel(
          const PushOffer(ios: false, distributors: ['org.example.up']),
          const RelayPush(),
        ),
        PushChannel.none,
      );
    });

    test('iOS: APNs when the relay wakes it', () {
      expect(
        choosePushChannel(const PushOffer(ios: true), relayWakes),
        PushChannel.apns,
      );
      expect(
        choosePushChannel(const PushOffer(ios: true), const RelayPush()),
        PushChannel.none,
      );
    });

    test('the distributor: the one chosen while installed, else the first', () {
      expect(
        distributorToUse(
          const PushOffer(
            ios: false,
            distributors: ['a', 'b'],
            distributor: 'b',
          ),
        ),
        'b',
      );
      expect(
        distributorToUse(
          const PushOffer(ios: false, distributors: ['a'], distributor: 'gone'),
        ),
        'a',
      );
      expect(distributorToUse(const PushOffer(ios: false)), isNull);
    });

    test('GET /v1/info: unifiedpush and the VAPID key; a key of another '
        'form is not taken', () {
      final info = RelayInfo.fromJson({
        'protocols': [1],
        'push': {'apns': false, 'fcm': true, 'unifiedpush': true},
        'vapid': vapid,
      });
      expect(info.push.wakesUnifiedPush, isTrue);
      expect(info.push.fcm, isTrue);
      final bad = RelayInfo.fromJson({
        'push': {'unifiedpush': true},
        'vapid': 'not a key',
      });
      expect(bad.vapid, isNull);
      expect(bad.push.wakesUnifiedPush, isFalse);
    });

    test('the UnifiedPush target is a Web Push subscription, keys in '
        'base64url without padding', () {
      final p256dh = base64.encode(List.filled(65, 0xfb));
      final auth = base64.encode(List.filled(16, 0xff));
      final target = UnifiedPushTarget(
        'https://push.example.net/up/x',
        p256dh: unpaddedB64Url(p256dh),
        auth: unpaddedB64Url(auth),
      );
      final json = target.toJson();
      expect(json['platform'], 'unifiedpush');
      expect(json['endpoint'], 'https://push.example.net/up/x');
      final keys = json['keys']! as Map;
      expect(keys['p256dh'], isNot(contains('=')));
      expect(keys['p256dh'], isNot(contains('+')));
      expect(b64UrlLength(keys['p256dh'] as String), 65);
      expect(b64UrlLength(keys['auth'] as String), 16);
      expect('$target', isNot(contains('push.example.net')));
    });
  });

  group('the registration', () {
    final space = Uint8List(16);

    test('registered once; the same target at the next opening is not sent '
        'again', () async {
      final source = FakePushSource(distributors: ['org.example.up']);
      final relay = RecordingPushRelay();
      final store = MemoryPushStore();
      final registrar = PushRegistrar(source, store);
      for (var i = 0; i < 2; i++) {
        expect(
          await registrar.refresh(
            space: space,
            relay: relay,
            relayPush: relayWakes,
            entry: 'entry-1',
          ),
          PushChannel.unifiedPush,
        );
      }
      expect(relay.calls, ['set unifiedpush']);
      // The connector asks for a registration at each start; the relay
      // gets the target once.
      expect(source.registered.map((r) => r.$3), [vapid, vapid]);
      expect(store.record!.distributor, 'org.example.up');
    });

    test('another distributor replaces the target, and the old one is '
        'unregistered', () async {
      final source = FakePushSource(distributors: ['org.a', 'org.b']);
      final relay = RecordingPushRelay();
      final store = MemoryPushStore();
      final registrar = PushRegistrar(source, store);
      Future<PushChannel> refresh({String? distributor}) => registrar.refresh(
        space: space,
        relay: relay,
        relayPush: relayWakes,
        entry: 'entry-1',
        distributor: distributor,
      );
      await refresh();
      expect(store.record!.distributor, 'org.a');
      await refresh(distributor: 'org.b');
      expect(source.unregistered, [PushChannel.unifiedPush]);
      expect(relay.calls, ['set unifiedpush', 'set unifiedpush']);
      expect((relay.target! as UnifiedPushTarget).endpoint, contains('org.b'));
      expect(store.record!.distributor, 'org.b');
    });

    test('the distributor removed: FCM when it is there, else the target is '
        'removed from the relay', () async {
      final source = FakePushSource(distributors: ['org.a']);
      final relay = RecordingPushRelay();
      final store = MemoryPushStore();
      final registrar = PushRegistrar(source, store);
      Future<PushChannel> refresh() => registrar.refresh(
        space: space,
        relay: relay,
        relayPush: relayWakes,
        entry: 'entry-1',
      );
      await refresh();
      source
        ..distributors = []
        ..saved = null
        ..fcmAvailable = true;
      expect(await refresh(), PushChannel.fcm);
      expect(relay.target, isA<FcmTarget>());
      source.fcmAvailable = false;
      expect(await refresh(), PushChannel.none);
      expect(relay.calls, ['set unifiedpush', 'set fcm', 'clear']);
      expect(store.record, isNull);
      expect(source.unregistered, [PushChannel.unifiedPush, PushChannel.fcm]);
    });

    test(
      'an endpoint the distributor rotates on its own is sent once',
      () async {
        final source = FakePushSource(distributors: ['org.a']);
        final relay = RecordingPushRelay();
        final store = MemoryPushStore();
        final registrar = PushRegistrar(source, store);
        await registrar.refresh(
          space: space,
          relay: relay,
          relayPush: relayWakes,
          entry: 'entry-1',
        );
        const renewed = UnifiedPushTarget(
          'https://push.example.net/new',
          p256dh: 'p',
          auth: 'a',
        );
        for (var i = 0; i < 2; i++) {
          await registrar.renewed(
            space: space,
            relay: relay,
            target: renewed,
            entry: 'entry-1',
          );
        }
        expect(relay.calls, ['set unifiedpush', 'set unifiedpush']);
        expect(store.record!.distributor, 'org.a');
      },
    );

    test('a phone that left its family in between sends nothing', () async {
      final source = FakePushSource(distributors: ['org.a']);
      final relay = RecordingPushRelay();
      final store = MemoryPushStore()..entry = 'entry-2';
      await expectLater(
        PushRegistrar(source, store).refresh(
          space: space,
          relay: relay,
          relayPush: relayWakes,
          entry: 'entry-1',
        ),
        throwsA(isA<PushAborted>()),
      );
      expect(relay.calls, isEmpty);
      expect(store.record, isNull);
    });
  });

  group('in the app', () {
    /// A phone that starts the family, with a home.
    Future<(AppState, FamilyDevice)> admin(MemoryRelay relay) async {
      final repository = await openRepository(seed: 7);
      addTearDown(repository.db.close);
      await repository.createHome(name: 'Cottage');
      final state = AppState(
        repository,
        store: MemoryStore(),
        relayClients: MemoryRelayClients(relay),
        syncDelay: const Duration(days: 1),
      );
      addTearDown(state.dispose);
      final context = await state.familyContext(relayAddress);
      final (device, _) = await context.start();
      await state.enterFamily(relayAddress, device);
      await state.syncWithFamily();
      return (state, device);
    }

    /// A second phone that joins it, with [source] for its push.
    Future<AppState> member(
      MemoryRelay relay,
      FamilyDevice host,
      FakePushSource source,
      MemoryRelayClients clients,
    ) async {
      final repository = await openRepository(seed: 11);
      addTearDown(repository.db.close);
      final state = AppState(
        repository,
        store: MemoryStore(),
        relayClients: clients,
        syncDelay: const Duration(days: 1),
        pushSource: source,
      );
      addTearDown(state.dispose);
      final context = await state.familyContext(relayAddress);
      final invitation = await host.invite(address);
      final joining = JoiningPhone(
        crypto,
        context.relay,
        Invitation.parse(invitation.toText()),
        id: context.deviceId,
        keys: context.keys,
        name: 'Sam',
      );
      final shown = await joining.claim();
      final claim = (await host.request(invitation))!;
      await host.admit(claim, typed: shown);
      final device = await joining.join(now: context.now);
      await state.enterFamily(relayAddress, device);
      await state.refreshPush();
      await state.syncWithFamily();
      return state;
    }

    test('the phone registers its distributor on entering the family, and '
        'the target is removed from the relay when it leaves', () async {
      final relay = MemoryRelay(crypto);
      final (_, host) = await admin(relay);
      final source = FakePushSource(distributors: ['org.example.up']);
      final clients = MemoryRelayClients(relay)..push = relayWakes;
      final phone = await member(relay, host, source, clients);
      final space = b64(host.space);
      expect(relay.pushTargets[space], isA<UnifiedPushTarget>());
      expect(phone.pushStatus.channel, PushChannel.unifiedPush);
      expect(phone.pushStatus.distributor, 'org.example.up');
      expect(
        await RepositoryPushStore(phone.repository).pushRecord(),
        isNotNull,
      );

      await phone.leaveFamily();
      expect(relay.pushTargets[space], isNull);
      expect(source.unregistered, [PushChannel.unifiedPush]);
      expect(phone.syncMode, SyncMode.alone);
      expect(await phone.repository.pushRecordText(), isNull);
      // The DELETE went before the keys were forgotten: it was signed.
      final clear = relay.calls.lastIndexOf('clearPush');
      expect(clear, greaterThanOrEqualTo(0));
    });

    test('with no distributor and a relay that wakes only UnifiedPush, '
        'nothing is registered and the settings say so', () async {
      final relay = MemoryRelay(crypto);
      final (_, host) = await admin(relay);
      final source = FakePushSource();
      final clients = MemoryRelayClients(relay)
        ..push = RelayPush(unifiedPush: true, vapid: vapid);
      final phone = await member(relay, host, source, clients);
      expect(relay.pushTargets, isEmpty);
      expect(phone.pushStatus.channel, PushChannel.none);
      expect(source.registered, isEmpty);
    });

    test(
      'a wake-up runs one round, with the lease of the background task',
      () async {
        final relay = MemoryRelay(crypto);
        final (boss, host) = await admin(relay);
        final source = FakePushSource(distributors: ['org.example.up']);
        final clients = MemoryRelayClients(relay)..push = relayWakes;
        final phone = await member(relay, host, source, clients);
        final cottage = boss.homes.first.id;
        await boss.repository.createRoom(cottage, name: 'Larder');
        await boss.syncWithFamily();

        phone.onScreen = false;
        final pulls = relay.calls.where((c) => c == 'batches').length;
        expect(await phone.onPushWake(), isTrue);
        expect(
          (await phone.repository.rooms(cottage)).map((r) => r.name),
          contains('Larder'),
        );
        expect(
          relay.calls.where((c) => c == 'batches').length - pulls,
          greaterThan(0),
        );

        // The app holds the lease: the wake-up does nothing.
        expect(
          await phone.repository.takeSyncLease(
            foregroundHolder,
            const Duration(minutes: 1),
          ),
          isTrue,
        );
        final seen = relay.calls.length;
        expect(await phone.onPushWake(), isTrue);
        expect(relay.calls.length, seen);
        await phone.repository.releaseSyncLease(foregroundHolder);

        // On screen: the round of the app.
        phone.onScreen = true;
        await boss.repository.createRoom(cottage, name: 'Attic');
        await boss.syncWithFamily();
        expect(await phone.onPushWake(), isTrue);
        expect(
          (await phone.repository.rooms(cottage)).map((r) => r.name),
          contains('Attic'),
        );
      },
    );

    test('outside a family a wake-up does nothing', () async {
      final repository = await openRepository(seed: 3);
      addTearDown(repository.db.close);
      final relay = MemoryRelay(crypto);
      final state = AppState(
        repository,
        store: MemoryStore(),
        relayClients: MemoryRelayClients(relay),
        pushSource: FakePushSource(distributors: ['org.a']),
      );
      addTearDown(state.dispose);
      expect(await state.onPushWake(), isTrue);
      await state.refreshPush();
      expect(relay.calls, isEmpty);
      expect(state.pushStatus.channel, PushChannel.none);
    });
  });
}
