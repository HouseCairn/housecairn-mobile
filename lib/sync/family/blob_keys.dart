// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:typed_data';

import '../crypto/keys.dart';
import '../crypto/wire.dart';

/// What a phone of the relay way must know to fetch and open the blob of a
/// file (docs/protocol.md section 2.9): its own key and the true size of
/// the file, both carried in the file reference of a signed batch.
typedef BlobSecret = ({Uint8List key, int size});

/// The key and size of each blob this phone made or read in a batch, by the
/// `file` of its reference. The reference the phone keeps in its column has
/// the form of section 2.10 (`file`, no `key`), the same in every way, so
/// the key lives here. The in-memory store serves the tests and the
/// transport until the relay client of lot 6 gives it a table of the
/// database; a key is never synced in clear and never leaves the phone
/// outside a sealed batch.
abstract interface class BlobKeys {
  Future<BlobSecret?> of(String file);

  Future<void> keep(String file, BlobSecret secret);
}

/// The blob keys of the app (lot 6e3): in the secure store, through
/// [SyncKeyStore], so that a restart of the app still opens the photos it
/// sent or read. Read once, then kept in memory too; each new key writes
/// the whole set again.
class StoredBlobKeys implements BlobKeys {
  StoredBlobKeys(this.keys);

  final SyncKeyStore keys;
  Map<String, (String, int)>? _all;

  Future<Map<String, (String, int)>> _read() async =>
      _all ??= await keys.blobSecrets();

  @override
  Future<BlobSecret?> of(String file) async {
    final found = (await _read())[file];
    if (found == null) return null;
    try {
      return (key: unb64(found.$1), size: found.$2);
    } on Object {
      return null;
    }
  }

  @override
  Future<void> keep(String file, BlobSecret secret) async {
    final all = await _read();
    final value = (b64(secret.key), secret.size);
    if (all[file] == value) return;
    all[file] = value;
    await keys.putBlobSecrets(all);
  }
}

class MemoryBlobKeys implements BlobKeys {
  final _secrets = <String, BlobSecret>{};

  @override
  Future<BlobSecret?> of(String file) async => _secrets[file];

  @override
  Future<void> keep(String file, BlobSecret secret) async {
    _secrets[file] = secret;
  }
}
