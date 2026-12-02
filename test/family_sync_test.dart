// SPDX-License-Identifier: AGPL-3.0-only

// Lot 6e2: the sync of the relay way as one call (FamilySync), against the
// in-memory relay: a round both ways, a cut answer sent again as the same
// batch, the pause of a 429, a phone behind the relay's retention that
// starts again from the snapshot, a new phone that starts from it, the
// snapshot made past its threshold, the orphan blobs, the purge of a home
// and its blobs, and recovery with one relay client per identity
// (docs/plan.md, lot 6; docs/protocol.md sections 2.4, 2.9 and 3.3).

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/domain/file_reference.dart';
import 'package:housecairn_mobile/domain/photos.dart';
import 'package:housecairn_mobile/sync/crypto/keys.dart';
import 'package:housecairn_mobile/sync/crypto/snapshot.dart';
import 'package:housecairn_mobile/sync/crypto/wire.dart';
import 'package:housecairn_mobile/sync/family/family_space.dart';
import 'package:housecairn_mobile/sync/family/family_sync.dart';
import 'package:housecairn_mobile/sync/family/relay_transport.dart';
import 'package:housecairn_mobile/sync/family/sealed_transport.dart';
import 'package:housecairn_mobile/sync/family/space_relay.dart';
import 'package:uuid/uuid.dart';

import 'support/family_fixture.dart';
import 'support/fakes.dart';
import 'support/fixture.dart';
import 'support/memory_relay.dart';
import 'support/sync_fixture.dart';

/// The service of [m], on the clock of its phone.
FamilySync serviceOf(Member m, {int snapshotEvery = 500}) => FamilySync(
  m.phone.repo,
  m.transport,
  snapshotEvery: snapshotEvery,
  now: m.phone.clock.now,
);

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

/// One photo in a room of [home]; returns its row id.
Future<String> photoIn(Member m, String home, {int width = 40}) async {
  final room = await m.phone.repo.createRoom(home, name: 'Photo room');
  return m.phone.repo.addPhoto(
    home,
    processPhoto(jpegWithGps(width: width, orientation: 1)),
    roomId: room,
  );
}

/// The blob id of the photo [id] on the phone of [m].
Future<String> blobOf(Member m, String id) async {
  final photo = (await m.phone.repo.photo(id))!;
  final file = FileReference.parse(photo.image, rowId: photo.id)!.file;
  return b64(SealedRelayTransport.blobIdOf(file)!);
}

Future<List<int>> bytesOf(Member m, String id) async {
  final photo = (await m.phone.repo.photo(id))!;
  final file = m.phone.repo.photoFile(photo);
  return file.existsSync() ? file.readAsBytesSync() : const [];
}

