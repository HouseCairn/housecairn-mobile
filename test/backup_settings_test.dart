// SPDX-License-Identifier: AGPL-3.0-only

// The encrypted export and its import reached from Settings (lot 8,
// docs/masvs.md MASWE-0002, 0014 and 0076): the rows of More open the
// screens of lot 5b2e with the Argon2id limits fixed in the code
// (`Backup.exportLimits`, libsodium's MODERATE; `Backup.importMaxLimits`,
// SENSITIVE), the file goes to the share sheet and comes from the picker of
// the system, and the import asks before it writes. Alone: export, restore
// or copy; in a family: export, copy only; with a server: neither.

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/core/sodium_crypto.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/l10n/app_localizations_en.dart';
import 'package:housecairn_mobile/sync/crypto/backup.dart';
import 'package:housecairn_mobile/sync/crypto/wire.dart';
import 'package:housecairn_mobile/sync/mode.dart';
import 'package:housecairn_mobile/ui/backup_rows.dart';
import 'package:housecairn_mobile/ui/backup_screens.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/fixture.dart';
import 'support/pwhash_spy.dart';
import 'support/server_fake.dart';
import 'support/subscription_app.dart';

const passphrase = 'quatre mots au chalet';

void main() {
  final l10n = AppLocalizationsEn();

  Future<void> tapAndSettle(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  Future<void> openMoreRow(WidgetTester tester, String key) async {
    await tester.tap(destination(l10n.navMore));
    await tester.pumpAndSettle();
    await scrollMoreTo(tester, find.byKey(Key(key)));
    await tapAndSettle(tester, key);
  }

  String errorText(WidgetTester tester) {
    final error = find.byKey(const Key('backup-error'));
    return error.evaluate().isEmpty ? '' : tester.widget<Text>(error).data!;
  }

  test('the limits fixed in the code are libsodium\'s MODERATE for the '
      'export and SENSITIVE as the most an import reads', () {
    final sodium = SodiumCrypto();
    expect(Backup.exportLimits, sodium.pwhashModerate);
    expect(Backup.importMaxLimits, sodium.pwhashSensitive);
    expect(Backup.exportLimits, (ops: 3, mem: 256 * 1024 * 1024));
  });

  // The export from Settings, then the import from Settings on a new
  // install, as one person does.
  Future<void> exportThenImport(WidgetTester tester) async {
    await onPhone(tester);

    final spy = PwhashSpy();
    Uint8List? file;
    String? sharedName;
    String? sharedType;
    String? sharedPath;
    final state = await pumpApp(
      tester,
      crypto: () => spy,
      openFile: (path, {required name, required type, origin}) async {
        file = File(path).readAsBytesSync();
        sharedPath = path;
        sharedName = name;
        sharedType = type;
        return true;
      },
    );
    final home = state.current!;

    await openMoreRow(tester, 'more-export');
    expect(
      tester.widget<ExportScreen>(find.byType(ExportScreen)).limits,
      Backup.exportLimits,
    );
    await tester.enterText(
      find.byKey(const Key('export-passphrase')),
      passphrase,
    );
    await tester.enterText(
      find.byKey(const Key('export-passphrase-again')),
      passphrase,
    );
    await tapAndSettle(tester, 'export-go');
    expect(errorText(tester), '');
    expect(find.byKey(const Key('export-done')), findsOneWidget);

    // The path of the app asked libsodium for MODERATE, once.
    expect(spy.calls, [Backup.exportLimits]);
    // The file says so in its header (docs/protocol.md section 5), went to
    // the share sheet of the system as a file, and is no longer in the
    // app's files.
    final bytes = file!;
    expect(bytes.sublist(0, 4), ascii('HCBK'));
    expect(bytes.sublist(21, 29), u64(Backup.exportLimits.ops));
    expect(bytes.sublist(29, 37), u64(Backup.exportLimits.mem));
    expect(sharedName, backupFileName(testNow));
    expect(sharedType, 'application/octet-stream');
    expect(File(sharedPath!).existsSync(), isFalse);

    // A new install (another phone): alone, with its own first home.
    final fresh = await openRepository(seed: 2);
    addTearDown(fresh.db.close);
    await fresh.setSyncMode(SyncMode.alone);
    final reader = PwhashSpy();
    await pumpApp(
      tester,
      again: fresh,
      crypto: () => reader,
      pickBackup: () async => bytes,
    );
    await openMoreRow(tester, 'more-import');
    final screen = tester.widget<ImportScreen>(find.byType(ImportScreen));
    expect(screen.maxLimits, Backup.importMaxLimits);
    expect(screen.restore, isTrue);

    await tapAndSettle(tester, 'import-pick');
    await tester.enterText(
      find.byKey(const Key('import-passphrase')),
      'wrong words',
    );
    await tapAndSettle(tester, 'import-open');
    expect(errorText(tester), l10n.backupWrongPassphrase);
    // The limits of the file, read from its header.
    expect(reader.calls, [Backup.exportLimits]);

    await tester.enterText(
      find.byKey(const Key('import-passphrase')),
      passphrase,
    );
    await tapAndSettle(tester, 'import-open');
    expect(find.text(home.name), findsOneWidget);

    // Cancel writes nothing; Restore everything writes after the yes.
    await tapAndSettle(tester, 'import-restore');
    expect(find.text(l10n.backupRestoreConfirmTitle), findsOneWidget);
    await tapAndSettle(tester, 'import-confirm-cancel');
    expect(find.byKey(const Key('import-done')), findsNothing);
    expect([
      for (final h in await fresh.homes()) h.id,
    ], isNot(contains(home.id)));
    await tapAndSettle(tester, 'import-restore');
    await tapAndSettle(tester, 'import-confirm-go');
    expect(find.byKey(const Key('import-done')), findsOneWidget);
    expect([for (final h in await fresh.homes()) h.id], contains(home.id));
  }

  testWidgets('alone: the export of Settings derives its key with MODERATE '
      'and hands the file to the share sheet; the import of Settings on a '
      'new install refuses a wrong passphrase, then restores after a '
      'confirmation; the passphrase is in no log', (tester) async {
    final logs = <String>[];
    final printed = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
    try {
      await exportThenImport(tester);
    } finally {
      debugPrint = printed;
    }
    expect(logs.where((line) => line.contains(passphrase)), isEmpty);
  });

  testWidgets('a share sheet that nobody took: the export says nothing was '
      'shared, and leaves no file', (tester) async {
    await onPhone(tester);
    String? sharedPath;
    await pumpApp(
      tester,
      openFile: (path, {required name, required type, origin}) async {
        sharedPath = path;
        return false;
      },
    );
    await openMoreRow(tester, 'more-export');
    for (final key in ['export-passphrase', 'export-passphrase-again']) {
      await tester.enterText(find.byKey(Key(key)), passphrase);
    }
    // The limits of the app: a real MODERATE derivation, once.
    await tapAndSettle(tester, 'export-go');
    expect(errorText(tester), l10n.backupExportFailed);
    expect(File(sharedPath!).existsSync(), isFalse);
  });

  testWidgets('in a family: both rows, and the import adds a copy only', (
    tester,
  ) async {
    await pumpSubscription(
      tester,
      const Scaffold(body: SingleChildScrollView(child: BackupRows())),
    );
    expect(find.byKey(const Key('more-export')), findsOneWidget);
    await tapAndSettle(tester, 'more-import-info');
    expect(find.text(l10n.backupImportInfoFamily), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tapAndSettle(tester, 'more-import');
    final screen = tester.widget<ImportScreen>(find.byType(ImportScreen));
    expect(screen.restore, isFalse);
    expect(screen.maxLimits, Backup.importMaxLimits);
  });

  testWidgets('with a Housecairn server: no export nor import in Settings', (
    tester,
  ) async {
    await onPhone(tester);
    await startOnServer(tester);
    await tester.tap(destination(l10n.navMore));
    await tester.pumpAndSettle();
    await scrollMoreTo(
      tester,
      find.byKey(const Key('settings-server-address')),
    );
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('way-row-alone')), findsOneWidget);
    expect(find.byKey(const Key('more-export')), findsNothing);
    expect(find.byKey(const Key('more-import')), findsNothing);
  });

  testWidgets('the rows and the confirmation meet the accessibility '
      'guidelines', (tester) async {
    final semantics = tester.ensureSemantics();
    await onPhone(tester);
    final source = await openRepository(seed: 3);
    addTearDown(source.db.close);
    await source.createHome(name: 'Main home');
    // Low limits, so that the test does not wait: the import reads them
    // from the file.
    final file = BackupContents.seal(
      SodiumCrypto(),
      await source.exportPlaintext(appVersion: '0.7.0'),
      passphrase: passphrase,
      limits: (ops: 1, mem: 8 * 1024 * 1024),
    );
    await pumpApp(tester, pickBackup: () async => file);
    Future<void> guidelines() async {
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    }

    await tester.tap(destination(l10n.navMore));
    await tester.pumpAndSettle();
    await scrollMoreTo(tester, find.byKey(const Key('more-import')));
    await guidelines();

    await tapAndSettle(tester, 'more-import');
    await tapAndSettle(tester, 'import-pick');
    await tester.enterText(
      find.byKey(const Key('import-passphrase')),
      passphrase,
    );
    await tapAndSettle(tester, 'import-open');
    await tapAndSettle(tester, 'import-copy-0');
    expect(find.byKey(const Key('import-confirm')), findsOneWidget);
    await guidelines();
    semantics.dispose();
  });
}
