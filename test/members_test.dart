// SPDX-License-Identifier: AGPL-3.0-only

// Members and assignment (lot 5b2b, docs/spec.md "Members and
// assignment"): the members of the family come from `family.member` rows
// another phone sent; a task is assigned to one of them, the assignment is
// one synced field (`assignee_id`, schema 14).

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/sync/operation.dart';
import 'package:housecairn_mobile/sync/transport.dart';

import 'support/fixture.dart';

const sam = '8f0c1d2e-3a4b-4c5d-9e6f-708192a3b4c5';
const alex = '1c2d3e4f-5a6b-4c7d-8e9f-a0b1c2d3e4f5';
const device = 'AQEBAQEBAQEBAQEBAQEBAQ==';

SyncOperation member(String id, Map<String, Object?> fields, String clock) => {
  Op.type: 'family.member',
  Op.id: id,
  Op.kind: Op.put,
  Op.clock: clock,
  Op.device: device,
  Op.schema: 14,
  Op.fields: fields,
};

void main() {
  late Repository r;

  setUp(() async {
    r = await openRepository();
    addTearDown(r.db.close);
  });

  test('no family: no member, a task is assigned to nobody', () async {
    final home = await r.createHome(name: 'Main home');
    final task = await r.createTask(home, const TaskInput(title: 'Gutters'));
    expect(await r.members(), isEmpty);
    expect(await r.assigneeOf(task), isNull);
    expect(
      () => r.assignTask(task, sam),
      throwsA(isA<Refused>()),
      reason: 'not a member',
    );
  });

  test('members by name, a deleted one left out; a task assigned and '
      'unassigned, each time one operation with assignee_id', () async {
    await r.applyOperations([
      member(sam, {'name': 'Sam', 'colour': 'sage'}, '0193a1b2c3d40001'),
      member(alex, {'name': 'alex'}, '0193a1b2c3d40002'),
      member('0a0b0c0d-0e0f-4a1b-8c2d-3e4f5a6b7c8d', {
        'name': 'Gone',
        'deleted_at': '0193a1b2c3d40003',
      }, '0193a1b2c3d40003'),
    ]);
    expect([for (final m in await r.members()) m.name], ['alex', 'Sam']);
    expect((await r.members()).last.colour, 'sage');

    final home = await r.createHome(name: 'Main home');
    final task = await r.createTask(home, const TaskInput(title: 'Gutters'));
    final before = (await r.outgoing()).length;
    await r.assignTask(task, sam);
    expect((await r.assigneeOf(task))?.name, 'Sam');
    final sent = (await r.outgoing()).skip(before).toList();
    expect(sent, hasLength(1));
    expect(sent.single.operation[Op.type], 'tasks.task');
    expect((sent.single.operation[Op.fields]! as Map)['assignee_id'], sam);

    await r.assignTask(task, null);
    expect(await r.assigneeOf(task), isNull);
    expect(
      ((await r.outgoing()).last.operation[Op.fields]! as Map)['assignee_id'],
      isNull,
    );
  });

  test('an assignee another phone sent lands in its column; a member removed '
      'later reads as nobody', () async {
    final home = await r.createHome(name: 'Main home');
    final task = await r.createTask(home, const TaskInput(title: 'Gutters'));
    await r.applyOperations([
      member(sam, {'name': 'Sam'}, '0193a1b2c3d40001'),
      {
        Op.type: 'tasks.task',
        Op.home: home,
        Op.id: task,
        Op.kind: Op.put,
        Op.clock: '0fff000000000001',
        Op.device: device,
        Op.schema: 14,
        Op.fields: {'assignee_id': sam},
      },
    ]);
    expect((await r.assigneeOf(task))?.id, sam);
    await r.applyOperations([
      member(sam, {'deleted_at': '0193a1b2c3d40009'}, '0193a1b2c3d40009'),
    ]);
    expect(await r.assigneeOf(task), isNull);
  });
}
