// SPDX-License-Identifier: AGPL-3.0-only

// Lot 5b2: the photos of the family as blobs through the sealed transport,
// the six-digit code typed on the admin phone, and recovery that removes
// the lost phone (docs/plan.md, lot 5, acceptance; docs/protocol.md
// section 2.9).

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/domain/file_reference.dart';
import 'package:housecairn_mobile/domain/photos.dart';
import 'package:housecairn_mobile/sync/crypto/batch.dart';
import 'package:housecairn_mobile/sync/crypto/wire.dart';
import 'package:housecairn_mobile/sync/family/family_space.dart';
import 'package:housecairn_mobile/sync/family/recovery.dart';
import 'package:housecairn_mobile/sync/family/sealed_transport.dart';
import 'package:housecairn_mobile/sync/transport.dart';

import 'support/family_fixture.dart';
import 'support/fakes.dart';
import 'support/fixture.dart';
import 'support/memory_relay.dart';
import 'support/sync_fixture.dart';

/// One photo in a room of each home of [homes], each of other bytes;
/// returns their row ids.
Future<List<String>> photosIn(Member m, TwoHomes homes) async {
  final ids = <String>[];
  var width = 40;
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
  group('photos as blobs (2.9)', () {
    test('an invited phone receives both homes and their photos; the relay '
        'holds only blobs it cannot read', () async {
      final relay = MemoryRelay(crypto);
      final a = await founder(relay, 81);
      final homes = await TwoHomes.create(a.phone.repo);
      final ids = await photosIn(a, homes);
      final report = await a.phone.sync();
      expect(report.filesSent, 2);
      final blobs = relay.allBlobs(a.family.space);
      expect(blobs, hasLength(2));
      final original = await photoBytes(a, ids);
      for (final blob in blobs.values) {
        expect(blob.sublist(0, 4), ascii('HCF1'));
        // No plaintext photo in the blob: its first bytes are not there.
        for (final bytes in original.values) {
          expect(_contains(blob, bytes.sublist(0, 32)), isFalse);
        }
      }
      // The batch carries the reference of section 2.2, its key included,
      // only inside the sealed batch.
      for (final bytes in relay.allBatches(a.family.space)) {
        expect(_contains(bytes, ascii('"key"')), isFalse);
      }

      final b = await Member.open(82);
      await invite(relay, a, b);
      final pulled = await b.phone.sync();
      expect(pulled.filesFetched, 2);
      expect(await dumpOf(b.phone.repo), await dumpOf(a.phone.repo));
      expect(await photoBytes(b, ids), original);
      for (final id in ids) {
        final photo = (await b.phone.repo.photo(id))!;
        expect(
          b.phone.repo.thumbnailOfRow(photo.homeId, id).existsSync(),
          isTrue,
        );
      }
      expect(b.transport.refused, isEmpty);
    });

    test('a photo made on the invited phone reaches the first one', () async {
      final relay = MemoryRelay(crypto);
      final a = await founder(relay, 83);
      final homes = await TwoHomes.create(a.phone.repo);
      await a.phone.sync();
      final b = await Member.open(84);
      await invite(relay, a, b);
      await b.phone.sync();
      final ids = await photosIn(b, homes);
      await b.phone.sync();
      await a.phone.sync();
      expect(await photoBytes(a, ids), await photoBytes(b, ids));
      expect(await dumpOf(a.phone.repo), await dumpOf(b.phone.repo));
    });

    test('a blob swapped, changed or cut by the relay is refused and the '
        'photo waits; the row is kept', () async {
      final relay = MemoryRelay(crypto);
      final a = await founder(relay, 85);
      final homes = await TwoHomes.create(a.phone.repo);
      final ids = await photosIn(a, homes);
      await a.phone.sync();
      final space = a.family.space;
      final names = relay.allBlobs(space).keys.toList();
      final first = relay.allBlobs(space)[names[0]]!;
      final second = relay.allBlobs(space)[names[1]]!;
      // Swapped: each blob under the other's id.
      relay.forgeBlob(space, unb64(names[0], length: 16), second);
      relay.forgeBlob(space, unb64(names[1], length: 16), first);

      final b = await Member.open(86);
      await invite(relay, a, b);
      await b.phone.sync();
      expect(b.transport.refused, isNotEmpty);
      final onB = await photoBytes(b, ids);
      expect(onB.values.every((bytes) => bytes.isEmpty), isTrue);
      // The rows came all the same.
      for (final id in ids) {
        expect(await b.phone.repo.photo(id), isNotNull);
      }

      // Cut before its last chunk, and one byte changed.
      final c = await Member.open(87);
      await invite(relay, a, c);
      relay.forgeBlob(
        space,
        unb64(names[0], length: 16),
        Uint8List.sublistView(first, 0, first.length - 10),
      );
      relay.forgeBlob(
        space,
        unb64(names[1], length: 16),
        Uint8List.fromList(second)..[40] ^= 1,
      );
      await c.phone.sync();
      expect(c.transport.refused, hasLength(2));
      expect(
        (await photoBytes(c, ids)).values.every((bytes) => bytes.isEmpty),
        isTrue,
      );
    });

    test('the blob id is the UUID of the file, and a file that is not named '
        'by a UUID is refused', () async {
      final relay = MemoryRelay(crypto);
      final a = await founder(relay, 88);
      const file = '0b7f2e3c-1d4a-4c8e-9f10-2a3b4c5d6e7f';
      expect(
        b64(SealedRelayTransport.blobIdOf(file)!),
        b64(
          Uint8List.fromList([
            0x0b, 0x7f, 0x2e, 0x3c, 0x1d, 0x4a, 0x4c, 0x8e, //
            0x9f, 0x10, 0x2a, 0x3b, 0x4c, 0x5d, 0x6e, 0x7f,
          ]),
        ),
      );
      expect(SealedRelayTransport.blobIdOf('not-a-uuid'), isNull);
      await expectLater(
        a.transport.putFile('h', 'x', Uint8List(3), sha256: '', type: ''),
        throwsA(isA<FileRefused>()),
      );
      // A blob the phone has no key for is not fetched.
      await expectLater(
        a.transport.getFile('h', file),
        throwsA(isA<FileNotFound>()),
      );
    });

    test('over the quota the photo stays marked not synced, and its row is '
        'still sent', () async {
      final relay = MemoryRelay(crypto)..full = false;
      final a = await founder(relay, 89);
      final homes = await TwoHomes.create(a.phone.repo);
      relay.full = true;
      final ids = await photosIn(a, homes);
      final report = await a.phone.sync();
      expect(report.filesSent, 0);
      expect(relay.allBlobs(a.family.space), isEmpty);
      final b = await Member.open(90);
      await invite(relay, a, b);
      await b.phone.sync();
      for (final id in ids) {
        expect(await b.phone.repo.photo(id), isNotNull);
      }
      expect(
        (await photoBytes(b, ids)).values.every((bytes) => bytes.isEmpty),
        isTrue,
      );
    });

    test('a deleted file is deleted from the relay, and a second delete is '
        'done', () async {
      final relay = MemoryRelay(crypto);
      final a = await founder(relay, 91);
      final homes = await TwoHomes.create(a.phone.repo);
      final ids = await photosIn(a, homes);
      await a.phone.sync();
      final photo = (await a.phone.repo.photo(ids.first))!;
      final file = FileReference.parse(photo.image, rowId: photo.id)!.file;
      await a.transport.deleteFile(homes.main, file);
      await a.transport.deleteFile(homes.main, file);
      expect(relay.allBlobs(a.family.space), hasLength(1));
    });
  });

  group('the six-digit code (2.7)', () {
    test('admit refuses a code that is not the one of the request; the '
        'right one adds the phone', () async {
      final relay = MemoryRelay(crypto);
      final a = await founder(relay, 92);
      final b = await Member.open(93);
      final (joining, request) = await claim(relay, a, b);
      final wrong = request.code == '000000' ? '000001' : '000000';
      final records = a.family.state.length;
      for (final typed in [wrong, '', '12345', 'abcdef']) {
        await expectLater(
          a.family.admit(request, typed: typed),
          throwsA(isA<WrongCode>()),
        );
      }
      expect((await relay.log(a.family.space)).length, records);
      await a.family.admit(request, typed: ' ${request.code} ');
      await b.attach(await joining.join(now: now));
      expect(b.family.state.device(b.id), isNotNull);
    });
  });

  group('recovery from the code alone', () {
    test('a new install gets every row and photo of both homes back, is an '
        'admin, and the lost phone opens no batch of the new epoch', () async {
      final relay = MemoryRelay(crypto);
      final a = await Member.open(94);
      final (device, code) = await FamilyDevice.create(
        crypto,
        relay,
        id: a.id,
        keys: a.keys,
        now: now,
      );
      await a.attach(device);
      final homes = await TwoHomes.create(a.phone.repo);
      final ids = await photosIn(a, homes);
      await a.phone.sync();
      final text = code.text(crypto);

      // A is lost. A new install with the code alone.
      final fresh = await Member.open(95);
      await fresh.attach(
        await FamilyDevice.recover(
          crypto,
          relay,
          RecoveryCode.parse(crypto, text),
          id: fresh.id,
          keys: fresh.keys,
          now: now,
          lost: [a.id],
        ),
      );
      expect(fresh.family.isAdmin, isTrue);
      expect(fresh.family.state.device(a.id)!.removed, isTrue);
      expect(fresh.family.state.epoch, 2);
      final report = await fresh.phone.sync();
      expect(report.filesFetched, 2);
      expect(await dumpOf(fresh.phone.repo), await dumpOf(a.phone.repo));
      expect(await photoBytes(fresh, ids), await photoBytes(a, ids));
      // The batches A sent before stay valid: none was refused.
      expect(fresh.transport.refused, isEmpty);

      // Both homes change under the new epoch.
      await fresh.phone.repo.createRoom(homes.main, name: 'Garage');
      await fresh.phone.repo.createRoom(homes.second, name: 'Shed');
      await fresh.phone.sync();
      final epochTwo = [
        for (final bytes in relay.allBatches(fresh.family.space))
          if (Batch.peek(bytes).epoch == 2) bytes,
      ];
      expect(epochTwo, isNotEmpty);
      expect(a.family.epochKeys.keys, [1]);
      for (final bytes in epochTwo) {
        expect(() => a.family.openBatch(bytes), throwsA(isA<FormatRejected>()));
      }
      // The relay gives the lost phone nothing more, and refuses its batches.
      await expectLater(a.family.refreshKeys(), throwsA(isA<Exception>()));
      await a.phone.repo.createRoom(homes.main, name: 'Lost');
      final pushed = a.family.seal([
        {'t': 'rooms.room', 'h': homes.main, 'id': 'x', 'k': 'put', 'c': '1'},
      ], sv: 1);
      await expectLater(
        relay.postBatch(fresh.family.space, pushed),
        throwsA(isA<Exception>()),
      );
    });

    test('a recovery stopped after the add goes on: the device is not added '
        'twice', () async {
      final relay = MemoryRelay(crypto);
      final a = await Member.open(96);
      final (device, code) = await FamilyDevice.create(
        crypto,
        relay,
        id: a.id,
        keys: a.keys,
        now: now,
      );
      await a.attach(device);
      final fresh = await Member.open(97);
      relay.failNext.add('appendRecord:admin');
      await expectLater(
        FamilyDevice.recover(
          crypto,
          relay,
          code,
          id: fresh.id,
          keys: fresh.keys,
          now: now,
        ),
        throwsA(isA<RelayDown>()),
      );
      final phone = await FamilyDevice.recover(
        crypto,
        relay,
        code,
        id: fresh.id,
        keys: fresh.keys,
        now: now,
        lost: [a.id],
      );
      expect(phone.isAdmin, isTrue);
      final adds = [
        for (final r in await relay.log(phone.space))
          if (r.type == 'add') r,
      ];
      expect(adds, hasLength(1));
      expect(phone.state.device(a.id)!.removed, isTrue);
    });
  });
}

bool _contains(List<int> haystack, List<int> needle) {
  outer:
  for (var i = 0; i + needle.length <= haystack.length; i++) {
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) continue outer;
    }
    return true;
  }
  return false;
}
