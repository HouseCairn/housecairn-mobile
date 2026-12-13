// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:typed_data';

import 'package:housecairn_mobile/core/crypto.dart';
import 'package:housecairn_mobile/core/sodium_crypto.dart';

/// libsodium, with every `pwhash` the app asks recorded: its limits, so
/// that a test shows which Argon2id profile a path of the app uses, not
/// only that the function exists. Everything else goes to [SodiumCrypto].
class PwhashSpy implements Crypto {
  PwhashSpy([Crypto? inner]) : _c = inner ?? SodiumCrypto();

  final Crypto _c;

  /// The limits of each call, in order.
  final calls = <({int ops, int mem})>[];

  @override
  Uint8List pwhash({
    required int length,
    required Uint8List passphrase,
    required Uint8List salt,
    required int opsLimit,
    required int memLimit,
  }) {
    calls.add((ops: opsLimit, mem: memLimit));
    return _c.pwhash(
      length: length,
      passphrase: passphrase,
      salt: salt,
      opsLimit: opsLimit,
      memLimit: memLimit,
    );
  }

  @override
  Uint8List randomBytes(int length) => _c.randomBytes(length);

  @override
  Uint8List aeadEncrypt({
    required Uint8List key,
    required Uint8List nonce,
    required Uint8List message,
    Uint8List? additionalData,
  }) => _c.aeadEncrypt(
    key: key,
    nonce: nonce,
    message: message,
    additionalData: additionalData,
  );

  @override
  Uint8List aeadDecrypt({
    required Uint8List key,
    required Uint8List nonce,
    required Uint8List ciphertext,
    Uint8List? additionalData,
  }) => _c.aeadDecrypt(
    key: key,
    nonce: nonce,
    ciphertext: ciphertext,
    additionalData: additionalData,
  );

  @override
  KeyPair boxKeyPair() => _c.boxKeyPair();

  @override
  Uint8List seal({required Uint8List publicKey, required Uint8List message}) =>
      _c.seal(publicKey: publicKey, message: message);

  @override
  Uint8List openSealed({
    required Uint8List publicKey,
    required Uint8List secretKey,
    required Uint8List box,
  }) => _c.openSealed(publicKey: publicKey, secretKey: secretKey, box: box);

  @override
  KeyPair signKeyPair() => _c.signKeyPair();

  @override
  KeyPair signKeyPairFromSeed(Uint8List seed) => _c.signKeyPairFromSeed(seed);

  @override
  KeyPair boxKeyPairFromSeed(Uint8List seed) => _c.boxKeyPairFromSeed(seed);

  @override
  Uint8List sign({required Uint8List secretKey, required Uint8List message}) =>
      _c.sign(secretKey: secretKey, message: message);

  @override
  bool verify({
    required Uint8List publicKey,
    required Uint8List message,
    required Uint8List signature,
  }) => _c.verify(publicKey: publicKey, message: message, signature: signature);

  @override
  Uint8List kdf({
    required Uint8List key,
    required int id,
    required String context,
    int length = 32,
  }) => _c.kdf(key: key, id: id, context: context, length: length);

  @override
  Uint8List hash(Uint8List message, {int length = 32, Uint8List? key}) =>
      _c.hash(message, length: length, key: key);

  @override
  Uint8List pad(Uint8List message, int blockSize) => _c.pad(message, blockSize);

  @override
  Uint8List unpad(Uint8List padded, int blockSize) =>
      _c.unpad(padded, blockSize);

  @override
  StreamPush streamPush(Uint8List key) => _c.streamPush(key);

  @override
  StreamPull streamPull(Uint8List key, Uint8List header) =>
      _c.streamPull(key, header);
}
