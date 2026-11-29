# 0016. libsodium through `sodium` 4.1.5, built from the source archive it carries

- Status: proposed, amends 0001
- Date: 2026-11-29

## Context

Lot 5 makes the byte formats of [protocol.md](../protocol.md): the batch, the snapshot, the
blob, the key envelope and the backup file. Section 1 of the protocol names libsodium for every
primitive (`aead`, `seal`, `sign`, `kdf`, `hash`, `stream`, `pwhash`, `pad`), and the threat model
commits to "cryptography only through libsodium constructions". [ADR 0001](0001-flutter-stack-and-packages.md)
chose the `sodium` package (4.1.2+1 at the time) and named `cryptography` as the fallback. This
record checks the choice again now that the code depends on it, pins the version, and says how
the native code is verified.

Facts read on 2026-11-29 from the pub.dev API (`/api/packages/sodium`, `/score`, `/publisher`),
the package archive, and the GitHub API of its repository.

## Decision

**`sodium` 4.1.5** (published 2026-11-20, publisher `skycoder42.de`, verified; BSD-3-Clause, with
libsodium under ISC; 160 of 160 pub points; Android, iOS and the desktop platforms;
<https://pub.dev/packages/sodium>, source <https://github.com/Skycoder42/libsodium_dart_bindings>,
last push 2026-11-25, not archived). It binds **libsodium 1.0.22**.

- **It does not ship binaries.** Since version 4, a build hook compiles libsodium from the source
  archive the package carries (`3rdparty/libsodium-1.0.22-stable.tar.gz`), with the Android NDK
  for Android, Xcode for iOS, and the host compiler for `flutter test`. The app gets the same
  library on every platform, built from the same source, and nothing is downloaded at build
  time.
- **4.1.5 and not 4.1.5+1** (2026-11-24): 4.1.5+1 only replaces the libsodium archive by a later
  `stable` snapshot, and it is younger than the seven days of the dependency rule
  ([ADR 0001](0001-flutter-stack-and-packages.md), "Consequences"). Dependabot proposes it once it
  is old enough; its update must change the pinned digest below, so it is reviewed as a change of
  native code.
- **The raw bindings** (`package:sodium/sodium.ffi.dart`, `LibSodiumFFI`) are used, not the
  high-level API: `SodiumCrypto` (`lib/core/sodium_crypto.dart`) implements the app's `Crypto`
  interface with one libsodium call per method, synchronously, on buffers from `sodium_malloc`
  that `sodium_free` wipes. The high-level API gives the secret stream only as Dart streams and
  wraps keys in its own objects; the formats read chunk by chunk and need the tag of each chunk.
- **New packages in the lock file**: `sodium` itself, and three transitive packages it brings,
  `freezed_annotation` 3.1.0 (MIT), `html` 0.15.7 (MIT) and `csslib` 1.0.2 (BSD-3-Clause), all
  older than seven days; `tool/check_licenses.dart` accepts all four without a new exception
  (174 packages checked, 0 refused).

**How the native code is verified.**

1. `pubspec.lock` pins the SHA-256 of the package archive
   (`3c6addc11118a27191d21b73548debb8632d63e9218c8dfc623d61585236bcc1`); `flutter pub get
   --enforce-lockfile` in CI refuses any other archive.
2. `test/sodium_source_test.dart` pins the SHA-256 of the libsodium archive inside it
   (`b9d1e8406c2128bcd32e4452ed98043af658186ce78827d64e8ccb38dc549c59`) and checks its minisign
   signature (`.minisig` next to it) with the key libsodium publishes for its releases,
   `RWQf6LRCGA9i53mlYecO4IzT51TGPpvWucNSCh1CBM0QTaLn73Y7GFO3`
   (<https://libsodium.gitbook.io/doc/installation>, "Integrity checking"). The signature was also
   checked outside the app, with Python's `cryptography`, before this record was written. The
   test checks it with the libsodium just built from that archive: it proves that the archive is
   the signed one, not that the compiler did its work right.
3. `test/protocol_vectors_test.dart` checks the built library against vectors made by another
   binding (PyNaCl, `tool/protocol_vectors.py`), and that it reports version 1.0.22.

**What cannot be verified by a digest**: the compiled libraries themselves (`libsodium.so` of each
Android ABI, the iOS framework). They are built on the CI runner by the NDK and Xcode of that
runner, and are not reproducible byte for byte from one runner image to the next; their
behaviour is what the tests check, on the Linux build only. The build hook of the package (Dart
code run at build time, `hook/build.dart` and `lib/src/hooks/`) is trusted as part of the package
archive pinned by step 1, as the hooks of `sqlite3` are.

**Rejected**:

- `sodium_libs`: discontinued, replaced by `sodium` (pub.dev, `isDiscontinued`, 4.0.1 of
  2026-07-11).
- `cryptography` 2.9.0 (Apache-2.0, last release 2025-11-21, over the twelve months of the
  rule of ADR 0001): it is not libsodium, which protocol section 1 and the threat model name.
- A binding of our own over the C library: the package already builds it with hooks for every
  platform the app has, and rule 1 of the project applies.

## Consequences

- The Android and iOS builds compile libsodium: CI is slower on its first run, then the hook's
  output is cached in the build directory like that of `sqlite3`.
- A new version of `sodium` fails `test/sodium_source_test.dart` until the version and the digest
  there and in this record are updated, after the signature is checked.
- The app links libsodium from this lot on, though no code path of the app calls it yet: see the
  export compliance note of the pull request and [ADR 0009](0009-early-testflight-builds.md),
  "Export compliance".
- One maintainer, 27 likes: the risk of ADR 0001 stands. The `Crypto` interface keeps the formats
  independent of the binding, and the vectors would show at once that a replacement differs.
