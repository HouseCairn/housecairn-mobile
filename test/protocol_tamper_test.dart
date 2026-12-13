// SPDX-License-Identifier: AGPL-3.0-only

// Tampering with the byte formats of docs/protocol.md (lot 5): each change is
// refused, and for the reason the protocol gives. Where the signature would
// catch a change first, the changed bytes are signed again by the device,
// so that the next check (the additional data, the FINAL chunk, the size) is
// the one shown to hold.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/core/crypto.dart';
import 'package:housecairn_mobile/core/sodium_crypto.dart';
import 'package:housecairn_mobile/sync/crypto/backup.dart';
import 'package:housecairn_mobile/sync/crypto/batch.dart';
import 'package:housecairn_mobile/sync/crypto/blob.dart';
import 'package:housecairn_mobile/sync/crypto/envelope.dart';
import 'package:housecairn_mobile/sync/crypto/keys.dart';
import 'package:housecairn_mobile/sync/crypto/snapshot.dart';
import 'package:housecairn_mobile/sync/crypto/wire.dart';

Matcher rejected(String reason) =>
    throwsA(isA<FormatRejected>().having((e) => e.reason, 'reason', reason));

Uint8List flipped(Uint8List bytes, int offset) =>
    Uint8List.fromList(bytes)..[offset] ^= 1;

