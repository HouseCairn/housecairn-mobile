// SPDX-License-Identifier: AGPL-3.0-only

// The screens of the family (lot 5b2d, docs/plan.md lot 5): invite then
// join over the in-memory relay, the six-digit code typed wrong then right,
// the member of the joining phone kept; the removal of a phone; the
// recovery code shown, then typed on a new install. No code is in an error.

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/design/qr_code.dart';
import 'package:housecairn_mobile/design/theme.dart';
import 'package:housecairn_mobile/l10n/app_localizations.dart';
import 'package:housecairn_mobile/sync/family/family_space.dart';
import 'package:housecairn_mobile/sync/family/recovery.dart';
import 'package:housecairn_mobile/sync/operation.dart';
import 'package:housecairn_mobile/ui/family_screens.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart' show shownRecoveryCode;
import 'support/family_fixture.dart';
import 'support/memory_relay.dart';

FamilyContext contextOf(Member m, MemoryRelay relay) => FamilyContext(
  crypto: crypto,
  relay: relay,
  relayAddress: 'https://relay.example.com',
  repo: m.phone.repo,
  deviceId: m.id,
  keys: m.keys,
  now: now,
);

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

/// Every text on screen, to check that no secret is shown in an error.
String errorText(WidgetTester tester) {
  final error = find.byKey(const Key('family-error'));
  return error.evaluate().isEmpty ? '' : tester.widget<Text>(error).data!;
}

