// SPDX-License-Identifier: AGPL-3.0-only

// The relay client against a real relay (lot 6e1 of docs/plan.md): the
// relay image started by the CI job "Relay client against the relay image
// (e2e)", pinned by digest, on the loopback of the runner. The scenarios are
// those the family tests play against the in-memory relay
// (test/family_test.dart, test/family_files_test.dart), with one
// RelayTransport per phone, as each phone holds its own token.
//
// HC_RELAY_URL is the relay's address; HC_RELAY_SHELL a command that runs
// Django's `manage shell` of that relay, reading Python on its standard
// input (used once, to age the snapshots and run the relay's retention).
// Without HC_RELAY_URL every test is skipped.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/sync/crypto/blob.dart';
import 'package:housecairn_mobile/sync/crypto/snapshot.dart';
import 'package:housecairn_mobile/sync/crypto/wire.dart';
import 'package:housecairn_mobile/sync/family/family_space.dart';
import 'package:housecairn_mobile/sync/family/invitation.dart';
import 'package:housecairn_mobile/sync/family/relay_transport.dart';
import 'package:housecairn_mobile/sync/family/space_relay.dart';
import 'package:housecairn_mobile/sync/server_address.dart';
import 'package:housecairn_mobile/sync/server_http_io.dart';
import 'package:housecairn_mobile/sync/transport.dart';

import 'package:housecairn_mobile/domain/photos.dart';

import '../test/support/fakes.dart';
import '../test/support/family_fixture.dart';
import '../test/support/fixture.dart';
import '../test/support/sync_fixture.dart';

final _url = Platform.environment['HC_RELAY_URL'];
final _skip = _url == null ? 'HC_RELAY_URL is not set' : null;

ServerAddress get _address => ServerAddress.parse(_url!).$1!;

/// One photo in a room of each home of [homes], each of other bytes;
/// returns their row ids (as test/family_files_test.dart).
Future<List<String>> photosIn(
  Member m,
  TwoHomes homes, {
  int width = 40,
}) async {
  final ids = <String>[];
  for (final home in [homes.main, homes.second]) {
    final room = await m.phone.repo.createRoom(home, name: 'Photo room');
    ids.add(
      await m.phone.repo.addPhoto(
        home,
        processPhoto(jpegWithGps(width: width, orientation: 1)),
        roomId: room,
      ),
    );
    width += 8;
  }
  return ids;
}

/// The bytes of each photo of [ids] on the phone of [m], by row id.
Future<Map<String, List<int>>> photoBytes(Member m, List<String> ids) async {
  final out = <String, List<int>>{};
  for (final id in ids) {
    final photo = (await m.phone.repo.photo(id))!;
    final file = m.phone.repo.photoFile(photo);
    out[id] = file.existsSync() ? file.readAsBytesSync() : const [];
  }
  return out;
}

/// A client of the relay for the phone [m], with its own token.
RelayTransport clientOf(Member m) => RelayTransport(
  crypto,
  IoServerHttp(_address),
  _address,
  device: m.id,
  signSecretKey: m.keys.sign.secretKey,
);

/// A phone that creates a space on the relay.
Future<(Member, RelayTransport)> founder(int seed) async {
  final a = await Member.open(seed);
  final relay = clientOf(a);
  final (device, _) = await FamilyDevice.create(
    crypto,
    relay,
    id: a.id,
    keys: a.keys,
    now: now,
  );
  a.attach(device);
  return (a, relay);
}

/// The admin [a] invites the phone [b] through the relay: QR code, claim,
/// six-digit code typed on [a], admission, then [b] opens the space.
Future<RelayTransport> inviteOver(Member a, Member b) async {
  final relay = clientOf(b);
  // A QR code names an https:// relay; the clients of the test reach the
  // relay of the job on the loopback.
  final invitation = Invitation.parse(
    (await a.family.invite('https://relay.example.com')).toText(),
  );
  final joining = JoiningPhone(
    crypto,
    relay,
    invitation,
    id: b.id,
    keys: b.keys,
    name: 'Sam',
  );
  final shown = await joining.claim();
  final request = (await a.family.request(invitation))!;
  expect(request.code, shown);
  await a.family.admit(request, typed: shown, member: newMemberId);
  b.attach(await joining.join(now: now));
  return relay;
}

