// SPDX-License-Identifier: AGPL-3.0-only

// Lot 8: the proofs of the OWASP MASVS checklist (docs/masvs.md) that a
// reading of the sources can give. Each test names the MASWE weakness it
// guards; the checklist points at it. They read files only: no build, no
// phone.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Dart sources of `lib/`, generated files excepted, by path.
Map<String, String> _sources() => {
  for (final file
      in Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where(
            (f) =>
                f.path.endsWith('.dart') &&
                !f.path.endsWith('.g.dart') &&
                !f.path.endsWith('.steps.dart') &&
                !f.path.contains('${Platform.pathSeparator}l10n'),
          ))
    file.path.replaceAll(Platform.pathSeparator, '/'): file.readAsStringSync(),
};

/// [text] without its comment lines (`//` and `///`).
String _code(String text) =>
    text.split('\n').where((l) => !l.trimLeft().startsWith('//')).join('\n');

/// The lines of `lib/` (comments excepted) where [pattern] is found, as
/// `path: line`.
List<String> _found(RegExp pattern, {Set<String> except = const {}}) => [
  for (final MapEntry(:key, :value) in _sources().entries)
    if (!except.contains(key))
      for (final line in _code(value).split('\n'))
        if (pattern.hasMatch(line)) '$key: ${line.trim()}',
];

/// The names under `dependencies:` of pubspec.yaml.
List<String> _dependencies() {
  final pubspec = File('pubspec.yaml').readAsStringSync();
  final block = RegExp(
    r'^dependencies:\n((?:  .*\n|\n)*)',
    multiLine: true,
  ).firstMatch(pubspec)!.group(1)!;
  return [
    for (final m in RegExp(r'^  (\w+):', multiLine: true).allMatches(block))
      m.group(1)!,
  ];
}

