// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:convert';
import 'dart:typed_data';

import '../../core/crypto.dart';

/// Helpers shared by the byte formats of docs/protocol.md (lot 5): `b64`,
/// big-endian integers, the chunks of a secret stream, and the one error
/// every format throws.

/// A format refused: a wrong magic or header, a signature that does not
/// verify, a ciphertext that does not open, a cut stream. [reason] is a
/// short code for the tests and the logs; nothing of the content is in it.
class FormatRejected implements Exception {
  const FormatRejected(this.reason, {this.chunk});

  final String reason;

  /// The index of the chunk of a stream that did not open, when it is one.
  final int? chunk;

  @override
  String toString() => 'FormatRejected: $reason';
}

/// base64url without padding (docs/protocol.md section 1, `b64`).
String b64(Uint8List bytes) => base64Url.encode(bytes).replaceAll('=', '');

/// Inverse of [b64]; throws [FormatRejected] on anything else, padding
/// included.
Uint8List unb64(Object? text, {int? length, String what = 'value'}) {
  if (text is! String ||
      text.contains('=') ||
      text.contains('+') ||
      text.contains('/')) {
    throw FormatRejected('$what is not b64');
  }
  final Uint8List bytes;
  try {
    bytes = base64Url.decode(base64Url.normalize(text));
  } on FormatException {
    throw FormatRejected('$what is not b64');
  }
  if (b64(bytes) != text) throw FormatRejected('$what is not b64');
  if (length != null && bytes.length != length) {
    throw FormatRejected('$what is not $length bytes');
  }
  return bytes;
}

/// The ASCII bytes of a magic or a fixed label.
Uint8List ascii(String text) => Uint8List.fromList(text.codeUnits);

Uint8List concat(List<List<int>> parts) {
  final out = BytesBuilder(copy: false);
  for (final part in parts) {
    out.add(part);
  }
  return out.takeBytes();
}

Uint8List u16(int value) {
  if (value < 0 || value > 0xffff) throw ArgumentError.value(value);
  return Uint8List(2)..buffer.asByteData().setUint16(0, value);
}

Uint8List u32(int value) {
  if (value < 0 || value > 0xffffffff) throw ArgumentError.value(value);
  return Uint8List(4)..buffer.asByteData().setUint32(0, value);
}

Uint8List u64(int value) {
  if (value < 0) throw ArgumentError.value(value);
  return Uint8List(8)..buffer.asByteData().setUint64(0, value);
}

/// Constant-time comparison of two byte strings of public length.
bool sameBytes(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff == 0;
}

/// A reader over the bytes of a format, which throws [FormatRejected] when
/// they end too soon.
class Reader {
  Reader(this.bytes);

  final Uint8List bytes;
  int offset = 0;

  int get remaining => bytes.length - offset;

  Uint8List take(int length, String what) {
    if (length < 0 || remaining < length) {
      throw FormatRejected('$what is cut');
    }
    final out = Uint8List.sublistView(bytes, offset, offset + length);
    offset += length;
    return out;
  }

  int u8(String what) => take(1, what)[0];

  int u16(String what) => ByteData.sublistView(take(2, what)).getUint16(0);

  /// A u64 that fits a Dart int (below 2^63); a larger one is refused.
  int u64(String what) {
    final value = ByteData.sublistView(take(8, what)).getUint64(0);
    if (value < 0) throw FormatRejected('$what is too large');
    return value;
  }

  Uint8List rest() => take(remaining, 'rest');
}

/// A header JSON object of a format: UTF-8, an object, `v` = 1.
Map<String, Object?> headerJson(Uint8List bytes) {
  final Object? decoded;
  try {
    decoded = jsonDecode(utf8.decode(bytes));
  } on FormatException {
    throw const FormatRejected('header is not JSON');
  }
  if (decoded is! Map<String, Object?>) {
    throw const FormatRejected('header is not an object');
  }
  if (decoded['v'] != 1) throw const FormatRejected('header version');
  return decoded;
}

/// The non-negative integer [key] of a header.
int headerInt(Map<String, Object?> header, String key, {int min = 0}) {
  final value = header[key];
  if (value is! int || value < min) {
    throw FormatRejected('header $key is not an integer');
  }
  return value;
}

/// Size of the plaintext of one chunk of a stream (docs/protocol.md 2.4, 2.9
/// and 5: chunks of 64 KiB).
const streamChunk = 65536;

/// Bytes a chunk adds to its plaintext (`crypto_secretstream_*_ABYTES`).
const streamOverhead = 17;

/// Size of a stream header (`crypto_secretstream_*_HEADERBYTES`).
const streamHeaderBytes = 24;

/// Encrypts [plaintext] as chunks of [streamChunk] bytes, the last one, which
/// may be shorter or empty, tagged `FINAL`. [firstAd] is the additional data
/// of the first chunk; the others have none.
Uint8List streamChunks(
  StreamPush stream,
  Uint8List plaintext, {
  required Uint8List firstAd,
}) {
  final out = BytesBuilder(copy: false);
  var offset = 0;
  var first = true;
  do {
    final end = offset + streamChunk < plaintext.length
        ? offset + streamChunk
        : plaintext.length;
    final last = end == plaintext.length;
    out.add(
      stream.push(
        Uint8List.sublistView(plaintext, offset, end),
        additionalData: first ? firstAd : null,
        tag: last ? StreamTag.finalChunk : StreamTag.message,
      ),
    );
    first = false;
    offset = end;
  } while (offset < plaintext.length);
  return out.takeBytes();
}

/// Inverse of [streamChunks] over the [chunks] bytes: every chunk but the
/// last is full and tagged as a message, the last one is tagged `FINAL`,
/// nothing follows it. Nothing is returned before every chunk opened.
/// With [fullChunks], the last chunk must be full too (a blob, whose
/// plaintext is padded to 64 KiB).
Uint8List openChunks(
  StreamPull stream,
  Uint8List chunks, {
  required Uint8List firstAd,
  bool fullChunks = false,
  int? maxPlaintext,
}) {
  const whole = streamChunk + streamOverhead;
  if (chunks.length < streamOverhead) {
    throw const FormatRejected('stream has no chunk');
  }
  if (fullChunks && chunks.length % whole != 0) {
    throw const FormatRejected('stream chunk is not full');
  }
  final count = (chunks.length + whole - 1) ~/ whole;
  if (maxPlaintext != null &&
      chunks.length - count * streamOverhead > maxPlaintext) {
    throw const FormatRejected('stream too large');
  }
  final out = BytesBuilder(copy: false);
  try {
    for (var i = 0; i < count; i++) {
      final start = i * whole;
      final end = start + whole < chunks.length ? start + whole : chunks.length;
      if (end - start < streamOverhead) {
        throw const FormatRejected('stream chunk is cut');
      }
      final ({Uint8List message, StreamTag tag}) opened;
      try {
        opened = stream.pull(
          Uint8List.sublistView(chunks, start, end),
          additionalData: i == 0 ? firstAd : null,
        );
      } on CryptoException {
        throw FormatRejected('stream chunk does not open', chunk: i);
      }
      final last = i == count - 1;
      if (last && opened.tag != StreamTag.finalChunk) {
        throw const FormatRejected('stream ends before FINAL');
      }
      if (!last && opened.tag != StreamTag.message) {
        throw const FormatRejected('stream chunk tag');
      }
      out.add(opened.message);
    }
  } finally {
    stream.close();
  }
  return out.takeBytes();
}
