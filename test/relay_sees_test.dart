// SPDX-License-Identifier: AGPL-3.0-only

// The screen of what the relay sees (lot 8) says what the threat model says,
// and no more: each claim of the screen is tied to a sentence of
// docs/threat-model.md or docs/protocol.md, which this test reads, so that a
// change of the documents that drops a claim fails here before the screen
// keeps promising it.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/design/theme.dart';
import 'package:housecairn_mobile/l10n/app_localizations.dart';
import 'package:housecairn_mobile/ui/relay_sees.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';

Widget _screen(String locale) => MaterialApp(
  theme: housecairnTheme(),
  locale: Locale(locale),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  home: const RelaySeesScreen(),
);

void main() {
  final threat = File('docs/threat-model.md').readAsStringSync();
  final protocol = File('docs/protocol.md').readAsStringSync();

  test('every claim is in the threat model or the protocol', () {
    // claim of the screen -> the words of the documents it rests on
    final grounds = <String, List<(String, String)>>{
      'cannot read the content and the homes': [
        (threat, '**Protected**: every content field'),
        (threat, 'and **the homes**: their number, their names'),
      ],
      'cannot read the names of the members': [
        (threat, 'every name of a member'),
      ],
      'cannot forge a change nor add a phone': [
        (threat, 'The relay cannot forge an operation'),
        (threat, 'cannot add a phone'),
      ],
      'sees the space, the phones and their changes': [
        (threat, 'the number of spaces, the number of phones per space'),
        (threat, 'when phones are\n  added or removed'),
      ],
      'sees times and sizes, hence activity and photos': [
        (threat, 'sizes (padded to 1 KiB for batches, 64 KiB for photos)'),
        (threat, 'hence roughly how many photos'),
        (protocol, 'pad(plaintext, 1024)'),
        (protocol, 'pad(file bytes, 65536)'),
      ],
      'sees the address and the push token': [
        (threat, 'IP addresses of the phones, and their push tokens'),
      ],
      'sees the deletion of a home, not how many remain': [
        (threat, 'it never says how many homes remain'),
      ],
      'sees the subscription; the store never gets the space': [
        (threat, 'the store, product and expiry of the subscription'),
        (threat, 'They never receive the space id'),
      ],
      'can refuse service, delete, withhold': [
        (threat, '**Can still do harm**: refuse service, delete a space'),
      ],
    };
    for (final MapEntry(key: claim, value: sentences) in grounds.entries) {
      for (final (document, sentence) in sentences) {
        expect(
          document.contains(sentence),
          isTrue,
          reason: '"$claim" rests on: $sentence',
        );
      }
    }
  });

  for (final locale in ['en', 'fr']) {
    testWidgets('the screen has its three parts and the line for a relay '
        'run by the person, $locale', (tester) async {
      await onPhone(tester, height: 4500);
      await tester.pumpWidget(_screen(locale));
      await tester.pumpAndSettle();
      final l10n = await AppLocalizations.delegate.load(Locale(locale));
      for (final text in [l10n.relaySeesIntro, l10n.relaySeesSelfHosted]) {
        expect(
          find.text(text, skipOffstage: false),
          findsOneWidget,
          reason: text,
        );
      }
      expect(find.text(l10n.relaySeesTitle), findsWidgets);
      // The headings are drawn in capitals.
      for (final heading in [
        l10n.relaySeesCannotHeading,
        l10n.relaySeesSeesHeading,
        l10n.relaySeesCanHeading,
      ]) {
        expect(
          find.text(heading.toUpperCase()),
          findsOneWidget,
          reason: heading,
        );
      }
      expect(find.byKey(const Key('relay-cannot-2')), findsOneWidget);
      expect(find.byKey(const Key('relay-sees-4')), findsOneWidget);
      expect(find.byKey(const Key('relay-can-0')), findsOneWidget);
    });
  }

  testWidgets('meets the guidelines of accessibility', (tester) async {
    final semantics = tester.ensureSemantics();
    await onPhone(tester, height: 4500);
    await tester.pumpWidget(_screen('en'));
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantics.dispose();
  });
}
