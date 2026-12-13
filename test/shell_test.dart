// SPDX-License-Identifier: AGPL-3.0-only

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart' hide testWidgets;
import 'package:housecairn_mobile/design/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'support/app.dart';
import 'support/platform_override.dart';

void main() {
  // The platform answers with these; the app never holds a version of its own.
  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'Housecairn',
      packageName: 'app.example',
      version: '9.8.7',
      buildNumber: '42',
      buildSignature: '',
    );
  });

  const sections = {
    'en': ['Today', 'Rooms', 'Projects', 'Budget', 'More'],
    'fr': ["Aujourd'hui", 'Pièces', 'Projets', 'Budget', 'Plus'],
  };

  for (final MapEntry(key: locale, value: labels) in sections.entries) {
    testWidgets('five sections in the order of the design guide ($locale)', (
      tester,
    ) async {
      await onPhone(tester);
      await pumpApp(tester, locale: locale);
      final shown = tester
          .widgetList<NavigationDestination>(find.byType(NavigationDestination))
          .map((d) => d.label)
          .toList();
      expect(shown, labels);
      // Today opens first.
      expect(find.widgetWithText(HcLargeTitle, labels.first), findsOneWidget);
      for (final label in labels) {
        await tester.tap(destination(label));
        await tester.pumpAndSettle();
        expect(find.widgetWithText(HcLargeTitle, label), findsOneWidget);
      }
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('every screen fits 360 px at text scale $scale ($locale)', (
        tester,
      ) async {
        await onPhone(tester, textScale: scale);
        await pumpApp(tester, locale: locale);
        for (final label in labels) {
          await tester.tap(destination(label));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: label);
        }
        await scrollMoreTo(tester, find.byKey(const Key('more-about')));
        await tester.ensureVisible(find.byKey(const Key('more-about')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('more-about')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'About');
      });
    }
  }

  testWidgets(
    'About shows the attribution of NOTICE, the version and the licences',
    (tester) async {
      await onPhone(tester);
      await pumpApp(tester);
      await tester.tap(destination('More'));
      await tester.pumpAndSettle();
      await scrollMoreTo(tester, find.text('About'));
      await scrollMoreTo(tester, find.text('About'));
      await tester.tap(find.text('About'));
      await tester.pumpAndSettle();
      expect(find.text('Housecairn, by Robvred'), findsOneWidget);
      expect(find.text('Version 9.8.7 (42)'), findsOneWidget);
      expect(
        find.text('Free software under the AGPL-3.0 licence.'),
        findsOneWidget,
      );
      expect(
        find.text('Source code and security reports on GitHub.'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Open source licences'));
      await tester.tap(find.text('Open source licences'));
      await tester.pumpAndSettle();
      expect(find.byType(LicensePage), findsOneWidget);
      expect(find.text('Housecairn, by Robvred'), findsOneWidget);
    },
  );

  testWidgets('a section keeps its screen when another one is opened', (
    tester,
  ) async {
    await onPhone(tester);
    await pumpApp(tester);
    await tester.tap(destination('More'));
    await tester.pumpAndSettle();
    await scrollMoreTo(tester, find.text('About'));
    await tester.tap(find.text('About'));
    await tester.pumpAndSettle();
    await tester.tap(destination('Today'));
    await tester.pumpAndSettle();
    await tester.tap(destination('More'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(HcLargeTitle, 'About'), findsOneWidget);
    // A second tap on the current section goes back to its root, scrolled
    // where it was (More is longer than the phone).
    await tester.tap(destination('More'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(HcLargeTitle, 'About'), findsNothing);
    expect(find.byKey(const Key('more-about')), findsOneWidget);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final (locale, shown) in [
      ('en', 'Version 9.8.7 (42)'),
      ('fr', 'Version 9.8.7 (42)'),
    ]) {
      testWidgets('About shows the version and build read from the platform, '
          'selectable ($platform, $locale)', (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        await onPhone(tester);
        await pumpApp(tester, locale: locale);
        await tester.tap(destination(locale == 'en' ? 'More' : 'Plus'));
        await tester.pumpAndSettle();
        await scrollMoreTo(tester, find.byKey(const Key('more-about')));
        await tester.tap(find.byKey(const Key('more-about')));
        await tester.pumpAndSettle();
        final version = find.byKey(const Key('about-version'));
        expect(version, findsOneWidget);
        expect(find.text(shown), findsOneWidget);
        expect(tester.widget(version), isA<SelectableText>());
      });
    }
  }
}
