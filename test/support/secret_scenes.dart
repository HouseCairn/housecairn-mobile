// SPDX-License-Identifier: AGPL-3.0-only

// The screens where a secret is typed (OWASP MASWE-0031): each one opened
// in the state where its secret fields are on screen. Shared by
// `secret_fields_test.dart` (behaviour) and `goldens_secret_fields_test.dart`
// (golden files).

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/design/qr_code.dart';
import 'package:housecairn_mobile/design/theme.dart';
import 'package:housecairn_mobile/l10n/app_localizations.dart';
import 'package:housecairn_mobile/sync/operation.dart';
import 'package:housecairn_mobile/ui/backup_screens.dart';
import 'package:housecairn_mobile/ui/family_screens.dart';
import 'package:material_ui/material_ui.dart';

import 'family_fixture.dart';
import 'memory_relay.dart';

/// Argon2id limits low enough for tests; the app writes `MODERATE`.
const fast = (ops: 1, mem: 8 * 1024 * 1024);

/// A recovery code of fixed text: the screen shows what it is given.
const codeText =
    'ABCD EFGH IJKL MNOP QRST UVWX YZ23 4567 ABCD EFGH IJKL MNOP QRST UVWX';

/// One field where a secret is typed: its key, the kind of keyboard it asks
/// for, and what is typed in it.
typedef SecretField = ({
  String key,
  TextInputType keyboard,
  String typed,
  TextCapitalization capitalization,
});

SecretField _field(
  String key,
  String typed, {
  TextInputType keyboard = TextInputType.visiblePassword,
  TextCapitalization capitalization = TextCapitalization.none,
}) => (
  key: key,
  keyboard: keyboard,
  typed: typed,
  capitalization: capitalization,
);

/// A screen with secret fields: [open] shows it and returns what a golden
/// file captures.
class SecretScene {
  const SecretScene(this.name, this.fields, this.open);

  final String name;
  final List<SecretField> fields;
  final Future<Finder> Function(WidgetTester tester, String locale) open;
}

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

FamilyContext _context(Member m, MemoryRelay relay) => FamilyContext(
  crypto: crypto,
  relay: relay,
  relayAddress: 'https://relay.example.com',
  repo: m.phone.repo,
  deviceId: m.id,
  keys: m.keys,
  now: now,
);

Future<Member> _member(int seed) async {
  final m = await Member.open(seed);
  addTearDown(m.phone.repo.db.close);
  return m;
}

Future<Finder> _show(WidgetTester tester, Widget screen, String locale) async {
  await tester.pumpWidget(app(screen, locale));
  await tester.pumpAndSettle();
  return find.byType(MaterialApp);
}

const _newMember = '8f0c1d2e-3a4b-4c5d-9e6f-708192a3b4c5';

/// The invitation, up to the screen where the six-digit code of the joining
/// phone is typed: both phones side by side, the joining one pastes the
/// invitation. The returned finder is the pane of the inviting phone.
Future<Finder> _inviteCode(WidgetTester tester, String locale) async {
  final relay = MemoryRelay(crypto);
  final a = await _member(1);
  final b = await _member(2);
  final (device, _) = await _context(a, relay).start();
  await b.phone.repo.applyOperations([
    {
      Op.type: 'family.member',
      Op.id: _newMember,
      Op.kind: Op.put,
      Op.clock: '0193a1b2c3d40001',
      Op.device: 'AQEBAQEBAQEBAQEBAQEBAQ==',
      Op.schema: 14,
      Op.fields: {'name': 'Sam'},
    },
  ]);
  await tester.pumpWidget(
    app(
      Row(
        children: [
          Expanded(
            child: RepaintBoundary(
              key: const Key('invite-pane'),
              child: FamilyInviteScreen(
                family: _context(a, relay),
                device: device,
                member: _newMember,
              ),
            ),
          ),
          Expanded(
            child: FamilyJoinScreen(
              family: _context(b, relay),
              name: 'Sam',
              onJoined: (_) {},
            ),
          ),
        ],
      ),
      locale,
    ),
  );
  await tester.pumpAndSettle();
  final qr = tester.widget<HcQrCode>(find.byKey(const Key('family-invite-qr')));
  await tester.enterText(find.byKey(const Key('family-join-text')), qr.text);
  await tester.tap(find.byKey(const Key('family-join-claim')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('family-invite-check')));
  await tester.pumpAndSettle();
  return find.byKey(const Key('invite-pane'));
}

Future<Finder> _import(WidgetTester tester, String locale) async {
  final source = await _member(6);
  final target = await _member(7);
  await source.phone.repo.createHome(name: 'Main home');
  final file = BackupContents.seal(
    crypto,
    await source.phone.repo.exportPlaintext(appVersion: '0.6.0'),
    passphrase: 'quatre mots au chalet',
    limits: fast,
  );
  await tester.pumpWidget(
    app(
      ImportScreen(
        repo: target.phone.repo,
        crypto: crypto,
        maxLimits: crypto.pwhashSensitive,
        pick: () async => Uint8List.fromList(file),
        onImported: () {},
      ),
      locale,
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('import-pick')));
  await tester.pumpAndSettle();
  return find.byType(MaterialApp);
}

final secretScenes = <SecretScene>[
  SecretScene('invite_code', [
    _field('family-invite-code', '123456', keyboard: TextInputType.number),
  ], _inviteCode),
  SecretScene('join', [_field('family-join-text', 'hcinvite:1:AbCd')], (
    tester,
    locale,
  ) async {
    final m = await _member(2);
    return _show(
      tester,
      FamilyJoinScreen(
        family: _context(m, MemoryRelay(crypto)),
        name: 'Sam',
        onJoined: (_) {},
        scan: () async => null,
      ),
      locale,
    );
  }),
  SecretScene(
    'recover',
    [
      _field(
        'recover-code',
        'ABCD-EFGH-IJKL',
        capitalization: TextCapitalization.characters,
      ),
    ],
    (tester, locale) async {
      final m = await _member(3);
      return _show(
        tester,
        RecoverFamilyScreen(
          family: _context(m, MemoryRelay(crypto)),
          onRecovered: (_) {},
        ),
        locale,
      );
    },
  ),
  SecretScene(
    'recovery_check',
    [
      _field(
        'recovery-check-1',
        'IJKL',
        capitalization: TextCapitalization.characters,
      ),
      _field(
        'recovery-check-2',
        'UVWX',
        capitalization: TextCapitalization.characters,
      ),
    ],
    (tester, locale) => _show(
      tester,
      RecoveryCodeScreen(text: codeText, check: (3, 6), onWritten: () {}),
      locale,
    ),
  ),
  SecretScene(
    'export',
    [
      _field('export-passphrase', 'quatre mots au chalet'),
      _field('export-passphrase-again', 'quatre mots au chalet'),
    ],
    (tester, locale) async {
      final m = await _member(5);
      return _show(
        tester,
        ExportScreen(
          repo: m.phone.repo,
          crypto: crypto,
          appVersion: '0.6.0',
          limits: fast,
          share: (_, _) async {},
          now: now,
        ),
        locale,
      );
    },
  ),
  SecretScene('import', [
    _field('import-passphrase', 'quatre mots au chalet'),
  ], _import),
];
