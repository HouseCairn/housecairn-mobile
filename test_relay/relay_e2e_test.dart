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
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/domain/file_reference.dart';
import 'package:housecairn_mobile/sync/family/family_space.dart';
import 'package:housecairn_mobile/sync/family/family_sync.dart';
import 'package:housecairn_mobile/sync/family/invitation.dart';
import 'package:housecairn_mobile/sync/family/relay_transport.dart';
import 'package:housecairn_mobile/sync/family/sealed_transport.dart';
import 'package:housecairn_mobile/sync/family/space_relay.dart';
import 'package:housecairn_mobile/sync/mode.dart';
import 'package:housecairn_mobile/sync/push/push_wake.dart';
import 'package:housecairn_mobile/sync/server_address.dart';
import 'package:housecairn_mobile/sync/server_http_io.dart';
import 'package:housecairn_mobile/sync/transport.dart';
import 'package:housecairn_mobile/core/store.dart';
import 'package:housecairn_mobile/sync/crypto/keys.dart';
import 'package:housecairn_mobile/sync/family/blob_keys.dart';
import 'package:housecairn_mobile/sync/family/family_link.dart';
import 'package:housecairn_mobile/sync/files.dart' show thumbnailHere;
import 'package:housecairn_mobile/ui/state.dart';

import 'package:housecairn_mobile/domain/photos.dart';

import '../test/support/fakes.dart';
import '../test/support/family_fixture.dart';
import '../test/support/fixture.dart';
import '../test/support/server_fake.dart' show MemoryStore;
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
  await a.attach(device);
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
  await b.attach(await joining.join(now: now));
  return relay;
}

