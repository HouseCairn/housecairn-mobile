// SPDX-License-Identifier: AGPL-3.0-only

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/ui/budget_parts.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/lot3b.dart';
import 'support/screens_2b.dart';

/// The tab Upkeep of Budget shows no Committed nor Used: committed is the sum
/// of the accepted quotes of a budget line of a project, so a task of the
/// upkeep has none, and its Used is its Paid. The projects keep the three
/// amounts. Only the rows change: no figure is worked out otherwise.
void main() {
  for (final MapEntry(key: locale, value: l) in labels.entries) {
    String t(String en, String fr) => locale == 'en' ? en : fr;
    final planned = t('Planned', 'Prévu');
    final committed = t('Committed', 'Engagé');
    final paid = t('Paid', 'Payé');
    final used = t('Used', 'Consommé');

    Future<void> start(WidgetTester tester) async {
      await onPhone(tester);
      late Lot3b data;
      final state = await pumpApp(
        tester,
        locale: locale,
        seed: (r) async => data = await Lot3b.seed(r),
      );
      await state.choose(data.main);
      await tester.pumpAndSettle();
    }

    Finder inFacts(String text) => find.descendant(
      of: find.byType(AmountFacts),
      matching: find.text(text),
      skipOffstage: false,
    );

    Future<void> showTotal(WidgetTester tester, String key) =>
        tester.scrollUntilVisible(
          find.byKey(Key(key)),
          200,
          scrollable: find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .last,
        );

    testWidgets('the upkeep shows no Committed nor Used, $locale', (
      tester,
    ) async {
      await start(tester);
      await budgetTab(tester, l, 3);
      await showTotal(tester, 'budget-tasks-total');
      expect(find.byType(AmountFacts), findsAtLeastNWidgets(2));
      expect(inFacts(planned), findsWidgets);
      expect(inFacts(paid), findsWidgets);
      expect(inFacts(committed), findsNothing);
      expect(inFacts(used), findsNothing);
    });

    testWidgets('the projects keep Committed and Used, $locale', (
      tester,
    ) async {
      await start(tester);
      await budgetTab(tester, l, 2);
      await showTotal(tester, 'budget-projects-total');
      for (final text in [planned, committed, paid, used]) {
        expect(inFacts(text), findsWidgets, reason: text);
      }
    });
  }
}
