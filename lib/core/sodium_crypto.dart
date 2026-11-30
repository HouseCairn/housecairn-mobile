// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:ffi';
import 'dart:typed_data';

import 'package:sodium/sodium.ffi.dart';

import 'crypto.dart';

/// [Crypto] on libsodium, through the raw bindings of the `sodium` package
/// (docs/adr/0016-libsodium-binding.md). The package builds libsodium from
/// the source archive it carries, by its build hook, for the phone and for
/// the tests; test/sodium_source_test.dart checks that archive.
///
/// Every buffer given to libsodium is allocated by `sodium_malloc` and wiped
/// by `sodium_free` as soon as the call returns; the results are copied to
/// Dart lists. A secret in a Dart list cannot be wiped: the keys of the
/// formats stay in memory as long as the garbage collector keeps them, a
/// limit the threat model names (docs/threat-model.md, lost or stolen phone).
class SodiumCrypto implements Crypto {
  SodiumCrypto._(this._s);

  static SodiumCrypto? _instance;

  /// The one instance, after `sodium_init`; throws [CryptoException] when
  /// libsodium cannot start.
  factory SodiumCrypto() {
    final existing = _instance;
    if (existing != null) return existing;
    const s = LibSodiumFFI();
    if (s.sodium_init() < 0) {
      throw const CryptoException('libsodium could not be initialised');
    }
    return _instance = SodiumCrypto._(s);
  }

  final LibSodiumFFI _s;

  /// The version of libsodium linked, as it reports it.
  String get version {
    final chars = _s.sodium_version_string().cast<Uint8>();
    var length = 0;
    while (chars[length] != 0) {
      length++;
    }
    return String.fromCharCodes(chars.asTypedList(length));
  }

  @override
  Uint8List randomBytes(int length) => _run((m) {
    final out = m.alloc(length);
    _s.randombytes_buf(out.cast(), length);
    return m.read(out, length);
  });

  @override
  Uint8List aeadEncrypt({
    required Uint8List key,
    required Uint8List nonce,
    required Uint8List message,
    Uint8List? additionalData,
  }) {
    _length(key, _s.crypto_aead_xchacha20poly1305_ietf_keybytes(), 'key');
    _length(nonce, _s.crypto_aead_xchacha20poly1305_ietf_npubbytes(), 'nonce');
    return _run((m) {
      final length =
          message.length + _s.crypto_aead_xchacha20poly1305_ietf_abytes();
      final out = m.alloc(length);
      final ad = additionalData ?? Uint8List(0);
      _check(
        _s.crypto_aead_xchacha20poly1305_ietf_encrypt(
          out,
          nullptr,
          m.copy(message),
          message.length,
          m.copy(ad),
          ad.length,
          nullptr,
          m.copy(nonce),
          m.copy(key),
        ),
        'aead encryption failed',
      );
      return m.read(out, length);
    });
  }

  @override
  Uint8List aeadDecrypt({
    required Uint8List key,
    required Uint8List nonce,
    required Uint8List ciphertext,
    Uint8List? additionalData,
  }) {
    _length(key, _s.crypto_aead_xchacha20poly1305_ietf_keybytes(), 'key');
    _length(nonce, _s.crypto_aead_xchacha20poly1305_ietf_npubbytes(), 'nonce');
    final tag = _s.crypto_aead_xchacha20poly1305_ietf_abytes();
    if (ciphertext.length < tag) {
      throw const CryptoException('aead ciphertext too short');
    }
    return _run((m) {
      final length = ciphertext.length - tag;
      final out = m.alloc(length);
      final ad = additionalData ?? Uint8List(0);
      _check(
        _s.crypto_aead_xchacha20poly1305_ietf_decrypt(
          out,
          nullptr,
          nullptr,
          m.copy(ciphertext),
          ciphertext.length,
          m.copy(ad),
          ad.length,
          m.copy(nonce),
          m.copy(key),
        ),
        'aead ciphertext does not open',
      );
      return m.read(out, length);
    });
  }

