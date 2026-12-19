// SPDX-License-Identifier: AGPL-3.0-only

// Golden files of the screens of lot 4c (the confirmation of a server with
// homes on the phone: both sides, or only the phone's; the export offered
// and the word typed before the phone's homes go) at 360 px, in English and
// French, at text scale 1 and 2. Regenerate after a deliberate change:
//   flutter test --update-goldens test/goldens_4c_test.dart
// and review every changed image in the pull request.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/sync/server_address.dart';
import 'package:housecairn_mobile/sync/server_transport.dart';
import 'package:housecairn_mobile/ui/server_screens.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/goldens.dart';

void main() {
  setUpAll(() async {
    useTolerantGoldens();
    await loadAppFonts();
  });

  Future<void> open(WidgetTester tester, List<ServerHome> homes) async {
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => ServerConfirmScreen(
            address: ServerAddress.parse('housecairn.example.com').$1!,
            homes: homes,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Taps "Keep the server's homes", at the end of the list (lazy, and out
  /// of view with the largest text).
  Future<void> keepServer(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      find.byKey(const Key('server-keep-server')),
      100,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('server-keep-server')));
  }

  Future<void> phoneWithHomes(WidgetTester tester, String locale) => pumpApp(
    tester,
    locale: locale,
    seed: (repository) async {
      await repository.createHome(name: 'Main home');
      await repository.createHome(name: 'Cottage');
    },
  );

  const serverHomes = [
    ServerHome(
      id: '0b6f2f0e-6c5a-4d33-9a7e-0d6b8f5c1a01',
      name: 'House',
      role: 'owner',
      members: [ServerMember(id: 'u1', name: 'Sam', role: 'owner')],
    ),
  ];

  for (final locale in ['en', 'fr']) {
    for (final scale in [1.0, 2.0]) {
      final name = '${locale}_x${scale.toInt()}';

      testWidgets('server confirmation, homes on both sides, $name', (
        tester,
      ) async {
        await onPhone(tester, textScale: scale);
        await phoneWithHomes(tester, locale);
        await open(tester, serverHomes);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/server_confirm_both_$name.png'),
        );
      });

      testWidgets('server confirmation, homes on the phone only, $name', (
        tester,
      ) async {
        await onPhone(tester, textScale: scale);
        await phoneWithHomes(tester, locale);
        await open(tester, const []);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/server_confirm_send_$name.png'),
        );
      });

      testWidgets('keep the server\'s homes, export offered, $name', (
        tester,
      ) async {
        await onPhone(tester, textScale: scale);
        await phoneWithHomes(tester, locale);
        await open(tester, serverHomes);
        await keepServer(tester);
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/server_keep_export_$name.png'),
        );
      });

      testWidgets('keep the server\'s homes, word to type, $name', (
        tester,
      ) async {
        await onPhone(tester, textScale: scale);
        await phoneWithHomes(tester, locale);
        await open(tester, serverHomes);
        await keepServer(tester);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('server-export-skip')));
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/server_keep_remove_$name.png'),
        );
      });
    }
  }
}
