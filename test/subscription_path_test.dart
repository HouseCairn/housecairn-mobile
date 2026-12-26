// SPDX-License-Identifier: AGPL-3.0-only

// The way from Family sync to the choice of a plan (lot 7): the relay is the
// one of the build, never asked for nor shown; when it asks for a
// subscription the plans come first, then the start or the join of a family
// space; a purchase made before the space goes to it once it exists. And
// every state of the screen of the subscription: none is a page with
// nothing to do.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/l10n/app_localizations_en.dart';
import 'package:housecairn_mobile/subscription/billing.dart';
import 'package:housecairn_mobile/subscription/subscription.dart';
import 'package:housecairn_mobile/sync/family/entitlement.dart';
import 'package:housecairn_mobile/sync/mode.dart';
import 'package:housecairn_mobile/ui/family_screens.dart';
import 'package:housecairn_mobile/ui/family_setup.dart';
import 'package:housecairn_mobile/ui/state.dart';
import 'package:housecairn_mobile/ui/subscription_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/fake_store.dart';
import 'support/family_fixture.dart' show crypto;
import 'support/memory_relay.dart';
import 'support/relay_clients.dart';
import 'support/server_fake.dart' show MemoryStore;
import 'support/subscription_app.dart';

const _none = Entitlement(required: true, state: EntitlementState.none);
const _relay = 'relay.example.com';

/// A store that answers when [answer] completes: the offers are being read.
class _SlowStore extends FakeStore {
  final answer = Completer<void>();

  @override
  Future<List<SubscriptionOffer>> offers() async {
    await answer.future;
    return listed;
  }
}

Finder get _offers => find.byKey(Key('buy-${FamilySyncProducts.appleMonthly}'));
Finder get _retry => find.byKey(const Key('subscription-retry'));

/// No text on screen, typed or shown, holds the address of the relay.
void expectNoRelayAddress(WidgetTester tester) {
  final texts = [
    for (final t in tester.widgetList<Text>(find.byType(Text)))
      t.data ?? t.textSpan?.toPlainText() ?? '',
    for (final t in tester.widgetList<RichText>(find.byType(RichText)))
      t.text.toPlainText(),
    for (final t in tester.widgetList<EditableText>(find.byType(EditableText)))
      t.controller.text,
  ];
  for (final text in texts) {
    expect(text, isNot(contains(_relay)));
  }
  expect(find.byType(TextField), findsNothing);
}

/// The app on a phone alone, its store [billing], over the in-memory relay
/// that asks for a subscription when [paid] is set.
Future<(AppState, MemoryRelay, FakeStore)> _app(
  WidgetTester tester, {
  bool paid = true,
  bool firstStart = false,
}) async {
  await onPhone(tester, height: 1600);
  final relay = MemoryRelay(crypto);
  final clients = MemoryRelayClients(relay)..entitlementRequired = paid;
  if (paid) relay.entitlement = _none;
  final store = FakeStore();
  addTearDown(store.close);
  final state = await pumpApp(
    tester,
    store: MemoryStore(),
    relayClients: clients,
    billing: store,
    firstStart: firstStart,
  );
  return (state, relay, store);
}

Future<void> _familySyncFromSettings(WidgetTester tester) async {
  await tester.tap(destination('More'));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(find.byKey(const Key('way-row-server')), 100);
  await tester.ensureVisible(find.byKey(const Key('way-row-relay')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('way-row-relay')));
  await tester.pumpAndSettle();
}

Future<void> _continue(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('subscription-continue')));
  await tester.tap(find.byKey(const Key('subscription-continue')));
  await tester.pumpAndSettle();
}