  @override
  KeyPair boxKeyPair() => _run((m) {
    final pk = m.alloc(_s.crypto_box_publickeybytes());
    final sk = m.alloc(_s.crypto_box_secretkeybytes());
    _check(_s.crypto_box_keypair(pk, sk), 'box key pair failed');
    return KeyPair(
      publicKey: m.read(pk, _s.crypto_box_publickeybytes()),
      secretKey: m.read(sk, _s.crypto_box_secretkeybytes()),
    );
  });

  @override
  Uint8List seal({required Uint8List publicKey, required Uint8List message}) {
    _length(publicKey, _s.crypto_box_publickeybytes(), 'box public key');
    return _run((m) {
      final length = message.length + _s.crypto_box_sealbytes();
      final out = m.alloc(length);
      _check(
        _s.crypto_box_seal(
          out,
          m.copy(message),
          message.length,
          m.copy(publicKey),
        ),
        'seal failed',
      );
      return m.read(out, length);
    });
  }

  @override
  Uint8List openSealed({
    required Uint8List publicKey,
    required Uint8List secretKey,
    required Uint8List box,
  }) {
    _length(publicKey, _s.crypto_box_publickeybytes(), 'box public key');
    _length(secretKey, _s.crypto_box_secretkeybytes(), 'box secret key');
    final overhead = _s.crypto_box_sealbytes();
    if (box.length < overhead) {
      throw const CryptoException('sealed box too short');
    }
    return _run((m) {
      final length = box.length - overhead;
      final out = m.alloc(length);
      _check(
        _s.crypto_box_seal_open(
          out,
          m.copy(box),
          box.length,
          m.copy(publicKey),
          m.copy(secretKey),
        ),
        'sealed box does not open',
      );
      return m.read(out, length);
    });
  }

  @override
  KeyPair signKeyPair() => _run((m) {
    final pk = m.alloc(_s.crypto_sign_publickeybytes());
    final sk = m.alloc(_s.crypto_sign_secretkeybytes());
    _check(_s.crypto_sign_keypair(pk, sk), 'sign key pair failed');
    return KeyPair(
      publicKey: m.read(pk, _s.crypto_sign_publickeybytes()),
      secretKey: m.read(sk, _s.crypto_sign_secretkeybytes()),
    );
  });

  @override
  KeyPair signKeyPairFromSeed(Uint8List seed) {
    _length(seed, _s.crypto_sign_seedbytes(), 'sign seed');
    return _run((m) {
      final pk = m.alloc(_s.crypto_sign_publickeybytes());
      final sk = m.alloc(_s.crypto_sign_secretkeybytes());
      _check(
        _s.crypto_sign_seed_keypair(pk, sk, m.copy(seed)),
        'sign seed key pair failed',
      );
      return KeyPair(
        publicKey: m.read(pk, _s.crypto_sign_publickeybytes()),
        secretKey: m.read(sk, _s.crypto_sign_secretkeybytes()),
      );
    });
  }

  @override
  KeyPair boxKeyPairFromSeed(Uint8List seed) {
    _length(seed, _s.crypto_box_seedbytes(), 'box seed');
    return _run((m) {
      final pk = m.alloc(_s.crypto_box_publickeybytes());
      final sk = m.alloc(_s.crypto_box_secretkeybytes());
      _check(
        _s.crypto_box_seed_keypair(pk, sk, m.copy(seed)),
        'box seed key pair failed',
      );
      return KeyPair(
        publicKey: m.read(pk, _s.crypto_box_publickeybytes()),
        secretKey: m.read(sk, _s.crypto_box_secretkeybytes()),
      );
    });
  }

  @override
  Uint8List sign({required Uint8List secretKey, required Uint8List message}) {
    _length(secretKey, _s.crypto_sign_secretkeybytes(), 'sign secret key');
    return _run((m) {
      final out = m.alloc(_s.crypto_sign_bytes());
      _check(
        _s.crypto_sign_detached(
          out,
          nullptr,
          m.copy(message),
          message.length,
          m.copy(secretKey),
        ),
        'signature failed',
      );
      return m.read(out, _s.crypto_sign_bytes());
    });
  }

