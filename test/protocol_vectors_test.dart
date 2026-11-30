// SPDX-License-Identifier: AGPL-3.0-only

// The byte formats of docs/protocol.md (lot 5) against the committed test
// vectors, made by tool/protocol_vectors.py with another binding of libsodium
// (PyNaCl) and Python's own BLAKE2b. The relay (lot 6) checks the same file.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as dart_crypto;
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

final vectors = jsonDecode(
  File('test/fixtures/protocol_vectors.json').readAsStringSync(),
) as Map<String, Object?>;

Uint8List hex(Object? text) {
  final s = text! as String;
  return Uint8List.fromList([
    for (var i = 0; i < s.length; i += 2)
      int.parse(s.substring(i, i + 2), radix: 16),
  ]);
}

String toHex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

Map<String, Object?> m(Object? value) => value! as Map<String, Object?>;

List<Map<String, Object?>> list(Object? value) =>
    (value! as List<Object?>).cast<Map<String, Object?>>();

String sha256(List<int> bytes) => dart_crypto.sha256.convert(bytes).toString();

/// The valid bytes of [cases] number [index], changed as a reject case says:
/// `flip` XORs one byte with 1, `cut` keeps that many bytes.
Uint8List changed(Uint8List valid, Map<String, Object?> reject) {
  final out = Uint8List.fromList(valid);
  if (reject['flip'] case final int offset) {
    out[offset] ^= 1;
    return out;
  }
  return Uint8List.sublistView(out, 0, reject['cut']! as int);
}

