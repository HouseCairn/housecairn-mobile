// SPDX-License-Identifier: AGPL-3.0-only

// The family of lot 5b over the in-memory relay: the membership log, the
// invitation with its six-digit code, removal and rotation, the recovery
// code, with two homes and the sync engine of lot 4.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/sync/crypto/batch.dart';
import 'package:housecairn_mobile/sync/crypto/wire.dart';
import 'package:housecairn_mobile/sync/family/family_space.dart';
import 'package:housecairn_mobile/sync/family/invitation.dart';
import 'package:housecairn_mobile/sync/family/membership.dart';
import 'package:housecairn_mobile/sync/family/recovery.dart';
import 'package:housecairn_mobile/sync/family/space_relay.dart';

import 'support/family_fixture.dart';
import 'support/fixture.dart';
import 'support/memory_relay.dart';
import 'support/sync_fixture.dart';

void main() {
  group('membership log (2.5)', () {
    late MemoryRelay relay;
    late Member admin;
    late Member other;

    setUp(() async {
      relay = MemoryRelay(crypto);
      admin = await Member.open(1);
      other = await Member.open(2);
      final (device, _) = await FamilyDevice.create(
        crypto,
        relay,
        id: admin.id,
        keys: admin.keys,
        now: now,
      );
      await admin.attach(device);
      await invite(relay, admin, other);
    });

    test('a record signed by a member who is not an admin is refused, '
        'a purge of a home included', () async {
      expect(other.family.isAdmin, isFalse);
      for (final call in <Future<void> Function()>[
        () => other.family.purge('5b7e1f00-0000-4000-8000-000000000001'),
        () => other.family.rotate(),
        () => other.family.setAdmin(other.id, admin: true),
        () => other.family.remove(admin.id),
        () => other.family.newRecoveryCode(),
      ]) {
        await expectLater(call, rejected('signer is not an admin'));
      }
      // The relay refuses it too, signed and placed right.
      final record = MembershipRecord.sign(
        crypto,
        space: other.family.space,
        n: other.family.state.length,
        previous: other.family.state.last,
        by: other.id,
        type: MembershipRecord.purge,
        clock: hlcOf(now()),
        extra: {'home': '5b7e1f00-0000-4000-8000-000000000001'},
        signSecretKey: other.keys.sign.secretKey,
      );
      await expectLater(
        relay.appendRecord(other.family.space, record),
        throwsA(isA<RelayRefused>()),
      );
      // And every phone reading such a log stops at it.
      final records = [...await relay.log(admin.family.space), record];
      expect(
        () => MembershipLog.verify(crypto, admin.family.space, records),
        rejected('signer is not an admin'),
      );
      expect(admin.family.state.purgedHomes, isEmpty);
    });

    test('an admin purges; a member made admin may then', () async {
      await admin.family.purge('5b7e1f00-0000-4000-8000-000000000001');
      await admin.family.setAdmin(other.id, admin: true);
      await other.family.refreshLog();
      await other.family.purge('5b7e1f00-0000-4000-8000-000000000002');
      await admin.family.refreshLog();
      expect(admin.family.state.purgedHomes, [
        '5b7e1f00-0000-4000-8000-000000000001',
        '5b7e1f00-0000-4000-8000-000000000002',
      ]);
    });

    test('a device may remove itself; an admin phone rotates at its next '
        'reading of the log', () async {
      await other.family.remove(other.id);
      // Left by itself, it rotates nothing.
      expect(other.family.state.epoch, 1);
      await admin.family.refreshLog();
      expect(admin.family.state.device(other.id)!.removed, isTrue);
      expect(admin.family.state.epoch, 2);
      expect(admin.family.epochKeys.keys, containsAll([1, 2]));
      await expectLater(
        other.family.refreshKeys(),
        throwsA(isA<RelayRefused>()),
      );
    });

    test('a changed byte of a record, a wrong prev or n is refused', () async {
      final records = await relay.log(admin.family.space);
      final space = admin.family.space;
      final added = records[1];
      final flipped = Uint8List.fromList(added.payload)..[20] ^= 1;
      for (final bad in [
        MembershipRecord.fromJson({
          'payload': b64(flipped),
          'sig': b64(added.signature),
        }),
      ]) {
        expect(
          () => MembershipLog.verify(crypto, space, [records[0], bad]),
          throwsA(isA<FormatRejected>()),
        );
      }
      // Signed right, but placed after a record it does not follow.
      final skipped = MembershipRecord.sign(
        crypto,
        space: space,
        n: 1,
        previous: added,
        by: admin.id,
        type: MembershipRecord.epoch,
        clock: hlcOf(now()),
        extra: {'epoch': 2},
        signSecretKey: admin.keys.sign.secretKey,
      );
      expect(
        () => MembershipLog.verify(crypto, space, [records[0], skipped]),
        rejected('record prev'),
      );
      expect(
        () => MembershipLog.verify(crypto, space, [records[0], records[0]]),
        rejected('record n'),
      );
      expect(
        () => MembershipLog.verify(crypto, crypto.randomBytes(16), records),
        rejected('record of another space'),
      );
    });

    test('a batch of a removed device above its last_seq is refused, '
        'up to it is read', () async {
      final b1 = other.family.seal([], sv: 13);
      final b2 = other.family.seal([], sv: 13);
      admin.family.openBatch(b1);
      // The admin merged seq 1 only, then removes the phone.
      await admin.family.remove(other.id);
      expect(admin.family.state.device(other.id)!.lastSeq, 1);
      expect(
        () => admin.family.openBatch(b2),
        rejected('batch of a removed device'),
      );
      expect(admin.family.openBatch(b1).header.seq, 1);
      // The relay refuses its uploads at once.
      await expectLater(
        relay.postBatch(admin.family.space, b2),
        throwsA(isA<RelayRefused>()),
      );
    });
  });

  group('invitation (2.7)', () {
    test('the QR text reads back, and anything else is refused', () {
      final invitation = Invitation.create(
        crypto,
        relay: 'https://relay.example.com',
        space: crypto.randomBytes(16),
        inviterSignPublicKey: crypto.signKeyPair().publicKey,
      );
      final read = Invitation.parse(invitation.toText());
      expect(read.toText(), invitation.toText());
      expect(
        () => Invitation.parse(invitation.toText().replaceFirst(':1:', ':2:')),
        rejected('invitation prefix'),
      );
      final http = Invitation(
        relay: 'http://relay.example.com',
        space: invitation.space,
        invite: invitation.invite,
        secret: invitation.secret,
        inviterSignPublicKey: invitation.inviterSignPublicKey,
      );
      expect(
        () => Invitation.parse(http.toText()),
        rejected('invitation relay'),
      );
      expect(
        () => Invitation.parse(http.toText(), debug: true),
        rejected('invitation relay'),
      );
    });

    test('plain HTTP: loopback only, debug build only', () {
      Invitation to(String relay) => Invitation(
        relay: relay,
        space: Uint8List(16),
        invite: Uint8List(16),
        secret: Uint8List(32),
        inviterSignPublicKey: Uint8List(32),
      );
      for (final relay in [
        'http://127.0.0.1:8000',
        'http://[::1]:8000',
        'http://localhost:8000',
        'http://10.0.2'
            '.2:8000',
      ]) {
        expect(
          Invitation.parse(to(relay).toText(), debug: true).relay,
          relay,
          reason: relay,
        );
        expect(
          () => Invitation.parse(to(relay).toText(), debug: false),
          rejected('invitation relay'),
          reason: relay,
        );
      }
      for (final relay in [
        'http://192.0.2.10:8000',
        'http://relay.example.com',
        'http://127.0.0.1.example.com',
        'ftp://127.0.0.1',
      ]) {
        expect(
          () => Invitation.parse(to(relay).toText(), debug: true),
          rejected('invitation relay'),
          reason: relay,
        );
      }
      expect(
        Invitation.parse(
          to('https://relay.example.com').toText(),
          debug: false,
        ).relay,
        'https://relay.example.com',
      );
    });

    test('a relay without the secret can neither claim nor change the '
        'request, and its own keys give another code', () async {
      final relay = MemoryRelay(crypto);
      final admin = await Member.open(1);
      final (device, _) = await FamilyDevice.create(
        crypto,
        relay,
        id: admin.id,
        keys: admin.keys,
        now: now,
      );
      await admin.attach(device);
      final invitation = await admin.family.invite('https://relay.example.com');
      // A claim without the proof is refused.
      await expectLater(
        relay.claimInvite(
          invitation.invite,
          crypto.randomBytes(32),
          crypto.randomBytes(24),
          crypto.randomBytes(64),
        ),
        throwsA(isA<RelayRefused>()),
      );
      final joiner = await Member.open(2);
      final joining = JoiningPhone(
        crypto,
        relay,
        invitation,
        id: joiner.id,
        keys: joiner.keys,
        name: 'Sam',
      );
      final code = await joining.claim();
      // One claim only.
      await expectLater(joining.claim(), throwsA(isA<RelayRefused>()));
      // A request the relay changed does not open.
      final claim = (await relay.invite(
        admin.family.space,
        invitation.invite,
      ))!;
      final box = Uint8List.fromList(claim.box)..[0] ^= 1;
      relay.forgeClaim(invitation.invite, claim.nonce, box);
      await expectLater(
        admin.family.request(invitation),
        throwsA(isA<FormatRejected>()),
      );
      // An attacker who also saw the QR code sends its own keys: the code
      // the admin phone shows is not the one on the joining phone.
      final attacker = newKeys();
      final forged = invitation.sealRequest(
        crypto,
        JoinRequest(
          signPublicKey: attacker.sign.publicKey,
          boxPublicKey: attacker.box.publicKey,
          device: crypto.randomBytes(16),
          name: 'Sam',
        ),
      );
      relay.forgeClaim(invitation.invite, forged.nonce, forged.box);
      final forgedClaim = (await admin.family.request(invitation))!;
      expect(forgedClaim.code, isNot(code));
      // The person types the code the joining phone shows: the admin phone
      // refuses to add the attacker's keys, and the log is unchanged.
      final records = admin.family.state.length;
      await expectLater(
        admin.family.admit(forgedClaim, typed: code),
        throwsA(isA<WrongCode>()),
      );
      expect(admin.family.state.length, records);
      expect((await relay.log(admin.family.space)).length, records);
    });
  });

  group('recovery code', () {
    test('reads back, typed in lower case with spaces, and a wrong '
        'character is caught by the checksum', () {
      final code = RecoveryCode.random(crypto);
      final text = code.text(crypto);
      expect(text, matches(RegExp(r'^([A-Z2-7]{7}-){7}[A-Z2-7]{7}$')));
      final typed = text.toLowerCase().replaceAll('-', ' ');
      expect(RecoveryCode.parse(crypto, typed).seed, code.seed);
      final i = text.indexOf(RegExp('[A-Z2-7]'), 9);
      final other = text[i] == 'A' ? 'B' : 'A';
      expect(
        () => RecoveryCode.parse(crypto, text.replaceRange(i, i + 1, other)),
        rejected('recovery code checksum'),
      );
      expect(
        () => RecoveryCode.parse(crypto, text.substring(1)),
        rejected('recovery code length'),
      );
    });

    test('the keys of a code are the same at each reading', () {
      final code = RecoveryCode.random(crypto);
      final a = code.member(crypto);
      final b = RecoveryCode.parse(crypto, code.text(crypto)).member(crypto);
      expect(a.id, b.id);
      expect(a.keys.sign.publicKey, b.keys.sign.publicKey);
      expect(a.keys.box.publicKey, b.keys.box.publicKey);
    });
  });

  group('with two homes, through the in-memory relay', () {
    test('an invited phone receives both homes; after its removal its keys '
        'open no batch of the new epoch, for either home', () async {
      final relay = MemoryRelay(crypto);
      final a = await Member.open(11);
      final b = await Member.open(12);
      final c = await Member.open(13);
      final (device, _) = await FamilyDevice.create(
        crypto,
        relay,
        id: a.id,
        keys: a.keys,
        now: now,
      );
      await a.attach(device);
      final homes = await TwoHomes.create(a.phone.repo);
      await a.sync();
      await invite(relay, a, b);
      await invite(relay, a, c);
      await b.sync();
      await c.sync();
      final first = await dumpOf(a.phone.repo);
      expect(first.where((l) => l.startsWith('homes ')), hasLength(2));
      expect(await dumpOf(b.phone.repo), first);
      expect(await dumpOf(c.phone.repo), first);

      // B makes a change, A merges it, then removes B and rotates.
      await b.phone.repo.createRoom(homes.main, name: 'Attic');
      await b.sync();
      await a.sync();
      final epochOne = b.family.epochKeys[1]!;
      await a.family.remove(b.id);
      expect(a.family.state.epoch, 2);
      // Both homes change under the new epoch, on A and on C.
      await a.phone.repo.createRoom(homes.main, name: 'Garage');
      await a.phone.repo.createRoom(homes.second, name: 'Shed');
      await a.sync();
      await c.sync();
      await c.phone.repo.createRoom(homes.second, name: 'Porch');
      await c.sync();
      await a.sync();
      expect(await dumpOf(c.phone.repo), await dumpOf(a.phone.repo));

      final after = [
        for (final bytes in relay.allBatches(a.family.space))
          if (Batch.peek(bytes).epoch == 2) bytes,
      ];
      expect(after, hasLength(2));
      final batchKeyOne = epochOne.batchKey(crypto);
      for (final bytes in after) {
        final header = Batch.peek(bytes);
        // B's key of epoch 1 does not open it, nor would any key B holds.
        expect(
          () => Batch.open(
            crypto,
            bytes,
            space: a.family.space,
            signPublicKey: a.family.state.device(header.device)!.signPublicKey,
            batchKey: batchKeyOne,
          ),
          rejected('batch does not open'),
        );
        expect(b.family.epochKeys.keys, [1]);
        expect(() => b.family.openBatch(bytes), throwsA(isA<FormatRejected>()));
      }
      // The relay gives B no key and no envelope any more.
      await expectLater(b.family.refreshKeys(), throwsA(isA<RelayRefused>()));
      // The rows of both homes made after the removal never reach B.
      final onB = await dumpOf(b.phone.repo);
      expect(onB.any((l) => l.contains('Garage')), isFalse);
      expect(onB.any((l) => l.contains('Shed')), isFalse);
    });

    test('from the recovery code alone, a new install gets every row of '
        'both homes back', () async {
      final relay = MemoryRelay(crypto);
      final a = await Member.open(21);
      final (device, code) = await FamilyDevice.create(
        crypto,
        relay,
        id: a.id,
        keys: a.keys,
        now: now,
      );
      await a.attach(device);
      final homes = await TwoHomes.create(a.phone.repo);
      await a.sync();
      // A rotation in between: the code still reads every epoch.
      await a.family.rotate();
      await a.phone.repo.createRoom(homes.second, name: 'Shed');
      await a.sync();
      final text = code.text(crypto);

      final fresh = await Member.open(22);
      await fresh.attach(
        await FamilyDevice.recover(
          crypto,
          relay,
          RecoveryCode.parse(crypto, text),
          id: fresh.id,
          keys: fresh.keys,
          now: now,
        ),
      );
      expect(fresh.family.epochKeys.keys.toList()..sort(), [1, 2]);
      await fresh.sync();
      final expected = await dumpOf(a.phone.repo);
      expect(expected.where((l) => l.startsWith('homes ')), hasLength(2));
      expect(await dumpOf(fresh.phone.repo), expected);
      // The recovery key, an admin, let the new install in.
      expect(fresh.family.state.device(fresh.id)!.removed, isFalse);
    });

    test('a new recovery code replaces the old one, which opens nothing '
        'new', () async {
      final relay = MemoryRelay(crypto);
      final a = await Member.open(31);
      final (device, old) = await FamilyDevice.create(
        crypto,
        relay,
        id: a.id,
        keys: a.keys,
        now: now,
      );
      await a.attach(device);
      final code = await a.family.newRecoveryCode();
      expect(await relay.spaceOfRecovery(old.member(crypto).id), isNull);
      expect(
        await relay.spaceOfRecovery(code.member(crypto).id),
        a.family.space,
      );
      final fresh = await Member.open(32);
      final restored = await FamilyDevice.recover(
        crypto,
        relay,
        code,
        id: fresh.id,
        keys: fresh.keys,
        now: now,
      );
      expect(restored.epochKeys.keys.toList()..sort(), [1, 2]);
    });

    test('a push over 256 KiB goes as several batches, each read', () async {
      final relay = MemoryRelay(crypto);
      final a = await Member.open(51);
      final (device, _) = await FamilyDevice.create(
        crypto,
        relay,
        id: a.id,
        keys: a.keys,
        now: now,
      );
      await a.attach(device);
      final ops = [
        for (var i = 0; i < 300; i++)
          {
            't': 'rooms.room',
            'h': '5b7e1f00-0000-4000-8000-000000000001',
            'id': 'room-$i',
            'k': 'put',
            'c': '0193a1b2c3d40000',
            'f': {'name': 'x' * 2000},
            'd': 'ignored',
            'sv': 13,
          },
      ];
      await a.transport.push(ops);
      final stored = relay.allBatches(a.family.space);
      expect(stored.length, greaterThan(1));
      expect(
        [for (final b in stored) Batch.peek(b).seq],
        [for (var i = 1; i <= stored.length; i++) i],
      );
      final pulled = await a.transport.pull();
      expect(pulled.operations, hasLength(300));
      expect(pulled.operations.first['d'], b64(a.id));
      expect(pulled.operations.first['sv'], 13);
    });

    test('a purge by an admin erases the home on every phone, the other '
        'home unchanged', () async {
      final relay = MemoryRelay(crypto);
      final a = await Member.open(41);
      final b = await Member.open(42);
      final (device, _) = await FamilyDevice.create(
        crypto,
        relay,
        id: a.id,
        keys: a.keys,
        now: now,
      );
      await a.attach(device);
      final homes = await TwoHomes.create(a.phone.repo);
      await a.sync();
      await invite(relay, a, b);
      await b.sync();
      await a.family.purge(homes.second);
      await b.sync();
      expect(await b.phone.repo.home(homes.second), isNull);
      expect(await b.phone.repo.home(homes.main), isNotNull);
      expect(jsonEncode(b.transport.refused), '[]');
    });
  });
}
