// SPDX-License-Identifier: AGPL-3.0-only

// Golden files of the way into the family from Settings (lot 6e3), at
// 360 px, in English and French: the address of the relay, the three ways
// in once it is checked, and the family rows of Settings when the space is
// full and when the relay cannot be reached. Regenerate after a deliberate
// change:
//   flutter test --update-goldens test/goldens_family_setup_test.dart
// and review every changed image in the pull request.

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/design/theme.dart';
import 'package:housecairn_mobile/l10n/app_localizations.dart';
import 'package:housecairn_mobile/ui/family_setup.dart';
import 'package:housecairn_mobile/ui/state.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/family_fixture.dart';
import 'support/fixture.dart';
import 'support/goldens.dart';
import 'support/memory_relay.dart';
import 'support/relay_clients.dart';
import 'support/server_fake.dart' show MemoryStore;

void main() {
  setUpAll(() async {
    useTolerantGoldens();
    await loadAppFonts();
  });

  for (final locale in ['en', 'fr']) {
    Future<AppState> shoot(
      WidgetTester tester,
      Widget screen,
      String name, {
      Future<void> Function(WidgetTester tester, AppState state)? before,
      double height = 760,
    }) async {
      await onPhone(tester, height: height);
      final repository = await openRepository();
      addTearDown(repository.db.close);
      await repository.setFamily(
        relayAddress: 'https://relay.example.com',
        space: 'AAAAAAAAAAAAAAAAAAAAAA',
      );
      final state = AppState(
        repository,
        store: MemoryStore(),
        relayClients: MemoryRelayClients(MemoryRelay(crypto)),
        syncDelay: const Duration(days: 1),
      );
      await tester.pumpWidget(
        AppScope(
          state: state,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: housecairnTheme(),
            locale: Locale(locale),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: screen,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await before?.call(tester, state);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/family_setup_${name}_$locale.png'),
      );
      return state;
    }

    testWidgets('$locale: the address of the relay', (tester) async {
      await shoot(tester, const RelayAddressScreen(), 'address');
    });

    testWidgets('$locale: the three ways in, once the relay answered', (
      tester,
    ) async {
      await shoot(
        tester,
        const RelayAddressScreen(),
        'ways',
        before: (tester, state) async {
          await tester.enterText(
            find.byKey(const Key('relay-address')),
            'https://relay.example.com',
          );
          await tester.tap(find.byKey(const Key('relay-check')));
          await tester.pumpAndSettle();
        },
      );
    });

    for (final (name, set) in [
      ('quota', (FamilySyncStatus s) => s.quotaFull = true),
      ('unreachable', (FamilySyncStatus s) => s.unreachable = true),
    ]) {
      testWidgets('$locale: Settings of the family, $name', (tester) async {
        await shoot(
          tester,
          const Scaffold(body: SafeArea(child: FamilySettingsRows())),
          'settings_$name',
          // The rows of the recovery code and of what the relay sees (lot 8).
          height: 1100,
          before: (tester, state) async {
            set(state.familySync);
            state.revision++;
            state.notifyListeners();
            await tester.pumpAndSettle();
          },
        );
      });
    }
  }
}
