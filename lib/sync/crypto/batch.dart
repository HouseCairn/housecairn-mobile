// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:convert';
import 'dart:typed_data';

import '../../core/crypto.dart';
import 'wire.dart';

/// The batch of docs/protocol.md section 2.3, the unit a device uploads:
///
/// ```
/// "HCB1" | header_len u16 | header JSON | nonce 24 |
/// aead(batch key, nonce, ad = magic||header_len||header, pad(plaintext, 1024)) |
/// signature 64 = sign(device signing key, everything above)
/// ```
///
/// `header` = `{"v": 1, "space": b64, "epoch": e, "device": b64, "seq": n,
/// "sv": n}`, `plaintext` = `{"ops": [operation, …]}`.
class Batch {
  const Batch({required this.header, required this.ops});

  final BatchHeader header;

  /// The operations, as decoded from the plaintext JSON.
  final List<Object?> ops;

  static final magic = ascii('HCB1');

  /// At most 256 KiB of padded plaintext.
  static const maxPadded = 256 * 1024;

  static const padBlock = 1024;

  /// The bytes of a batch of [ops] under [batchKey] (`kdf` of the epoch key
  /// of `header.epoch`), signed with [signSecretKey]. [nonce] is drawn at
  /// random unless given (test vectors). Throws [ArgumentError] when the
  /// padded plaintext is over [maxPadded].
  static Uint8List encode(
    Crypto crypto, {
    required BatchHeader header,
    required List<Object?> ops,
    required Uint8List batchKey,
    required Uint8List signSecretKey,
    Uint8List? nonce,
  }) {
    final headerBytes = header.toBytes();
    final padded = crypto.pad(utf8.encode(jsonEncode({'ops': ops})), padBlock);
    if (padded.length > maxPadded) {
      throw ArgumentError('a batch holds at most 256 KiB after padding');
    }
    final ad = concat([magic, u16(headerBytes.length), headerBytes]);
    final n = nonce ?? crypto.randomBytes(24);
    final body = concat([
      ad,
      n,
      crypto.aeadEncrypt(
        key: batchKey,
        nonce: n,
        message: padded,
        additionalData: ad,
      ),
    ]);
    return concat([body, crypto.sign(secretKey: signSecretKey, message: body)]);
  }

  /// The header of [bytes], unverified: the receiver reads `device` and
  /// `epoch` in it to find the signing key and the batch key that [open]
  /// needs. Throws [FormatRejected].
  static BatchHeader peek(Uint8List bytes) => _split(bytes).header;

  /// Checks [bytes] and decrypts them: the magic, the header, [space] (the
  /// space of the route), the signature by [signPublicKey] (the key of the
  /// header's device in the membership log), then the ciphertext under
  /// [batchKey] and the padding. Throws [FormatRejected]; returns nothing
  /// partial.
  static Batch open(
    Crypto crypto,
    Uint8List bytes, {
    required Uint8List space,
    required Uint8List signPublicKey,
    required Uint8List batchKey,
  }) {
    final parts = _split(bytes);
    if (!sameBytes(parts.header.space, space)) {
      throw const FormatRejected('batch of another space');
    }
    if (!crypto.verify(
      publicKey: signPublicKey,
      message: parts.signed,
      signature: parts.signature,
    )) {
      throw const FormatRejected('batch signature');
    }
    final Uint8List padded;
    try {
      padded = crypto.aeadDecrypt(
        key: batchKey,
        nonce: parts.nonce,
        ciphertext: parts.ciphertext,
        additionalData: parts.ad,
      );
    } on CryptoException {
      throw const FormatRejected('batch does not open');
    }
    final Uint8List plain;
    try {
      plain = crypto.unpad(padded, padBlock);
    } on CryptoException {
      throw const FormatRejected('batch padding');
    }
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(plain));
    } on FormatException {
      throw const FormatRejected('batch plaintext is not JSON');
    }
    if (json is! Map<String, Object?> || json['ops'] is! List<Object?>) {
      throw const FormatRejected('batch plaintext has no ops');
    }
    return Batch(header: parts.header, ops: json['ops'] as List<Object?>);
  }

  static ({
    BatchHeader header,
    Uint8List ad,
    Uint8List nonce,
    Uint8List ciphertext,
    Uint8List signed,
    Uint8List signature,
  })
  _split(Uint8List bytes) {
    final r = Reader(bytes);
    if (!sameBytes(r.take(4, 'magic'), magic)) {
      throw const FormatRejected('batch magic');
    }
    final headerLength = r.u16('header length');
    final header = BatchHeader.fromBytes(r.take(headerLength, 'header'));
    final adEnd = r.offset;
    final nonce = r.take(24, 'nonce');
    final ciphertextLength = r.remaining - 64;
    // At least the tag of one padded block, at most 256 KiB and its tag.
    if (ciphertextLength < padBlock + 16 ||
        ciphertextLength > maxPadded + 16 ||
        (ciphertextLength - 16) % padBlock != 0) {
      throw const FormatRejected('batch size');
    }
    final ciphertext = r.take(ciphertextLength, 'ciphertext');
    final signedEnd = r.offset;
    final signature = r.take(64, 'signature');
    return (
      header: header,
      ad: Uint8List.sublistView(bytes, 0, adEnd),
      nonce: nonce,
      ciphertext: ciphertext,
      signed: Uint8List.sublistView(bytes, 0, signedEnd),
      signature: signature,
    );
  }
}

/// The header of a [Batch].
class BatchHeader {
  BatchHeader({
    required this.space,
    required this.epoch,
    required this.device,
    required this.seq,
    required this.sv,
  }) : _bytes = null;

  BatchHeader._read(
    this._bytes, {
    required this.space,
    required this.epoch,
    required this.device,
    required this.seq,
    required this.sv,
  });

  final Uint8List space;
  final int epoch;
  final Uint8List device;

  /// 1 for the first batch of the device, then one more per batch.
  final int seq;

  /// The writer's schema version.
  final int sv;

  // The bytes it was read from: signed as they are, never rewritten.
  final Uint8List? _bytes;

  Uint8List toBytes() =>
      _bytes ??
      utf8.encode(
        jsonEncode({
          'v': 1,
          'space': b64(space),
          'epoch': epoch,
          'device': b64(device),
          'seq': seq,
          'sv': sv,
        }),
      );

  factory BatchHeader.fromBytes(Uint8List bytes) {
    final json = headerJson(bytes);
    return BatchHeader._read(
      Uint8List.fromList(bytes),
      space: unb64(json['space'], length: 16, what: 'space'),
      epoch: headerInt(json, 'epoch', min: 1),
      device: unb64(json['device'], length: 16, what: 'device'),
      seq: headerInt(json, 'seq', min: 1),
      sv: headerInt(json, 'sv'),
    );
  }
}