void main() {
  final crypto = SodiumCrypto();
  final space = crypto.randomBytes(16);
  final device = crypto.randomBytes(16);
  final signer = crypto.signKeyPair();
  final epoch = EpochKey.random(crypto, 1);

  Uint8List resign(Uint8List withoutSignature) => concat([
    withoutSignature,
    crypto.sign(secretKey: signer.secretKey, message: withoutSignature),
  ]);

  Uint8List unsigned(Uint8List bytes) =>
      Uint8List.sublistView(bytes, 0, bytes.length - 64);

  group('batch', () {
    final header = BatchHeader(
      space: space,
      epoch: 1,
      device: device,
      seq: 3,
      sv: 13,
    );
    final bytes = Batch.encode(
      crypto,
      header: header,
      ops: [
        {'t': 'rooms.room', 'k': 'put'},
      ],
      batchKey: epoch.batchKey(crypto),
      signSecretKey: signer.secretKey,
    );
    final headerLength = header.toBytes().length;

    Batch open(Uint8List data) => Batch.open(
      crypto,
      data,
      space: space,
      signPublicKey: signer.publicKey,
      batchKey: epoch.batchKey(crypto),
    );

    test('a changed byte of the header, ciphertext or signature', () {
      expect(open(bytes).ops, hasLength(1));
      // A digit of the header: "seq":3 becomes "seq":2, still a header.
      final seq = utf8.decode(header.toBytes()).indexOf('"seq":3') + 6;
      for (final offset in [
        6 + seq, // the header
        6 + headerLength + 30, // the ciphertext
        bytes.length - 10, // the signature
      ]) {
        expect(() => open(flipped(bytes, offset)), rejected('batch signature'));
      }
    });

    test('a header changed and signed again does not open: it is the ad', () {
      // "seq": 3 becomes "seq": 2, a valid header the device signs again.
      final text = utf8
          .decode(header.toBytes())
          .replaceFirst('"seq":3', '"seq":2');
      final changed = concat([
        Batch.magic,
        u16(headerLength),
        utf8.encode(text),
        Uint8List.sublistView(bytes, 6 + headerLength, bytes.length - 64),
      ]);
      expect(() => open(resign(changed)), rejected('batch does not open'));
    });

    test('a batch over 256 KiB after padding is neither made nor read', () {
      final big = [
        {'f': 'x' * (256 * 1024)},
      ];
      expect(
        () => Batch.encode(
          crypto,
          header: header,
          ops: big,
          batchKey: epoch.batchKey(crypto),
          signSecretKey: signer.secretKey,
        ),
        throwsArgumentError,
      );
    });
  });

  group('snapshot', () {
    final header = SnapshotHeader(
      space: space,
      epoch: 1,
      device: device,
      covers: 9,
      vv: {b64(device): 3},
      sv: 13,
    );
    final plaintext = Uint8List.fromList(
      List<int>.generate(2 * streamChunk + 10, (i) => i % 251),
    );
    final bytes = Snapshot.encode(
      crypto,
      header: header,
      plaintext: plaintext,
      snapshotKey: epoch.snapshotKey(crypto),
      signSecretKey: signer.secretKey,
    );
    final before = 6 + header.toBytes().length + streamHeaderBytes;

    Snapshot open(Uint8List data) => Snapshot.open(
      crypto,
      data,
      space: space,
      signPublicKey: signer.publicKey,
      snapshotKey: epoch.snapshotKey(crypto),
    );

    test('opens, and a changed byte anywhere is refused', () {
      expect(open(bytes).plaintext, plaintext);
      // "covers":9 becomes "covers":8, still a header.
      final covers =
          6 + utf8.decode(header.toBytes()).indexOf('"covers":9') + 9;
      for (final offset in [covers, before - 2, before + 5, bytes.length - 1]) {
        expect(
          () => open(flipped(bytes, offset)),
          rejected('snapshot signature'),
        );
      }
    });

    test('cut before FINAL, signed again', () {
      final cut = Uint8List.sublistView(
        bytes,
        0,
        before + 2 * (streamChunk + streamOverhead),
      );
      expect(() => open(resign(cut)), rejected('stream ends before FINAL'));
    });

    test('a changed chunk, signed again, does not open', () {
      final changed = flipped(unsigned(bytes), before + streamChunk + 40);
      expect(
        () => open(resign(changed)),
        throwsA(isA<FormatRejected>().having((e) => e.chunk, 'chunk', 1)),
      );
    });

    test('another stream header, signed again: the first chunk fails', () {
      final changed = flipped(unsigned(bytes), before - 1);
      expect(
        () => open(resign(changed)),
        throwsA(isA<FormatRejected>().having((e) => e.chunk, 'chunk', 0)),
      );
    });
  });

  group('blob', () {
    final key = Blob.newKey(crypto);
    final id = Blob.newId(crypto);
    final otherId = Blob.newId(crypto);
    final file = Uint8List.fromList(
      List<int>.generate(streamChunk + 100, (i) => i * 7 % 256),
    );
    final bytes = Blob.encode(
      crypto,
      space: space,
      blobId: id,
      blobKey: key,
      file: file,
    );

    Uint8List open(
      Uint8List data, {
      Uint8List? blobId,
      Uint8List? inSpace,
      int? size,
    }) => Blob.open(
      crypto,
      data,
      space: inSpace ?? space,
      blobId: blobId ?? id,
      blobKey: key,
      size: size ?? file.length,
    );

    test('opens to the file', () {
      expect(open(bytes), file);
    });

    test('swapped blobs: another id or another space', () {
      final other = Blob.encode(
        crypto,
        space: space,
        blobId: otherId,
        blobKey: key,
        file: file,
      );
      // The relay serves the blob of [otherId] for [id].
      expect(() => open(other), rejected('stream chunk does not open'));
      expect(
        () => open(bytes, inSpace: crypto.randomBytes(16)),
        rejected('stream chunk does not open'),
      );
    });

    test('cut before FINAL', () {
      final cut = Uint8List.sublistView(bytes, 0, 28 + streamChunk + 17);
      expect(() => open(cut, size: 10), rejected('stream ends before FINAL'));
    });

    test('another size than its reference', () {
      expect(
        () => open(bytes, size: file.length + 1),
        rejected('blob is not of the size of its reference'),
      );
      expect(
        () => open(bytes, size: file.length - 1),
        rejected('blob is not of the size of its reference'),
      );
      expect(
        () => open(bytes, size: 10),
        rejected('blob is not of the size of its reference'),
      );
    });

    test('a changed byte of the header or of a chunk', () {
      expect(() => open(flipped(bytes, 2)), rejected('blob magic'));
      expect(
        () => open(flipped(bytes, 10)),
        rejected('stream chunk does not open'),
      );
      expect(
        () => open(flipped(bytes, bytes.length - 3)),
        rejected('stream chunk does not open'),
      );
    });

    test('a chunk after FINAL', () {
      // A stream whose first chunk is FINAL, then one more chunk.
      final stream = crypto.streamPush(key);
      final ad = concat([Blob.magic, space, id]);
      final forged = concat([
        Blob.magic,
        stream.header,
        stream.push(
          crypto.pad(Uint8List(10), streamChunk),
          additionalData: ad,
          tag: StreamTag.finalChunk,
        ),
        stream.push(Uint8List(streamChunk), tag: StreamTag.finalChunk),
      ]);
      stream.close();
      expect(
        () => open(forged, size: streamChunk + 10),
        rejected('stream chunk tag'),
      );
    });

    test('a file over 20 MiB is not made', () {
      expect(
        () => Blob.encode(
          crypto,
          space: space,
          blobId: id,
          blobKey: key,
          file: Uint8List(Blob.maxFile + 1),
        ),
        throwsArgumentError,
      );
    });
  });

  group('envelope', () {
    final recipient = crypto.boxKeyPair();
    final admin = crypto.randomBytes(16);
    final envelope = KeyEnvelope.seal(
      crypto,
      space: space,
      key: epoch,
      device: device,
      boxPublicKey: recipient.publicKey,
      by: admin,
      signSecretKey: signer.secretKey,
    );

    EpochKey open(KeyEnvelope e, {KeyPair? box}) => e.open(
      crypto,
      space: space,
      device: device,
      signerPublicKey: signer.publicKey,
      boxKeys: box ?? recipient,
    );

    test('opens to the epoch key, for its device only', () {
      expect(open(envelope).key, epoch.key);
      expect(
        () => open(envelope, box: crypto.boxKeyPair()),
        rejected('envelope does not open'),
      );
    });

    test('a changed sealed key, signed again, does not open', () {
      final sealed = flipped(envelope.sealed, 50);
      final changed = KeyEnvelope(
        epoch: 1,
        device: device,
        sealed: sealed,
        by: admin,
        signature: crypto.sign(
          secretKey: signer.secretKey,
          message: KeyEnvelope.signed(space, 1, device, sealed),
        ),
      );
      expect(() => open(changed), rejected('envelope does not open'));
    });

    test('a changed signature', () {
      final changed = KeyEnvelope(
        epoch: 1,
        device: device,
        sealed: envelope.sealed,
        by: admin,
        signature: flipped(envelope.signature, 3),
      );
      expect(() => open(changed), rejected('envelope signature'));
    });
  });

  group('backup', () {
    final limits = (ops: 2, mem: 67108864); // INTERACTIVE, for speed
    final plaintext = Uint8List.fromList(
      List<int>.generate(streamChunk + 5, (i) => i % 13),
    );
    final bytes = Backup.encode(
      crypto,
      passphrase: 'une phrase de passe',
      plaintext: plaintext,
      opsLimit: limits.ops,
      memLimit: limits.mem,
    );

    Uint8List open(Uint8List data, String passphrase) => Backup.open(
      crypto,
      data,
      passphrase: passphrase,
      maxOps: crypto.pwhashSensitive.ops,
      maxMem: crypto.pwhashSensitive.mem,
    );

    test('opens with its passphrase', () {
      expect(open(bytes, 'une phrase de passe'), plaintext);
    });

    test('a wrong passphrase gives a clear error and no data', () {
      Uint8List? got;
      Object? error;
      try {
        got = open(bytes, 'une phrase de pass');
      } on Object catch (e) {
        error = e;
      }
      expect(got, isNull);
      expect(error, isA<WrongPassphrase>());
      expect('$error', contains('wrong passphrase'));
    });

    test('a damaged second chunk is damage, not a wrong passphrase', () {
      expect(
        () => open(
          flipped(bytes, Backup.headerBytes + streamChunk + 30),
          'une phrase de passe',
        ),
        throwsA(
          isA<FormatRejected>()
              .having((e) => e is WrongPassphrase, 'wrong passphrase', isFalse)
              .having((e) => e.chunk, 'chunk', 1),
        ),
      );
    });

    test('cut before FINAL', () {
      final cut = Uint8List.sublistView(
        bytes,
        0,
        Backup.headerBytes + streamChunk + streamOverhead,
      );
      expect(
        () => open(cut, 'une phrase de passe'),
        rejected('stream ends before FINAL'),
      );
    });

    test('limits above SENSITIVE are refused before any work', () {
      final heavy = Uint8List.fromList(bytes);
      ByteData.sublistView(heavy).setUint64(4 + 1 + 16 + 8, 1 << 40);
      expect(
        () => open(heavy, 'une phrase de passe'),
        rejected('backup limits too high'),
      );
    });
  });

  test('outside the family flow, only the backup and the family screens use '
      'the formats (lot 5a, 5b2c, 5b2d, 5b2e)', () {
    // The engine, the other screens and the transports do not change: the
    // code of lot 5a is reached from its tests, from the export and import of
    // lot 5b2c (`lib/data/backup_repository.dart`, a part of repository.dart),
    // from the family screens of lot 5b2d, which take the device keys and
    // the errors of the formats, and from the screens of the export and the
    // import of lot 5b2e, which take the error of a wrong passphrase.
    final users = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !file.path.startsWith('lib/sync/crypto/') &&
            !file.path.endsWith('lib/core/sodium_crypto.dart') &&
            !file.path.endsWith('lib/data/repository.dart') &&
            !file.path.endsWith('lib/ui/family_screens.dart') &&
            !file.path.endsWith('lib/ui/backup_screens.dart') &&
            // Lot 8: the rows of Settings give the export and the import
            // the Argon2id limits fixed in `Backup` (docs/masvs.md, 0014).
            !file.path.endsWith('lib/ui/backup_rows.dart') &&
            // Lot 6e3: the state of the app holds the device keys of the
            // family and the crypto of the relay way, and the start of the
            // app gives it the install mark (lot 6e4: opened in
            // lib/phone.dart, for the app and the background sync).
            !file.path.endsWith('lib/ui/state.dart') &&
            !file.path.endsWith('lib/phone.dart') &&
            RegExp(
              r'^import .*(sync/crypto/|sodium_crypto\.dart|package:sodium/)',
              multiLine: true,
            ).hasMatch(file.readAsStringSync()))
          file.path,
    ];
    expect(users, isEmpty);
  });
}
