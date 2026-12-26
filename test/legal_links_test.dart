// SPDX-License-Identifier: AGPL-3.0-only

// Lot 8: the privacy policy and the terms of use. On the subscription screen
// they are under the offers, with the sentence on the automatic renewal,
// before the purchase (App Review Guideline 3.1.2); in About, in the first
// card. Both open the page of the site in the language of the app, in the
// browser of the system.

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/subscription/billing.dart';
import 'package:housecairn_mobile/sync/family/entitlement.dart';
import 'package:housecairn_mobile/ui/subscription_screen.dart';
import 'package:housecairn_mobile/version.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'support/app.dart';
import 'support/subscription_app.dart';

const _pages = {
  'en': (
    privacy: 'https://housecairn.app/privacy/',
    terms: 'https://housecairn.app/terms/',
    privacyLabel: 'Privacy policy',
    termsLabel: 'Terms of use',
    // The facts the stores ask for: automatic renewal, and how it stops.
    renewal:
        'Renews automatically each period unless you cancel it in the store',
    more: 'More',
  ),
  'fr': (
    privacy: 'https://housecairn.app/fr/privacy/',
    terms: 'https://housecairn.app/fr/terms/',
    privacyLabel: 'Politique de confidentialité',
    termsLabel: 'Conditions d’utilisation',
    renewal:
        'Renouvellement automatique à chaque période, sauf résiliation dans la '
        'boutique d’applications',
    more: 'Plus',
  ),
};

const _none = Entitlement(required: true, state: EntitlementState.none);

void main() {
  test('the addresses of the pages, by the language of the app', () {
    expect(
      legalAddress(LegalPage.privacy, 'en'),
      Uri.parse('https://housecairn.app/privacy/'),
    );
    expect(
      legalAddress(LegalPage.terms, 'fr'),
      Uri.parse('https://housecairn.app/fr/terms/'),
    );
    // A language the site does not publish gets the English page.
    expect(
      legalAddress(LegalPage.privacy, 'de'),
      Uri.parse('https://housecairn.app/privacy/'),
    );
  });

  for (final locale in ['en', 'fr']) {
    final w = _pages[locale]!;

    group('the screen of the purchase, $locale', () {
      testWidgets('the renewal and both links are under the offers, above '
          'restoring', (tester) async {
        await pumpSubscription(
          tester,
          const SubscriptionScreen(),
          locale: locale,
          seen: _none,
        );
        final privacy = find.byKey(const Key('subscription-privacy'));
        final terms = find.byKey(const Key('subscription-terms'));
        final renewal = find.byKey(const Key('subscription-renewal'));
        expect(privacy, findsOneWidget);
        expect(terms, findsOneWidget);
        expect(find.text(w.privacyLabel), findsOneWidget);
        expect(find.text(w.termsLabel), findsOneWidget);
        expect(find.textContaining(w.renewal), findsOneWidget);
        // Under the last offer, above the restoring: seen before buying.
        final lastBuy = tester.getRect(
          find.byKey(Key('buy-${FamilySyncProducts.appleYearly}')),
        );
        final restore = tester.getRect(
          find.byKey(const Key('subscription-restore')),
        );
        expect(tester.getRect(renewal).top, greaterThan(lastBuy.bottom));
        expect(tester.getRect(privacy).top, greaterThan(lastBuy.bottom));
        expect(tester.getRect(privacy).bottom, lessThan(restore.top));
        expect(tester.getRect(terms).bottom, lessThan(restore.top));
      });

      testWidgets('each link opens its page in the language of the app', (
        tester,
      ) async {
        final opened = <Uri>[];
        await pumpSubscription(
          tester,
          const SubscriptionScreen(),
          locale: locale,
          seen: _none,
          openUrl: (uri) async {
            opened.add(uri);
            return true;
          },
        );
        for (final (key, address) in [
          ('subscription-privacy', w.privacy),
          ('subscription-terms', w.terms),
        ]) {
          opened.clear();
          await tester.ensureVisible(find.byKey(Key(key)));
          await tester.tap(find.byKey(Key(key)));
          await tester.pump();
          expect(opened, [Uri.parse(address)], reason: key);
        }
      });

      testWidgets('paid: no renewal sentence, the links stay', (tester) async {
        await pumpSubscription(
          tester,
          const SubscriptionScreen(),
          locale: locale,
          seen: Entitlement(
            required: true,
            state: EntitlementState.active,
            expires: DateTime.utc(2027, 1, 10),
          ),
        );
        expect(find.byKey(const Key('subscription-renewal')), findsNothing);
        expect(find.byKey(const Key('subscription-privacy')), findsOneWidget);
        expect(find.byKey(const Key('subscription-terms')), findsOneWidget);
      });

      testWidgets('a build with no store and a relay that asks for nothing '
          'keep the links', (tester) async {
        await pumpSubscription(
          tester,
          const SubscriptionScreen(),
          locale: locale,
          noStore: true,
          seen: _none,
        );
        expect(find.byKey(const Key('subscription-privacy')), findsOneWidget);
        expect(find.byKey(const Key('subscription-renewal')), findsNothing);
      });

      testWidgets('a link the phone cannot open says so', (tester) async {
        await pumpSubscription(
          tester,
          const SubscriptionScreen(),
          locale: locale,
          seen: _none,
          openUrl: (_) async => false,
        );
        await tester.ensureVisible(find.byKey(const Key('subscription-terms')));
        await tester.tap(find.byKey(const Key('subscription-terms')));
        await tester.pumpAndSettle();
        expect(find.byType(SnackBar), findsOneWidget);
      });
    });

    group('About, $locale', () {
      setUp(() {
        PackageInfo.setMockInitialValues(
          appName: 'Housecairn',
          packageName: 'app.example',
          version: '0.7.0',
          buildNumber: '1',
          buildSignature: '',
        );
      });

      testWidgets('both links are in the first card and open the page in '
          'the language of the app', (tester) async {
        final opened = <Uri>[];
        await onPhone(tester, width: 390, height: 844);
        await pumpApp(
          tester,
          locale: locale,
          openUrl: (uri) async {
            opened.add(uri);
            return true;
          },
        );
        await tester.tap(destination(w.more));
        await tester.pumpAndSettle();
        // By its row: the ⓘ of Settings draw the same icon.
        await scrollMoreTo(tester, find.byKey(const Key('more-about')));
        await tester.tap(find.byKey(const Key('more-about')));
        await tester.pumpAndSettle();
        final card = find.byKey(const Key('about-card'));
        for (final (key, address) in [
          ('about-privacy', w.privacy),
          ('about-terms', w.terms),
        ]) {
          final link = find.descendant(
            of: card,
            matching: find.byKey(Key(key)),
          );
          expect(link, findsOneWidget, reason: key);
          opened.clear();
          await tester.ensureVisible(link);
          await tester.pumpAndSettle();
          await tester.tap(link);
          await tester.pumpAndSettle();
          expect(opened, [Uri.parse(address)], reason: key);
        }
      });
    });
  }
}