void main() {
  late MemoryRelay relay;
  late Member a;
  late Member b;
  final logs = <String>[];

  /// Runs [body] with what `debugPrint` prints kept in [logs].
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

  setUp(() async {
    relay = MemoryRelay(crypto);
    a = await Member.open(1);
    b = await Member.open(2);
    addTearDown(a.phone.repo.db.close);
    addTearDown(b.phone.repo.db.close);
  });

  for (final locale in ['en', 'fr']) {
    testWidgets(
      '$locale: invite then join, the code typed wrong then right, '
      'the member of the joining phone kept',
      (tester) => withLogs(() async {
        tester.view.physicalSize = const Size(2400, 1600);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final (device, _) = await contextOf(a, relay).start();
        // The member the new phone is for, a row the family already holds.
        await b.phone.repo.applyOperations([
          {
            Op.type: 'family.member',
            Op.id: newMemberId,
            Op.kind: Op.put,
            Op.clock: '0193a1b2c3d40001',
            Op.device: 'AQEBAQEBAQEBAQEBAQEBAQ==',
            Op.schema: 14,
            Op.fields: {'name': 'Sam'},
          },
        ]);
        FamilyDevice? joined;
        await tester.pumpWidget(
          app(
            Row(
              children: [
                Expanded(
                  child: FamilyInviteScreen(
                    family: contextOf(a, relay),
                    device: device,
                    member: newMemberId,
                  ),
                ),
                Expanded(
                  child: FamilyJoinScreen(
                    family: contextOf(b, relay),
                    name: 'Sam',
                    onJoined: (d) => joined = d,
                  ),
                ),
              ],
            ),
            locale: locale,
          ),
        );
        await tester.pumpAndSettle();
        final l10n = await AppLocalizations.delegate.load(Locale(locale));

        // The joining phone reads the QR code (pasted here) and claims.
        final qr = tester.widget<HcQrCode>(
          find.byKey(const Key('family-invite-qr')),
        );
        await tester.enterText(
          find.byKey(const Key('family-join-text')),
          qr.text,
        );
        await tester.tap(find.byKey(const Key('family-join-claim')));
        await tester.pumpAndSettle();
        final shown = tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(const Key('family-join-code')),
                matching: find.byType(Text),
              ),
            )
            .data!
            .replaceAll(' ', '');
        expect(shown, matches(RegExp(r'^\d{6}$')));

        // The admin phone sees the request; a wrong code adds nothing.
        await tester.tap(find.byKey(const Key('family-invite-check')));
        await tester.pumpAndSettle();
        final wrong = shown == '000000' ? '111111' : '000000';
        await tester.enterText(
          find.byKey(const Key('family-invite-code')),
          wrong,
        );
        await tester.tap(find.byKey(const Key('family-invite-admit')));
        await tester.pumpAndSettle();
        expect(errorText(tester), l10n.familyWrongCode);
        expect(errorText(tester), isNot(contains(shown)));
        expect(errorText(tester), isNot(contains(wrong)));
        expect(device.state.devices.length, 1);

        await tester.enterText(
          find.byKey(const Key('family-invite-code')),
          shown,
        );
        await tester.tap(find.byKey(const Key('family-invite-admit')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('family-invite-added')), findsOneWidget);
        expect(device.state.devices.length, 2);

        await tester.tap(find.byKey(const Key('family-join-done')));
        await tester.pumpAndSettle();
        expect(joined, isNotNull);
        expect(joined!.state.devices.length, 2);
        expect(await b.phone.repo.ownMember(), newMemberId);
        for (final line in logs) {
          expect(line, isNot(contains(shown)));
          expect(line, isNot(contains(qr.text)));
        }
      }),
    );
  }

  testWidgets(
    'a pasted text that is no invitation: a clear error, nothing '
    'sent',
    (tester) => withLogs(() async {
      await tester.pumpWidget(
        app(
          FamilyJoinScreen(
            family: contextOf(b, relay),
            name: 'Sam',
            onJoined: (_) {},
          ),
        ),
      );
      await tester.enterText(
        find.byKey(const Key('family-join-text')),
        'hcinvite:1:not-base64!',
      );
      await tester.tap(find.byKey(const Key('family-join-claim')));
      await tester.pumpAndSettle();
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      expect(errorText(tester), l10n.familyDamaged);
      expect(find.byKey(const Key('family-join-code')), findsNothing);
    }),
  );

  testWidgets(
    'the admin removes a phone after a confirmation: the epoch '
    'turns, and that phone is gone from the list',
    (tester) => withLogs(() async {
      final family = contextOf(a, relay);
      final (device, _) = await family.start();
      await a.attach(device);
      await invite(relay, a, b);
      await device.refreshLog();
      final epoch = device.state.epoch;
      await tester.pumpWidget(
        app(FamilyDevicesScreen(family: family, device: device)),
      );
      await tester.pumpAndSettle();
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      expect(find.text(l10n.familyThisPhone), findsOneWidget);
      expect(find.byKey(const Key('family-device-1')), findsOneWidget);

      // Cancelled: nothing changes.
      await tester.tap(find.byKey(const Key('family-remove-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('family-remove-cancel')));
      await tester.pumpAndSettle();
      expect(device.state.epoch, epoch);

      await tester.tap(find.byKey(const Key('family-remove-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('family-remove-confirm')));
      await tester.pumpAndSettle();
      expect(device.state.epoch, epoch + 1);
      expect(device.state.device(b.id)!.removed, isTrue);
      expect(find.byKey(const Key('family-device-1')), findsNothing);
      // This phone cannot be removed from here.
      expect(find.byKey(const Key('family-remove-0')), findsNothing);
    }),
  );

  testWidgets(
    'the recovery code shown once, then typed on a new install: '
    'a wrong one refused without its text, the right one restores an '
    'admin',
    (tester) => withLogs(() async {
      final (device, code) = await contextOf(a, relay).start();
      final text = code.text(crypto);
      var written = false;
      tester.view.physicalSize = const Size(1080, 4200);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        app(
          RecoveryCodeScreen(
            text: text,
            check: (3, 6),
            onWritten: () => written = true,
          ),
        ),
      );
      expect(shownRecoveryCode(tester), text);
      // It can still be selected and copied, under a warning.
      expect(find.byType(SelectionArea), findsOneWidget);
      final l10n0 = await AppLocalizations.delegate.load(const Locale('en'));
      expect(find.text(l10n0.recoveryCodeWarning), findsOneWidget);
      // The data is lost only when the code *and* every phone are lost: the
      // warning says both, never one or the other.
      expect(find.text(l10n0.recoveryCodeLost), findsOneWidget);
      expect(l10n0.recoveryCodeLost, contains('this code and every phone'));
      final fr0 = await AppLocalizations.delegate.load(const Locale('fr'));
      expect(fr0.recoveryCodeLost, contains('ce code et tous vos téléphones'));
      for (final lost in [l10n0.recoveryCodeLost, fr0.recoveryCodeLost]) {
        expect(lost, isNot(matches(RegExp(r'\b(or|ou|ni)\b'))));
      }
      // The step cannot be left on its button alone: two groups of the code
      // are typed back first.
      await tester.tap(find.byKey(const Key('recovery-code-written')));
      await tester.pump();
      expect(written, isFalse);
      final groups = text.split('-');
      await tester.enterText(
        find.byKey(const Key('recovery-check-1')),
        groups[2],
      );
      await tester.enterText(
        find.byKey(const Key('recovery-check-2')),
        groups[0],
      );
      await tester.tap(find.byKey(const Key('recovery-code-written')));
      await tester.pump();
      expect(written, isFalse);
      expect(find.byKey(const Key('recovery-code-wrong')), findsOneWidget);
      // As written down: lower case, spaces and dashes do not matter.
      await tester.enterText(
        find.byKey(const Key('recovery-check-2')),
        ' ${groups[5].toLowerCase()}',
      );
      await tester.tap(find.byKey(const Key('recovery-code-written')));
      expect(written, isTrue);

      final c = await Member.open(3);
      addTearDown(c.phone.repo.db.close);
      FamilyDevice? recovered;
      await tester.pumpWidget(
        app(
          RecoverFamilyScreen(
            family: contextOf(c, relay),
            onRecovered: (d) => recovered = d,
          ),
        ),
      );
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      // One character changed: the checksum refuses it.
      final typo = (text[0] == 'A' ? 'B' : 'A') + text.substring(1);
      await tester.enterText(find.byKey(const Key('recover-code')), typo);
      await tester.tap(find.byKey(const Key('recover-continue')));
      await tester.pumpAndSettle();
      expect(errorText(tester), l10n.recoveryCodeInvalid);
      expect(errorText(tester), isNot(contains(typo.substring(0, 8))));
      expect(recovered, isNull);

      // A valid code of no family on this relay.
      final other = RecoveryCode.random(crypto).text(crypto);
      await tester.enterText(find.byKey(const Key('recover-code')), other);
      await tester.tap(find.byKey(const Key('recover-continue')));
      await tester.pumpAndSettle();
      expect(errorText(tester), l10n.familyNotFound);

      await tester.enterText(
        find.byKey(const Key('recover-code')),
        text.toLowerCase(),
      );
      await tester.tap(find.byKey(const Key('recover-continue')));
      await tester.pumpAndSettle();
      expect(recovered, isNotNull);
      expect(recovered!.isAdmin, isTrue);
      expect(recovered!.space, device.space);
      // The log names no member for a recovered phone: none is kept, and
      // "Who are you?" asks for it next (member_choice_test.dart).
      expect(await c.phone.repo.ownMember(), isNull);
      expect(await contextOf(c, relay).needsOwnMember(), isTrue);
      for (final line in logs) {
        expect(line, isNot(contains(text.substring(0, 8))));
      }
    }),
  );
}
