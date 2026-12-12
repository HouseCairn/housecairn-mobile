// SPDX-License-Identifier: AGPL-3.0-only

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/domain/recurrence.dart' as recurrence;
import 'package:housecairn_mobile/l10n/app_localizations.dart';
import 'package:housecairn_mobile/ui/project_screens.dart';
import 'package:housecairn_mobile/ui/task_form_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/lot2b.dart';
import 'support/lot3b.dart';
import 'support/screens_2b.dart';

/// The rules of the budget open on demand (docs/writing.md, principle 3):
/// each ⓘ opens its own sheet. An empty tab says what to do and has the
/// button that does it (principle 6).
void main() {
  for (final MapEntry(key: locale, value: l) in labels.entries) {
    final l10n = lookupAppLocalizations(Locale(locale));

    Finder scrollable() => find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .last;

    /// Brings [finder] to the middle of the screen, clear of the bars.
    Future<void> show(WidgetTester tester, Finder finder) async {
      if (finder.evaluate().isEmpty) {
        await tester.scrollUntilVisible(finder, 200, scrollable: scrollable());
      }
      await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
      await tester.pumpAndSettle();
    }

    /// Taps the ⓘ of [key] and reads its sheet, then closes it.
    Future<String> sheetOf(WidgetTester tester, String key) async {
      final rule = find.byKey(Key(key));
      await show(tester, rule);
      final button = find.descendant(
        of: rule,
        matching: find.byType(IconButton),
      );
      await tester.tap(button.evaluate().isEmpty ? rule : button);
      await tester.pumpAndSettle();
      final text = tester
          .widget<Text>(find.byKey(const Key('info-sheet-text')))
          .data!;
      await tester.tap(find.byKey(const Key('info-sheet-close')));
      await tester.pumpAndSettle();
      return text;
    }

    /// Opens [tab] of Budget, from wherever the list was scrolled to.
    Future<void> tab(WidgetTester tester, int tab) async {
      final tabs = find.byKey(const Key('budget-tabs'));
      // Back to the top of the list, where the tabs are.
      for (var i = 0; i < 10 && tabs.hitTestable().evaluate().isEmpty; i++) {
        await tester.dragFrom(const Offset(180, 300), const Offset(0, 600));
        await tester.pumpAndSettle();
      }
      await budgetTab(tester, l, tab);
    }

    testWidgets('each rule of the budget opens its sheet, $locale', (
      tester,
    ) async {
      await onPhone(tester);
      late Lot3b data;
      final state = await pumpApp(
        tester,
        locale: locale,
        seed: (r) async {
          data = await Lot3b.seed(r);
          // A task that repeats, so that the upkeep has a cost a year.
          final yearly = await r.createTask(
            data.main,
            TaskInput(
              title: 'Sweep the chimney',
              dueOn: r.today(),
              repeatMode: recurrence.fixed,
              repeatUnit: recurrence.yearUnit,
            ),
          );
          await r.setTaskBudgets(yearly, material: '', labour: '90');
        },
      );
      await state.choose(data.main);
      await tester.pumpAndSettle();
      final year = state.repository.today().year;

      await tab(tester, 0);
      await show(tester, find.byKey(const Key('envelope-details')));
      await tester.tap(find.byKey(const Key('envelope-details')));
      await tester.pumpAndSettle();
      expect(await sheetOf(tester, 'rule-spent'), l10n.spentInfo);
      expect(await sheetOf(tester, 'rule-nature'), l10n.natureInfo);
      expect(await sheetOf(tester, 'rule-rolling'), l10n.rollingInfo);

      await tab(tester, 1);
      expect(await sheetOf(tester, 'rule-rooms'), l10n.roomsInfo(year));
      await tab(tester, 2);
      expect(await sheetOf(tester, 'rule-projects'), l10n.projectsInfo);
      await tab(tester, 3);
      expect(await sheetOf(tester, 'rule-upkeep'), l10n.upkeepInfo(year));
      expect(await sheetOf(tester, 'rule-cost-a-year'), l10n.costAYearInfo);

      await openScreen(
        tester,
        ProjectScreen(homeId: data.main, projectId: data.project),
      );
      expect(await sheetOf(tester, 'rule-committed'), l10n.committedInfo);
    });

    Future<void> close(WidgetTester tester) async {
      Navigator.of(tester.element(find.byType(Form).last)).pop();
      await tester.pumpAndSettle();
    }

    testWidgets('an empty tab has the button that fills it, $locale', (
      tester,
    ) async {
      await onPhone(tester);
      await pumpApp(tester, locale: locale);

      await budgetTab(tester, l, 1);
      expect(find.text(l10n.roomsBudgetEmpty), findsOneWidget);
      await tester.tap(find.byKey(const Key('budget-rooms-add-task')));
      await tester.pumpAndSettle();
      expect(find.byType(TaskFormScreen), findsOneWidget);
      await close(tester);

      await budgetTab(tester, l, 2);
      expect(find.text(l10n.projectsEmptyShort), findsOneWidget);
      await tester.tap(find.byKey(const Key('budget-projects-add')));
      await tester.pumpAndSettle();
      expect(find.byType(ProjectFormScreen), findsOneWidget);
      await close(tester);

      await budgetTab(tester, l, 3);
      expect(find.text(l10n.upkeepEmpty), findsOneWidget);
      await tester.tap(find.byKey(const Key('budget-upkeep-add-task')));
      await tester.pumpAndSettle();
      expect(find.byType(TaskFormScreen), findsOneWidget);
    });
  }
}
