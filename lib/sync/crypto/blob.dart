// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:typed_data';

import '../../core/crypto.dart';
import 'wire.dart';

/// The blob of docs/protocol.md section 2.9, one photo or PDF on the relay:
///
/// ```
/// "HCF1" | stream header 24 bytes | chunks of 64 KiB of plaintext (+ 17)
/// ```
///
/// Plaintext = `pad(file bytes, 65536)`, under the blob's own random key;
/// additional data of the first chunk = `"HCF1" || space || blob_id`, of the
/// others none; the last chunk tagged `FINAL`. A blob carries no signature:
/// its key and its size are in the file reference of a signed batch, so
/// only the holder of that batch can make a blob that opens.
class Blob {
  Blob._();

  static final magic = ascii('HCF1');

  /// At most 20 MiB of file.
  static const maxFile = 20 * 1024 * 1024;

  /// A new blob key: 32 random bytes, for this blob only.
  static Uint8List newKey(Crypto crypto) => crypto.randomBytes(32);

  /// A new blob id: 16 random bytes.
  static Uint8List newId(Crypto crypto) => crypto.randomBytes(16);

  static Uint8List encode(
    Crypto crypto, {
    required Uint8List space,
    required Uint8List blobId,
    required Uint8List blobKey,
    required Uint8List file,
  }) {
    if (space.length != 16 || blobId.length != 16) {
      throw ArgumentError('space and blob id are 16 bytes');
    }
    if (file.length > maxFile) {
      throw ArgumentError('a file is at most 20 MiB');
    }
    final stream = crypto.streamPush(blobKey);
    try {
      return concat([
        magic,
        stream.header,
        streamChunks(
          stream,
          crypto.pad(file, streamChunk),
          firstAd: concat([magic, space, blobId]),
        ),
      ]);
    } finally {
      stream.close();
    }
  }

  /// The file of [bytes], checked against its reference: [space] and
  /// [blobId] (a relay that swaps two blobs is caught), [blobKey] and [size].
  /// Throws [FormatRejected]; returns nothing partial.
  static Uint8List open(
    Crypto crypto,
    Uint8List bytes, {
    required Uint8List space,
    required Uint8List blobId,
    required Uint8List blobKey,
    required int size,
  }) {
    if (size < 0 || size > maxFile) {
      throw const FormatRejected('blob size of the reference');
    }
    final r = Reader(bytes);
    if (!sameBytes(r.take(4, 'magic'), magic)) {
      throw const FormatRejected('blob magic');
    }
    final header = r.take(streamHeaderBytes, 'stream header');
    // The padded plaintext of [size] bytes is this many full chunks.
    final expected = (size ~/ streamChunk + 1) * (streamChunk + streamOverhead);
    if (r.remaining != expected) {
      throw const FormatRejected('blob is not of the size of its reference');
    }
    final StreamPull stream;
    try {
      stream = crypto.streamPull(blobKey, header);
    } on CryptoException {
      throw const FormatRejected('blob stream header');
    }
    final padded = openChunks(
      stream,
      r.rest(),
      firstAd: concat([magic, space, blobId]),
      fullChunks: true,
    );
    final Uint8List file;
    try {
      file = crypto.unpad(padded, streamChunk);
    } on CryptoException {
      throw const FormatRejected('blob padding');
    }
    if (file.length != size) {
      throw const FormatRejected('blob is not of the size of its reference');
    }
    return file;
  }
}