void main() {
  test('the relay speaks protocol 1 and announces its limits', () async {
    final a = await Member.open(1);
    final info = await clientOf(a).info();
    expect(info.speaksV1, isTrue);
    expect(info.entitlementRequired, isFalse);
    // Lowered by the job, for the quota test below.
    expect(info.limits['space_bytes'], 1048576);
  }, skip: _skip);

  test(
    'two phones: create, invite, batches both ways, a photo each way',
    () async {
      final (a, relayA) = await founder(611);
      final homes = await TwoHomes.create(a.phone.repo);
      final ids = await photosIn(a, homes);
      final first = await a.phone.sync();
      expect(first.filesSent, 2);
      final listed = await relayA.blobs(a.family.space);
      expect(listed, hasLength(2));
      for (final blob in listed) {
        final bytes = (await relayA.blob(a.family.space, blob.id))!;
        expect(bytes.sublist(0, 4), ascii('HCF1'));
        expect(bytes.length, blob.size);
      }

      final b = await Member.open(612);
      await inviteOver(a, b);
      final pulled = await b.phone.sync();
      expect(pulled.filesFetched, 2);
      expect(await dumpOf(b.phone.repo), await dumpOf(a.phone.repo));
      expect(await photoBytes(b, ids), await photoBytes(a, ids));
      expect(b.transport.refused, isEmpty);

      // And back: a photo made on the invited phone reaches the first one.
      final more = await photosIn(b, homes, width: 72);
      await b.phone.sync();
      await a.phone.sync();
      expect(await photoBytes(a, more), await photoBytes(b, more));
      expect(await dumpOf(a.phone.repo), await dumpOf(b.phone.repo));
      final head = await relayA.head(a.family.space);
      expect(head.pos, greaterThanOrEqualTo(2));
      expect(head.usedBytes, greaterThan(0));
    },
    skip: _skip,
  );

  test('a removed phone: its token is refused, a new one too', () async {
    final (a, _) = await founder(621);
    await TwoHomes.create(a.phone.repo);
    await a.phone.sync();
    final b = await Member.open(622);
    final relayB = await inviteOver(a, b);
    await b.phone.sync();
    expect(await relayB.head(b.family.space), isA<RelayHead>());

    await a.family.remove(b.id);
    // The relay dropped b's token with the record; the client asks for a
    // new one once, and the relay refuses it: b is out of the log.
    await expectLater(
      relayB.head(b.family.space),
      throwsA(
        isA<RelayRefused>().having((e) => e.code, 'code', 'unauthorized'),
      ),
    );
    await expectLater(
      relayB.batches(b.family.space),
      throwsA(
        isA<RelayRefused>().having((e) => e.code, 'code', 'unauthorized'),
      ),
    );
  }, skip: _skip);

  test('410 once the relay dropped old batches, then the snapshot and the '
      'batches after it', () async {
    final shell = Platform.environment['HC_RELAY_SHELL'];
    if (shell == null) fail('HC_RELAY_SHELL is not set');
    final (a, relayA) = await founder(631);
    final homes = await TwoHomes.create(a.phone.repo);
    await a.phone.sync();
    await a.phone.repo.createRoom(homes.main, name: 'Attic');
    await a.phone.sync();
    final space = a.family.space;
    final covers = (await relayA.head(space)).pos;
    expect(covers, greaterThanOrEqualTo(2));

    // Two snapshots covering every batch so far: the relay keeps two and
    // drops the batches both cover once they are 30 days old.
    final epoch = a.family.epochKeys[a.family.state.epoch]!;
    Uint8List snapshotOf(String text) => Snapshot.encode(
      crypto,
      header: SnapshotHeader(
        space: space,
        epoch: a.family.state.epoch,
        device: a.id,
        covers: covers,
        vv: {b64(a.id): a.family.seq},
        sv: 1,
      ),
      plaintext: Uint8List.fromList(utf8.encode(text)),
      snapshotKey: epoch.snapshotKey(crypto),
      signSecretKey: a.keys.sign.secretKey,
    );
    await relayA.putSnapshot(space, snapshotOf('first'));
    await relayA.putSnapshot(space, snapshotOf('second'));
    // One batch after the snapshots: it stays.
    await a.phone.repo.createRoom(homes.main, name: 'Cellar');
    await a.phone.sync();

    final aged = await Process.start('sh', ['-c', shell]);
    aged.stdin.add(File('tool/relay_e2e/age_and_prune.py').readAsBytesSync());
    await aged.stdin.close();
    final out = await aged.stdout.transform(utf8.decoder).join();
    expect(await aged.exitCode, 0, reason: out);
    expect((await relayA.head(space)).oldestPos, covers);

    // A phone that pulls from the start is told to load the snapshot.
    await expectLater(
      relayA.batches(space),
      throwsA(isA<RelaySnapshotNeeded>()),
    );
    final bytes = (await relayA.snapshot(space))!;
    final opened = Snapshot.open(
      crypto,
      bytes,
      space: space,
      signPublicKey: a.keys.sign.publicKey,
      snapshotKey: epoch.snapshotKey(crypto),
    );
    expect(opened.header.covers, covers);
    expect(utf8.decode(opened.plaintext), anyOf('first', 'second'));
    final after = await relayA.batches(space, after: opened.header.covers);
    expect(after, isNotEmpty);
    expect(after.first.$1, covers + 1);
  }, skip: _skip);

  test(
    'over the quota: a typed error, and the photo stays not synced',
    () async {
      final (a, relayA) = await founder(641);
      final space = a.family.space;
      // 1.2 MB of file: over the 1 MiB the job gives each space.
      final big = Uint8List(1200 * 1024);
      final id = Uint8List.fromList(List.generate(16, (i) => i + 1));
      final blob = Blob.encode(
        crypto,
        space: space,
        blobId: id,
        blobKey: Blob.newKey(crypto),
        file: big,
      );
      await expectLater(
        relayA.putBlob(space, id, blob),
        throwsA(
          isA<RelayQuotaExceeded>().having((e) => e.limit, 'limit', 1048576),
        ),
      );
      // Through the sealed transport, as a sync would send it.
      await expectLater(
        a.transport.putFile(
          'home',
          '01020304-0506-4708-890a-0b0c0d0e0f10',
          big,
          sha256: '0' * 64,
          type: 'image/jpeg',
        ),
        throwsA(
          isA<FileRefused>().having((e) => e.code, 'code', 'quota_exceeded'),
        ),
      );
      expect(await relayA.blobs(space), isEmpty);
    },
    skip: _skip,
  );

  test(
    'recovery: the space of a recovery key, and nothing for another',
    () async {
      final a = await Member.open(651);
      final relay = clientOf(a);
      final (device, code) = await FamilyDevice.create(
        crypto,
        relay,
        id: a.id,
        keys: a.keys,
        now: now,
      );
      final found = await relay.spaceOfRecovery(code.member(crypto).id);
      expect(found, device.space);
      expect(await relay.spaceOfRecovery(Uint8List(16)), isNull);
    },
    skip: _skip,
  );

  test('push token: set and cleared', () async {
    final (a, relayA) = await founder(661);
    await relayA.setPushToken(a.family.space, platform: 'fcm', token: 'x' * 40);
    await relayA.clearPushToken(a.family.space);
  }, skip: _skip);
}
