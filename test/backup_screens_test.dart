// SPDX-License-Identifier: AGPL-3.0-only

// The screens of the export and the import (lot 5b2e, docs/plan.md lot 5):
// export with the passphrase typed twice and the file handed to the share
// sheet, then import of that file on a new install (restore), again on the
// same phone (refused with HomesAlreadyHere, then added as a copy), and the
// errors of a damaged file, a wrong passphrase and a file of a later
// schema. The passphrase is in no error and no log.

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/core/sodium_crypto.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/design/theme.dart';
import 'package:housecairn_mobile/l10n/app_localizations.dart';
import 'package:housecairn_mobile/ui/backup_screens.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fixture.dart';

/// Argon2id limits low enough for tests; the app writes `MODERATE`.
const fast = (ops: 1, mem: 8 * 1024 * 1024);
const passphrase = 'quatre mots au chalet';

Widget app(Widget child, {String locale = 'en'}) => MaterialApp(
  theme: housecairnTheme(),
  locale: Locale(locale),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  home: child,
);

String errorText(WidgetTester tester) {
  final error = find.byKey(const Key('backup-error'));
  return error.evaluate().isEmpty ? '' : tester.widget<Text>(error).data!;
}

/// [plaintext] with the `schema` of its manifest set to [schema].
Uint8List withSchema(Uint8List plaintext, int schema) {
  final zip = ZipDecoder().decodeBytes(plaintext);
  final out = Archive();
  for (final f in zip.files) {
    var bytes = f.readBytes()!;
    if (f.name == 'manifest.json') {
      final manifest = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      manifest['schema'] = schema;
      bytes = Uint8List.fromList(utf8.encode(jsonEncode(manifest)));
    }
    out.addFile(ArchiveFile.bytes(f.name, bytes));
  }
  return Uint8List.fromList(ZipEncoder().encodeBytes(out));
}

