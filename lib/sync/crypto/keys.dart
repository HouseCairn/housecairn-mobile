// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:convert';
import 'dart:typed_data';

import '../../core/crypto.dart';
import '../../core/store.dart';
import 'wire.dart';

/// The keys of docs/protocol.md section 2.1 that this lot makes (lot 5):
/// the device keys, the epoch keys and their subkeys. The recovery seed and
/// its keys come with the recovery code (lot 5b).

/// The keys of this phone: an Ed25519 key pair to sign and an X25519 key
/// pair to receive sealed epoch keys, made at random once and never sent
/// (docs/adr/0004-encryption-and-family-keys.md).
class DeviceKeys {
  const DeviceKeys({required this.sign, required this.box});

  final KeyPair sign;
  final KeyPair box;

  static const _version = 1;

  /// The bytes kept in the secure store: version, the install mark, the
  /// Ed25519 secret key (64 bytes, its public key is its last 32), the X25519
  /// public key and secret key (32 each).
  Uint8List _encode(Uint8List install) => concat([
    [_version],
    install,
    sign.secretKey,
    box.publicKey,
    box.secretKey,
  ]);

  static (Uint8List install, DeviceKeys keys)? _decode(Uint8List bytes) {
    if (bytes.length != 1 + 16 + 64 + 32 + 32 || bytes[0] != _version) {
      return null;
    }
    final r = Reader(bytes)..u8('version');
    final install = Uint8List.fromList(r.take(16, 'install'));
    final signSecret = Uint8List.fromList(r.take(64, 'sign'));
    final boxPublic = Uint8List.fromList(r.take(32, 'box'));
    final boxSecret = Uint8List.fromList(r.take(32, 'box'));
    return (
      install,
      DeviceKeys(
        sign: KeyPair(
          publicKey: Uint8List.fromList(signSecret.sublist(32)),
          secretKey: signSecret,
        ),
        box: KeyPair(publicKey: boxPublic, secretKey: boxSecret),
      ),
    );
  }
}

/// The key of one epoch `E[e]` (32 random bytes, `e` ≥ 1) and its subkeys.
class EpochKey {
  EpochKey(this.epoch, this.key) {
    if (epoch < 1) throw ArgumentError.value(epoch, 'epoch');
    if (key.length != 32) throw ArgumentError('an epoch key is 32 bytes');
  }

  /// A new epoch key, at random.
  factory EpochKey.random(Crypto crypto, int epoch) =>
      EpochKey(epoch, crypto.randomBytes(32));

  final int epoch;
  final Uint8List key;

  /// `kdf(E[e], id=1, ctx="hcbatch_")`.
  Uint8List batchKey(Crypto crypto) =>
      crypto.kdf(key: key, id: 1, context: 'hcbatch_');

  /// `kdf(E[e], id=2, ctx="hcsnap__")`.
  Uint8List snapshotKey(Crypto crypto) =>
      crypto.kdf(key: key, id: 2, context: 'hcsnap__');

  /// `kdf(E[e], id=3, ctx="hcepoch_")`: the key check `kc` that the `epoch`
  /// record of [epoch] carries (docs/protocol.md section 2.5, lot 5b).
  Uint8List check(Crypto crypto) =>
      crypto.kdf(key: key, id: 3, context: 'hcepoch_');
}

/// A small value kept in the app's own files, which the system deletes with
/// the app. It tells the keys of this install from those an earlier install
/// left in the iOS Keychain, which survives the removal of an app
/// (docs/threat-model.md, "Lost or stolen phone").
abstract interface class InstallMark {
  Future<Uint8List?> read();

  Future<void> write(Uint8List value);
}

/// [InstallMark] of a test: a value in memory.
class MemoryInstallMark implements InstallMark {
  Uint8List? value;

  @override
  Future<Uint8List?> read() async => value;

  @override
  Future<void> write(Uint8List value) async => this.value = value;
}

/// The keys of sync in the secure store ([Store]): the device keys and the
/// epoch keys of each space, and the keys of the blobs. The app opens it
/// for the family way (lot 6e3): the device keys of the relay, the blob keys
/// of the sealed transport.
///
/// The keys survive an update of the app, since the Keychain and the
/// Keystore keep their items and the app keeps its files. They are gone
/// after an uninstall: Android deletes the app's data and its Keystore keys;
/// iOS keeps Keychain items, but the install mark of [mark] goes with the
/// app, so keys found without it are an earlier install's and are deleted
/// before new ones are made. A backup by the system never carries the
/// secure store (docs/threat-model.md).
class SyncKeyStore {
  SyncKeyStore(this.crypto, this.store, this.mark);

  final Crypto crypto;
  final Store store;
  final InstallMark mark;

  static const deviceKeysKey = 'sync_device_keys';
  static const epochKeysKey = 'sync_epoch_keys';

