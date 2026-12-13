// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:convert';
import 'dart:typed_data';

import 'package:unorm_dart/unorm_dart.dart' as unorm;

import '../../core/crypto.dart';
import 'wire.dart';

/// The backup file of docs/protocol.md section 5, the encrypted export:
///
/// ```
/// "HCBK" | u8 version = 1 | salt 16 bytes | u64 opslimit | u64 memlimit |
/// stream header 24 bytes | chunks
/// ```
///
/// Key = `pwhash(32, passphrase, salt, opslimit, memlimit, Argon2id13)`,
/// libsodium's `MODERATE` limits by default; chunks of 64 KiB of plaintext,
/// the last one tagged `FINAL`. The plaintext (a ZIP with its manifest) is
/// given and returned as bytes: the export and the import come in lot 5b.
///
/// The section says nothing of additional data: the chunks have none, and
/// the header is bound to the key all the same, since the salt and the
/// limits make it (a changed byte gives another key, and the first chunk
/// does not open). The passphrase is prepared by [preparePassphrase].
class Backup {
  Backup._();

  static final magic = ascii('HCBK');
  static const version = 1;

  /// Bytes before the first chunk.
  static const headerBytes = 4 + 1 + 16 + 8 + 8 + streamHeaderBytes;

  /// The Argon2id limits of every export the app writes: libsodium's
  /// `MODERATE` (3 passes, 256 MiB), the default of section 5. Fixed here
  /// rather than read from libsodium at run time, so that the work a file
  /// asks does not move with the library; `test/backup_settings_test.dart`
  /// checks that they are still libsodium's, and that the export of the
  /// settings writes them.
  static const exportLimits = (ops: 3, mem: 256 * 1024 * 1024);

  /// The most an imported file may ask: libsodium's `SENSITIVE` (4 passes,
  /// 1 GiB). A file above is refused before any work ([open]).
  static const importMaxLimits = (ops: 4, mem: 1024 * 1024 * 1024);

  /// The bytes of [text] given to `pwhash`, as section 5 prepares them after
  /// the `OpaqueString` profile of RFC 8265: every non-ASCII space (Unicode
  /// category `Zs`) becomes U+0020, then the text is normalized to NFC, then
  /// encoded in UTF-8. A passphrase typed with decomposed accents (NFD) thus
  /// gives the same key as the composed one. The `FreeformClass` check of
  /// RFC 8264 is not applied. Throws [ArgumentError] for an empty passphrase.
  static Uint8List preparePassphrase(String text) {
    final spaced = text.replaceAll(_nonAsciiSpace, ' ');
    final normalized = unorm.nfc(spaced);
    if (normalized.isEmpty) {
      throw ArgumentError.value(text, 'passphrase', 'empty');
    }
    return Uint8List.fromList(utf8.encode(normalized));
  }

  /// Unicode general category Zs, U+0020 excepted (Unicode 18).
  static final _nonAsciiSpace = RegExp(
    '[\u00A0\u1680\u2000-\u200A\u202F\u205F\u3000]',
  );

  static Uint8List encode(
    Crypto crypto, {
    required String passphrase,
    required Uint8List plaintext,
    required int opsLimit,
    required int memLimit,
    Uint8List? salt,
  }) {
    final prepared = preparePassphrase(passphrase);
    final s = salt ?? crypto.randomBytes(16);
    final key = crypto.pwhash(
      length: 32,
      passphrase: prepared,
      salt: s,
      opsLimit: opsLimit,
      memLimit: memLimit,
    );
    final stream = crypto.streamPush(key);
    try {
      return concat([
        magic,
        [version],
        s,
        u64(opsLimit),
        u64(memLimit),
        stream.header,
        streamChunks(stream, plaintext, firstAd: Uint8List(0)),
      ]);
    } finally {
      stream.close();
    }
  }

  /// The plaintext of [bytes]. A wrong or empty passphrase, or a file changed in its
  /// header or its first chunk, throws [WrongPassphrase]; a file changed or
  /// cut further on throws [FormatRejected]. Nothing is returned before the
  /// `FINAL` chunk opened. Limits above [maxOps] and [maxMem] (libsodium's
  /// `SENSITIVE`) are refused before any work, so that a file cannot make
  /// the phone spend more.
  static Uint8List open(
    Crypto crypto,
    Uint8List bytes, {
    required String passphrase,
    required int maxOps,
    required int maxMem,
  }) {
    final r = Reader(bytes);
    if (!sameBytes(r.take(4, 'magic'), magic)) {
      throw const FormatRejected('backup magic');
    }
    if (r.u8('version') != version) {
      throw const FormatRejected('backup version');
    }
    final salt = r.take(16, 'salt');
    final ops = r.u64('opslimit');
    final mem = r.u64('memlimit');
    if (ops > maxOps || mem > maxMem) {
      throw const FormatRejected('backup limits too high');
    }
    final header = r.take(streamHeaderBytes, 'stream header');
    if (r.remaining < streamOverhead) {
      throw const FormatRejected('backup has no chunk');
    }
    final Uint8List prepared;
    try {
      prepared = preparePassphrase(passphrase);
    } on ArgumentError {
      throw const WrongPassphrase();
    }
    final Uint8List key;
    try {
      key = crypto.pwhash(
        length: 32,
        passphrase: prepared,
        salt: Uint8List.fromList(salt),
        opsLimit: ops,
        memLimit: mem,
      );
    } on CryptoException {
      throw const FormatRejected('backup limits');
    }
    final StreamPull stream;
    try {
      stream = crypto.streamPull(key, header);
    } on CryptoException {
      throw const FormatRejected('backup stream header');
    }
    try {
      return openChunks(stream, r.rest(), firstAd: Uint8List(0));
    } on FormatRejected catch (e) {
      // A wrong key fails on the first chunk; a later one is damage.
      if (e.chunk == 0) throw const WrongPassphrase();
      rethrow;
    }
  }
}

/// The passphrase does not open the backup file (or its header was
/// changed, which cannot be told apart).
class WrongPassphrase extends FormatRejected {
  const WrongPassphrase() : super('wrong passphrase');
}