void main() {
  test('the sources of lib/ are read', () {
    expect(_sources().length, greaterThan(50));
  });

  group('MASVS-STORAGE', () {
    test('MASWE-0005: a log line of lib/ names the type of an error, never '
        'a value', () {
      final calls = _found(RegExp(r'\bdebugPrint\('));
      final typeOnly = RegExp(
        r"debugPrint\('[a-z -]+: \$\{\w+\.runtimeType\}'\)",
      );
      expect(calls, isNotEmpty);
      expect([
        for (final c in calls)
          if (!typeOnly.hasMatch(c)) c,
      ], isEmpty);
      // No other way to write to the system log.
      expect(
        _found(RegExp(r'''\b(print\(|developer\.log\(|dart:developer)''')),
        isEmpty,
      );
    });

    test('MASWE-0003, MASWE-0006: the secure store is of this device only, '
        'readable after the first unlock', () {
      final store = File('lib/core/secure_store.dart').readAsStringSync();
      expect(store, contains('KeychainAccessibility.first_unlock_this_device'));
    });

    test('MASWE-0006: no Android backup or transfer carries the secure '
        'store', () {
      const files = [
        '<exclude domain="sharedpref" path="FlutterSecureStorage.xml" />',
        '<exclude domain="sharedpref" path="FlutterSecureKeyStorage.xml" />',
      ];
      final extraction = File(
        'android/app/src/main/res/xml/data_extraction_rules.xml',
      ).readAsStringSync();
      for (final section in ['cloud-backup', 'device-transfer']) {
        final body = RegExp(
          '<$section>(.*?)</$section>',
          dotAll: true,
        ).firstMatch(extraction)!.group(1)!;
        for (final f in files) {
          expect(body, contains(f), reason: section);
        }
      }
      final legacy = File('android/app/src/main/res/xml/backup_rules.xml')
          .readAsStringSync();
      for (final f in files) {
        expect(legacy, contains(f));
      }
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(
        manifest,
        contains('android:fullBackupContent="@xml/backup_rules"'),
      );
      expect(
        manifest,
        contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
      );
    });
  });

  group('MASVS-CRYPTO', () {
    test('MASWE-0012: no random generator of lib/ but the secure ones', () {
      // `Random.secure()` and libsodium's `randombytes_buf` only: a
      // `Random()` would be a generator of dart:math that is not.
      expect(_found(RegExp(r'\bRandom\(')), isEmpty);
    });

    test('MASWE-0008: no MD5 nor SHA-1; SHA-256 and BLAKE2b only', () {
      expect(_found(RegExp(r'\b(md5|sha1)\b', caseSensitive: false)), isEmpty);
    });

    test('MASWE-0009: no MAC outside the AEAD constructions of libsodium', () {
      expect(_found(RegExp(r'\b(Hmac|crypto_auth\w*)\b')), isEmpty);
    });

    test('MASWE-0047: no cryptography package beside libsodium and the '
        'SHA-256 of package:crypto', () {
      const others = {
        'pointycastle',
        'cryptography',
        'cryptography_flutter',
        'encrypt',
        'steel_crypt',
        'webcrypto',
        'fast_rsa',
        'flutter_sodium',
      };
      expect(_dependencies().where(others.contains), isEmpty);
      expect(_dependencies(), containsAll(['sodium', 'crypto']));
    });
  });

  group('MASVS-NETWORK', () {
    test('MASWE-0027: no certificate check is ever skipped', () {
      expect(
        _found(RegExp(r'\b(badCertificateCallback|onBadCertificate)\b')),
        isEmpty,
      );
    });

    test('MASWE-0026, MASWE-0027: App Transport Security is not loosened '
        '(iOS)', () {
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(plist, isNot(contains('NSAppTransportSecurity')));
      expect(plist, isNot(contains('NSAllowsArbitraryLoads')));
    });

    test('MASWE-0026: no cleartext, no debuggable flag, no network '
        'configuration of its own in the Android manifests', () {
      for (final path in [
        'android/app/src/main/AndroidManifest.xml',
        'android/app/src/play/AndroidManifest.xml',
      ]) {
        final manifest = File(path).readAsStringSync();
        expect(manifest, isNot(contains('usesCleartextTraffic')), reason: path);
        expect(manifest, isNot(contains('android:debuggable')), reason: path);
        expect(
          manifest,
          isNot(contains('networkSecurityConfig')),
          reason: path,
        );
      }
    });
  });

  group('MASVS-PLATFORM', () {
    test('MASWE-0018, MASWE-0032: the launcher activity is the only '
        'component the app exports', () {
      final exported = RegExp(r'android:exported="true"');
      final main = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(exported.allMatches(main), hasLength(1));
      final activity = RegExp(
        r'<activity\b[^>]*android:exported="true"',
        dotAll: true,
      ).firstMatch(main)!.group(0)!;
      expect(activity, contains('android:name=".MainActivity"'));
      final play = File('android/app/src/play/AndroidManifest.xml')
          .readAsStringSync();
      expect(exported.allMatches(play), isEmpty);
    });

    test('MASWE-0030: the clipboard only ever receives the public address '
        'of the beta', () {
      expect(_found(RegExp(r'\bClipboard\.setData\(')), [
        'lib/ui/about.dart: await Clipboard.setData(const ClipboardData(text: '
            'testFlightAddress));',
      ]);
    });

    test('MASWE-0033, MASWE-0034, MASWE-0035: no WebView; a link opens in '
        'the app of the system', () {
      const webViews = {'webview_flutter', 'flutter_inappwebview'};
      expect(_dependencies().where(webViews.contains), isEmpty);
      final launches = _found(RegExp(r'\blaunchUrl\('));
      expect(launches, isNotEmpty);
      expect([
        for (final l in launches)
          if (!l.contains('LaunchMode.externalApplication')) l,
      ], isEmpty);
    });

    test('the camera is optional: the main manifest declares both camera '
        'features not required, and wins over the plugin that requires one', () {
      final main = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      // `camera_android_camerax` declares camera.any without `required`
      // (true); the merge keeps "required" when one side says so, unless
      // the main manifest replaces the attribute.
      expect(
        main,
        matches(
          RegExp(
            r'<uses-feature\s+android:name="android.hardware.camera.any"\s+'
            r'android:required="false"\s+tools:replace="android:required"\s*/>',
          ),
        ),
      );
      expect(
        main,
        matches(
          RegExp(
            r'<uses-feature\s+android:name="android.hardware.camera"\s+'
            r'android:required="false"\s*/>',
          ),
        ),
      );
      // The merged manifest of the APK is read by CI, on both flavors.
      final ci = File('.github/workflows/ci.yml').readAsStringSync();
      expect(ci, contains('check-apk-features.sh'));
      expect(ci, contains('badging-foss.txt'));
      expect(ci, contains('badging-play.txt'));
    });
  });
}