void main() {
  final l10n = AppLocalizationsEn();

  group('Household sync', () {
    testWidgets('from Settings, on a relay that asks for a subscription: '
        'the plans first, no address of the relay, then the ways in', (
      tester,
    ) async {
      await _app(tester);
      await _familySyncFromSettings(tester);
      expect(find.byType(SubscriptionScreen), findsOneWidget);
      expect(_offers, findsOneWidget);
      expectNoRelayAddress(tester);
      await _continue(tester);
      expect(find.byType(SubscriptionScreen), findsNothing);
      expect(find.byKey(const Key('family-start')), findsOneWidget);
      expect(find.byKey(const Key('family-join')), findsOneWidget);
      expect(find.byKey(const Key('family-recover')), findsOneWidget);
      expectNoRelayAddress(tester);
    });

    testWidgets('at the first start, the same: the plans first', (
      tester,
    ) async {
      final (state, _, _) = await _app(tester, firstStart: true);
      await nameFirstHome(tester);
      await tester.tap(find.byKey(const Key('way-relay')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ways-continue')));
      await tester.pumpAndSettle();
      expect(find.byType(SubscriptionScreen), findsOneWidget);
      expect(_offers, findsOneWidget);
      expectNoRelayAddress(tester);
      expect(await state.repository.storedSyncMode(), SyncMode.alone);
    });

    testWidgets('on a relay that asks for none: straight to the ways in', (
      tester,
    ) async {
      await _app(tester, paid: false);
      await _familySyncFromSettings(tester);
      expect(find.byType(SubscriptionScreen), findsNothing);
      expect(find.byKey(const Key('family-start')), findsOneWidget);
      expectNoRelayAddress(tester);
    });

    testWidgets('back from the plans leaves Family sync, the phone alone', (
      tester,
    ) async {
      final (state, _, _) = await _app(tester);
      await _familySyncFromSettings(tester);
      Navigator.of(tester.element(find.byType(SubscriptionScreen))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(SubscriptionScreen), findsNothing);
      expect(find.byType(FamilySyncScreen), findsNothing);
      expect(state.syncMode, SyncMode.alone);
    });

    testWidgets('a plan bought before the space pays for it once it is '
        'started, and the store transaction is finished then', (tester) async {
      final (state, relay, store) = await _app(tester);
      await _familySyncFromSettings(tester);
      await tester.tap(_offers);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(state.subscription.message, SubscriptionMessage.needsFamily);
      expect(find.text(l10n.subscriptionMessageNeedsFamily), findsOneWidget);
      expect(state.subscription.holding, isTrue);
      expect(store.completed, isEmpty);
      expect(relay.calls, isNot(contains('entitlement')));
      await _continue(tester);
      await tester.tap(find.byKey(const Key('family-start')));
      await tester.pumpAndSettle();
      await writeCodeDown(tester);
      await tester.pumpAndSettle();
      expect(find.byType(WhoAreYouScreen), findsOneWidget);
      expect(relay.calls, contains('entitlement'));
      expect(state.subscription.holding, isFalse);
      expect(store.completed, hasLength(1));
      expect(state.subscription.entitlement?.paid, isTrue);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    });

    testWidgets('Settings of a family name no relay address', (tester) async {
      final (state, _, _) = await _app(tester, paid: false);
      await _familySyncFromSettings(tester);
      await tester.tap(find.byKey(const Key('family-start')));
      await tester.pumpAndSettle();
      await writeCodeDown(tester);
      await tester.enterText(find.byKey(const Key('who-new-name')), 'Robin');
      await tester.tap(find.byKey(const Key('who-add')));
      await tester.pumpAndSettle();
      expect(state.syncMode, SyncMode.relay);
      expect(find.byKey(const Key('family-sync')), findsOneWidget);
      expect(find.byKey(const Key('family-relay-address')), findsNothing);
      expectNoRelayAddress(tester);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    });
  });

  group('every state of the screen of the subscription shows something to '
      'do', () {
    testWidgets('no round of the sync yet: the plans', (tester) async {
      await pumpSubscription(tester, const SubscriptionScreen());
      expect(_offers, findsOneWidget);
    });

    testWidgets('the relay asks for a subscription once the screen is open: '
        'the plans are read and shown', (tester) async {
      final state = await pumpSubscription(
        tester,
        const SubscriptionScreen(),
        seen: Entitlement.notRequired,
      );
      expect(find.byKey(const Key('subscription-not-asked')), findsOneWidget);
      await state.subscription.note(_none);
      await tester.pumpAndSettle();
      expect(_offers, findsOneWidget);
    });

    testWidgets('the store lists no plan: a message and Try again, which '
        'shows the plans once the store gives them', (tester) async {
      final store = FakeStore();
      final listed = store.listed;
      store.listed = const [];
      await pumpSubscription(
        tester,
        const SubscriptionScreen(),
        seen: _none,
        billing: store,
      );
      expect(find.byKey(const Key('subscription-no-offers')), findsOneWidget);
      expect(_retry, findsOneWidget);
      // Restoring and the legal links stay.
      expect(find.byKey(const Key('subscription-restore')), findsOneWidget);
      store.listed = listed;
      await tester.tap(_retry);
      await tester.pumpAndSettle();
      expect(_offers, findsOneWidget);
      expect(_retry, findsNothing);
    });

    testWidgets('the store is out of reach: a message and Try again', (
      tester,
    ) async {
      await pumpSubscription(
        tester,
        const SubscriptionScreen(),
        seen: _none,
        billing: FakeStore()..isAvailable = false,
      );
      expect(
        find.byKey(const Key('subscription-store-unavailable')),
        findsOneWidget,
      );
      expect(_retry, findsOneWidget);
    });

    testWidgets('a build with no store says so; before the space, Continue '
        'stays', (tester) async {
      await pumpSubscription(
        tester,
        SubscriptionScreen(onContinue: () {}),
        noStore: true,
      );
      expect(find.byKey(const Key('subscription-no-store')), findsOneWidget);
      expect(find.textContaining('relay'), findsNothing);
      expect(find.byKey(const Key('subscription-continue')), findsOneWidget);
    });

    testWidgets('while the store answers, the screen says it reads the '
        'plans', (tester) async {
      final store = _SlowStore();
      await pumpSubscription(
        tester,
        const SubscriptionScreen(),
        seen: _none,
        billing: store,
      );
      expect(find.byKey(const Key('subscription-loading')), findsOneWidget);
      store.answer.complete();
      await tester.pumpAndSettle();
      expect(_offers, findsOneWidget);
    });

    testWidgets('before the space: the plans, restoring, the legal links and '
        'Continue, in the order of reading', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpSubscription(tester, SubscriptionScreen(onContinue: () {}));
      final order = [
        find.byKey(Key('buy-${FamilySyncProducts.appleMonthly}')),
        find.byKey(Key('buy-${FamilySyncProducts.appleYearly}')),
        find.byKey(const Key('subscription-renewal')),
        find.byKey(const Key('subscription-privacy')),
        find.byKey(const Key('subscription-restore')),
        find.byKey(const Key('subscription-continue')),
      ];
      final tops = [for (final f in order) tester.getTopLeft(f).dy];
      for (var i = 1; i < tops.length; i++) {
        expect(tops[i], greaterThan(tops[i - 1]), reason: '$i');
      }
      expect(find.bySemanticsLabel(l10n.subscriptionContinue), findsOneWidget);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
    });
  });
}
