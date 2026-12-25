// SPDX-License-Identifier: AGPL-3.0-only

// Lot 7: the screens of the subscription to Family sync, in English and
// French: the offers as the store gives them (never a price of the app's
// own), the purchase and the restoring, the states of the space, the banner
// of a read-only space with the days left, the row of Settings, the build
// with no store, and the accessibility guidelines.

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/subscription/billing.dart';
import 'package:housecairn_mobile/subscription/subscription.dart'
    show SubscriptionMessage;
import 'package:housecairn_mobile/sync/family/entitlement.dart';
import 'package:housecairn_mobile/sync/family/relay_transport.dart';
import 'package:housecairn_mobile/sync/family/space_relay.dart'
    show RelayRefused;
import 'package:housecairn_mobile/version.dart' show supportUri;
import 'package:housecairn_mobile/sync/mode.dart';
import 'package:housecairn_mobile/ui/subscription_screen.dart';
import 'package:housecairn_mobile/l10n/app_localizations_en.dart';
import 'package:housecairn_mobile/l10n/app_localizations_fr.dart';
import 'package:housecairn_mobile/ui/family_screens.dart' show familyProblem;
import 'package:housecairn_mobile/ui/family_setup.dart'
    show FamilySettingsRows, familySyncText;
import 'package:housecairn_mobile/ui/state.dart' show FamilySyncStatus;
import 'package:housecairn_mobile/design/tokens.dart' show HcColors;
import 'package:material_ui/material_ui.dart';

import 'support/family_fixture.dart' show crypto;
import 'support/fake_store.dart';
import 'support/memory_relay.dart';
import 'support/subscription_app.dart';

final _now = DateTime.utc(2026, 12, 10, 12);

Entitlement _readOnly(int daysLeft, {EntitlementState? state}) => Entitlement(
  required: true,
  state: state ?? EntitlementState.expired,
  expires: _now.subtract(const Duration(days: 30 - 7)),
  deleteAfter: _now.add(Duration(days: daysLeft)),
);

final _paid = Entitlement(
  required: true,
  state: EntitlementState.active,
  expires: DateTime.utc(2027, 1, 10),
);

const _words = {
  'en': (
    monthly: '0,99 € per month',
    yearly: '9,99 € per year',
    trial: 'Includes a free trial of 14 days.',
    subscribe: 'Subscribe',
    restore: 'Restore purchases',
    none: 'Not subscribed: read only.',
    ended: 'Subscription ended: read only.',
    banner: 'Read only: subscription ended.',
    seven: 'Household space deleted in 7 days.',
    one: 'Household space deleted in 1 day.',
    keep: 'Your phones keep their data',
    noStore: 'No in-app purchase in this version.',
    notAsked: 'No subscription is needed here.',
    conflict:
        'This purchase could not be activated. Tap Restore, or contact us.',
    waiting:
        'Thank you! Your subscription will be active within a few minutes.',
    manage: 'Manage the subscription in the store',
    nothing: 'No purchase to restore on this store account.',
    title: 'Subscription',
    service: 'Household sync',
  ),
  'fr': (
    monthly: '0,99 € par mois',
    yearly: '9,99 € par an',
    trial: 'Comprend un essai gratuit de 14 jours.',
    subscribe: 'S’abonner',
    restore: 'Restaurer les achats',
    none: 'Non abonné : lecture seule.',
    ended: 'Abonnement terminé : lecture seule.',
    banner: 'Lecture seule : abonnement terminé.',
    seven: 'Espace du foyer supprimé dans 7 jours.',
    one: 'Espace du foyer supprimé dans 1 jour.',
    keep: 'Vos téléphones gardent leurs données',
    noStore: 'Pas d’achat dans cette version.',
    notAsked: 'Aucun abonnement n’est nécessaire ici.',
    conflict: 'Cet achat n’a pas pu être activé. Touchez Restaurer, ou contactez-nous.',
    waiting: 'Merci ! Votre abonnement sera actif d’ici quelques minutes.',
    manage: 'Gérer l’abonnement dans la boutique d’applications',
    nothing:
        'Aucun achat à restaurer sur ce compte de la boutique d’applications.',
    title: 'Abonnement',
    service: 'La synchronisation du foyer',
  ),
};

