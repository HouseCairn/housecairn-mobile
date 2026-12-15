// SPDX-License-Identifier: AGPL-3.0-only

// Golden files of the way into the family from Settings (lot 6e3), at
// 360 px, in English and French, at text size 1 and 2: the plans before
// the family space when the relay asks for a subscription, the three ways
// in once the relay answered, the relay out of reach, and the family rows
// of Settings when the space is full and when the relay cannot be reached.
// No image shows the address of the relay. Regenerate after a deliberate
// change:
//   flutter test --update-goldens test/goldens_family_setup_test.dart
// and review every changed image in the pull request.

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/design/theme.dart';
import 'package:housecairn_mobile/l10n/app_localizations.dart';
import 'package:housecairn_mobile/ui/family_setup.dart';
import 'package:housecairn_mobile/ui/state.dart';
import 'package:housecairn_mobile/ui/subscription_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/fake_store.dart';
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
      double textScale = 1,
      MemoryRelayClients? clients,
      FakeStore? billing,
    }) async {
      await onPhone(tester, height: height, textScale: textScale);
      final repository = await openRepository();
      addTearDown(repository.db.close);
      await repository.setFamily(
        relayAddress: 'https://relay.example.com',
        space: 'AAAAAAAAAAAAAAAAAAAAAA',
      );
      final state = AppState(
        repository,
        store: MemoryStore(),
        relayClients: clients ?? MemoryRelayClients(MemoryRelay(crypto)),
        syncDelay: const Duration(days: 1),
        familyRelay: 'https://relay.example.com',
        billing: billing,
      );
      if (billing != null) addTearDown(billing.close);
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
        matchesGoldenFile(
          'goldens/family_setup_${name}_${locale}_x${textScale.toInt()}.png',
        ),
      );
      return state;
    }

    for (final (scale, tall) in [(1.0, 1.0), (2.0, 2.2)]) {
      final tag = 'x${scale.toInt()}';

      testWidgets('$locale, $tag: the plans before the family space', (
        tester,
      ) async {
        await shoot(
          tester,
          SubscriptionScreen(onContinue: () {}),
          'plans',
          textScale: scale,
          height: 1300 * tall,
          billing: FakeStore(),
        );
      });

      testWidgets('$locale, $tag: the three ways in, once the relay '
          'answered', (tester) async {
        await shoot(
          tester,
          const FamilySyncScreen(),
          'ways',
          textScale: scale,
          height: 760 * tall,
        );
      });

      testWidgets('$locale, $tag: the relay out of reach', (tester) async {
        await shoot(
          tester,
          const FamilySyncScreen(),
          'unreachable',
          textScale: scale,
          height: 760 * tall,
          clients: MemoryRelayClients(MemoryRelay(crypto))
            ..unreachable.add('https://relay.example.com'),
        );
      });
    }

    for (final (name, set) in [
      ('quota', (FamilySyncStatus s) => s.quotaFull = true),
      ('unreachable', (FamilySyncStatus s) => s.unreachable = true),
    ]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('$locale, x${scale.toInt()}: Settings of the family, '
            '$name', (tester) async {
          await shoot(
            tester,
            const Scaffold(body: SafeArea(child: FamilySettingsRows())),
            'settings_$name',
            // The rows of the recovery code and of what the relay sees
            // (lot 8).
            height: scale == 1 ? 1100 : 2600,
            textScale: scale,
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
}
