// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:convert';
import 'dart:typed_data';

import '../../core/crypto.dart';
import 'wire.dart';

/// The snapshot of docs/protocol.md section 2.4, the merged state of the
/// space:
///
/// ```
/// "HCS1" | header_len u16 | header JSON | stream header 24 bytes |
/// stream chunks | signature 64
/// ```
///
/// Stream key = snapshot key (`kdf` of the epoch key of `header.epoch`);
/// additional data of the first chunk = the bytes before it, of the others
/// none; chunks of 64 KiB of plaintext, the last one tagged `FINAL`. The
/// signature is that of the header's device over every byte before it, as
/// for a batch. The plaintext (JSON lines of rows, then the settings) is
/// given and returned as bytes: the engine that writes and reads it comes
/// with the relay.
class Snapshot {
  const Snapshot({required this.header, required this.plaintext});

  final SnapshotHeader header;
  final Uint8List plaintext;

  static final magic = ascii('HCS1');

  static Uint8List encode(
    Crypto crypto, {
    required SnapshotHeader header,
    required Uint8List plaintext,
    required Uint8List snapshotKey,
    required Uint8List signSecretKey,
  }) {
    final headerBytes = header.toBytes();
    final stream = crypto.streamPush(snapshotKey);
    try {
      final before = concat([
        magic,
        u16(headerBytes.length),
        headerBytes,
        stream.header,
      ]);
      final body = concat([
        before,
        streamChunks(stream, plaintext, firstAd: before),
      ]);
      return concat([
        body,
        crypto.sign(secretKey: signSecretKey, message: body),
      ]);
    } finally {
      stream.close();
    }
  }

  /// The header of [bytes], unverified (to find the device key and the
  /// epoch). Throws [FormatRejected].
  static SnapshotHeader peek(Uint8List bytes) => _split(bytes).header;

  /// Checks and decrypts [bytes]: magic, header, [space], the signature by
  /// [signPublicKey], then every chunk under [snapshotKey] up to `FINAL`.
  /// Throws [FormatRejected]; returns nothing partial.
  static Snapshot open(
    Crypto crypto,
    Uint8List bytes, {
    required Uint8List space,
    required Uint8List signPublicKey,
    required Uint8List snapshotKey,
  }) {
    final parts = _split(bytes);
    if (!sameBytes(parts.header.space, space)) {
      throw const FormatRejected('snapshot of another space');
    }
    if (!crypto.verify(
      publicKey: signPublicKey,
      message: parts.signed,
      signature: parts.signature,
    )) {
      throw const FormatRejected('snapshot signature');
    }
    final StreamPull stream;
    try {
      stream = crypto.streamPull(snapshotKey, parts.streamHeader);
    } on CryptoException {
      throw const FormatRejected('snapshot stream header');
    }
    final plaintext = openChunks(stream, parts.chunks, firstAd: parts.before);
    return Snapshot(header: parts.header, plaintext: plaintext);
  }

  static ({
    SnapshotHeader header,
    Uint8List before,
    Uint8List streamHeader,
    Uint8List chunks,
    Uint8List signed,
    Uint8List signature,
  })
  _split(Uint8List bytes) {
    final r = Reader(bytes);
    if (!sameBytes(r.take(4, 'magic'), magic)) {
      throw const FormatRejected('snapshot magic');
    }
    final headerLength = r.u16('header length');
    final header = SnapshotHeader.fromBytes(r.take(headerLength, 'header'));
    final streamHeader = r.take(streamHeaderBytes, 'stream header');
    final beforeEnd = r.offset;
    final chunksLength = r.remaining - 64;
    if (chunksLength < streamOverhead) {
      throw const FormatRejected('snapshot has no chunk');
    }
    final chunks = r.take(chunksLength, 'chunks');
    final signedEnd = r.offset;
    return (
      header: header,
      before: Uint8List.sublistView(bytes, 0, beforeEnd),
      streamHeader: streamHeader,
      chunks: chunks,
      signed: Uint8List.sublistView(bytes, 0, signedEnd),
      signature: r.take(64, 'signature'),
    );
  }
}

/// The header of a [Snapshot]: `{"v": 1, "space", "epoch", "device",
/// "covers": pos, "vv": {device_b64: seq}, "sv"}`.
class SnapshotHeader {
  SnapshotHeader({
    required this.space,
    required this.epoch,
    required this.device,
    required this.covers,
    required this.vv,
    required this.sv,
  }) : _bytes = null;

  SnapshotHeader._read(
    this._bytes, {
    required this.space,
    required this.epoch,
    required this.device,
    required this.covers,
    required this.vv,
    required this.sv,
  });

  final Uint8List space;
  final int epoch;
  final Uint8List device;

  /// The last relay position merged.
  final int covers;

  /// The last `seq` merged, per device (`b64` of its id).
  final Map<String, int> vv;
  final int sv;
  final Uint8List? _bytes;

  Uint8List toBytes() =>
      _bytes ??
      utf8.encode(
        jsonEncode({
          'v': 1,
          'space': b64(space),
          'epoch': epoch,
          'device': b64(device),
          'covers': covers,
          'vv': vv,
          'sv': sv,
        }),
      );

  factory SnapshotHeader.fromBytes(Uint8List bytes) {
    final json = headerJson(bytes);
    final vv = json['vv'];
    if (vv is! Map<String, Object?>) {
      throw const FormatRejected('header vv is not an object');
    }
    final versions = <String, int>{};
    for (final MapEntry(:key, :value) in vv.entries) {
      unb64(key, length: 16, what: 'vv device');
      if (value is! int || value < 0) {
        throw const FormatRejected('header vv seq');
      }
      versions[key] = value;
    }
    return SnapshotHeader._read(
      Uint8List.fromList(bytes),
      space: unb64(json['space'], length: 16, what: 'space'),
      epoch: headerInt(json, 'epoch', min: 1),
      device: unb64(json['device'], length: 16, what: 'device'),
      covers: headerInt(json, 'covers'),
      vv: versions,
      sv: headerInt(json, 'sv'),
    );
  }
}
