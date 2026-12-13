// SPDX-License-Identifier: AGPL-3.0-only

// Golden files of the export and the import in Settings (lot 8), at 360 px,
// at text size 1 and 2, in English and French: the two rows of More, alone
// on the phone, and the confirmation before a restore. Regenerate after a
// deliberate change:
//   flutter test --update-goldens test/goldens_backup_test.dart
// and review every changed image in the pull request.

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/core/sodium_crypto.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/design/theme.dart';
import 'package:housecairn_mobile/l10n/app_localizations.dart';
import 'package:housecairn_mobile/l10n/app_localizations_en.dart';
import 'package:housecairn_mobile/l10n/app_localizations_fr.dart';
import 'package:housecairn_mobile/ui/backup_screens.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/fixture.dart';
import 'support/goldens.dart';

const _passphrase = 'quatre mots au chalet';

void main() {
  setUpAll(() async {
    useTolerantGoldens();
    await loadAppFonts();
  });

  final more = {
    'en': AppLocalizationsEn().navMore,
    'fr': AppLocalizationsFr().navMore,
  };

  for (final locale in more.keys) {
    for (final scale in [1.0, 2.0]) {
      final tag = '${locale}_x${scale.toInt()}';

      testWidgets('the rows of Settings, $tag', (tester) async {
        await onPhone(tester, textScale: scale);
        await pumpApp(tester, locale: locale);
        await tester.tap(destination(more[locale]!));
        await tester.pumpAndSettle();
        await scrollMoreTo(tester, find.byKey(const Key('more-import')));
        await precacheImages(tester);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/backup_rows_$tag.png'),
        );
      });

      testWidgets('the confirmation of a restore, $tag', (tester) async {
        await onPhone(tester, textScale: scale);
        final source = await openRepository();
        addTearDown(source.db.close);
        await source.createHome(name: 'Main home');
        final crypto = SodiumCrypto();
        // Low limits, so that the test does not wait.
        final file = BackupContents.seal(
          crypto,
          await source.exportPlaintext(appVersion: '0.7.0'),
          passphrase: _passphrase,
          limits: (ops: 1, mem: 8 * 1024 * 1024),
        );
        final target = await openRepository(seed: 2);
        addTearDown(target.db.close);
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
            home: ImportScreen(
              repo: target,
              crypto: crypto,
              maxLimits: crypto.pwhashSensitive,
              pick: () async => file,
              onImported: () {},
            ),
          ),
        );
        await tester.tap(find.byKey(const Key('import-pick')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('import-passphrase')),
          _passphrase,
        );
        await tester.tap(find.byKey(const Key('import-open')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('import-restore')));
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/backup_confirm_restore_$tag.png'),
        );
      });
    }
  }
}