void main() {
  group('one round (FamilySync.syncNow)', () {
    test('a change and a photo of one phone reach the other', () async {
      final relay = MemoryRelay(crypto, now: () => testNow);
      final a = await founder(relay, 701);
      final homes = await TwoHomes.create(a.phone.repo);
      final photo = await photoIn(a, homes.main);
      final first = await serviceOf(a).syncNow();
      expect(first.report!.filesSent, 1);
      expect(first.pausedFor, isNull);

      final b = await Member.open(702);
      await invite(relay, a, b);
      final pulled = await serviceOf(b).syncNow();
      expect(pulled.report!.filesFetched, 1);
      expect(await dumpOf(b.phone.repo), await dumpOf(a.phone.repo));
      expect(await bytesOf(b, photo), await bytesOf(a, photo));
      expect(b.transport.refused, isEmpty);
    });

    test('two calls at once run one round', () async {
      final relay = MemoryRelay(crypto, now: () => testNow);
      final a = await founder(relay, 703);
      await TwoHomes.create(a.phone.repo);
      final service = serviceOf(a);
      final one = service.syncNow();
      final two = service.syncNow();
      expect(identical(await one, await two), isTrue);
      expect(relay.calls.where((c) => c == 'postBatch'), hasLength(1));
    });

    test('an answer lost after the relay stored the batch: the same bytes '
        'go again, nothing is stored twice and nothing is lost', () async {
      final relay = MemoryRelay(crypto, now: () => testNow);
      final a = await founder(relay, 705);
      final homes = await TwoHomes.create(a.phone.repo);
      final service = serviceOf(a);
      relay.loseAnswer.add('postBatch');
      await expectLater(service.syncNow(), throwsA(isA<RelayDown>()));
      expect(relay.allBatches(a.family.space), hasLength(1));
      expect(await a.phone.repo.outgoing(), isNotEmpty);

      // A change made meanwhile goes after the batch sent again.
      await a.phone.repo.createRoom(homes.main, name: 'Attic');
      await service.syncNow();
      expect(relay.calls, contains('postBatch:again'));
      expect(relay.allBatches(a.family.space), hasLength(2));
      expect(await a.phone.repo.outgoing(), isEmpty);

      final b = await Member.open(706);
      await invite(relay, a, b);
      await serviceOf(b).syncNow();
      expect(await dumpOf(b.phone.repo), await dumpOf(a.phone.repo));
    });

    test('the app restarts after an answer lost: the same seq and bytes go '
        'again from the database, the relay holds one batch', () async {
      final relay = MemoryRelay(crypto, now: () => testNow);
      final a = await founder(relay, 741);
      final homes = await TwoHomes.create(a.phone.repo);
      relay.loseAnswer.add('postBatch');
      await expectLater(serviceOf(a).syncNow(), throwsA(isA<RelayDown>()));
      final space = a.family.space;
      expect(relay.allBatches(space), hasLength(1));
      final seq = a.family.seq;

      // A restart: a new device, transport and service on the same database;
      // nothing of the first ones is left in memory.
      final reopened = await FamilyDevice.open(
        crypto,
        relay,
        space: space,
        id: a.id,
        keys: a.keys,
        now: now,
      );
      expect(reopened.seq, 0);
      await a.attach(reopened);
      await serviceOf(a).syncNow();
      expect(relay.calls, contains('postBatch:again'));
      expect(relay.allBatches(space), hasLength(1));
      expect(reopened.seq, seq);
      expect(await a.phone.repo.outgoing(), isEmpty);

      // The next change takes the next number, after one more restart.
      await a.attach(
        await FamilyDevice.open(
          crypto,
          relay,
          space: space,
          id: a.id,
          keys: a.keys,
          now: now,
        ),
      );
      await a.phone.repo.createRoom(homes.main, name: 'Attic');
      await serviceOf(a).syncNow();
      expect(relay.allBatches(space), hasLength(2));
      expect(a.family.seq, seq + 1);
      expect(a.transport.refused, isEmpty);

      final b = await Member.open(742);
      await invite(relay, a, b);
      await serviceOf(b).syncNow();
      expect(b.transport.refused, isEmpty);
      expect(await dumpOf(b.phone.repo), await dumpOf(a.phone.repo));
    });

    test('a 429: the round stops, no request goes before retry_after, then '
        'it goes on', () async {
      final relay = MemoryRelay(crypto, now: () => testNow);
      final a = await founder(relay, 707);
      await TwoHomes.create(a.phone.repo);
      final service = serviceOf(a);
      relay.busyNext = 30;
      final paused = await service.syncNow();
      expect(paused.pausedFor, const Duration(seconds: 30));
      expect(paused.report, isNull);
      final before = relay.calls.length;
      final still = await service.syncNow();
      expect(still.pausedFor, const Duration(seconds: 30));
      expect(relay.calls.length, before);
      a.phone.clock.advance(const Duration(seconds: 31));
      final done = await service.syncNow();
      expect(done.pausedFor, isNull);
      expect(done.report, isNotNull);
    });

    test('a 429 received by one service stops another on the same database '
        '(the app and the background task), until retry_after', () async {
      final relay = MemoryRelay(crypto, now: () => testNow);
      final a = await founder(relay, 708);
      await TwoHomes.create(a.phone.repo);
      relay.busyNext = 30;
      final paused = await serviceOf(a).syncNow();
      expect(paused.pausedFor, const Duration(seconds: 30));
      final before = relay.calls.length;
      final other = await serviceOf(a).syncNow();
      expect(other.pausedFor, const Duration(seconds: 30));
      expect(relay.calls.length, before, reason: 'no request in the pause');
      a.phone.clock.advance(const Duration(seconds: 31));
      final done = await serviceOf(a).syncNow();
      expect(done.pausedFor, isNull);
      expect(done.report, isNotNull);
      expect(await a.phone.repo.syncPausedUntil(), isNull);
    });
  });

  group('a leave marked while a round runs', () {
    test('no round starts once the leave is marked, so no pause the relay '
        'asks for is written; one is before it', () async {
      final relay = MemoryRelay(crypto, now: () => testNow);
      final a = await founder(relay, 709);
      await TwoHomes.create(a.phone.repo);
      await a.phone.repo.markLeavingFamily();
      relay.busyNext = 30;
      final before = relay.calls.length;
      final paused = await serviceOf(a).syncNow();
      expect(paused.aborted, isTrue);
      expect(paused.pausedFor, isNull);
      expect(relay.calls.length, before, reason: 'nothing asked of the relay');
      expect(await a.phone.repo.syncPausedUntil(), isNull);
      await a.phone.repo.doneLeavingFamily();
      relay.busyNext = 30;
      await serviceOf(a).syncNow();
      expect(await a.phone.repo.syncPausedUntil(), isNotNull);
    });

    test('the cursor is not written once the leave is marked: the round '
        'stops, and the next one goes on from the old cursor', () async {
      final relay = MemoryRelay(crypto, now: () => testNow);
      final a = await founder(relay, 710);
      final homes = await TwoHomes.create(a.phone.repo);
      await serviceOf(a).syncNow();
      final b = await Member.open(711);
      await invite(relay, a, b);
      await serviceOf(b).syncNow();
      await b.phone.repo.createRoom(homes.main, name: 'Cellar');
      await serviceOf(b).syncNow();
      final before = await a.phone.repo.syncCursor();
      await a.phone.repo.markLeavingFamily();
      await serviceOf(a).syncNow();
      expect(
        (await a.phone.repo.syncCursor())?.toString(),
        before?.toString(),
        reason: 'no cursor of the family left after the mark',
      );
      await a.phone.repo.doneLeavingFamily();
      await serviceOf(a).syncNow();
      expect(
        (await a.phone.repo.syncCursor())?.toString(),
        isNot(before?.toString()),
      );
    });
  });

  group('snapshots (2.4)', () {
    test('sent past the threshold only, never with changes waiting', () async {
      final relay = MemoryRelay(crypto, now: () => testNow);
      final a = await founder(relay, 711);
      final homes = await TwoHomes.create(a.phone.repo);
      final service = serviceOf(a, snapshotEvery: 3);
      expect((await service.syncNow()).snapshotSent, isFalse);
      for (final name in ['Attic', 'Cellar', 'Garage']) {
        await a.phone.repo.createRoom(homes.main, name: name);
        await service.syncNow();
      }
      // The phone's own batches come back to it on the next pull.
      await service.syncNow();
      expect((await relay.head(a.family.space)).snapshotCovers, greaterThan(0));
      final covers = (await relay.head(a.family.space)).snapshotCovers;

      // A change waiting: no snapshot, whatever the count.
      await a.phone.repo.createRoom(homes.main, name: 'Shed');
      expect(await service.sendSnapshotIfDue(), isFalse);
      expect((await relay.head(a.family.space)).snapshotCovers, covers);
    });

    test('a phone behind the retention of the relay gets 410, loads the '
        'snapshot and goes on after its covers', () async {
      final relay = MemoryRelay(crypto, now: () => testNow);
      final a = await founder(relay, 713);
      final homes = await TwoHomes.create(a.phone.repo);
      final serviceA = serviceOf(a, snapshotEvery: 1);
      await serviceA.syncNow();
      final b = await Member.open(714);
      await invite(relay, a, b);
      await serviceOf(b).syncNow();
      final bCursor = await b.phone.repo.syncCursor();

      for (final name in ['Attic', 'Cellar']) {
        await a.phone.repo.createRoom(homes.main, name: name);
        await serviceA.syncNow();
      }
      await serviceA.syncNow();
      final head = await relay.head(a.family.space);
      expect(head.snapshotCovers, greaterThan(bCursor!));
      relay.dropBatches(a.family.space, head.snapshotCovers);
      // One more change after the snapshot: in a batch only.
      await a.phone.repo.createRoom(homes.second, name: 'Porch');
      await serviceA.syncNow();

      await expectLater(
        relay.batches(a.family.space, after: bCursor),
        throwsA(isA<RelaySnapshotNeeded>()),
      );
      await serviceOf(b).syncNow();
      expect(b.transport.refused, isEmpty);
      expect(await dumpOf(b.phone.repo), await dumpOf(a.phone.repo));
      expect(await b.phone.repo.syncCursor(), greaterThan(head.snapshotCovers));
    });

    test('a new phone starts from the snapshot, photos included', () async {
      final relay = MemoryRelay(crypto, now: () => testNow);
      final a = await founder(relay, 715);
      final homes = await TwoHomes.create(a.phone.repo);
      final photo = await photoIn(a, homes.second);
      final serviceA = serviceOf(a, snapshotEvery: 1);
      await serviceA.syncNow();
      await serviceA.syncNow();
      final covers = (await relay.head(a.family.space)).snapshotCovers;
      expect(covers, greaterThan(0));
      relay.dropBatches(a.family.space, covers);

      final c = await Member.open(716);
      await invite(relay, a, c);
      final pulled = await serviceOf(c).syncNow();
      expect(c.transport.refused, isEmpty);
      expect(pulled.report!.filesFetched, 1);
      expect(await dumpOf(c.phone.repo), await dumpOf(a.phone.repo));
      expect(await bytesOf(c, photo), await bytesOf(a, photo));
    });

    test('the orphans are swept before the snapshot: what they free is what '
        'the snapshot needs', () async {
      var relayNow = testNow;
      final relay = MemoryRelay(crypto, now: () => relayNow);
      final a = await founder(relay, 761);
      await TwoHomes.create(a.phone.repo);
      await serviceOf(a, snapshotEvery: 1000).syncNow();
      const orphan = '11111111-2222-4333-8444-555555555581';
      await a.transport.putFile(
        'h',
        orphan,
        Uint8List(20000),
        sha256: '',
        type: '',
      );
      relayNow = testNow.add(const Duration(days: 8));
      // Room for nothing more than the orphan holds.
      final space = a.family.space;
      relay.limitBytes = (await relay.head(space)).usedBytes;

      final result = await serviceOf(a, snapshotEvery: 1).syncNow();
      expect(result.orphansDeleted, 1);
      expect(result.snapshotSent, isTrue);
      expect(result.snapshotRefused, isNull);
    });

    test('a snapshot the relay refuses does not stop the round: the result '
        'says it, and it is not sent again before the delay or the next '
        'threshold', () async {
      final relay = MemoryRelay(crypto, now: () => testNow);
      final a = await founder(relay, 763);
      final homes = await TwoHomes.create(a.phone.repo);
      await serviceOf(a, snapshotEvery: 1000).syncNow();
      final space = a.family.space;
      relay.limitBytes = (await relay.head(space)).usedBytes;
      final service = serviceOf(a, snapshotEvery: 1);
      int refusals() =>
          relay.calls.where((c) => c == 'putSnapshot:refused').length;

      final first = await service.syncNow();
      expect(first.report, isNotNull);
      expect(first.snapshotSent, isFalse);
      expect(first.snapshotRefused, 'too_large');
      expect(refusals(), 1);

      // The next rounds do not rebuild and send it again.
      final second = await service.syncNow();
      expect(second.snapshotRefused, isNull);
      expect(second.snapshotSent, isFalse);
      expect(refusals(), 1);

      // After the delay, once more.
      a.phone.clock.advance(
        FamilySync.snapshotRetryAfter + const Duration(minutes: 1),
      );
      expect((await service.syncNow()).snapshotRefused, 'too_large');
      expect(refusals(), 2);

      // One more batch since the refusal, the threshold of this service:
      // no waiting for the delay.
      relay.limitBytes = 2 * 1024 * 1024 * 1024;
      await a.phone.repo.createRoom(homes.main, name: 'Attic');
      await service.syncNow();
      final again = await service.syncNow();
      expect(
        relay.calls.where((c) => c == 'putSnapshot'),
        hasLength(1),
        reason: 'snapshotSent: ${again.snapshotSent}',
      );
    });

    test('410 from the start with no snapshot: SnapshotUnavailable', () async {
      final relay = MemoryRelay(crypto, now: () => testNow);
      final a = await founder(relay, 717);
      await TwoHomes.create(a.phone.repo);
      await serviceOf(a).syncNow();
      relay.dropBatches(a.family.space, 1);
      final b = await Member.open(718);
      await invite(relay, a, b);
      await expectLater(
        serviceOf(b).syncNow(),
        throwsA(isA<SnapshotUnavailable>()),
      );
    });
  });

  group('blobs (2.9)', () {
    test(
      'over the quota the photo stays not synced and its row is sent',
      () async {
        final relay = MemoryRelay(crypto, now: () => testNow);
        final a = await founder(relay, 721);
        final homes = await TwoHomes.create(a.phone.repo);
        relay.full = true;
        final photo = await photoIn(a, homes.main);
        final result = await serviceOf(a).syncNow();
        expect(result.report!.filesSent, 0);
        expect(
          (await a.phone.repo.fileProblems()).values,
          contains('quota_exceeded'),
        );
        final b = await Member.open(722);
        await invite(relay, a, b);
        await serviceOf(b).syncNow();
        expect(await b.phone.repo.photo(photo), isNotNull);
        expect(await bytesOf(b, photo), isEmpty);
      },
    );

    test('a 429 then a 503 on the upload of a photo: it stays waiting and '
        'goes up at a later round, never failed', () async {
      final relay = MemoryRelay(crypto, now: () => testNow);
      final a = await founder(relay, 771);
      final homes = await TwoHomes.create(a.phone.repo);
      await photoIn(a, homes.main);
      relay.putBlobErrors.addAll([
        const RelayRateLimited(retryAfter: 5),
        const RelayRefused('unavailable'),
      ]);
      final service = serviceOf(a);

      expect((await service.syncNow()).report!.filesSent, 0);
      expect(await a.phone.repo.fileProblems(), isEmpty);
      expect(relay.allBlobs(a.family.space), isEmpty);

      a.phone.clock.advance(const Duration(minutes: 1));
      expect((await service.syncNow()).report!.filesSent, 0);
      expect(await a.phone.repo.fileProblems(), isEmpty);

      a.phone.clock.advance(const Duration(minutes: 5));
      expect((await service.syncNow()).report!.filesSent, 1);
      expect(relay.allBlobs(a.family.space), hasLength(1));
      expect(await a.phone.repo.fileProblems(), isEmpty);
    });

    test('an orphan older than 7 days is deleted; a referenced blob and a '
        'young orphan are kept', () async {
      var relayNow = testNow;
      final relay = MemoryRelay(crypto, now: () => relayNow);
      final a = await founder(relay, 723);
      final homes = await TwoHomes.create(a.phone.repo);
      final photo = await photoIn(a, homes.main);
      final service = serviceOf(a);
      await service.syncNow();
      // An upload whose batch never came.
      const orphan = '11111111-2222-4333-8444-555555555555';
      const young = '66666666-7777-4888-8999-aaaaaaaaaaaa';
      await a.transport.putFile(
        'h',
        orphan,
        Uint8List(10),
        sha256: '',
        type: '',
      );
      relayNow = testNow.add(const Duration(days: 6, hours: 23));
      await a.transport.putFile(
        'h',
        young,
        Uint8List(10),
        sha256: '',
        type: '',
      );
      // The age is the relay's: its clock is what moved.
      relayNow = testNow.add(const Duration(days: 8));
      final space = a.family.space;
      expect(await service.sweepOrphans(), 1);
      final left = relay.allBlobs(space).keys.toSet();
      expect(left, contains(await blobOf(a, photo)));
      expect(left, contains(b64(SealedRelayTransport.blobIdOf(young)!)));
      expect(
        left,
        isNot(contains(b64(SealedRelayTransport.blobIdOf(orphan)!))),
      );
    });

    test('a blob a row waiting in pending refers to is kept, however old; '
        'one no row refers to goes', () async {
      var relayNow = testNow;
      final relay = MemoryRelay(crypto, now: () => relayNow);
      final a = await founder(relay, 751);
      final homes = await TwoHomes.create(a.phone.repo);
      final service = serviceOf(a);
      await service.syncNow();
      const parkedByBlob = '11111111-2222-4333-8444-555555555551';
      const parkedByText = '11111111-2222-4333-8444-555555555552';
      const nobody = '11111111-2222-4333-8444-555555555553';
      for (final id in [parkedByBlob, parkedByText, nobody]) {
        await a.transport.putFile(
          homes.main,
          id,
          Uint8List(10),
          sha256: '',
          type: '',
        );
      }
      // Two operations of a type this version does not know, kept in
      // `pending`: one with the reference of a batch, one with the text of
      // section 2.10.
      var n = 0;
      for (final fields in [
        {
          'file': {
            'blob': b64(SealedRelayTransport.blobIdOf(parkedByBlob)!),
            'key': b64(Uint8List(32)),
            'size': 10,
          },
        },
        {'file': '{"file": "$parkedByText", "size": 10}'},
      ]) {
        await a.phone.repo.db.customStatement(
          'INSERT INTO pending (key, entity, home_id, body) '
          'VALUES (?, ?, ?, ?)',
          [
            'k${n++}',
            'tasks.attachment',
            Uint8List.fromList(Uuid.parse(homes.main)),
            jsonEncode({'t': 'tasks.attachment', 'f': fields}),
          ],
        );
      }
      expect(
        await a.phone.repo.referencedFiles(),
        containsAll([parkedByBlob, parkedByText]),
      );
      relayNow = testNow.add(const Duration(days: 8));
      expect(await service.sweepOrphans(), 1);
      expect(relay.allBlobs(a.family.space).keys.toSet(), {
        b64(SealedRelayTransport.blobIdOf(parkedByBlob)!),
        b64(SealedRelayTransport.blobIdOf(parkedByText)!),
      });
    });

    test('the age of a blob is the relay\'s: a phone clock ahead deletes '
        'nothing young, a phone clock behind keeps nothing old', () async {
      var relayNow = testNow;
      final relay = MemoryRelay(crypto, now: () => relayNow);
      final a = await founder(relay, 753);
      await TwoHomes.create(a.phone.repo);
      final service = serviceOf(a);
      await service.syncNow();
      const orphan = '11111111-2222-4333-8444-555555555561';
      await a.transport.putFile(
        'h',
        orphan,
        Uint8List(10),
        sha256: '',
        type: '',
      );
      // The phone's clock runs 8 days ahead of the relay's.
      a.phone.clock.advance(const Duration(days: 8));
      relayNow = testNow.add(const Duration(hours: 1));
      expect(await service.sweepOrphans(), 0);
      expect(relay.allBlobs(a.family.space), isNotEmpty);
      // The relay's clock is what says it is old, the phone's behind.
      relayNow = testNow.add(const Duration(days: 8));
      a.phone.clock.advance(-const Duration(days: 8));
      expect(await service.sweepOrphans(), 1);
    });

    test('a relay that gives no clock: a phone whose clock is ahead of '
        'the newest blob deletes nothing', () async {
      var relayNow = testNow;
      final relay = MemoryRelay(crypto, now: () => relayNow)..sendsDate = false;
      final a = await founder(relay, 755);
      await TwoHomes.create(a.phone.repo);
      final service = serviceOf(a);
      await service.syncNow();
      const orphan = '11111111-2222-4333-8444-555555555571';
      await a.transport.putFile(
        'h',
        orphan,
        Uint8List(10),
        sha256: '',
        type: '',
      );
      // Young on the relay's clock, old on the phone's, which is ahead.
      relayNow = testNow.add(const Duration(hours: 1));
      a.phone.clock.advance(const Duration(days: 8));
      expect(await service.sweepOrphans(), 0);
      expect(relay.allBlobs(a.family.space), isNotEmpty);
    });

    test('a purge deletes the blobs of the home at once and usage goes '
        'down by their size', () async {
      final relay = MemoryRelay(crypto, now: () => testNow);
      final a = await founder(relay, 725);
      final homes = await TwoHomes.create(a.phone.repo);
      final kept = await photoIn(a, homes.main);
      final gone = await photoIn(a, homes.second, width: 56);
      final service = serviceOf(a);
      await service.syncNow();
      final space = a.family.space;
      final goneBlob = await blobOf(a, gone);
      final goneSize = relay.allBlobs(space)[goneBlob]!.length;
      final before = (await relay.head(space)).usedBytes;
      expect(await service.purgeHome(homes.second), 1);
      expect(relay.allBlobs(space).keys, [await blobOf(a, kept)]);
      expect((await relay.head(space)).usedBytes, before - goneSize);
      await service.syncNow();
      expect(await a.phone.repo.isPurged(homes.second), isTrue);
    });
  });

  test('recovery: the records of the recovery key go through a client of '
      'that identity', () async {
    final relay = MemoryRelay(crypto, now: () => testNow);
    final a = await Member.open(731);
    final (device, code) = await FamilyDevice.create(
      crypto,
      relay,
      id: a.id,
      keys: a.keys,
      now: now,
    );
    await a.attach(device);
    final fresh = await Member.open(732);
    final asked = <Uint8List>[];
    final phone = await FamilyDevice.recover(
      crypto,
      relay,
      code,
      id: fresh.id,
      keys: fresh.keys,
      now: now,
      lost: [a.id],
      relayOf: (Uint8List id, DeviceKeys keys) {
        asked.add(id);
        return relay;
      },
    );
    expect(asked, hasLength(1));
    expect(b64(asked.single), b64(code.member(crypto).id));
    expect(phone.isAdmin, isTrue);
    expect(phone.state.device(a.id)!.removed, isTrue);
  });

  test('recovery after the relay dropped the batches a snapshot covers: the '
      'lost phone\'s batches stay valid, from the snapshot\'s vv and the '
      'batches after it', () async {
    final relay = MemoryRelay(crypto, now: () => testNow);
    final a = await Member.open(735);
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
    // The snapshot is made by another phone of the family, which stays.
    final b = await Member.open(737);
    await invite(relay, a, b);
    final serviceB = serviceOf(b, snapshotEvery: 1);
    await serviceB.syncNow();
    await serviceB.syncNow();
    final space = a.family.space;
    final covers = (await relay.head(space)).snapshotCovers;
    expect(covers, greaterThan(0));
    final snapshot = Snapshot.peek((await relay.snapshot(space))!);
    expect(b64(snapshot.device), b64(b.id));
    expect(snapshot.vv[b64(a.id)], greaterThan(0));
    relay.dropBatches(space, covers);
    await expectLater(
      relay.batches(space),
      throwsA(isA<RelaySnapshotNeeded>()),
    );
    // One batch of the lost phone after the snapshot: in a batch only.
    await a.phone.repo.createRoom(homes.main, name: 'Attic');
    await serviceOf(a).syncNow();

    final fresh = await Member.open(736);
    final phone = await FamilyDevice.recover(
      crypto,
      relay,
      code,
      id: fresh.id,
      keys: fresh.keys,
      now: now,
      lost: [a.id],
    );
    expect(phone.state.device(a.id)!.removed, isTrue);
    expect(phone.state.acceptsBatch(a.id, a.family.seq), isTrue);
    expect(phone.state.acceptsBatch(a.id, a.family.seq + 1), isFalse);
    await fresh.attach(phone);
    await serviceOf(fresh).syncNow();
    expect(fresh.transport.refused, isEmpty);
    expect(await dumpOf(fresh.phone.repo), await dumpOf(a.phone.repo));
  });

  test('a blob listed with a created time no date holds is a bad answer', () {
    for (final created in [-1, 8640000000001, 1 << 62]) {
      expect(
        () => RelayBlob.fromJson({
          'id': b64(Uint8List(16)),
          'size': 1,
          'created': created,
        }),
        throwsA(
          isA<RelayRefused>().having((e) => e.code, 'code', 'bad_answer'),
        ),
      );
    }
    expect(
      RelayBlob.fromJson({
        'id': b64(Uint8List(16)),
        'size': 1,
        'created': 8640000000000,
      }).created.year,
      275760,
    );
  });
}