void main() {
  final crypto = SodiumCrypto();
  final logs = <String>[];

  Future<void> withLogs(Future<void> Function() body) async {
    final printed = debugPrint;
    logs.clear();
    debugPrint = (message, {wrapWidth}) => logs.add(message ?? '');
    try {
      await body();
    } finally {
      debugPrint = printed;
    }
  }

  Future<void> tapAndSettle(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('export, then import: restore on a new install, refused on a '
      'phone that holds the homes, then added as a copy', (tester) async {
    await withLogs(() async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      final source = await openRepository();
      addTearDown(source.db.close);
      final home = await source.createHome(name: 'Main home');
      final task = await source.createTask(
        home,
        const TaskInput(title: 'Gutters'),
      );

      Uint8List? shared;
      String? sharedName;
      await tester.pumpWidget(
        app(
          ExportScreen(
            repo: source,
            crypto: crypto,
            appVersion: '0.6.0',
            limits: fast,
            now: () => DateTime(2026, 11, 14),
            share: (bytes, name) async {
              shared = bytes;
              sharedName = name;
            },
          ),
        ),
      );
      // Empty, then two passphrases that differ: nothing is made.
      await tapAndSettle(tester, 'export-go');
      expect(errorText(tester), l10n.backupPassphraseRequired);
      await tester.enterText(
        find.byKey(const Key('export-passphrase')),
        passphrase,
      );
      await tester.enterText(
        find.byKey(const Key('export-passphrase-again')),
        '${passphrase}x',
      );
      await tapAndSettle(tester, 'export-go');
      expect(errorText(tester), l10n.backupPassphrasesDiffer);
      expect(shared, isNull);

      await tester.enterText(
        find.byKey(const Key('export-passphrase-again')),
        passphrase,
      );
      await tapAndSettle(tester, 'export-go');
      expect(errorText(tester), '');
      expect(find.byKey(const Key('export-done')), findsOneWidget);
      expect(sharedName, 'housecairn-2026-11-14.hcbackup');
      expect(shared, isNotNull);
      final file = shared!;

      // A new install: a damaged file, a wrong passphrase, then a restore.
      final fresh = await openRepository(seed: 2);
      addTearDown(fresh.db.close);
      final picks = [Uint8List.fromList(utf8.encode('not a backup')), file];
      var imported = 0;
      await tester.pumpWidget(
        app(
          ImportScreen(
            key: const Key('import-1'),
            repo: fresh,
            crypto: crypto,
            maxLimits: crypto.pwhashSensitive,
            pick: () async => picks.removeAt(0),
            onImported: () => imported++,
          ),
        ),
      );
      await tapAndSettle(tester, 'import-pick');
      await tester.enterText(
        find.byKey(const Key('import-passphrase')),
        passphrase,
      );
      await tapAndSettle(tester, 'import-open');
      expect(errorText(tester), l10n.backupDamaged);

      await tapAndSettle(tester, 'import-pick');
      await tester.enterText(
        find.byKey(const Key('import-passphrase')),
        'wrong words',
      );
      await tapAndSettle(tester, 'import-open');
      expect(errorText(tester), l10n.backupWrongPassphrase);

      await tester.enterText(
        find.byKey(const Key('import-passphrase')),
        passphrase,
      );
      await tapAndSettle(tester, 'import-open');
      expect(find.text('Main home'), findsOneWidget);
      await tapAndSettle(tester, 'import-restore');
      await tapAndSettle(tester, 'import-confirm-go');
      expect(find.byKey(const Key('import-done')), findsOneWidget);
      expect(imported, 1);
      expect([for (final h in await fresh.homes()) h.id], [home]);
      expect((await fresh.task(task))?.title, 'Gutters');

      // The same file again: the restore is refused, the home is added as
      // a copy, with a new id.
      await tester.pumpWidget(
        app(
          ImportScreen(
            key: const Key('import-2'),
            repo: fresh,
            crypto: crypto,
            maxLimits: crypto.pwhashSensitive,
            pick: () async => file,
            onImported: () => imported++,
          ),
        ),
      );
      await tapAndSettle(tester, 'import-pick');
      await tester.enterText(
        find.byKey(const Key('import-passphrase')),
        passphrase,
      );
      await tapAndSettle(tester, 'import-open');
      await tapAndSettle(tester, 'import-restore');
      await tapAndSettle(tester, 'import-confirm-go');
      expect(errorText(tester), l10n.backupHomesAlreadyHere);
      expect(find.byKey(const Key('import-restore')), findsNothing);
      expect(imported, 1);
      // The copy names the home and asks first; Cancel writes nothing.
      await tapAndSettle(tester, 'import-copy-0');
      expect(
        find.text(l10n.backupCopyConfirmTitle('Main home')),
        findsOneWidget,
      );
      await tapAndSettle(tester, 'import-confirm-cancel');
      expect(imported, 1);
      expect(await fresh.homes(), hasLength(1));
      await tapAndSettle(tester, 'import-copy-0');
      await tapAndSettle(tester, 'import-confirm-go');
      expect(find.byKey(const Key('import-done')), findsOneWidget);
      expect(imported, 2);
      final homes = await fresh.homes();
      expect(homes, hasLength(2));
      expect([for (final h in homes) h.name], everyElement('Main home'));

      for (final line in logs) {
        expect(line, isNot(contains(passphrase)));
      }
    });
  });

  testWidgets('a file of a later schema is refused when opened, with words '
      'that ask for an update', (tester) async {
    final l10n = await AppLocalizations.delegate.load(const Locale('fr'));
    final source = await openRepository();
    addTearDown(source.db.close);
    await source.createHome(name: 'Main home');
    final plaintext = withSchema(
      await source.exportPlaintext(appVersion: '0.6.0'),
      source.schemaVersion + 1,
    );
    final file = BackupContents.seal(
      crypto,
      plaintext,
      passphrase: passphrase,
      limits: fast,
    );
    final target = await openRepository(seed: 3);
    addTearDown(target.db.close);
    await tester.pumpWidget(
      app(
        ImportScreen(
          repo: target,
          crypto: crypto,
          maxLimits: crypto.pwhashSensitive,
          pick: () async => file,
          onImported: () {},
        ),
        locale: 'fr',
      ),
    );
    await tapAndSettle(tester, 'import-pick');
    await tester.enterText(
      find.byKey(const Key('import-passphrase')),
      passphrase,
    );
    await tapAndSettle(tester, 'import-open');
    expect(errorText(tester), l10n.backupTooNew);
    expect(find.byKey(const Key('import-restore')), findsNothing);
    expect(await target.homes(), isEmpty);
  });
}
