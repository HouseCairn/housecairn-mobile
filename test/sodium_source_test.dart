// SPDX-License-Identifier: AGPL-3.0-only

// The libsodium the app is built with (docs/adr/0016-libsodium-binding.md):
// the `sodium` package carries the source archive of libsodium and its build
// hook compiles it for the phone. `pubspec.lock` pins the digest of the
// package's archive; this test pins the digest of the libsodium archive
// inside it, and checks the signature libsodium's author made of it, with
// the key published in the libsodium documentation. A new version of the
// package fails here until the record and these values are updated.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as dart_crypto;
import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/core/sodium_crypto.dart';

/// The version of `sodium` in pubspec.yaml and pubspec.lock.
const sodiumVersion = '4.1.2+1';

/// SHA-256 of `3rdparty/libsodium-1.0.22-stable.tar.gz` of that version.
const archiveSha256 =
    '5d829f95ea7be72eedf373b197f01df765171da80619b1291692d3f854e10e46';

/// The minisign key of libsodium's releases
/// (https://libsodium.gitbook.io/doc/installation, "Integrity checking").
const libsodiumKey = 'RWQf6LRCGA9i53mlYecO4IzT51TGPpvWucNSCh1CBM0QTaLn73Y7GFO3';

Directory sodiumRoot() {
  final config = jsonDecode(
    File('.dart_tool/package_config.json').readAsStringSync(),
  ) as Map<String, Object?>;
  for (final package in config['packages']! as List<Object?>) {
    final p = package! as Map<String, Object?>;
    if (p['name'] == 'sodium') {
      final root = Uri.parse(p['rootUri']! as String);
      final absolute = root.isAbsolute
          ? root
          : Directory('.dart_tool').absolute.uri.resolveUri(root);
      return Directory.fromUri(
        absolute.path.endsWith('/') ? absolute : Uri.parse('$absolute/'),
      );
    }
  }
  throw StateError('sodium is not in the package config');
}

void main() {
  test('the locked sodium is the version this test pins', () {
    final lock = File('pubspec.lock').readAsStringSync();
    expect(
      RegExp(r'\n  sodium:\n(?:    .*\n)*?    version: "([^"]+)"')
          .firstMatch(lock)
          ?.group(1),
      sodiumVersion,
    );
    expect(sodiumRoot().path, contains('sodium-$sodiumVersion'));
  });

  test('the libsodium source archive is the one pinned and signed', () {
    final dir = '${sodiumRoot().path}3rdparty';
    final archive = File('$dir/libsodium-1.0.22-stable.tar.gz')
        .readAsBytesSync();
    expect(dart_crypto.sha256.convert(archive).toString(), archiveSha256);

    // minisign: "ED" = Ed25519 over BLAKE2b-512 of the file, then a global
    // signature over that signature and the trusted comment.
    final crypto = SodiumCrypto();
    final key = base64.decode(libsodiumKey);
    final lines = File('$dir/libsodium-1.0.22-stable.tar.gz.minisig')
        .readAsLinesSync();
    final sig = base64.decode(lines[1]);
    expect(String.fromCharCodes(sig.sublist(0, 2)), 'ED');
    expect(sig.sublist(2, 10), key.sublist(2, 10), reason: 'key id');
    final publicKey = Uint8List.fromList(key.sublist(10, 42));
    final signature = Uint8List.fromList(sig.sublist(10, 74));
    expect(
      crypto.verify(
        publicKey: publicKey,
        message: crypto.hash(archive, length: 64),
        signature: signature,
      ),
      isTrue,
    );
    final trusted = utf8.encode(lines[2].substring('trusted comment: '.length));
    expect(
      crypto.verify(
        publicKey: publicKey,
        message: Uint8List.fromList([...signature, ...trusted]),
        signature: Uint8List.fromList(base64.decode(lines[3])),
      ),
      isTrue,
    );
  });
}
