// SPDX-License-Identifier: AGPL-3.0-only

// The assignment on the task screen (lot 5b2e, docs/spec.md "Members and
// assignment"): hidden without a family; with members, the row says who
// the task is assigned to, and a tap chooses another member or nobody.

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/l10n/app_localizations_en.dart';
import 'package:housecairn_mobile/sync/operation.dart';
import 'package:housecairn_mobile/sync/transport.dart';
import 'package:housecairn_mobile/ui/task_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/lot2b.dart';

const sam = '8f0c1d2e-3a4b-4c5d-9e6f-708192a3b4c5';
const robin = '1c2d3e4f-5a6b-4c7d-8e9f-a0b1c2d3e4f5';

SyncOperation member(String id, String name, String clock) => {
  Op.type: 'family.member',
  Op.id: id,
  Op.kind: Op.put,
  Op.clock: clock,
  Op.device: 'AQEBAQEBAQEBAQEBAQEBAQ==',
  Op.schema: 14,
  Op.fields: {'name': name},
};

void main() {
  final l = AppLocalizationsEn();

  Future<(Repository, String)> open(
    WidgetTester tester, {
    required bool family,
  }) async {
    await onPhone(tester, height: 1600);
    late String home;
    late String task;
    final state = await pumpApp(
      tester,
      seed: (r) async {
        home = await r.createHome(name: 'House');
        task = await r.createTask(home, const TaskInput(title: 'Gutters'));
        if (family) {
          await r.applyOperations([
            member(sam, 'Sam', '0193a1b2c3d40001'),
            member(robin, 'Robin', '0193a1b2c3d40002'),
          ]);
        }
      },
    );
    await openScreen(tester, TaskScreen(homeId: home, taskId: task));
    return (state.repository, task);
  }

  testWidgets('no family: no assignment on the task', (tester) async {
    await open(tester, family: false);
    expect(find.byKey(const Key('task-assignee')), findsNothing);
    expect(find.text(l.taskAssignedTo.toUpperCase()), findsNothing);
  });

  testWidgets('with members: nobody, then a member chosen, then nobody '
      'again, each time written on the task', (tester) async {
    final (repo, task) = await open(tester, family: true);
    final row = find.byKey(const Key('task-assignee'));
    expect(row, findsOneWidget);
    expect(
      find.descendant(of: row, matching: find.text(l.taskAssignedNobody)),
      findsOneWidget,
    );

    await tester.tap(row);
    await tester.pumpAndSettle();
    // Nobody first, then the members by name.
    expect(find.byKey(const Key('assignee-nobody')), findsOneWidget);
    expect(find.byKey(const Key('assignee-$robin')), findsOneWidget);
    await tester.tap(find.byKey(const Key('assignee-$sam')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: row, matching: find.text('Sam')),
      findsOneWidget,
    );
    expect((await repo.assigneeOf(task))?.id, sam);

    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('assignee-nobody')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: row, matching: find.text(l.taskAssignedNobody)),
      findsOneWidget,
    );
    expect(await repo.assigneeOf(task), isNull);
  });
}
