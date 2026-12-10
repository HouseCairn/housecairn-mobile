// SPDX-License-Identifier: AGPL-3.0-only

// Golden files of the screens of lot 8, at 360 px, at text size 1 and 2, in
// English and French: the recovery code with its step, what the relay sees,
// the app lock (off, on, unavailable) and the lock screen. Regenerate after
// a deliberate change:
//   flutter test --update-goldens test/goldens_lock_test.dart
// and review every changed image in the pull request.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/core/app_lock.dart';
import 'package:housecairn_mobile/design/theme.dart';
import 'package:housecairn_mobile/l10n/app_localizations.dart';
import 'package:housecairn_mobile/ui/app_lock_screens.dart';
import 'package:housecairn_mobile/ui/family_screens.dart';
import 'package:housecairn_mobile/ui/relay_sees.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/app_lock_fakes.dart';
import 'support/goldens.dart';
import 'support/server_fake.dart' show MemoryStore;

const _code = 'ABCDEFG-HIJKLMN-OPQRSTU-VWXYZ23-4567ABC-DEFGHIJ-KLMNOPQ-RSTUVWX';

Future<AppLock> _lock({
  required bool on,
  bool hasAuth = true,
  LockDelay delay = LockDelay.oneMinute,
}) async {
  final store = MemoryStore();
  if (on) {
    store.values[AppLock.storeKey] = Uint8List.fromList(
      utf8.encode('1;${delay.name}'),
    );
  }
  final lock = AppLock(
    store: store,
    auth: FakeAuth(hasAuth: hasAuth),
    privacy: FakePrivacy(),
  );
  await lock.load();
  return lock;
}

void main() {
  setUpAll(() async {
    useTolerantGoldens();
    await loadAppFonts();
  });

  // name, the screen, its height at text size 1 and 2
  final scenes = <(String, Future<Widget> Function(), double, double)>[
    (
      'recovery_code',
      () async =>
          RecoveryCodeScreen(text: _code, check: (3, 6), onWritten: () {}),
      1000,
      1900,
    ),
    ('relay_sees', () async => const RelaySeesScreen(), 2000, 4000),
    (
      'app_lock_off',
      () async => AppLockScreen(lock: await _lock(on: false)),
      760,
      1300,
    ),
    (
      'app_lock_on',
      () async => AppLockScreen(
        lock: await _lock(on: true, delay: LockDelay.fiveMinutes),
      ),
      760,
      1300,
    ),
    (
      'app_lock_unavailable',
      () async => AppLockScreen(lock: await _lock(on: false, hasAuth: false)),
      760,
      1400,
    ),
    (
      'locked',
      () async => AppLockedScreen(lock: await _lock(on: true)),
      760,
      760,
    ),
  ];

  for (final locale in ['en', 'fr']) {
    for (final (name, make, h1, h2) in scenes) {
      for (final (scale, height) in [(1.0, h1), (2.0, h2)]) {
        final tag = 'x${scale.toInt()}';
        testWidgets('$name, $locale, $tag', (tester) async {
          await onPhone(tester, textScale: scale, height: height);
          final screen = await make();
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: housecairnTheme(),
              locale: Locale(locale),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              home: screen,
            ),
          );
          await tester.pumpAndSettle();
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/lock_${name}_${locale}_$tag.png'),
          );
        });
      }
    }
  }
}
