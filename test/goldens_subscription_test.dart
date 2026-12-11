// SPDX-License-Identifier: AGPL-3.0-only

// Golden files of the subscription to Family sync (lot 7), at 360 px, at
// text size 1 and 2, in English and French: the offers with the price, the
// period and the free trial the store gives; the state of a paid space; a
// read-only space with its banner and the days before the deletion.
// Regenerate after a deliberate change:
//   flutter test --update-goldens test/goldens_subscription_test.dart
// and review every changed image in the pull request.

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/sync/family/entitlement.dart';
import 'package:housecairn_mobile/ui/subscription_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/goldens.dart';
import 'support/subscription_app.dart';

final _now = DateTime.utc(2026, 12, 10, 12);

void main() {
  setUpAll(() async {
    useTolerantGoldens();
    await loadAppFonts();
  });

  final scenes = <(String, Entitlement, double, double, bool)>[
    // name, what the relay said, height at text size 1 and 2, the banner
    (
      'offers',
      const Entitlement(required: true, state: EntitlementState.none),
      // Tall enough for the renewal, the legal links, restoring and the
      // store page under the offers (lot 8).
      1200,
      3200,
      false,
    ),
    (
      'active',
      Entitlement(
        required: true,
        state: EntitlementState.active,
        expires: DateTime.utc(2027, 1, 10),
      ),
      760,
      1500,
      false,
    ),
    (
      'readonly',
      Entitlement(
        required: true,
        state: EntitlementState.expired,
        expires: DateTime.utc(2026, 11, 17),
        deleteAfter: _now.add(const Duration(days: 7)),
      ),
      1100,
      2300,
      true,
    ),
  ];

  for (final locale in ['en', 'fr']) {
    for (final (name, seen, h1, h2, banner) in scenes) {
      for (final (scale, height) in [(1.0, h1), (2.0, h2)]) {
        final tag = 'x${scale.toInt()}';
        testWidgets('$name, $locale, $tag', (tester) async {
          await pumpSubscription(
            tester,
            const SubscriptionScreen(),
            locale: locale,
            textScale: scale,
            height: height,
            seen: seen,
            now: _now,
            around: banner
                ? (screen) => Scaffold(
                    body: screen,
                    bottomNavigationBar: const SubscriptionBanner(),
                  )
                : null,
          );
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile(
              'goldens/subscription_${name}_${locale}_$tag.png',
            ),
          );
        });
      }
    }
  }
}
