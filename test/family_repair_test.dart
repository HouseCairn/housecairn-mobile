// SPDX-License-Identifier: AGPL-3.0-only

// What a relay that fails part way, or lies, leaves behind (lot 5b1
// review): the anchor of an invitation in the inviter's key, a rotation
// that stops between its envelopes and its record, an admission whose
// envelopes did not arrive, a phone without the key of the current epoch.

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/sync/crypto/batch.dart';
import 'package:housecairn_mobile/sync/crypto/envelope.dart';
import 'package:housecairn_mobile/sync/crypto/keys.dart';
import 'package:housecairn_mobile/sync/crypto/wire.dart';
import 'package:housecairn_mobile/sync/family/family_space.dart';
import 'package:housecairn_mobile/sync/family/invitation.dart';
import 'package:housecairn_mobile/sync/family/membership.dart';
import 'package:housecairn_mobile/sync/family/space_relay.dart';

import 'support/family_fixture.dart';
import 'support/fixture.dart';
import 'support/memory_relay.dart';
import 'support/sync_fixture.dart';

void main() {
  group('the invitation is anchored in the inviter key (2.7)', () {
    test('a relay that makes up a log under the space of the QR code, '
        'with a device carrying the inviter key, does not make a phone '
        'join it', () async {
      final real = MemoryRelay(crypto);
      final a = await Member.open(71);
      final (device, _) = await FamilyDevice.create(
        crypto,
        real,
        id: a.id,
        keys: a.keys,
        now: now,
      );
      await a.attach(device);
      final invitation = Invitation.parse(
        (await a.family.invite('https://relay.example.com')).toText(),
      );
      final joiner = await Member.open(72);

      // The hostile relay holds the QR code, not the inviter's secret key.
      final hostile = MemoryRelay(crypto);
      final space = invitation.space;
      final mal = newKeys();
      final malId = crypto.randomBytes(16);
      final recovery = newKeys();
      MembershipRecord next(
        MembershipRecord? previous,
        int n,
        String type,
        Map<String, Object?> extra,
      ) => MembershipRecord.sign(
        crypto,
        space: space,
        n: n,
        previous: previous,
        by: malId,
        type: type,
        clock: hlcOf(now()),
        extra: extra,
        signSecretKey: mal.sign.secretKey,
      );
      final genesis = next(null, 0, MembershipRecord.genesis, {
        'device': MembershipLog.deviceJson(
          malId,
          mal.sign.publicKey,
          mal.box.publicKey,
        ),
        'recovery': MembershipLog.deviceJson(
          crypto.randomBytes(16),
          recovery.sign.publicKey,
          recovery.box.publicKey,
        ),
      });
      await hostile.createSpace(space, genesis, const []);
      // A device with the inviter's public key, read in the QR code.
      final asInviter = next(genesis, 1, MembershipRecord.add, {
        'device': MembershipLog.deviceJson(
          crypto.randomBytes(16),
          invitation.inviterSignPublicKey,
          crypto.boxKeyPair().publicKey,
        ),
      });
      await hostile.appendRecord(space, asInviter);
      final joinerAdded = next(asInviter, 2, MembershipRecord.add, {
        'device': MembershipLog.deviceJson(
          joiner.id,
          joiner.keys.sign.publicKey,
          joiner.keys.box.publicKey,
        ),
      });
      await hostile.appendRecord(space, joinerAdded);
      await hostile.putEnvelopes(space, [
        KeyEnvelope.seal(
          crypto,
          space: space,
          key: EpochKey.random(crypto, 1),
          device: joiner.id,
          boxPublicKey: joiner.keys.box.publicKey,
          by: malId,
          signSecretKey: mal.sign.secretKey,
        ),
      ]);

      final joining = JoiningPhone(
        crypto,
        hostile,
        invitation,
        id: joiner.id,
        keys: joiner.keys,
        name: 'Sam',
      );
      await expectLater(joining.join(now: now), throwsA(isA<FormatRejected>()));
    });

    test(
      'a phone let in by another admin than the inviter does not join',
      () async {
        final relay = MemoryRelay(crypto);
        final a = await Member.open(73);
        final b = await Member.open(74);
        final (device, _) = await FamilyDevice.create(
          crypto,
          relay,
          id: a.id,
          keys: a.keys,
          now: now,
        );
        await a.attach(device);
        await invite(relay, a, b);
        await a.family.setAdmin(b.id, admin: true);
        await b.family.refreshLog();
        final joiner = await Member.open(75);
        final (joining, request) = await claim(relay, a, joiner);
        // B admits the request of A's invitation: the QR code names A.
        await b.family.admit(request, typed: request.code);
        await expectLater(
          joining.join(now: now),
          throwsA(isA<FormatRejected>()),
        );
      },
    );
  });

  group('a step that fails part way', () {
    late MemoryRelay relay;
    late Member a;
    late Member b;
    late Member c;
    late TwoHomes homes;

    setUp(() async {
      relay = MemoryRelay(crypto);
      a = await Member.open(61);
      b = await Member.open(62);
      c = await Member.open(63);
      final (device, _) = await FamilyDevice.create(
        crypto,
        relay,
        id: a.id,
        keys: a.keys,
        now: now,
      );
      await a.attach(device);
      homes = await TwoHomes.create(a.phone.repo);
      await a.sync();
      await invite(relay, a, b);
      await invite(relay, a, c);
      await b.sync();
      await c.sync();
    });

    Future<int> epochOnRelay() async => MembershipLog.verify(
      crypto,
      a.family.space,
      await relay.log(a.family.space),
    ).epoch;

    /// After the admin phone's next round: epoch 2 in the log, A and C
    /// hold the same key of it, B none; the rows of both homes made after
    /// it reach C and not B.
    Future<void> expectRotatedWithoutB() async {
      await a.sync();
      expect(await epochOnRelay(), 2);
      await c.sync();
      expect(c.family.epochKeys[2]?.key, isNotNull);
      expect(c.family.epochKeys[2]!.key, a.family.epochKeys[2]!.key);
      expect(b.family.epochKeys.containsKey(2), isFalse);
      await expectLater(b.family.refreshKeys(), throwsA(isA<RelayRefused>()));
      await a.phone.repo.createRoom(homes.main, name: 'Garage');
      await a.phone.repo.createRoom(homes.second, name: 'Shed');
      await a.sync();
      await c.sync();
      expect(await dumpOf(c.phone.repo), await dumpOf(a.phone.repo));
      final after = [
        for (final bytes in relay.allBatches(a.family.space))
          if (Batch.peek(bytes).epoch == 2) bytes,
      ];
      expect(after, isNotEmpty);
      for (final bytes in after) {
        expect(() => b.family.openBatch(bytes), throwsA(isA<FormatRejected>()));
      }
    }

    test('the envelopes of the rotation after a removal fail', () async {
      relay.failNext.add('putEnvelopes');
      await expectLater(a.family.remove(b.id), throwsA(isA<RelayDown>()));
      // The removal is in the log; the epoch did not move, so no phone is
      // left without the key of the current epoch.
      expect(await epochOnRelay(), 1);
      await expectRotatedWithoutB();
    });

    test('the epoch record after a removal fails', () async {
      relay.failNext.add('appendRecord:epoch');
      await expectLater(a.family.remove(b.id), throwsA(isA<RelayDown>()));
      expect(await epochOnRelay(), 1);
      // The phone's view is the log's, not the record the relay refused.
      expect(a.family.state.epoch, 1);
      // The envelopes of the stopped rotation are on the relay, before
      // those of the repair: C takes the key the record names.
      await expectRotatedWithoutB();
    });

    test('the epoch record of a rotation fails, and a second one '
        'goes through', () async {
      relay.failNext.add('appendRecord:epoch');
      await expectLater(a.family.rotate(), throwsA(isA<RelayDown>()));
      expect(a.family.state.epoch, 1);
      await a.sync();
      await a.family.rotate();
      expect(await epochOnRelay(), 2);
      await c.sync();
      expect(c.family.epochKeys[2]!.key, a.family.epochKeys[2]!.key);
      await b.sync();
      expect(b.family.epochKeys[2]!.key, a.family.epochKeys[2]!.key);
    });

    test(
      'the envelopes of an admission fail; admitting again seals them',
      () async {
        final d = await Member.open(64);
        final (joining, request) = await claim(relay, a, d);
        relay.failNext.add('putEnvelopes');
        await expectLater(
          a.family.admit(request, typed: request.code),
          throwsA(isA<RelayDown>()),
        );
        await a.family.admit(request, typed: request.code);
        await d.attach(await joining.join(now: now));
        expect(d.family.epochKeys.keys, [1]);
        await d.sync();
        expect(await dumpOf(d.phone.repo), await dumpOf(a.phone.repo));
      },
    );

    test('a phone without the key of the current epoch waits, its changes '
        'kept, and reads everything once the key comes', () async {
      relay.withhold = (e) => sameBytes(e.device, c.id) && e.epoch == 2;
      await a.family.rotate();
      await a.phone.repo.createRoom(homes.main, name: 'Garage');
      await a.sync();
      await c.phone.repo.createRoom(homes.second, name: 'Porch');
      await c.sync();
      expect(c.family.epochKeys.containsKey(2), isFalse);
      relay.withhold = null;
      await c.sync();
      await a.sync();
      final onA = await dumpOf(a.phone.repo);
      expect(await dumpOf(c.phone.repo), onA);
      expect(onA.any((l) => l.contains('Garage')), isTrue);
      expect(onA.any((l) => l.contains('Porch')), isTrue);
    });
  });

  test('an epoch record whose epoch is written as a decimal is refused', () {
    final keys = newKeys();
    final id = crypto.randomBytes(16);
    final space = crypto.randomBytes(16);
    final recovery = newKeys();
    final genesis = MembershipRecord.sign(
      crypto,
      space: space,
      n: 0,
      previous: null,
      by: id,
      type: MembershipRecord.genesis,
      clock: hlcOf(now()),
      extra: {
        'device': MembershipLog.deviceJson(
          id,
          keys.sign.publicKey,
          keys.box.publicKey,
        ),
        'recovery': MembershipLog.deviceJson(
          crypto.randomBytes(16),
          recovery.sign.publicKey,
          recovery.box.publicKey,
        ),
      },
      signSecretKey: keys.sign.secretKey,
    );
    MembershipRecord epoch(Object value) => MembershipRecord.sign(
      crypto,
      space: space,
      n: 1,
      previous: genesis,
      by: id,
      type: MembershipRecord.epoch,
      clock: hlcOf(now()),
      extra: {'epoch': value, 'kc': b64(crypto.randomBytes(32))},
      signSecretKey: keys.sign.secretKey,
    );
    expect(MembershipLog.verify(crypto, space, [genesis, epoch(2)]).epoch, 2);
    // Through its bytes, as a phone reads it from the relay.
    final decimal = MembershipRecord.fromJson(epoch(2.0).toJson());
    expect(
      () => MembershipLog.verify(crypto, space, [genesis, decimal]),
      rejected('record epoch'),
    );
  });
}