Uint8List hexBytes(String hex) => Uint8List.fromList([
  for (var i = 0; i < hex.length; i += 2)
    int.parse(hex.substring(i, i + 2), radix: 16),
]);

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

  group('FamilySync over the relay (lot 6e2)', () {
    /// Runs [script] of tool/relay_e2e inside the relay.
    Future<void> inRelay(String script) async {
      final shell = Platform.environment['HC_RELAY_SHELL'];
      if (shell == null) fail('HC_RELAY_SHELL is not set');
      final run = await Process.start('sh', ['-c', shell]);
      run.stdin.add(File('tool/relay_e2e/$script').readAsBytesSync());
      await run.stdin.close();
      final out = await run.stdout.transform(utf8.decoder).join();
      expect(await run.exitCode, 0, reason: out);
    }

    FamilySync serviceOf(
      Member m, {
      int snapshotEvery = 500,
      DateTime Function()? now,
    }) => FamilySync(
      m.phone.repo,
      m.transport,
      snapshotEvery: snapshotEvery,
      now: now ?? m.phone.clock.now,
    );

    test('two phones: a change and a photo one side, seen on the other; '
        '410, then the snapshot and the batches after it', () async {
      final (a, relayA) = await founder(671);
      final homes = await TwoHomes.create(a.phone.repo);
      final ids = await photosIn(a, homes);
      final serviceA = serviceOf(a, snapshotEvery: 1);
      await serviceA.syncNow();
      final b = await Member.open(672);
      await inviteOver(a, b);
      final serviceB = serviceOf(b);
      final pulled = await serviceB.syncNow();
      expect(pulled.report!.filesFetched, 2);
      expect(await dumpOf(b.phone.repo), await dumpOf(a.phone.repo));
      expect(await photoBytes(b, ids), await photoBytes(a, ids));
      final behind = (await b.phone.repo.syncCursor())!;

      // Two snapshots sent by the service, then the relay's retention.
      for (final name in ['Attic', 'Cellar']) {
        await a.phone.repo.createRoom(homes.main, name: name);
        await serviceA.syncNow();
        await serviceA.syncNow();
      }
      final covers = (await relayA.head(a.family.space)).snapshotCovers;
      expect(covers, greaterThan(behind));
      await inRelay('age_and_prune.py');
      expect(
        (await relayA.head(a.family.space)).oldestPos,
        greaterThan(behind),
      );
      await a.phone.repo.createRoom(homes.second, name: 'Porch');
      await serviceA.syncNow();

      await serviceB.syncNow();
      expect(b.transport.refused, isEmpty);
      expect(await dumpOf(b.phone.repo), await dumpOf(a.phone.repo));
      expect(await b.phone.repo.syncCursor(), greaterThan(covers));
    }, skip: _skip);

    test(
      'a batch whose answer was lost goes again as the same bytes',
      () async {
        final (a, relayA) = await founder(673);
        final homes = await TwoHomes.create(a.phone.repo);
        final service = serviceOf(a);
        await service.syncNow();
        final pos = (await relayA.head(a.family.space)).pos;
        // The same batch twice: the relay gives the same position.
        final batch = a.family.seal([
          {'t': 'core.room', 'h': homes.main},
        ], sv: 1);
        final first = await relayA.postBatch(a.family.space, batch);
        expect(await relayA.postBatch(a.family.space, batch), first);
        expect(first, pos + 1);
      },
      skip: _skip,
    );

    test('over the quota the photo stays not synced; orphans older than 7 '
        'days go, referenced blobs stay; a purge takes the blobs of its home '
        'and usage goes down', () async {
      final (a, relayA) = await founder(674);
      final space = a.family.space;
      final homes = await TwoHomes.create(a.phone.repo);
      final ids = await photosIn(a, homes);
      // The relay dates its blobs by its own clock, the real one, and
      // age_blobs.py moves them 8 days back from it: the sweep compares
      // with the same clock, not the fixed one of the test phone.
      final service = serviceOf(a, now: () => DateTime.now().toUtc());
      expect((await service.syncNow()).report!.filesSent, 2);

      // An upload whose batch never came: an orphan of 500 KiB.
      const orphan = '11111111-2222-4333-8444-555555555555';
      await a.transport.putFile(
        'h',
        orphan,
        Uint8List(500 * 1024),
        sha256: '0' * 64,
        type: 'application/pdf',
      );
      // The space is nearly full: a new photo answers 413 and stays here.
      const filler = '22222222-3333-4444-8555-666666666666';
      await a.transport.putFile(
        'h',
        filler,
        Uint8List(300 * 1024),
        sha256: '0' * 64,
        type: 'application/pdf',
      );
      final room = await a.phone.repo.createRoom(homes.main, name: 'Full');
      final late = await a.phone.repo.addPhoto(
        homes.main,
        processPhoto(jpegWithGps(width: 96, orientation: 1)),
        roomId: room,
      );
      final full = await service.syncNow();
      expect(full.report!.filesSent, 0);
      expect(
        (await a.phone.repo.fileProblems()).values,
        contains('quota_exceeded'),
      );
      // The row went all the same.
      expect(await a.phone.repo.outgoing(), isEmpty);
      expect(await photoBytes(a, [late]), isNot({late: const <int>[]}));

      await inRelay('age_blobs.py');
      expect(await service.sweepOrphans(), 2);
      final left = {for (final b in await relayA.blobs(space)) b64(b.id)};
      expect(left, hasLength(2));
      for (final id in ids) {
        final photo = (await a.phone.repo.photo(id))!;
        final file = FileReference.parse(photo.image, rowId: photo.id)!.file;
        expect(left, contains(b64(SealedRelayTransport.blobIdOf(file)!)));
      }

      final before = (await relayA.head(space)).usedBytes;
      final second = (await a.phone.repo.photo(ids[1]))!;
      final secondId = SealedRelayTransport.blobIdOf(
        FileReference.parse(second.image, rowId: second.id)!.file,
      )!;
      final secondSize = (await relayA.blobs(space))
          .singleWhere((b) => b64(b.id) == b64(secondId))
          .size;
      expect(await service.purgeHome(homes.second), 1);
      expect(await relayA.blobs(space), hasLength(1));
      expect(
        (await relayA.head(space)).usedBytes,
        lessThanOrEqualTo(before - secondSize + 1024),
      );
    }, skip: _skip);

    test('recovery from the code alone, one client per identity', () async {
      final a = await Member.open(675);
      final relay = clientOf(a);
      final (device, code) = await FamilyDevice.create(
        crypto,
        relay,
        id: a.id,
        keys: a.keys,
        now: now,
      );
      await a.attach(device);
      final homes = await TwoHomes.create(a.phone.repo);
      await serviceOf(a).syncNow();

      final fresh = await Member.open(676);
      final phone = await FamilyDevice.recover(
        crypto,
        clientOf(fresh),
        code,
        id: fresh.id,
        keys: fresh.keys,
        now: now,
        lost: [a.id],
        relayOf: (id, keys) => RelayTransport(
          crypto,
          IoServerHttp(_address),
          _address,
          device: id,
          signSecretKey: keys.sign.secretKey,
        ),
      );
      expect(phone.isAdmin, isTrue);
      expect(phone.state.device(a.id)!.removed, isTrue);
      await fresh.attach(phone);
      await serviceOf(fresh).syncNow();
      expect(fresh.transport.refused, isEmpty);
      expect(await dumpOf(fresh.phone.repo), await dumpOf(a.phone.repo));
      expect(await fresh.phone.repo.isPurged(homes.main), isFalse);
    }, skip: _skip);

    test('recovery once the relay dropped the batches its snapshots cover: '
        'the lost phone\'s batches stay valid', () async {
      final a = await Member.open(677);
      final relayA = clientOf(a);
      final (device, code) = await FamilyDevice.create(
        crypto,
        relayA,
        id: a.id,
        keys: a.keys,
        now: now,
      );
      await a.attach(device);
      final homes = await TwoHomes.create(a.phone.repo);
      await serviceOf(a).syncNow();
      // Two snapshots, made by another phone of the family, which stays.
      final b = await Member.open(678);
      await inviteOver(a, b);
      final serviceB = serviceOf(b, snapshotEvery: 1);
      for (final name in ['Attic', 'Cellar']) {
        await a.phone.repo.createRoom(homes.main, name: name);
        await serviceOf(a).syncNow();
        await serviceB.syncNow();
        await serviceB.syncNow();
      }
      final space = a.family.space;
      await inRelay('age_and_prune.py');
      expect((await relayA.head(space)).oldestPos, greaterThan(0));
      await expectLater(
        relayA.batches(space),
        throwsA(isA<RelaySnapshotNeeded>()),
      );
      await a.phone.repo.createRoom(homes.second, name: 'Porch');
      await serviceOf(a).syncNow();

      final fresh = await Member.open(679);
      final phone = await FamilyDevice.recover(
        crypto,
        clientOf(fresh),
        code,
        id: fresh.id,
        keys: fresh.keys,
        now: now,
        lost: [a.id],
        relayOf: (id, keys) => RelayTransport(
          crypto,
          IoServerHttp(_address),
          _address,
          device: id,
          signSecretKey: keys.sign.secretKey,
        ),
      );
      expect(phone.state.device(a.id)!.removed, isTrue);
      expect(phone.state.acceptsBatch(a.id, a.family.seq), isTrue);
      await fresh.attach(phone);
      await serviceOf(fresh).syncNow();
      expect(fresh.transport.refused, isEmpty);
      expect(await dumpOf(fresh.phone.repo), await dumpOf(a.phone.repo));
    }, skip: _skip);
  });

  test('push token: set and cleared', () async {
    final (a, relayA) = await founder(661);
    await relayA.setPushToken(a.family.space, platform: 'fcm', token: 'x' * 40);
    await relayA.clearPushToken(a.family.space);
  }, skip: _skip);

  // Lot 6e4b: the relay of the job runs with a VAPID key, so it announces
  // UnifiedPush; a Web Push subscription is taken, replaced by an FCM token
  // and back, an endpoint of a private address is refused, and the target
  // is removed. No wake-up is sent here: no other device posts a batch.
  test('UnifiedPush: the VAPID key of /v1/info, a Web Push subscription '
      'registered and replaced, a private endpoint refused', () async {
    final (a, relayA) = await founder(662);
    final info = await relayA.info();
    expect(info.push.wakesUnifiedPush, isTrue, reason: 'RELAY_VAPID_KEY_FILE');
    expect(info.vapid, hasLength(87));
    // The generator of P-256, uncompressed: a point on the curve.
    final g = Uint8List.fromList([
      0x04,
      ...hexBytes(
        '6b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296',
      ),
      ...hexBytes(
        '4fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5',
      ),
    ]);
    final target = UnifiedPushTarget(
      'https://push.example.net/up/e2e',
      p256dh: unpaddedB64Url(base64.encode(g)),
      auth: unpaddedB64Url(base64.encode(List.filled(16, 7))),
    );
    final space = a.family.space;
    await relayA.setPush(space, target);
    await relayA.setPush(space, target); // the same again: no change
    await relayA.setPush(space, FcmTarget('f' * 40));
    await relayA.setPush(space, target);
    await expectLater(
      relayA.setPush(
        space,
        UnifiedPushTarget(
          'https://127.0.0.1/up/e2e',
          p256dh: target.p256dh,
          auth: target.auth,
        ),
      ),
      throwsA(isA<RelayRefused>()),
    );
    await relayA.clearPush(space);
  }, skip: _skip);

  // Lot 6e3: two apps through the services the screens call (the address
  // checked, a space started, the invitation, the join, the foreground
  // sync of AppState), each with one client per identity; then a restart
  // of the invited app keeps the keys of the blobs it read.
  test(
    'two apps: start, invite, join, a change and a photo each way, restart',
    () async {
      AppState appOf(Repository repo, Store store, InstallMark mark) =>
          AppState(
            repo,
            store: store,
            installMark: mark,
            relayClients: HttpRelayClients(crypto, IoServerHttp.new),
            thumbnailer: thumbnailHere,
            syncDelay: const Duration(days: 1),
            familyRelay: _url!,
          );
      Future<String> photoIn(Repository repo, String home, int width) async =>
          repo.addPhoto(
            home,
            processPhoto(jpegWithGps(width: width, orientation: 1)),
            roomId: await repo.createRoom(home, name: 'Room $width'),
          );
      Future<List<int>> bytesOf(Repository repo, String id) async {
        final file = repo.photoFile((await repo.photo(id))!);
        return file.existsSync() ? file.readAsBytesSync() : const [];
      }

      final repoA = await openRepository(seed: 671);
      final repoB = await openRepository(seed: 672);
      addTearDown(repoA.db.close);
      addTearDown(repoB.db.close);
      final a = appOf(repoA, MemoryStore(), MemoryInstallMark());
      await a.checkFamilyRelay();
      final ca = await a.familyContext(_address);
      final (deviceA, _) = await ca.start();
      await a.enterFamily(_address, deviceA);
      final homes = await TwoHomes.create(repoA);
      final fromA = await photoIn(repoA, homes.main, 40);
      await a.syncWithFamily();
      expect(a.familySync.failed || a.familySync.unreachable, isFalse);
      expect(await a.unsentChanges(), isEmpty);

      final storeB = MemoryStore();
      final markB = MemoryInstallMark();
      final b = appOf(repoB, storeB, markB);
      final cb = await b.familyContext(_address);
      final invitation = Invitation.parse(
        (await deviceA.invite('https://relay.example.com')).toText(),
      );
      final joining = JoiningPhone(
        crypto,
        cb.relay,
        invitation,
        id: cb.deviceId,
        keys: cb.keys,
        name: 'Sam',
      );
      final shown = await joining.claim();
      final claim = (await deviceA.request(invitation))!;
      await deviceA.admit(claim, typed: shown);
      await b.enterFamily(_address, await joining.join(now: cb.now));
      await b.syncWithFamily();
      expect(b.familySync.failed || b.familySync.unreachable, isFalse);
      expect(b.homes.map((h) => h.name), containsAll(['Main home']));
      expect(await bytesOf(repoB, fromA), await bytesOf(repoA, fromA));
      expect(await bytesOf(repoB, fromA), isNotEmpty);

      // And back: a change and a photo of the invited app.
      final fromB = await photoIn(repoB, homes.main, 72);
      await b.syncWithFamily();
      await a.syncWithFamily();
      expect(await bytesOf(repoA, fromB), await bytesOf(repoB, fromB));
      expect(await bytesOf(repoA, fromB), isNotEmpty);
      expect(
        (await repoA.rooms(homes.main)).map((r) => r.name),
        contains('Room 72'),
      );

      // The invited app restarts: a new state over the same database and
      // secure store; the keys of every blob it knows are still there.
      b.dispose();
      final again = appOf(repoB, storeB, markB);
      addTearDown(again.dispose);
      await again.syncWithFamily();
      expect(again.familySync.failed || again.familySync.unreachable, isFalse);
      final keys = StoredBlobKeys(SyncKeyStore(crypto, storeB, markB));
      for (final file in await repoB.referencedFiles()) {
        expect(await keys.of(file), isNotNull, reason: file);
      }
      a.dispose();
    },
    skip: _skip,
  );

  // A phone that left the family joins it again by a new invitation: the
  // real relay holds the old device id in the log of the space, so the phone
  // comes back under a new one (docs/protocol.md section 2.9).
  test(
    'a phone leaves the family and joins it again by a new invitation',
    () async {
      AppState appOf(Repository repo) => AppState(
        repo,
        store: MemoryStore(),
        installMark: MemoryInstallMark(),
        relayClients: HttpRelayClients(crypto, IoServerHttp.new),
        thumbnailer: thumbnailHere,
        syncDelay: const Duration(days: 1),
      );
      final repoA = await openRepository(seed: 681);
      final repoB = await openRepository(seed: 682);
      addTearDown(repoA.db.close);
      addTearDown(repoB.db.close);
      final a = appOf(repoA);
      addTearDown(a.dispose);
      final ca = await a.familyContext(_address);
      final (deviceA, _) = await ca.start();
      await a.enterFamily(_address, deviceA);
      await repoA.createHome(name: 'Cottage');
      await a.syncWithFamily();

      final b = appOf(repoB);
      addTearDown(b.dispose);
      Future<void> join() async {
        final cb = await b.familyContext(_address);
        final invitation = Invitation.parse(
          (await deviceA.invite('https://relay.example.com')).toText(),
        );
        final joining = JoiningPhone(
          crypto,
          cb.relay,
          invitation,
          id: cb.deviceId,
          keys: cb.keys,
          name: 'Sam',
        );
        final shown = await joining.claim();
        final claim = (await deviceA.request(invitation))!;
        await deviceA.admit(claim, typed: shown);
        await b.enterFamily(_address, await joining.join(now: cb.now));
        await b.syncWithFamily();
        expect(b.familySync.failed || b.familySync.unreachable, isFalse);
        expect(b.familySync.removed, isFalse);
      }

      await join();
      final first = repoB.deviceB64;
      expect(b.homes.map((h) => h.name), contains('Cottage'));
      await b.leaveFamily();
      expect(b.syncMode, SyncMode.alone);
      expect(repoB.deviceB64, isNot(first));
      await join();
      expect(b.syncMode, SyncMode.relay);
      expect(b.homes.map((h) => h.name), contains('Cottage'));
    },
    skip: _skip,
  );
}
