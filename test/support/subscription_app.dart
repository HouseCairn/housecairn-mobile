// SPDX-License-Identifier: AGPL-3.0-only

// The screens of the subscription (lot 7) on a phone of 360 px, over the
// in-memory relay and a fake store, for the widget tests and the goldens.

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/core/clock.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/design/theme.dart';
import 'package:housecairn_mobile/l10n/app_localizations.dart';
import 'package:housecairn_mobile/sync/family/entitlement.dart';
import 'package:housecairn_mobile/sync/mode.dart';
import 'package:housecairn_mobile/ui/state.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'fake_store.dart';
import 'fixture.dart';
import 'memory_relay.dart';
import 'relay_clients.dart';
import 'family_fixture.dart' show crypto;
import 'server_fake.dart' show MemoryStore;

/// A phone in a family on a relay (the way of the family, a space), the
/// store [billing] (none: the `foss` build), what the relay last said
/// ([seen], none: nothing yet), and [screen] on show.
Future<AppState> pumpSubscription(
  WidgetTester tester,
  Widget screen, {
  String locale = 'en',
  double textScale = 1,
  double height = 2400,
  Entitlement? seen,
  FakeStore? billing,
  bool noStore = false,
  DateTime? now,
  UrlOpener? openUrl,
  MemoryRelay? relay,
  Widget Function(Widget screen)? around,
}) async {
  // Tall, so that the whole screen is built: a list builds only what it shows.
  await onPhone(tester, textScale: textScale, height: height);
  final repository = await openRepository(
    clock: now == null ? null : FixedClock(now),
  );
  addTearDown(repository.db.close);
  await repository.setFamily(
    relayAddress: 'https://relay.example.com',
    space: 'AAAAAAAAAAAAAAAAAAAAAA',
  );
  await repository.setSyncMode(SyncMode.relay);
  if (seen != null) await repository.setEntitlementSeen(seen);
  final store = noStore ? null : (billing ?? FakeStore());
  addTearDown(() async => store?.close());
  final state = AppState(
    repository,
    store: MemoryStore(),
    relayClients: MemoryRelayClients(relay ?? MemoryRelay(crypto)),
    syncDelay: const Duration(days: 1),
    billing: store,
    subscriptionSettle: const Duration(milliseconds: 100),
    openUrl: openUrl ?? (_) async => true,
  );
  await state.refresh();
  await state.subscription.load();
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
        home: around == null ? screen : around(screen),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return state;
}