  /// The keys of this phone, made at random on the first call of this
  /// install.
  Future<DeviceKeys> deviceKeys() async {
    final install = await _install();
    final stored = await store.read(deviceKeysKey);
    final decoded = stored == null ? null : DeviceKeys._decode(stored);
    if (decoded != null && sameBytes(decoded.$1, install)) return decoded.$2;
    if (stored != null) await _forgetKeys();
    final keys = DeviceKeys(
      sign: crypto.signKeyPair(),
      box: crypto.boxKeyPair(),
    );
    await store.write(deviceKeysKey, keys._encode(install));
    return keys;
  }

  /// Keeps the key of [epoch] of the space [space].
  Future<void> putEpochKey(Uint8List space, EpochKey key) async {
    final all = await _epochKeys();
    (all[b64(space)] ??= {})['${key.epoch}'] = b64(key.key);
    await store.write(epochKeysKey, _encodeEpochs(await _install(), all));
  }

  /// The key of [epoch] of [space], or `null` when this phone has none.
  Future<EpochKey?> epochKey(Uint8List space, int epoch) async {
    final text = (await _epochKeys())[b64(space)]?['$epoch'];
    return text == null ? null : EpochKey(epoch, unb64(text, length: 32));
  }

  /// Deletes every key of sync of this phone.
  Future<void> forget() => _forgetKeys();

  static const blobKeysKey = 'sync_blob_keys';

  /// The keys and sizes of the blobs of the relay way, by the `file` of
  /// their reference, as text pairs (`b64` key, size) (lot 6e3): kept in
  /// the secure store with the other keys, bound to this install as they
  /// are, and gone with them.
  Future<Map<String, (String, int)>> blobSecrets() async {
    final install = await _install();
    final bytes = await store.read(blobKeysKey);
    if (bytes == null || bytes.length < 17 || bytes[0] != 1) return {};
    if (!sameBytes(bytes.sublist(1, 17), install)) return {};
    try {
      final decoded = jsonDecode(utf8.decode(bytes.sublist(17)));
      return {
        for (final MapEntry(:key, :value)
            in (decoded as Map<String, Object?>).entries)
          key: switch (value) {
            [final String k, final int size] => (k, size),
            _ => throw const FormatException(),
          },
      };
    } on Object {
      return {};
    }
  }

  /// Writes every blob secret of [all] at once.
  Future<void> putBlobSecrets(Map<String, (String, int)> all) async {
    final install = await _install();
    await store.write(
      blobKeysKey,
      concat([
        [1],
        install,
        utf8.encode(
          jsonEncode({
            for (final MapEntry(:key, :value) in all.entries)
              key: [value.$1, value.$2],
          }),
        ),
      ]),
    );
  }

  static const recoveryCodeKey = 'sync_recovery_pending';

  /// Keeps the recovery code of a space this phone just started, in the
  /// secure store, until the person confirms they wrote it down (lot 6e3):
  /// closing the app before that must not lose the only time it is shown.
  /// Bound to this install as the keys are.
  Future<void> putRecoveryCode(String text) async {
    final install = await _install();
    await store.write(
      recoveryCodeKey,
      concat([
        [1],
        install,
        utf8.encode(text),
      ]),
    );
  }

  /// The recovery code not confirmed yet, or `null` when there is none.
  Future<String?> pendingRecoveryCode() async {
    final bytes = await store.read(recoveryCodeKey);
    if (bytes == null || bytes.length < 18 || bytes[0] != 1) return null;
    if (!sameBytes(bytes.sublist(1, 17), await _install())) return null;
    try {
      return utf8.decode(bytes.sublist(17));
    } on FormatException {
      return null;
    }
  }

  /// The person wrote the code down: it is deleted.
  Future<void> clearRecoveryCode() => store.delete(recoveryCodeKey);

  Future<void> _forgetKeys() async {
    await store.delete(deviceKeysKey);
    await store.delete(epochKeysKey);
    await store.delete(blobKeysKey);
    await store.delete(recoveryCodeKey);
  }

  Future<Uint8List> _install() async {
    final existing = await mark.read();
    if (existing != null && existing.length == 16) return existing;
    // A new install: whatever the secure store holds is of an earlier one.
    await _forgetKeys();
    final install = crypto.randomBytes(16);
    await mark.write(install);
    return install;
  }

  Future<Map<String, Map<String, String>>> _epochKeys() async {
    final install = await _install();
    final bytes = await store.read(epochKeysKey);
    if (bytes == null || bytes.length < 17 || bytes[0] != 1) return {};
    if (!sameBytes(bytes.sublist(1, 17), install)) return {};
    final decoded = jsonDecode(utf8.decode(bytes.sublist(17)));
    return {
      for (final MapEntry(:key, :value)
          in (decoded as Map<String, Object?>).entries)
        key: (value as Map<String, Object?>).cast<String, String>(),
    };
  }

  static Uint8List _encodeEpochs(
    Uint8List install,
    Map<String, Map<String, String>> all,
  ) => concat([
    [1],
    install,
    utf8.encode(jsonEncode(all)),
  ]);
}
