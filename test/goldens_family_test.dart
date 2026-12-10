// SPDX-License-Identifier: AGPL-3.0-only

// Golden files of the screens of the family and of the backup (lots 5b2d
// and 5b2e), at 360 px, in English and French: join, the phones of the
// family, the recovery code shown (with its warning) and typed, "Who are
// you?", the export and the import of a file opened. The invitation is left
// out: its QR code holds fresh random keys, so it differs at every run.
// Regenerate after a deliberate change:
//   flutter test --update-goldens test/goldens_family_test.dart
// and review every changed image in the pull request.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/design/theme.dart';
import 'package:housecairn_mobile/l10n/app_localizations.dart';
import 'package:housecairn_mobile/sync/operation.dart';
import 'package:housecairn_mobile/ui/backup_screens.dart';
import 'package:housecairn_mobile/ui/family_screens.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/family_fixture.dart';
import 'support/goldens.dart';
import 'support/memory_relay.dart';

const fast = (ops: 1, mem: 8 * 1024 * 1024);
const passphrase = 'quatre mots au chalet';

/// A recovery code of fixed text: the screen shows what it is given.
const codeText =
    'ABCD EFGH IJKL MNOP QRST UVWX YZ23 4567 ABCD EFGH IJKL MNOP QRST UVWX';

Widget app(Widget child, String locale) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: housecairnTheme(),
  locale: Locale(locale),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  home: child,
);

Future<void> members(Repository repo) => repo.applyOperations([
  for (final (i, name) in ['Robin', 'Sam'].indexed)
    {
      Op.type: 'family.member',
      Op.id: '8f0c1d2e-3a4b-4c5d-9e6f-70819200000$i',
      Op.kind: Op.put,
      Op.clock: '0193a1b2c3d4000$i',
      Op.device: 'AQEBAQEBAQEBAQEBAQEBAQ==',
      Op.schema: 14,
      Op.fields: {'name': name},
    },
]);

void main() {
  setUpAll(() async {
    useTolerantGoldens();
    await loadAppFonts();
  });

  for (final locale in ['en', 'fr']) {
    Future<void> shoot(WidgetTester tester, Widget screen, String name) async {
      await onPhone(tester);
      await tester.pumpWidget(app(screen, locale));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/family_${name}_$locale.png'),
      );
    }

    testWidgets('$locale: join', (tester) async {
      final m = await Member.open(2);
      addTearDown(m.phone.repo.db.close);
      await shoot(
        tester,
        FamilyJoinScreen(
          family: _context(m, MemoryRelay(crypto)),
          name: 'Sam',
          onJoined: (_) {},
          scan: () async => null,
        ),
        'join',
      );
    });

    testWidgets('$locale: recovery code shown, with its warning', (
      tester,
    ) async {
      await shoot(
        tester,
        RecoveryCodeScreen(text: codeText, check: (3, 6), onWritten: () {}),
        'recovery_code',
      );
    });

    testWidgets('$locale: recovery code typed', (tester) async {
      final m = await Member.open(3);
      addTearDown(m.phone.repo.db.close);
      await shoot(
        tester,
        RecoverFamilyScreen(
          family: _context(m, MemoryRelay(crypto)),
          onRecovered: (_) {},
        ),
        'recover',
      );
    });

    testWidgets('$locale: who are you', (tester) async {
      final m = await Member.open(4);
      addTearDown(m.phone.repo.db.close);
      await members(m.phone.repo);
      await shoot(
        tester,
        WhoAreYouScreen(repo: m.phone.repo, onChosen: (_) {}),
        'who_are_you',
      );
    });

    testWidgets('$locale: the phones of the family', (tester) async {
      final relay = MemoryRelay(crypto);
      final a = await Member.open(1);
      final b = await Member.open(2);
      addTearDown(a.phone.repo.db.close);
      addTearDown(b.phone.repo.db.close);
      final (device, _) = await _context(a, relay).start();
      await a.attach(device);
      await invite(relay, a, b);
      await device.refreshLog();
      await shoot(
        tester,
        FamilyDevicesScreen(family: _context(a, relay), device: device),
        'devices',
      );
    });

    testWidgets('$locale: export', (tester) async {
      final m = await Member.open(5);
      addTearDown(m.phone.repo.db.close);
      await shoot(
        tester,
        ExportScreen(
          repo: m.phone.repo,
          crypto: crypto,
          appVersion: '0.6.0',
          limits: fast,
          share: (_, _) async {},
          now: now,
        ),
        'export',
      );
    });

    testWidgets('$locale: import of a file opened', (tester) async {
      final source = await Member.open(6);
      final target = await Member.open(7);
      addTearDown(source.phone.repo.db.close);
      addTearDown(target.phone.repo.db.close);
      await source.phone.repo.createHome(name: 'Main home');
      final file = BackupContents.seal(
        crypto,
        await source.phone.repo.exportPlaintext(appVersion: '0.6.0'),
        passphrase: passphrase,
        limits: fast,
      );
      await shoot(
        tester,
        ImportScreen(
          repo: target.phone.repo,
          crypto: crypto,
          maxLimits: crypto.pwhashSensitive,
          pick: () async => Uint8List.fromList(file),
          onImported: () {},
        ),
        'import_start',
      );
      await tester.tap(find.byKey(const Key('import-pick')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('import-passphrase')),
        passphrase,
      );
      await tester.tap(find.byKey(const Key('import-open')));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/family_import_opened_$locale.png'),
      );
    });
  }
}

FamilyContext _context(Member m, MemoryRelay relay) => FamilyContext(
  crypto: crypto,
  relay: relay,
  relayAddress: 'https://relay.example.com',
  repo: m.phone.repo,
  deviceId: m.id,
  keys: m.keys,
  now: now,
);
