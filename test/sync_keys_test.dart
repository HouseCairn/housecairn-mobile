// SPDX-License-Identifier: AGPL-3.0-only

// The keys of sync in the secure store (lot 5): made once at random, kept
// across starts (an update of the app), gone with the install mark (an
// uninstall: iOS keeps the Keychain, not the app's files).

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/core/sodium_crypto.dart';
import 'package:housecairn_mobile/sync/crypto/install_mark_io.dart';
import 'package:housecairn_mobile/sync/crypto/keys.dart';

import 'support/server_fake.dart' show MemoryStore;

void main() {
  final crypto = SodiumCrypto();

  test('the device keys are made once, and kept', () async {
    final store = MemoryStore();
    final mark = MemoryInstallMark();
    final first = await SyncKeyStore(crypto, store, mark).deviceKeys();
    expect(first.sign.publicKey, hasLength(32));
    expect(first.sign.secretKey, hasLength(64));
    expect(first.box.publicKey, hasLength(32));
    expect(first.box.secretKey, hasLength(32));
    // The public key is the last half of the Ed25519 secret key.
    expect(first.sign.secretKey.sublist(32), first.sign.publicKey);
    // A new start of the app, after an update: the same keys.
    final again = await SyncKeyStore(crypto, store, mark).deviceKeys();
    expect(again.sign.secretKey, first.sign.secretKey);
    expect(again.box.secretKey, first.box.secretKey);
    final signature = crypto.sign(
      secretKey: again.sign.secretKey,
      message: Uint8List(3),
    );
    expect(
      crypto.verify(
        publicKey: first.sign.publicKey,
        message: Uint8List(3),
        signature: signature,
      ),
      isTrue,
    );
  });

  test('two installs never share keys', () async {
    final a = await SyncKeyStore(
      crypto,
      MemoryStore(),
      MemoryInstallMark(),
    ).deviceKeys();
    final b = await SyncKeyStore(
      crypto,
      MemoryStore(),
      MemoryInstallMark(),
    ).deviceKeys();
    expect(a.sign.publicKey, isNot(b.sign.publicKey));
    expect(a.box.publicKey, isNot(b.box.publicKey));
  });

  test('keys left by an earlier install are deleted, not used', () async {
    // The Keychain survived an uninstall; the app's files did not.
    final store = MemoryStore();
    final old = SyncKeyStore(crypto, store, MemoryInstallMark());
    final before = await old.deviceKeys();
    final space = crypto.randomBytes(16);
    await old.putEpochKey(space, EpochKey.random(crypto, 1));
    final reinstalled = SyncKeyStore(crypto, store, MemoryInstallMark());
    expect(await reinstalled.epochKey(space, 1), isNull);
    final after = await reinstalled.deviceKeys();
    expect(after.sign.publicKey, isNot(before.sign.publicKey));
    expect(store.values.keys, [SyncKeyStore.deviceKeysKey]);
  });

  test('epoch keys are kept per space and epoch', () async {
    final keys = SyncKeyStore(crypto, MemoryStore(), MemoryInstallMark());
    final space = crypto.randomBytes(16);
    final other = crypto.randomBytes(16);
    final one = EpochKey.random(crypto, 1);
    final two = EpochKey.random(crypto, 2);
    await keys.putEpochKey(space, one);
    await keys.putEpochKey(space, two);
    expect((await keys.epochKey(space, 1))!.key, one.key);
    expect((await keys.epochKey(space, 2))!.key, two.key);
    expect(await keys.epochKey(space, 3), isNull);
    expect(await keys.epochKey(other, 1), isNull);
    await keys.forget();
    expect(await keys.epochKey(space, 1), isNull);
  });

  test('the install mark in a file survives a new start', () async {
    final dir = await Directory.systemTemp.createTemp('mark');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/sub/install_mark');
    final store = MemoryStore();
    final a = await SyncKeyStore(
      crypto,
      store,
      FileInstallMark(file),
    ).deviceKeys();
    final b = await SyncKeyStore(
      crypto,
      store,
      FileInstallMark(file),
    ).deviceKeys();
    expect(b.sign.publicKey, a.sign.publicKey);
    expect(await file.readAsBytes(), hasLength(16));
  });
}