  @override
  bool verify({
    required Uint8List publicKey,
    required Uint8List message,
    required Uint8List signature,
  }) {
    if (publicKey.length != _s.crypto_sign_publickeybytes() ||
        signature.length != _s.crypto_sign_bytes()) {
      return false;
    }
    return _run(
      (m) =>
          _s.crypto_sign_verify_detached(
            m.copy(signature),
            m.copy(message),
            message.length,
            m.copy(publicKey),
          ) ==
          0,
    );
  }

  @override
  Uint8List kdf({
    required Uint8List key,
    required int id,
    required String context,
    int length = 32,
  }) {
    _length(key, _s.crypto_kdf_keybytes(), 'kdf key');
    final ctx = Uint8List.fromList(context.codeUnits);
    if (ctx.length != _s.crypto_kdf_contextbytes() ||
        ctx.any((c) => c < 0x20 || c > 0x7e)) {
      throw const CryptoException('kdf context is not 8 ASCII characters');
    }
    if (id < 0 ||
        length < _s.crypto_kdf_bytes_min() ||
        length > _s.crypto_kdf_bytes_max()) {
      throw const CryptoException('kdf id or length out of range');
    }
    return _run((m) {
      final out = m.alloc(length);
      _check(
        _s.crypto_kdf_derive_from_key(
          out,
          length,
          id,
          m.copy(ctx).cast(),
          m.copy(key),
        ),
        'kdf failed',
      );
      return m.read(out, length);
    });
  }

  @override
  Uint8List hash(Uint8List message, {int length = 32, Uint8List? key}) {
    if (length < _s.crypto_generichash_bytes_min() ||
        length > _s.crypto_generichash_bytes_max()) {
      throw const CryptoException('hash length out of range');
    }
    final k = key ?? Uint8List(0);
    return _run((m) {
      final out = m.alloc(length);
      _check(
        _s.crypto_generichash(
          out,
          length,
          m.copy(message),
          message.length,
          k.isEmpty ? nullptr : m.copy(k),
          k.length,
        ),
        'hash failed',
      );
      return m.read(out, length);
    });
  }

  @override
  Uint8List pad(Uint8List message, int blockSize) {
    if (blockSize <= 0) throw const CryptoException('pad block size');
    final max = (message.length ~/ blockSize + 1) * blockSize;
    return _run((m) {
      final buffer = m.alloc(max);
      m.view(buffer, max).setAll(0, message);
      final size = m.allocSize();
      _check(
        _s.sodium_pad(size, buffer, message.length, blockSize, max),
        'pad failed',
      );
      return m.read(buffer, size.value);
    });
  }

  @override
  Uint8List unpad(Uint8List padded, int blockSize) {
    if (blockSize <= 0 || padded.isEmpty || padded.length % blockSize != 0) {
      throw const CryptoException('padding is wrong');
    }
    return _run((m) {
      final buffer = m.copy(padded);
      final size = m.allocSize();
      _check(
        _s.sodium_unpad(size, buffer, padded.length, blockSize),
        'padding is wrong',
      );
      return m.read(buffer, size.value);
    });
  }

  @override
  StreamPush streamPush(Uint8List key) {
    _length(key, _s.crypto_secretstream_xchacha20poly1305_keybytes(), 'key');
    final state = _Native.alloc(
      _s,
      _s.crypto_secretstream_xchacha20poly1305_statebytes(),
    );
    try {
      return _run((m) {
        final headerBytes = _s
            .crypto_secretstream_xchacha20poly1305_headerbytes();
        final header = m.alloc(headerBytes);
        _check(
          _s.crypto_secretstream_xchacha20poly1305_init_push(
            state.pointer.cast(),
            header,
            m.copy(key),
          ),
          'stream could not start',
        );
        return _SodiumPush(this, state, m.read(header, headerBytes));
      });
    } on Object {
      state.free();
      rethrow;
    }
  }

