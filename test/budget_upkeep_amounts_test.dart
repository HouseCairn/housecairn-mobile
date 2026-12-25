// SPDX-License-Identifier: AGPL-3.0-only

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/design/values.dart';
import 'package:housecairn_mobile/domain/budget.dart' as budget;
import 'package:housecairn_mobile/ui/budget_parts.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/arb.dart';
import 'support/lot3b.dart';
import 'support/screens_2b.dart';

/// The tab Upkeep of Budget shows no Committed: committed is the sum
/// of the accepted quotes of a budget line of a project, so a task of the
/// upkeep has none. The projects keep Committed. Only the rows change, and the
/// gauge of the upkeep says paid; no figure is worked out otherwise.
void main() {
  for (final MapEntry(key: locale, value: l) in labels.entries) {
    String t(String en, String fr) => locale == 'en' ? en : fr;
    final planned = t('Planned', 'Prévu');
    final committed = t('Committed', 'Engagé');
    final paid = t('Paid', 'Payé');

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

    testWidgets('the upkeep shows no Committed, $locale', (tester) async {
      await start(tester);
      await budgetTab(tester, l, 3);
      await showTotal(tester, 'budget-tasks-total');
      expect(find.byType(AmountFacts), findsAtLeastNWidgets(2));
      expect(inFacts(planned), findsWidgets);
      expect(inFacts(paid), findsWidgets);
      expect(inFacts(committed), findsNothing);
    });

    testWidgets('the projects keep Committed, with no Used row, $locale', (
      tester,
    ) async {
      await start(tester);
      await budgetTab(tester, l, 2);
      await showTotal(tester, 'budget-projects-total');
      for (final text in [planned, committed, paid]) {
        expect(inFacts(text), findsWidgets, reason: text);
      }
    });

    /// The gauges of the rows on screen, each with the amounts of its row.
    List<(HcProgress, budget.Amounts)> gauges(WidgetTester tester) => [
      for (final facts in tester.widgetList<AmountFacts>(
        find.byType(AmountFacts, skipOffstage: false),
      ))
        for (final gauge in tester.widgetList<HcProgress>(
          find.descendant(
            of: find.byWidget(facts, skipOffstage: false),
            matching: find.byKey(const Key('amount-gauge')),
            skipOffstage: false,
          ),
        ))
          (gauge, facts.amounts),
    ];

    final usedWords = RegExp(r'\b(used|consommé)\b', caseSensitive: false);

    testWidgets('the gauge of the upkeep says paid, worked out as before, '
        '$locale', (tester) async {
      await start(tester);
      await budgetTab(tester, l, 3);
      await showTotal(tester, 'budget-tasks-total');
      final shown = gauges(tester);
      expect(shown, isNotEmpty);
      for (final (gauge, amounts) in shown) {
        expect(
          gauge.text,
          t('${gauge.percent} % paid', '${gauge.percent} % payé'),
        );
        expect(gauge.label, paid);
        // The same share as the projects' gauge: engaged against planned.
        expect(gauge.percent, budget.usedPercent(amounts));
      }
      expect(find.textContaining(usedWords, skipOffstage: false), findsNothing);
      // Its ⓘ sheet does not speak of used either.
      expect(arbMessages(locale)['upkeepInfo'], isNot(matches(usedWords)));
    });

    testWidgets('the gauge of the projects says committed, $locale', (
      tester,
    ) async {
      await start(tester);
      await budgetTab(tester, l, 2);
      await showTotal(tester, 'budget-projects-total');
      final shown = gauges(tester);
      expect(shown, isNotEmpty);
      for (final (gauge, amounts) in shown) {
        expect(
          gauge.text,
          t('${gauge.percent} % committed', '${gauge.percent} % engagé'),
        );
        expect(gauge.label, committed);
        expect(gauge.percent, budget.usedPercent(amounts));
      }
    });
  }
}
