// SPDX-License-Identifier: AGPL-3.0-only

// The screen of the recovery code (lot 8): a group of the code is never cut in
// two, at any width or text size, and the screen and the lock screen meet the
// guidelines of accessibility.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/core/app_lock.dart';
import 'package:housecairn_mobile/design/theme.dart';
import 'package:housecairn_mobile/l10n/app_localizations.dart';
import 'package:housecairn_mobile/ui/app_lock_screens.dart';
import 'package:housecairn_mobile/ui/family_screens.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/app_lock_fakes.dart';
import 'support/goldens.dart' show loadAppFonts;
import 'support/server_fake.dart' show MemoryStore;

const _code = 'ABCDEFG-HIJKLMN-OPQRSTU-VWXYZ23-4567ABC-DEFGHIJ-KLMNOPQ-RSTUVWX';

Widget _app(String locale, Widget home) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: housecairnTheme(),
  locale: Locale(locale),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  home: home,
);

Future<AppLock> _lockedLock() async {
  final store = MemoryStore();
  store.values[AppLock.storeKey] = Uint8List.fromList(
    utf8.encode('1;oneMinute'),
  );
  final lock = AppLock(store: store, auth: FakeAuth(), privacy: FakePrivacy());
  await lock.load();
  return lock;
}

void main() {
  // The fonts of the app, not the square ones of the test framework: the width
  // of a group is the real one.
  setUpAll(loadAppFonts);

  for (final locale in ['en', 'fr']) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('no group of the code is cut in two, $locale, text size '
          '$scale', (tester) async {
        await onPhone(tester, textScale: scale, height: 2400);
        await tester.pumpWidget(
          _app(
            locale,
            RecoveryCodeScreen(text: _code, check: (3, 6), onWritten: () {}),
          ),
        );
        await tester.pumpAndSettle();
        expect(shownRecoveryCode(tester), _code);
        // A group that fits on one line is as high as the first one: a group
        // cut in two would be twice as high.
        final oneLine = tester
            .getSize(find.byKey(const Key('recovery-code-group-1')))
            .height;
        for (var i = 1; i <= 8; i++) {
          expect(
            tester.getSize(find.byKey(Key('recovery-code-group-$i'))).height,
            oneLine,
            reason: 'group $i on one line',
          );
        }
      });
    }
  }

  testWidgets('the recovery code screen meets the guidelines of '
      'accessibility', (tester) async {
    final semantics = tester.ensureSemantics();
    await onPhone(tester, height: 1400);
    await tester.pumpWidget(
      _app(
        'en',
        RecoveryCodeScreen(text: _code, check: (3, 6), onWritten: () {}),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantics.dispose();
  });

  testWidgets('the lock screen meets the guidelines of accessibility', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await onPhone(tester, height: 1000);
    final lock = await _lockedLock();
    await tester.pumpWidget(_app('en', AppLockedScreen(lock: lock)));
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantics.dispose();
  });
}