  @override
  StreamPull streamPull(Uint8List key, Uint8List header) {
    _length(key, _s.crypto_secretstream_xchacha20poly1305_keybytes(), 'key');
    _length(
      header,
      _s.crypto_secretstream_xchacha20poly1305_headerbytes(),
      'stream header',
    );
    final state = _Native.alloc(
      _s,
      _s.crypto_secretstream_xchacha20poly1305_statebytes(),
    );
    try {
      _run(
        (m) => _check(
          _s.crypto_secretstream_xchacha20poly1305_init_pull(
            state.pointer.cast(),
            m.copy(header),
            m.copy(key),
          ),
          'stream header is wrong',
        ),
      );
      return _SodiumPull(this, state);
    } on Object {
      state.free();
      rethrow;
    }
  }

  @override
  Uint8List pwhash({
    required int length,
    required Uint8List passphrase,
    required Uint8List salt,
    required int opsLimit,
    required int memLimit,
  }) {
    _length(salt, _s.crypto_pwhash_saltbytes(), 'salt');
    if (opsLimit < _s.crypto_pwhash_opslimit_min() ||
        opsLimit > _s.crypto_pwhash_opslimit_max() ||
        memLimit < _s.crypto_pwhash_memlimit_min() ||
        memLimit > _s.crypto_pwhash_memlimit_max() ||
        length < _s.crypto_pwhash_bytes_min()) {
      throw const CryptoException('pwhash limits out of range');
    }
    return _run((m) {
      final out = m.alloc(length);
      _check(
        _s.crypto_pwhash(
          out,
          length,
          m.copy(passphrase).cast(),
          passphrase.length,
          m.copy(salt),
          opsLimit,
          memLimit,
          _s.crypto_pwhash_alg_argon2id13(),
        ),
        'pwhash failed (out of memory?)',
      );
      return m.read(out, length);
    });
  }

  /// The Argon2id limits libsodium calls `MODERATE`, the defaults of the
  /// backup file (docs/protocol.md section 5).
  ({int ops, int mem}) get pwhashModerate => (
    ops: _s.crypto_pwhash_opslimit_moderate(),
    mem: _s.crypto_pwhash_memlimit_moderate(),
  );

  /// The Argon2id limits libsodium calls `SENSITIVE`, the highest the app
  /// reads in a backup file.
  ({int ops, int mem}) get pwhashSensitive => (
    ops: _s.crypto_pwhash_opslimit_sensitive(),
    mem: _s.crypto_pwhash_memlimit_sensitive(),
  );

  int _tagValue(StreamTag tag) => switch (tag) {
    StreamTag.message => _s.crypto_secretstream_xchacha20poly1305_tag_message(),
    StreamTag.push => _s.crypto_secretstream_xchacha20poly1305_tag_push(),
    StreamTag.rekey => _s.crypto_secretstream_xchacha20poly1305_tag_rekey(),
    StreamTag.finalChunk =>
      _s.crypto_secretstream_xchacha20poly1305_tag_final(),
  };

  StreamTag _tagOf(int value) {
    for (final tag in StreamTag.values) {
      if (_tagValue(tag) == value) return tag;
    }
    throw const CryptoException('unknown stream tag');
  }

  T _run<T>(T Function(_Scope m) body) {
    final scope = _Scope(_s);
    try {
      return body(scope);
    } finally {
      scope.free();
    }
  }

  static void _check(int result, String message) {
    if (result != 0) throw CryptoException(message);
  }

  static void _length(Uint8List value, int expected, String name) {
    if (value.length != expected) {
      throw CryptoException('$name must be $expected bytes');
    }
  }
}

class _SodiumPush implements StreamPush {
  _SodiumPush(this._c, this._state, this.header);

  final SodiumCrypto _c;
  final _Native _state;

  @override
  final Uint8List header;