void main() {
  final crypto = SodiumCrypto();
  final space = hex(vectors['space']);
  final otherSpace = hex(vectors['other_space']);
  final devices = m(vectors['devices']);
  KeyPair signOf(String name) => KeyPair(
    publicKey: hex(m(devices[name])['sign_pk']),
    secretKey: hex(m(devices[name])['sign_sk']),
  );
  KeyPair boxOf(String name) => KeyPair(
    publicKey: hex(m(devices[name])['box_pk']),
    secretKey: hex(m(devices[name])['box_sk']),
  );
  Uint8List idOf(String name) => hex(m(devices[name])['id']);
  final epochs = list(vectors['epochs']);
  final epoch1 = EpochKey(1, hex(epochs[0]['key']));

  test('the libsodium of the app is 1.0.22', () {
    expect(crypto.version, '1.0.22');
  });

  group('keys (2.1)', () {
    test('the subkeys of an epoch are those of the vectors', () {
      for (final e in epochs) {
        final key = EpochKey(e['epoch']! as int, hex(e['key']));
        expect(toHex(key.batchKey(crypto)), e['batch_key']);
        expect(toHex(key.snapshotKey(crypto)), e['snapshot_key']);
      }
    });

    test('pad is sodium_pad', () {
      for (final p in list(vectors['pad'])) {
        final block = p['block']! as int;
        expect(toHex(crypto.pad(hex(p['data']), block)), p['padded']);
        expect(toHex(crypto.unpad(hex(p['padded']), block)), p['data']);
      }
    });

    test('a secret key of the vectors signs as its public key verifies', () {
      for (final name in ['admin', 'member']) {
        final keys = signOf(name);
        final signature = crypto.sign(
          secretKey: keys.secretKey,
          message: ascii('x'),
        );
        expect(
          crypto.verify(
            publicKey: keys.publicKey,
            message: ascii('x'),
            signature: signature,
          ),
          isTrue,
        );
      }
    });
  });

  group('key envelope (2.6)', () {
    final env = m(vectors['envelope']);
    final valid = list(env['valid']).single;
    final json = m(valid['envelope']);

    EpochKey open(Map<String, Object?> envelope) =>
        KeyEnvelope.fromJson(envelope).open(
          crypto,
          space: space,
          device: idOf('member'),
          signerPublicKey: signOf('admin').publicKey,
          boxKeys: boxOf('member'),
        );

    test('opens to the epoch key, and signs the same bytes', () {
      final key = open(json);
      expect(key.epoch, 1);
      expect(toHex(key.key), valid['epoch_key']);
      final read = KeyEnvelope.fromJson(json);
      final signed = KeyEnvelope.signed(space, 1, read.device, read.sealed);
      expect(toHex(signed), valid['signed']);
      // Ed25519 is deterministic: the same signature from the Dart side.
      expect(
        b64(crypto.sign(secretKey: signOf('admin').secretKey, message: signed)),
        json['sig'],
      );
      expect(jsonEncode(read.toJson()), jsonEncode(json));
    });

    test('every reject case is refused', () {
      for (final reject in list(env['reject'])) {
        final changedJson = {...json, ...m(reject['set'])};
        expect(
          () => open(changedJson),
          throwsA(isA<FormatRejected>()),
          reason: reject['why']! as String,
        );
      }
    });

    test('is refused in another space or by another signer', () {
      final read = KeyEnvelope.fromJson(json);
      expect(
        () => read.open(
          crypto,
          space: otherSpace,
          device: idOf('member'),
          signerPublicKey: signOf('admin').publicKey,
          boxKeys: boxOf('member'),
        ),
        throwsA(isA<FormatRejected>()),
      );
      expect(
        () => read.open(
          crypto,
          space: space,
          device: idOf('member'),
          signerPublicKey: signOf('member').publicKey,
          boxKeys: boxOf('member'),
        ),
        throwsA(isA<FormatRejected>()),
      );
    });
  });

  group('batch (2.3)', () {
    final b = m(vectors['batch']);
    final valid = list(b['valid']).single;
    final bytes = hex(valid['bytes']);

    Batch open(
      Uint8List data, {
      Uint8List? inSpace,
      String signer = 'member',
      Uint8List? batchKey,
    }) => Batch.open(
      crypto,
      data,
      space: inSpace ?? space,
      signPublicKey: signOf(signer).publicKey,
      batchKey: batchKey ?? epoch1.batchKey(crypto),
    );

    test('opens to the operations, and the Dart side makes the same bytes', () {
      final batch = open(bytes);
      expect(jsonEncode(batch.ops), jsonEncode(valid['ops']));
      expect(utf8.decode(batch.header.toBytes()), valid['header']);
      expect(batch.header.seq, 1);
      expect(batch.header.epoch, 1);
      expect(batch.header.device, idOf('member'));
      final peeked = Batch.peek(bytes);
      expect(peeked.device, idOf('member'));
      final made = Batch.encode(
        crypto,
        header: BatchHeader(
          space: space,
          epoch: 1,
          device: idOf('member'),
          seq: 1,
          sv: 13,
        ),
        ops: valid['ops']! as List<Object?>,
        batchKey: epoch1.batchKey(crypto),
        signSecretKey: signOf('member').secretKey,
        nonce: hex(valid['nonce']),
      );
      expect(toHex(made), valid['bytes']);
    });

    test('every reject case is refused', () {
      for (final reject in list(b['reject'])) {
        expect(
          () => open(changed(bytes, reject)),
          throwsA(isA<FormatRejected>()),
          reason: reject['why']! as String,
        );
      }
      expect(
        () => open(bytes, inSpace: otherSpace),
        throwsA(isA<FormatRejected>()),
      );
      expect(
        () => open(bytes, signer: 'admin'),
        throwsA(isA<FormatRejected>()),
      );
      expect(
        () => open(
          bytes,
          batchKey: EpochKey(2, hex(epochs[1]['key'])).batchKey(crypto),
        ),
        throwsA(isA<FormatRejected>()),
      );
    });
  });

  group('snapshot (2.4)', () {
    final s = m(vectors['snapshot']);
    final cases = list(s['valid']);

    Snapshot open(Uint8List data) => Snapshot.open(
      crypto,
      data,
      space: space,
      signPublicKey: signOf('member').publicKey,
      snapshotKey: epoch1.snapshotKey(crypto),
    );

    test('opens to the plaintext', () {
      for (final c in cases) {
        final snapshot = open(hex(c['bytes']));
        expect(snapshot.plaintext.length, c['plaintext_length']);
        expect(sha256(snapshot.plaintext), c['plaintext_sha256']);
        expect(snapshot.header.covers, 42);
        expect(snapshot.header.vv, {b64(idOf('member')): 7});
        expect(Snapshot.peek(hex(c['bytes'])).epoch, 1);
      }
    });

    test('every reject case is refused', () {
      for (final reject in list(s['reject'])) {
        final valid = hex(cases[reject['case']! as int]['bytes']);
        var data = changed(valid, reject);
        if (reject['resign'] case final String signer) {
          data = concat([
            data,
            crypto.sign(secretKey: signOf(signer).secretKey, message: data),
          ]);
        }
        expect(
          () => open(data),
          throwsA(isA<FormatRejected>()),
          reason: reject['why']! as String,
        );
      }
    });
  });

  group('blob (2.9)', () {
    final b = m(vectors['blob']);
    final cases = list(b['valid']);

    Uint8List open(
      Map<String, Object?> c,
      Uint8List data, {
      Uint8List? id,
      Uint8List? inSpace,
      int? size,
    }) => Blob.open(
      crypto,
      data,
      space: inSpace ?? space,
      blobId: id ?? hex(c['id']),
      blobKey: hex(c['key']),
      size: size ?? c['size']! as int,
    );

    test('opens to the file', () {
      for (final c in cases) {
        final file = open(c, hex(c['bytes']));
        expect(file.length, c['size']);
        expect(sha256(file), c['file_sha256']);
      }
    });

    test('every reject case is refused', () {
      for (final reject in list(b['reject'])) {
        final c = cases[reject['case']! as int];
        expect(
          () => open(
            c,
            changed(hex(c['bytes']), reject),
            size: reject['size'] as int?,
          ),
          throwsA(isA<FormatRejected>()),
          reason: reject['why']! as String,
        );
      }
      for (final reject in list(b['reject_context'])) {
        final c = cases[reject['case']! as int];
        expect(
          () => open(
            c,
            hex(c['bytes']),
            id: reject['id'] == null ? null : hex(reject['id']),
            inSpace: reject['space'] == null ? null : hex(reject['space']),
            size: reject['size'] as int?,
          ),
          throwsA(isA<FormatRejected>()),
          reason: reject['why']! as String,
        );
      }
    });
  });

  group('backup file (5)', () {
    final b = m(vectors['backup']);
    final cases = list(b['valid']);
    final limits = crypto.pwhashSensitive;

    Uint8List open(Uint8List data, String passphrase) => Backup.open(
      crypto,
      data,
      passphrase: passphrase,
      maxOps: limits.ops,
      maxMem: limits.mem,
    );

    test('the key and the plaintext are those of the vectors', () {
      final moderate = crypto.pwhashModerate;
      expect(cases[0]['opslimit'], moderate.ops);
      expect(cases[0]['memlimit'], moderate.mem);
      for (final c in cases) {
        final key = crypto.pwhash(
          length: 32,
          passphrase: Backup.preparePassphrase(c['passphrase']! as String),
          salt: hex(c['salt']),
          opsLimit: c['opslimit']! as int,
          memLimit: c['memlimit']! as int,
        );
        expect(toHex(key), c['key']);
        final plain = open(hex(c['bytes']), c['passphrase']! as String);
        expect(plain.length, c['plaintext_length']);
        expect(sha256(plain), c['plaintext_sha256']);
      }
    });

    test('every reject case is refused, a wrong passphrase by name', () {
      for (final reject in list(b['reject'])) {
        final c = cases[reject['case']! as int];
        final why = reject['why']! as String;
        expect(
          () => open(
            changed(hex(c['bytes']), reject),
            c['passphrase']! as String,
          ),
          throwsA(
            why.contains('wrong passphrase')
                ? isA<WrongPassphrase>()
                : isA<FormatRejected>().having(
                    (e) => e is WrongPassphrase,
                    'is WrongPassphrase',
                    isFalse,
                  ),
          ),
          reason: why,
        );
      }
      for (final reject in list(b['reject_context'])) {
        final c = cases[reject['case']! as int];
        expect(
          () => open(hex(c['bytes']), reject['passphrase']! as String),
          throwsA(isA<WrongPassphrase>()),
        );
      }
    });
  });

  group('backup passphrase (5)', () {
    final b = m(vectors['backup_passphrase']);
    final cases = list(b['valid']);
    String typed(Map<String, Object?> c) => utf8.decode(hex(c['text_utf8']));

    test('is prepared as the vectors say, and every case gives one key', () {
      expect(typed(cases[0]), isNot(typed(cases[1])), reason: 'NFC and NFD');
      for (final c in cases) {
        final prepared = Backup.preparePassphrase(typed(c));
        expect(toHex(prepared), c['prepared'], reason: c['name']! as String);
        final key = crypto.pwhash(
          length: 32,
          passphrase: prepared,
          salt: hex(b['salt']),
          opsLimit: b['opslimit']! as int,
          memLimit: b['memlimit']! as int,
        );
        expect(toHex(key), c['key'], reason: c['name']! as String);
      }
    });

    test(
      'a backup made with NFD opens with NFC, one made with NFC with NFD',
      () {
        final limits = (ops: b['opslimit']! as int, mem: b['memlimit']! as int);
        final plaintext = Uint8List.fromList(utf8.encode('PK backup'));
        for (final (made, opened) in [
          (typed(cases[1]), typed(cases[0])),
          (typed(cases[0]), typed(cases[2])),
        ]) {
          final data = Backup.encode(
            crypto,
            passphrase: made,
            plaintext: plaintext,
            opsLimit: limits.ops,
            memLimit: limits.mem,
          );
          expect(
            Backup.open(
              crypto,
              data,
              passphrase: opened,
              maxOps: limits.ops,
              maxMem: limits.mem,
            ),
            plaintext,
          );
        }
      },
    );

    test('an empty passphrase is refused', () {
      for (final reject in list(b['reject'])) {
        expect(
          () => Backup.preparePassphrase(typed(reject)),
          throwsArgumentError,
        );
      }
    });
  });
}
