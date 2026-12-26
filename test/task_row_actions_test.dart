// SPDX-License-Identifier: AGPL-3.0-only

// Postpone and Skip, which a row of To do no longer shows as a menu button
// (docs/adr/0023), stay within reach and are found: as two buttons on the
// page of the task, one tap from the row; on a long press of the row, which
// opens a dialog that names them; and, for a screen reader, as actions of
// the row, announced with it.

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/design/widgets.dart';
import 'package:housecairn_mobile/ui/task_screen.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'screens_2b_test.dart' show reveal;
import 'support/app.dart';
import 'support/arb.dart';
import 'support/fakes.dart';
import 'support/lot3c.dart';
import 'support/screens_2b.dart';

void main() {
  setUpAll(initializeDateFormatting);

  for (final locale in labels.keys) {
    final m = arbMessages(locale);

    /// To do of the main home of the fixture, and the row of [title].
    Future<(Repository, String, String, Finder)> start(
      WidgetTester tester,
      String title,
    ) async {
      await onPhone(tester);
      late Lot3c data;
      final state = await pumpApp(
        tester,
        locale: locale,
        seed: (r) async => data = await Lot3c.seed(r),
        notifier: FakeNotifier(),
      );
      await state.choose(data.main);
      await tester.pumpAndSettle();
      final entry = (await state.repository.todayEntries(homeId: data.main))
          .firstWhere((e) => e.task.title == title);
      final row = find.byKey(Key('today-${entry.occurrence.id}'));
      await reveal(tester, row);
      return (state.repository, entry.occurrence.id, entry.task.id, row);
    }

    testWidgets('the row opens the task, which has Postpone and Skip as '
        'buttons side by side, $locale', (tester) async {
      final (_, _, taskId, row) = await start(tester, 'Main smoke alarm');
      await tester.tap(
        find.descendant(of: row, matching: find.text('Main smoke alarm')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TaskScreen), findsOneWidget);
      expect(tester.widget<TaskScreen>(find.byType(TaskScreen)).taskId, taskId);
      final postpone = find.byKey(const Key('task-postpone'));
      final skip = find.byKey(const Key('task-skip'));
      expect(
        find.descendant(
          of: postpone,
          matching: find.text(m['actionPostpone']!),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: skip, matching: find.text(m['actionSkip']!)),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(postpone).dy,
        tester.getTopLeft(skip).dy,
        reason: 'side by side, as high as each other',
      );
      expect(
        tester.getSize(postpone).height,
        tester.getSize(skip).height,
        reason: 'as high as each other',
      );
    });

    testWidgets('a long press on the row offers Postpone and Skip, and '
        'Skip closes it, $locale', (tester) async {
      final (repository, occurrence, _, row) = await start(
        tester,
        'Main smoke alarm',
      );
      await tester.longPress(row);
      await tester.pumpAndSettle();
      expect(find.byType(SimpleDialog), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SimpleDialog),
          matching: find.text('Main smoke alarm'),
        ),
        findsOneWidget,
        reason: 'the dialog names the task',
      );
      expect(find.text(m['actionPostpone']!), findsOneWidget);
      await tester.tap(find.text(m['actionSkip']!));
      await tester.pumpAndSettle();
      expect((await repository.occurrence(occurrence))!.status, 'skipped');
    });

    testWidgets('Postpone from a long press asks the date and moves the '
        'task, $locale', (tester) async {
      final (repository, occurrence, _, row) = await start(
        tester,
        'Main smoke alarm',
      );
      await tester.longPress(row);
      await tester.pumpAndSettle();
      await tester.tap(find.text(m['actionPostpone']!));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      final moved = (await repository.occurrence(occurrence))!;
      expect(moved.status, 'postponed');
      expect(moved.dueOn, repository.today().addDays(1).iso);
    });

    testWidgets('a screen reader has Postpone and Skip as actions of the '
        'row, and they work, $locale', (tester) async {
      final semantics = tester.ensureSemantics();
      final (repository, occurrence, _, row) = await start(
        tester,
        'Main smoke alarm',
      );
      final node = tester.getSemantics(
        find
            .descendant(
              of: row,
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Semantics &&
                    (w.properties.customSemanticsActions?.isNotEmpty ?? false),
              ),
            )
            .first,
      );
      // The hint of the long press is an action without a label of its own.
      final actions = {
        for (final id
            in node.getSemanticsData().customSemanticsActionIds ?? <int>[])
          if (CustomSemanticsAction.getAction(id)!.label != null)
            CustomSemanticsAction.getAction(id)!.label: id,
      };
      expect(actions.keys, {m['actionPostpone'], m['actionSkip']});
      // And what the long press does is said after the row.
      final announced = tester.widget<Semantics>(
        find
            .descendant(
              of: row,
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Semantics &&
                    w.properties.hintOverrides?.onLongPressHint ==
                        m['taskRowLongPressHint'],
              ),
            )
            .first,
      );
      expect(announced.properties.hintOverrides?.onLongPressHint, isNotEmpty);
      // Done is announced as a button with its label, apart from the row.
      expect(tester.widget<HcDoneCircle>(doneOf(row)).label, m['actionDone']);
      // A screen reader runs the callback of the action it is given.
      final wired = tester.widget<Semantics>(
        find
            .descendant(
              of: row,
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Semantics &&
                    (w.properties.customSemanticsActions?.isNotEmpty ?? false),
              ),
            )
            .first,
      );
      wired.properties.customSemanticsActions!.entries
          .firstWhere((e) => e.key.label == m['actionSkip'])
          .value();
      // No frame follows an action of the semantics: pump until the write is
      // done.
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
      expect((await repository.occurrence(occurrence))!.status, 'skipped');
      semantics.dispose();
    });
  }
}
