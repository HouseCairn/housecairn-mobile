// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:typed_data';

/// Cryptography of the app, behind an interface
/// (docs/adr/0001-flutter-stack-and-packages.md, "Consequences").
///
/// Each method is one primitive of docs/protocol.md, section 1, under the same
/// name. `SodiumCrypto` (`sodium_crypto.dart`, lot 5,
/// docs/adr/0016-libsodium-binding.md) implements them with libsodium, and
/// test/protocol_vectors_test.dart checks them against the committed test
/// vectors. Nothing in the app calls them yet: the formats of
/// `lib/sync/crypto/` use them, and no transport sends what they make.
abstract interface class Crypto {
  /// `randombytes_buf`: [length] bytes from the system's secure generator.
  Uint8List randomBytes(int length);

  /// `aead`: XChaCha20-Poly1305 (IETF) encryption of [message] with [key]
  /// (32 bytes) and [nonce] (24 bytes), authenticating [additionalData].
  Uint8List aeadEncrypt({
    required Uint8List key,
    required Uint8List nonce,
    required Uint8List message,
    Uint8List? additionalData,
  });

  /// Inverse of [aeadEncrypt]; throws [CryptoException] when the ciphertext,
  /// the nonce, the key or [additionalData] do not match.
  Uint8List aeadDecrypt({
    required Uint8List key,
    required Uint8List nonce,
    required Uint8List ciphertext,
    Uint8List? additionalData,
  });

  /// A new random X25519 key pair (`crypto_box_keypair`), for [seal].
  KeyPair boxKeyPair();

  /// `seal`: anonymous sealed box of [message] for the X25519 [publicKey].
  Uint8List seal({required Uint8List publicKey, required Uint8List message});

  /// Inverse of [seal] with the recipient's key pair; throws [CryptoException]
  /// when the box is not for these keys or was changed.
  Uint8List openSealed({
    required Uint8List publicKey,
    required Uint8List secretKey,
    required Uint8List box,
  });

  /// A new random Ed25519 key pair (`crypto_sign_keypair`): a public key of
  /// 32 bytes and a secret key of 64 (the seed, then the public key).
  KeyPair signKeyPair();

  /// The Ed25519 key pair of a 32-byte [seed] (`crypto_sign_seed_keypair`),
  /// for the keys of the recovery code (docs/protocol.md section 2.1).
  KeyPair signKeyPairFromSeed(Uint8List seed);

  /// The X25519 key pair of a 32-byte [seed] (`crypto_box_seed_keypair`).
  KeyPair boxKeyPairFromSeed(Uint8List seed);

  /// `sign`: detached Ed25519 signature of [message].
  Uint8List sign({required Uint8List secretKey, required Uint8List message});

  /// Checks a detached Ed25519 [signature] of [message].
  bool verify({
    required Uint8List publicKey,
    required Uint8List message,
    required Uint8List signature,
  });

  /// `kdf`: subkey [id] of [key] in [context] (8 ASCII characters), of
  /// [length] bytes (BLAKE2b, `crypto_kdf_derive_from_key`).
  Uint8List kdf({
    required Uint8List key,
    required int id,
    required String context,
    int length = 32,
  });

  /// `hash`: BLAKE2b of [message], of [length] bytes (`crypto_generichash`),
  /// keyed by [key] when it is given.
  Uint8List hash(Uint8List message, {int length = 32, Uint8List? key});

  /// `pad`: [message] padded to a multiple of [blockSize] (`sodium_pad`,
  /// ISO/IEC 7816-4: at least one byte is added).
  Uint8List pad(Uint8List message, int blockSize);

  /// Inverse of [pad]; throws [CryptoException] when the padding is wrong.
  Uint8List unpad(Uint8List padded, int blockSize);

  /// `stream`: a new encrypting `crypto_secretstream_xchacha20poly1305` under
  /// [key] (32 bytes). Its [StreamPush.header] goes before the chunks.
  StreamPush streamPush(Uint8List key);

  /// The decrypting side of [streamPush], from the [header] of 24 bytes;
  /// throws [CryptoException] when the header is not one.
  StreamPull streamPull(Uint8List key, Uint8List header);

  /// `pwhash`: [length] bytes derived from [passphrase] (its bytes, as
  /// given) and [salt] (16 bytes) by Argon2id 1.3 with [opsLimit] and
  /// [memLimit] (bytes).
  Uint8List pwhash({
    required int length,
    required Uint8List passphrase,
    required Uint8List salt,
    required int opsLimit,
    required int memLimit,
  });
}

/// A public key and its secret key.
class KeyPair {
  const KeyPair({required this.publicKey, required this.secretKey});

  final Uint8List publicKey;
  final Uint8List secretKey;
}

/// The tag of a chunk of a secret stream: the last chunk of each format of
/// docs/protocol.md is [finalChunk], every other one [message].
enum StreamTag { message, push, rekey, finalChunk }

/// One encrypting secret stream: chunks are pushed in order.
abstract interface class StreamPush {
  /// The stream header (24 bytes), written before the first chunk.
  Uint8List get header;

  /// The encrypted chunk of [message] (17 bytes longer), with [tag] and
  /// [additionalData].
  Uint8List push(
    Uint8List message, {
    Uint8List? additionalData,
    StreamTag tag = StreamTag.message,
  });

  /// Wipes the state; nothing can be pushed after.
  void close();
}

/// One decrypting secret stream: chunks are pulled in the order pushed.
abstract interface class StreamPull {
  /// The plaintext and the tag of [chunk]; throws [CryptoException] when the
  /// chunk, its place in the stream or [additionalData] do not match.
  ({Uint8List message, StreamTag tag}) pull(
    Uint8List chunk, {
    Uint8List? additionalData,
  });

  /// Wipes the state; nothing can be pulled after.
  void close();
}

/// A failed check: wrong key, changed ciphertext or signature.
class CryptoException implements Exception {
  const CryptoException(this.message);

  final String message;

  @override
  String toString() => 'CryptoException: $message';
}
