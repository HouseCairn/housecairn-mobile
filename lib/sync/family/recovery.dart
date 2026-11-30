// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:typed_data';

import '../../core/crypto.dart';
import '../crypto/keys.dart';
import '../crypto/wire.dart';

/// The recovery code of docs/adr/0004-encryption-and-family-keys.md: a seed
/// of 32 random bytes, written as 8 groups of 7 base32 characters with a
/// checksum, from which the keys of the recovery member come
/// (docs/protocol.md section 2.1):
///
/// - signing key pair: `crypto_sign_seed_keypair(kdf(seed, 1, "hcrecov_"))`;
/// - box key pair: `crypto_box_seed_keypair(kdf(seed, 2, "hcrecov_"))`;
/// - its device id in the log: `kdf(seed, 3, "hcrecov_")`, 16 bytes, so that
///   the code alone finds it again.
///
/// Text: the 32 bytes of the seed and 3 bytes of checksum (the first 3 of
/// `hash("hcrcode1" || seed)`), 35 bytes, in base32 of RFC 4648 without
/// padding (56 characters), in groups of 7 joined by `-`. Reading accepts
/// lower case, spaces and dashes anywhere, and refuses a wrong checksum.
class RecoveryCode {
  RecoveryCode(this.seed) {
    if (seed.length != 32) throw ArgumentError('a recovery seed is 32 bytes');
  }

  factory RecoveryCode.random(Crypto crypto) =>
      RecoveryCode(crypto.randomBytes(32));

  final Uint8List seed;

  static const _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

  static Uint8List _checksum(Crypto crypto, Uint8List seed) =>
      Uint8List.sublistView(
        crypto.hash(concat([ascii('hcrcode1'), seed])),
        0,
        3,
      );

  /// The code as the person writes it down.
  String text(Crypto crypto) {
    final bytes = concat([seed, _checksum(crypto, seed)]);
    final out = StringBuffer();
    var buffer = 0;
    var bits = 0;
    var count = 0;
    for (final byte in bytes) {
      buffer = (buffer << 8) | byte;
      bits += 8;
      while (bits >= 5) {
        bits -= 5;
        if (count > 0 && count % 7 == 0) out.write('-');
        out.write(_alphabet[(buffer >> bits) & 31]);
        buffer &= (1 << bits) - 1;
        count++;
      }
    }
    // 35 bytes are 280 bits: exactly 56 characters, nothing left.
    return out.toString();
  }

  /// Reads a code typed or scanned. Throws [FormatRejected] when it is not
  /// 56 base32 characters or its checksum is wrong.
  factory RecoveryCode.parse(Crypto crypto, String text) {
    final clean = text.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
    if (clean.length != 56) throw const FormatRejected('recovery code length');
    final out = BytesBuilder();
    var buffer = 0;
    var bits = 0;
    for (final char in clean.split('')) {
      final value = _alphabet.indexOf(char);
      if (value < 0) throw const FormatRejected('recovery code character');
      buffer = (buffer << 5) | value;
      bits += 5;
      if (bits >= 8) {
        bits -= 8;
        out.addByte((buffer >> bits) & 0xff);
        buffer &= (1 << bits) - 1;
      }
    }
    final bytes = out.takeBytes();
    final seed = Uint8List.fromList(bytes.sublist(0, 32));
    if (!sameBytes(bytes.sublist(32), _checksum(crypto, seed))) {
      throw const FormatRejected('recovery code checksum');
    }
    return RecoveryCode(seed);
  }

  /// The keys and the device id of the recovery member.
  ({Uint8List id, DeviceKeys keys}) member(Crypto crypto) => (
    id: crypto.kdf(key: seed, id: 3, context: 'hcrecov_', length: 16),
    keys: DeviceKeys(
      sign: crypto.signKeyPairFromSeed(
        crypto.kdf(key: seed, id: 1, context: 'hcrecov_'),
      ),
      box: crypto.boxKeyPairFromSeed(
        crypto.kdf(key: seed, id: 2, context: 'hcrecov_'),
      ),
    ),
  );
}