void main() {
  for (final locale in ['en', 'fr']) {
    final w = _words[locale]!;

    group('the screen of the subscription, $locale', () {
      testWidgets('a space never paid for: the offers as the store gives '
          'them, with the price, the period and the free trial', (
        tester,
      ) async {
        await pumpSubscription(
          tester,
          const SubscriptionScreen(),
          locale: locale,
          seen: const Entitlement(required: true, state: EntitlementState.none),
        );
        expect(find.text(w.title), findsOneWidget);
        // The screen names the service it sells (App Review Guideline
        // 3.1.2): the intro opens on its name.
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is Text && (widget.data ?? '').startsWith(w.service),
          ),
          findsOneWidget,
        );
        expect(find.textContaining(w.none), findsOneWidget);
        expect(find.text(w.monthly), findsOneWidget);
        expect(find.text(w.yearly), findsOneWidget);
        expect(find.text(w.trial), findsNWidgets(2));
        expect(find.text(w.subscribe), findsNWidgets(2));
        expect(find.text(w.restore), findsOneWidget);
      });

      testWidgets('no trial line for an offer the store gives none for', (
        tester,
      ) async {
        final store = FakeStore()
          ..listed = [
            const SubscriptionOffer(
              id: 'm',
              store: StoreKind.apple,
              period: StorePeriod(1, PeriodUnit.month),
              price: '1,23 €',
              handle: 'm',
            ),
          ];
        await pumpSubscription(
          tester,
          const SubscriptionScreen(),
          locale: locale,
          billing: store,
          seen: const Entitlement(required: true, state: EntitlementState.none),
        );
        expect(
          find.text(locale == 'en' ? '1,23 € per month' : '1,23 € par mois'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('offer-trial-m')), findsNothing);
      });

      testWidgets('buying: the store is asked, the relay takes it, the state '
          'and a thank-you are shown', (tester) async {
        final store = FakeStore();
        final state = await pumpSubscription(
          tester,
          const SubscriptionScreen(),
          locale: locale,
          billing: store,
          seen: const Entitlement(required: true, state: EntitlementState.none),
        );
        // The relay of the test answers a purchase with the state active.
        await tester.tap(
          find.byKey(Key('buy-${FamilySyncProducts.appleMonthly}')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(store.calls, contains('buy:${FamilySyncProducts.appleMonthly}'));
        // No family space on the relay of the test: the purchase waits.
        expect(state.subscription.message, isNotNull);
      });

      testWidgets('a purchase the relay did not activate yet: a simple '
          'thank-you in the normal colour, no offer, then sent again by '
          'itself and activated', (tester) async {
        final relay = MemoryRelay(crypto)
          ..entitlementAnswers.addAll([
            const RelayRefused('unavailable'),
            EntitlementAnswer(
              state: EntitlementState.active,
              expires: DateTime.utc(2027, 1, 10),
            ),
          ]);
        final store = FakeStore();
        final state = await pumpSubscription(
          tester,
          const SubscriptionScreen(),
          locale: locale,
          billing: store,
          relay: relay,
          seen: const Entitlement(required: true, state: EntitlementState.none),
        );
        final buy = find.byKey(Key('buy-${FamilySyncProducts.appleMonthly}'));
        await tester.tap(buy);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump();
        expect(state.subscription.message, SubscriptionMessage.offline);
        final message = find.byKey(const Key('subscription-message'));
        expect(tester.widget<Text>(message).data, w.waiting);
        expect(tester.widget<Text>(message).style?.color, HcColors.text);
        // Only restoring and the store's page: no offer, no renewal line.
        expect(buy, findsNothing);
        expect(find.text(w.subscribe), findsNothing);
        expect(find.byKey(const Key('subscription-renewal')), findsNothing);
        expect(find.text(w.restore), findsOneWidget);
        expect(find.text(w.manage), findsOneWidget);
        expect(find.byKey(const Key('subscription-contact')), findsNothing);
        expect(store.completed, isEmpty);
        // The clock runs out: sent again without a tap, activated.
        await tester.pump(const Duration(seconds: 30));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pumpAndSettle();
        expect(relay.calls.where((c) => c == 'entitlement'), hasLength(2));
        expect(store.completed, hasLength(1));
        expect(state.subscription.entitlement?.paid, isTrue);
        expect(state.subscription.unsettled, isFalse);
        expect(find.byKey(const Key('subscription-state')), findsOneWidget);
        expect(buy, findsNothing);
      });

      for (final (name, code, proof) in [
        ('400', 'bad_request', 'bad'),
        ('409', 'conflict', 'other'),
      ]) {
        testWidgets('a purchase refused ($name): said in simple words in red, '
            'a link to write to us, no offer, Restore stays', (tester) async {
          final relay = MemoryRelay(crypto)
            ..entitlementAnswers.add(RelayRefused(code));
          final store = FakeStore()..onBuy = (_) => [FakeStore.apple(proof)];
          final opened = <Uri>[];
          final state = await pumpSubscription(
            tester,
            const SubscriptionScreen(),
            locale: locale,
            billing: store,
            relay: relay,
            openUrl: (address) async {
              opened.add(address);
              return true;
            },
            seen: const Entitlement(
              required: true,
              state: EntitlementState.none,
            ),
          );
          final buy = find.byKey(Key('buy-${FamilySyncProducts.appleMonthly}'));
          await tester.tap(buy);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          await tester.pump();
          final message = find.byKey(const Key('subscription-message'));
          expect(tester.widget<Text>(message).data, w.conflict);
          expect(tester.widget<Text>(message).style?.color, HcColors.danger);
          expect(buy, findsNothing);
          expect(find.text(w.restore), findsOneWidget);
          expect(find.text(w.manage), findsOneWidget);
          expect(state.subscription.activating, isFalse);
          // Nothing is sent again by the clock.
          await tester.pump(const Duration(minutes: 10));
          expect(relay.calls.where((c) => c == 'entitlement'), hasLength(1));
          // The link writes a short e-mail: no purchase, no identifier.
          final contact = find.byKey(const Key('subscription-contact'));
          await tester.ensureVisible(contact);
          await tester.tap(contact);
          await tester.pump();
          expect(opened, [supportUri]);
          expect(supportUri.scheme, 'mailto');
          expect(supportUri.queryParameters.keys, ['subject']);
        });
      }

      testWidgets('restoring with nothing to restore says so', (tester) async {
        await pumpSubscription(
          tester,
          const SubscriptionScreen(),
          locale: locale,
          seen: const Entitlement(required: true, state: EntitlementState.none),
        );
        await tester.ensureVisible(
          find.byKey(const Key('subscription-restore')),
        );
        await tester.tap(find.byKey(const Key('subscription-restore')));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();
        expect(find.textContaining(w.nothing), findsOneWidget);
      });

      testWidgets('paid: the state and the date, no offer to buy', (
        tester,
      ) async {
        await pumpSubscription(
          tester,
          const SubscriptionScreen(),
          locale: locale,
          seen: _paid,
        );
        expect(find.byKey(const Key('subscription-state')), findsOneWidget);
        expect(find.text(w.subscribe), findsNothing);
        // Restoring and managing stay.
        expect(find.text(w.restore), findsOneWidget);
      });

      testWidgets('read only, ended: says it, says the days left and that '
          'the data of the phones stays', (tester) async {
        await pumpSubscription(
          tester,
          const SubscriptionScreen(),
          locale: locale,
          seen: _readOnly(30),
          now: _now,
        );
        expect(find.textContaining(w.ended), findsOneWidget);
        expect(find.textContaining(w.keep, findRichText: true), findsOneWidget);
        expect(
          find.textContaining(locale == 'en' ? 'in 30 days' : 'dans 30 jours'),
          findsOneWidget,
        );
      });

      testWidgets('the page of the store opens from the link', (tester) async {
        final opened = <Uri>[];
        await pumpSubscription(
          tester,
          const SubscriptionScreen(),
          locale: locale,
          seen: _paid,
          openUrl: (uri) async {
            opened.add(uri);
            return true;
          },
        );
        await tester.ensureVisible(
          find.text(
            locale == 'en'
                ? 'Manage the subscription in the store'
                : 'Gérer l’abonnement dans la boutique d’applications',
          ),
        );
        await tester.tap(
          find.text(
            locale == 'en'
                ? 'Manage the subscription in the store'
                : 'Gérer l’abonnement dans la boutique d’applications',
          ),
        );
        await tester.pump();
        expect(opened, [Uri.parse('https://example.com/manage')]);
      });

      testWidgets('a build with no store (foss): the state, and a word on '
          'how the family syncs there; nothing to buy', (tester) async {
        await pumpSubscription(
          tester,
          const SubscriptionScreen(),
          locale: locale,
          noStore: true,
          seen: _readOnly(30),
          now: _now,
        );
        expect(find.byKey(const Key('subscription-no-store')), findsOneWidget);
        expect(find.textContaining(w.noStore), findsOneWidget);
        expect(find.text(w.subscribe), findsNothing);
        expect(find.text(w.restore), findsNothing);
      });

      testWidgets('a relay that asks for no subscription: nothing to buy', (
        tester,
      ) async {
        await pumpSubscription(
          tester,
          const SubscriptionScreen(),
          locale: locale,
          seen: Entitlement.notRequired,
        );
        expect(find.text(w.notAsked), findsOneWidget);
        expect(find.text(w.subscribe), findsNothing);
      });
    });

    group('the banner of a read-only space, $locale', () {
      Future<void> pumpBanner(
        WidgetTester tester,
        Entitlement? seen, {
        bool noStore = false,
      }) => pumpSubscription(
        tester,
        const SizedBox.shrink(),
        locale: locale,
        seen: seen,
        now: _now,
        noStore: noStore,
        around: (_) => const Scaffold(
          body: SizedBox.expand(),
          bottomNavigationBar: SubscriptionBanner(),
        ),
      );

      testWidgets('ended, thirty days left: read only, the days, the data '
          'of the phones stays', (tester) async {
        await pumpBanner(tester, _readOnly(30));
        expect(find.byKey(const Key('subscription-banner')), findsOneWidget);
        expect(find.textContaining(w.banner), findsOneWidget);
        expect(
          find.textContaining(locale == 'en' ? 'in 30 days' : 'dans 30 jours'),
          findsOneWidget,
        );
        expect(find.textContaining(w.keep), findsOneWidget);
      });

      testWidgets('never subscribed: its own words', (tester) async {
        await pumpBanner(
          tester,
          Entitlement(
            required: true,
            state: EntitlementState.none,
            deleteAfter: _now.add(const Duration(days: 30)),
          ),
        );
        expect(
          find.textContaining(
            locale == 'en'
                ? 'Read only: not subscribed.'
                : 'Lecture seule : non abonné.',
          ),
          findsOneWidget,
        );
      });

      testWidgets('seven days before the deletion', (tester) async {
        await pumpBanner(tester, _readOnly(7));
        expect(find.textContaining(w.seven), findsOneWidget);
      });

      testWidgets('one day before the deletion', (tester) async {
        await pumpBanner(tester, _readOnly(1));
        expect(find.textContaining(w.one), findsOneWidget);
      });

      testWidgets('paid, not asked, or not seen yet: no banner', (
        tester,
      ) async {
        for (final seen in [_paid, Entitlement.notRequired, null]) {
          await pumpBanner(tester, seen);
          expect(find.byKey(const Key('subscription-banner')), findsNothing);
        }
      });

      testWidgets('tapping it opens the subscription', (tester) async {
        await pumpBanner(tester, _readOnly(30));
        await tester.tap(find.byKey(const Key('subscription-banner')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('subscription-state')), findsOneWidget);
      });
    });

    group('the row of Settings, $locale', () {
      testWidgets('shown when the relay asks for a subscription, and opens '
          'the screen', (tester) async {
        await pumpSubscription(
          tester,
          const Scaffold(body: SingleChildScrollView(child: SubscriptionRow())),
          locale: locale,
          seen: _readOnly(30),
        );
        expect(find.byKey(const Key('subscription-row')), findsOneWidget);
        await tester.tap(find.byKey(const Key('subscription-row')));
        await tester.pumpAndSettle();
        expect(find.text(w.title), findsOneWidget);
      });

      testWidgets('hidden when the relay asks for nothing, or has not said', (
        tester,
      ) async {
        for (final seen in [Entitlement.notRequired, null]) {
          await pumpSubscription(
            tester,
            const Scaffold(body: SubscriptionRow()),
            locale: locale,
            seen: seen,
          );
          expect(find.byKey(const Key('subscription-row')), findsNothing);
        }
      });

      testWidgets('among the rows of the family in Settings', (tester) async {
        await pumpSubscription(
          tester,
          const Scaffold(
            body: SingleChildScrollView(child: FamilySettingsRows()),
          ),
          locale: locale,
          seen: _readOnly(30),
        );
        expect(find.byKey(const Key('subscription-row')), findsOneWidget);
      });
    });

    group('accessibility, $locale', () {
      for (final (name, seen, noStore) in <(String, Entitlement, bool)>[
        (
          'offers',
          const Entitlement(required: true, state: EntitlementState.none),
          false,
        ),
        ('paid', _paid, false),
        ('read only', _readOnly(7), false),
        ('no store', _readOnly(30), true),
      ]) {
        testWidgets('the screen, $name: targets and labels, text size 2', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          await pumpSubscription(
            tester,
            const SubscriptionScreen(),
            locale: locale,
            seen: seen,
            noStore: noStore,
            textScale: 2,
            now: _now,
          );
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          semantics.dispose();
        });
      }

      testWidgets('the banner: a button with its words, a target of 48', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await pumpSubscription(
          tester,
          const SizedBox.shrink(),
          locale: locale,
          seen: _readOnly(7),
          now: _now,
          around: (_) => const Scaffold(
            body: SizedBox.expand(),
            bottomNavigationBar: SubscriptionBanner(),
          ),
        );
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
      });
    });
  }

  group('the first-start choice', () {
    test(
      'Family sync is offered at the first start, as the two other ways',
      () {
        for (final way in SyncMode.values) {
          expect(wayAtFirstStart(way), isTrue, reason: way.name);
        }
      },
    );
  });

  test('402 is a typed refusal the sync keeps from the other errors', () {
    expect(const RelayPaymentRequired().code, 'payment_required');
  });

  test(
    'the line of the sync says the space is read only, in both languages',
    () {
      final status = FamilySyncStatus()..paymentRequired = true;
      expect(
        familySyncText(AppLocalizationsEn(), status),
        startsWith('Read only: not subscribed.'),
      );
      expect(
        familySyncText(AppLocalizationsFr(), status),
        startsWith('Lecture seule : non abonné.'),
      );
      // And a refusal of the relay's `402` reads the same where a family
      // screen shows a problem.
      expect(
        familyProblem(AppLocalizationsEn(), const RelayPaymentRequired()),
        familySyncText(AppLocalizationsEn(), status),
      );
    },
  );

  test('no word of the subscription screen names the relay or a code', () {
    final named = RegExp(
      r'relay|relais|\b(400|409|503)\b',
      caseSensitive: false,
    );
    for (final l10n in [AppLocalizationsEn(), AppLocalizationsFr()]) {
      for (final message in SubscriptionMessage.values) {
        expect(
          subscriptionMessageText(l10n, message),
          isNot(contains(named)),
          reason: '${l10n.localeName} ${message.name}',
        );
      }
      for (final text in [
        l10n.subscriptionNotAsked,
        l10n.subscriptionDeleteIn(7),
        l10n.subscriptionContact,
      ]) {
        expect(text, isNot(contains(named)), reason: text);
      }
    }
    // The two decisions, word for word.
    final en = AppLocalizationsEn();
    final fr = AppLocalizationsFr();
    expect(
      en.subscriptionMessageOffline,
      'Thank you! Your subscription will be active within a few minutes.',
    );
    expect(
      fr.subscriptionMessageOffline,
      'Merci ! Votre abonnement sera actif d’ici quelques minutes.',
    );
    for (final text in [
      en.subscriptionMessageRejected,
      en.subscriptionMessageConflict,
    ]) {
      expect(
        text,
        'This purchase could not be activated. Tap Restore, or contact us.',
      );
    }
    for (final text in [
      fr.subscriptionMessageRejected,
      fr.subscriptionMessageConflict,
    ]) {
      expect(
        text,
        'Cet achat n’a pas pu être activé. Touchez Restaurer, ou contactez-nous.',
      );
    }
  });
}