  @override
  Uint8List push(
    Uint8List message, {
    Uint8List? additionalData,
    StreamTag tag = StreamTag.message,
  }) {
    final s = _c._s;
    final pointer = _state.live;
    final ad = additionalData ?? Uint8List(0);
    return _c._run((m) {
      final length =
          message.length + s.crypto_secretstream_xchacha20poly1305_abytes();
      final out = m.alloc(length);
      SodiumCrypto._check(
        s.crypto_secretstream_xchacha20poly1305_push(
          pointer.cast(),
          out,
          nullptr,
          m.copy(message),
          message.length,
          m.copy(ad),
          ad.length,
          _c._tagValue(tag),
        ),
        'stream push failed',
      );
      return m.read(out, length);
    });
  }

  @override
  void close() => _state.free();
}

class _SodiumPull implements StreamPull {
  _SodiumPull(this._c, this._state);

  final SodiumCrypto _c;
  final _Native _state;

  @override
  ({Uint8List message, StreamTag tag}) pull(
    Uint8List chunk, {
    Uint8List? additionalData,
  }) {
    final s = _c._s;
    final pointer = _state.live;
    final overhead = s.crypto_secretstream_xchacha20poly1305_abytes();
    if (chunk.length < overhead) {
      throw const CryptoException('stream chunk too short');
    }
    final ad = additionalData ?? Uint8List(0);
    return _c._run((m) {
      final length = chunk.length - overhead;
      final out = m.alloc(length);
      final tag = m.alloc(1);
      SodiumCrypto._check(
        s.crypto_secretstream_xchacha20poly1305_pull(
          pointer.cast(),
          out,
          nullptr,
          tag,
          m.copy(chunk),
          chunk.length,
          m.copy(ad),
          ad.length,
        ),
        'stream chunk does not open',
      );
      return (
        message: m.read(out, length),
        tag: _c._tagOf(tag.cast<Uint8>().value),
      );
    });
  }

  @override
  void close() => _state.free();
}

/// A block of `sodium_malloc` memory that outlives one call (the state of a
/// stream).
class _Native {
  _Native._(this._s, this.pointer);

  factory _Native.alloc(LibSodiumFFI s, int size) {
    final pointer = s.sodium_malloc(size);
    if (pointer == nullptr) throw const CryptoException('out of memory');
    return _Native._(s, pointer.cast());
  }

  final LibSodiumFFI _s;
  final Pointer<UnsignedChar> pointer;
  bool _freed = false;

  Pointer<UnsignedChar> get live {
    if (_freed) throw const CryptoException('stream is closed');
    return pointer;
  }

  void free() {
    if (_freed) return;
    _freed = true;
    _s.sodium_free(pointer.cast());
  }
}

/// The buffers of one call, freed (and wiped) together.
class _Scope {
  _Scope(this._s);

  final LibSodiumFFI _s;
  final _owned = <Pointer<Void>>[];

  Pointer<UnsignedChar> alloc(int length) {
    // sodium_malloc(0) may return a pointer that must not be read; one byte
    // keeps every buffer a real one.
    final pointer = _s.sodium_malloc(length < 1 ? 1 : length);
    if (pointer == nullptr) throw const CryptoException('out of memory');
    _owned.add(pointer);
    return pointer.cast();
  }

  Pointer<Size> allocSize() {
    final pointer = _s.sodium_malloc(sizeOf<Size>());
    if (pointer == nullptr) throw const CryptoException('out of memory');
    _owned.add(pointer);
    return pointer.cast();
  }

  Pointer<UnsignedChar> copy(Uint8List bytes) {
    final pointer = alloc(bytes.length);
    view(pointer, bytes.length).setAll(0, bytes);
    return pointer;
  }

  Uint8List view(Pointer<UnsignedChar> pointer, int length) =>
      pointer.cast<Uint8>().asTypedList(length);

  Uint8List read(Pointer<UnsignedChar> pointer, int length) =>
      Uint8List.fromList(view(pointer, length));

  void free() {
    for (final pointer in _owned) {
      _s.sodium_free(pointer);
    }
    _owned.clear();
  }
}
