// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/core/clock.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/domain/file_reference.dart';
import 'package:housecairn_mobile/domain/photos.dart';
import 'package:housecairn_mobile/sync/mode.dart';
import 'package:housecairn_mobile/sync/operation.dart';
import 'package:housecairn_mobile/sync/server_address.dart';
import 'package:housecairn_mobile/sync/server_http.dart';
import 'package:housecairn_mobile/sync/server_sign_in.dart';
import 'package:housecairn_mobile/sync/server_transport.dart';
import 'package:housecairn_mobile/ui/state.dart';
import 'package:uuid/uuid.dart';

import 'support/app.dart' show readGuideFiles;
import 'support/fakes.dart' show jpegWithGps;
import 'support/fixture.dart';
import 'support/homes_server.dart';
import 'support/server_fake.dart' show MemoryStore;
import 'support/sync_fixture.dart';

/// The move alone → server of a phone with homes (docs/plan.md, lot 4c;
/// docs/adr/0010, "Moving from one way to another"): "keep this phone's
/// homes" creates them on the server under the phone's ids and sends every
/// row with its own id, a cut taken up with no duplicate; a refusal of the
/// server leaves the phone as it was; "keep the server's homes" removes the
/// phone's; the example home of the guide never leaves the phone.
void main() {
  final address = ServerAddress.parse('https://hc.example.com').$1!;
  const serverHome = '5b7e8a1c-2d3f-4a5b-9c6d-7e8f9a0b1c2d';

  late Repository repo;
  late MemoryStore store;
  late HomesServer server;
  late AppState state;

  setUp(() async {
    repo = await openRepository();
    addTearDown(repo.db.close);
    store = MemoryStore();
    server = HomesServer()..address = address;
    state = AppState(
      repo,
      store: store,
      serverHttp: (_) => server,
      loadGuide: () async => readGuideFiles(),
      syncDelay: const Duration(days: 1),
    );
    addTearDown(state.dispose);
    await repo.setSyncMode(SyncMode.alone);
  });

  /// The sign-in done: the access is in the secure store.
  Future<void> signedIn() => ServerCredential(
    access: 'hca_one',
    refresh: 'hcr_one',
    token: address.resolve('/o/token/'),
    revoke: address.resolve('/o/revoke_token/'),
  ).write(store);

  /// The rows of the phone in [homes], the home rows left out, as `(t, id)`.
  Future<Set<(String, String)>> phoneRows(Set<String> homes) async => {
    for (final row in (await repo.snapshot()).rows)
      if (row.type != 'homes.home' && homes.contains(row.home))
        (row.type, row.id),
  };

  /// The values of every row of [homes] on the phone, without what the sync
  /// itself moves (`updated_at`): equal when no data was lost or changed.
  Future<List<String>> valuesOf(Set<String> homes) async => [
    for (final line in await dumpOf(
      repo,
      tables: ['homes', ...homeTables],
      where: (table, row) {
        final id = table == 'homes' ? row['id'] : row['home_id'];
        return id is Uint8List && homes.contains(Uuid.unparse(id));
      },
    ))
      line.replaceAll(RegExp(r' updated_at=\d+'), ''),
  ];

  group('keep this phone\'s homes', () {
    test('two homes: created under the phone\'s ids, every row on the server '
        'with its own id, parents first, their files too; nothing changes '
        'on the phone', () async {
      final two = await TwoHomes.create(repo);
      final photo = await repo.addPhoto(
        two.main,
        processPhoto(jpegWithGps(width: 320, orientation: 1)),
        roomId: (await repo.rooms(two.main)).first.id,
      );
      final file = FileReference.parse(
        (await repo.photo(photo))!.image,
        rowId: photo,
      )!.file;
      final homes = {two.main, two.second};
      final rows = await phoneRows(homes);
      final before = await valuesOf(homes);
      await state.refresh();
      await signedIn();

      await state.sendHomesToServer(address);

      expect(server.created.keys.toSet(), homes);
      expect(server.created.values, everyElement(1));
      expect(server.rejected, isEmpty, reason: 'every reference known');
      for (final home in homes) {
        expect(server.rowsOf(home), {
          for (final r in rows)
            if (server.rows[home]!.containsKey(r)) r,
        });
      }
      expect(
        {for (final h in homes) ...server.rowsOf(h)},
        rows,
        reason: 'every row of the phone, under its id, once',
      );
      expect(server.files.keys, contains(file));
      expect(await repo.outgoing(), isEmpty);
      expect(await repo.refusedChanges(), isEmpty);
      expect(await repo.storedSyncMode(), SyncMode.server);
      expect(await repo.serverAddress(), address.display);
      expect(state.serverSync.failed, isFalse);
      expect(state.serverSync.unreachable, isFalse);
      expect(await valuesOf(homes), before, reason: 'no data lost');
      expect((await repo.fileQueue()).toSend, 0);
    });

    test('a send cut in the middle is taken up by the next sync with no '
        'duplicate; the state of the sync says it', () async {
      final two = await TwoHomes.create(repo);
      final homes = {two.main, two.second};
      final rows = await phoneRows(homes);
      await state.refresh();
      await signedIn();
      // The first push is applied, its answer never comes.
      server.cutAfter = 0;

      await state.sendHomesToServer(address);

      expect(state.serverSync.unreachable, isTrue);
      expect(await repo.storedSyncMode(), SyncMode.server);
      expect(await repo.outgoing(), isNotEmpty, reason: 'what is left waits');

      await state.syncWithServer(throwing: true);

      expect(server.created.values, everyElement(1));
      expect(server.rejected, isEmpty);
      expect({for (final h in homes) ...server.rowsOf(h)}, rows);
      final pushedIds = [for (final op in server.pushed) op['id']];
      expect(
        pushedIds.length,
        greaterThan(rows.length),
        reason: 'the push cut was sent again',
      );
      expect(await repo.outgoing(), isEmpty);
      expect(state.serverSync.unreachable, isFalse);
    });

    test('a cut between two creations leaves the phone as it was; sent '
        'again, the first home is the same, not a second one', () async {
      final two = await TwoHomes.create(repo);
      await state.refresh();
      await signedIn();
      final before = await dumpOf(repo);
      final waiting = await repo.outgoing();
      server
        ..cutKind = 'create'
        ..cutAfter = 0;

      await expectLater(
        state.sendHomesToServer(address),
        throwsA(isA<ServerHttpException>()),
      );

      expect(server.homes, hasLength(1));
      expect(await repo.storedSyncMode(), SyncMode.alone);
      expect(await repo.serverAddress(), isNull);
      expect(await dumpOf(repo), before);
      expect(
        [for (final o in await repo.outgoing()) o.seq],
        [for (final o in waiting) o.seq],
      );

      await state.sendHomesToServer(address);

      expect(server.homes.keys.toSet(), {two.main, two.second});
      expect(server.created.values, everyElement(1));
      expect(server.rejected, isEmpty);
    });

    for (final (status, code) in [
      (403, 'cannot_create_homes'),
      (409, 'id_taken'),
      (400, 'malformed'),
    ]) {
      test('refused by the server ($status $code): the phone is as it was, '
          'and the error names it', () async {
        await TwoHomes.create(repo);
        await state.refresh();
        await signedIn();
        final before = await dumpOf(repo);
        final waiting = [for (final o in await repo.outgoing()) o.seq];
        server.refuseCreate = (status, code);

        await expectLater(
          state.sendHomesToServer(address),
          throwsA(isA<HomeRefused>().having((e) => e.code, 'code', code)),
        );

        expect(await repo.storedSyncMode(), SyncMode.alone);
        expect(await repo.serverAddress(), isNull);
        expect(await repo.serverState.readServerState(), isNull);
        expect(await dumpOf(repo), before);
        expect([for (final o in await repo.outgoing()) o.seq], waiting);
        expect(server.pushed, isEmpty);
      });
    }

    test('an archived home stays archived on the server and on the phone, '
        'though the server creates it active', () async {
      final two = await TwoHomes.create(repo);
      await repo.archiveHome(two.second);
      final at = (await repo.home(two.second))!.archivedAt!;
      await state.refresh();
      await signedIn();

      await state.sendHomesToServer(address);

      expect((await repo.home(two.second))!.archivedAt, at);
      final row = server.rows[two.second]![('homes.home', two.second)]!;
      expect(row['archived_at']![0], isNotNull);
      expect(await repo.serverRearchive(), isEmpty);
      expect(await repo.outgoing(), isEmpty);
    });

    test('with homes on both sides, the server\'s come to the phone too, and '
        'none of the phone\'s is removed', () async {
      final two = await TwoHomes.create(repo);
      server.addHome(serverHome, 'Server house');
      await state.refresh();
      await signedIn();

      await state.sendHomesToServer(address);

      expect(server.created.keys.toSet(), {two.main, two.second});
      expect((await repo.homes()).map((h) => h.name).toSet(), {
        'Main home',
        'Second home',
        'Server house',
      });
      expect(server.rejected, isEmpty);
    });
  });

  group('back on a server the phone left', () {
    /// The phone on the server with its home Server house and the room of
    /// it, then alone again, the home kept: the room's id.
    Future<String> leftServer() async {
      server.addHome(serverHome, 'Server house');
      await signedIn();
      await state.startServer(address);
      expect((await repo.homes()).map((h) => h.id), [serverHome]);
      expect(await state.leaveServer(), isEmpty);
      expect(await repo.storedSyncMode(), SyncMode.alone);
      return serverHome.replaceRange(0, 8, 'aaaaaaaa');
    }

    test(
      'a home of the phone the access lists already is not created '
      'again: renamed on the web since, the server would refuse it',
      () async {
        await leftServer();
        // The same id with other fields is `409 id_taken`, as the web answers.
        server.homes[serverHome]!['name'] = 'Renamed on the web';
        server.webEdit(serverHome, 'homes.home', serverHome, {
          'name': 'Renamed on the web',
        });
        await state.refresh();
        await signedIn();

        await state.sendHomesToServer(address);

        expect(server.creations, isEmpty);
        expect(await repo.storedSyncMode(), SyncMode.server);
        expect(state.serverSync.failed, isFalse);
        expect((await repo.home(serverHome))!.name, 'Renamed on the web');
      },
    );

    test('a field changed on the web since is not written over by the older '
        'value of the phone; the change of the phone goes', () async {
      final room = await leftServer();
      // On the web, an hour after the phone left; on the phone, later
      // still, another field of the same row.
      server.webEdit(serverHome, 'rooms.room', room, {'name': 'Hall'});
      (repo.clock as FixedClock).advance(const Duration(hours: 2));
      await repo.updateRoom(
        room,
        const RoomInput(name: 'Server room', notes: 'Damp'),
      );
      await state.refresh();
      await signedIn();

      await state.sendHomesToServer(address);

      final row = server.rows[serverHome]![('rooms.room', room)]!;
      expect(row['name']![0], 'Hall', reason: 'the web wrote it last');
      expect(row['notes']![0], 'Damp');
      final mine = (await repo.room(room))!;
      expect(mine.name, 'Hall');
      expect(mine.notes, 'Damp');
      expect(await repo.outgoing(), isEmpty);
      expect(server.rejected, isEmpty);
    });
  });

  group('a home made on the phone on a server', () {
    test('created on the server under the phone\'s id before its rows go, '
        'once; the example home of the guide stays on the phone', () async {
      server.addHome(serverHome, 'Server house');
      await signedIn();
      await state.startServer(address);
      final example = await repo.createExampleHome(readGuideFiles().guide);
      final flat = await repo.createHome(
        name: 'Flat',
        currency: 'CHF',
        hemisphere: 'south',
      );
      final room = await repo.createRoom(flat, name: 'Kitchen');
      await repo.createItem(flat, roomId: room, name: 'Oven');

      await state.syncWithServer(throwing: true);

      expect(server.creations, [
        {'id': flat, 'name': 'Flat', 'currency': 'CHF', 'hemisphere': 'south'},
      ]);
      final create = server.log.indexOf('POST /api/v1/sync/homes/');
      final push = server.log.indexOf('POST /api/v1/sync/homes/$flat/push');
      expect(push, greaterThan(create));
      expect(server.rowsOf(flat), await phoneRows({flat}));
      expect(server.rejected, isEmpty);
      expect(await repo.outgoing(), isEmpty);
      expect(server.log.where((l) => l.contains(example)), isEmpty);

      await repo.updateRoom(room, const RoomInput(name: 'Big kitchen'));
      await state.syncWithServer(throwing: true);

      expect(server.creations, hasLength(1), reason: 'listed now');
      expect(
        server.rows[flat]![('rooms.room', room)]!['name']![0],
        'Big kitchen',
      );
    });

    test('refused (403 cannot_create_homes): said on the line of the sync, '
        'its changes wait on the phone, the other homes sync; allowed, the '
        'next sync sends it', () async {
      server.addHome(serverHome, 'Server house');
      await signedIn();
      await state.startServer(address);
      final flat = await repo.createHome(name: 'Flat');
      await repo.createRoom(flat, name: 'Kitchen');
      final attic = await repo.createRoom(serverHome, name: 'Attic');
      Future<List<int>> waitingOf(String home) async => [
        for (final o in await repo.outgoing())
          if (o.operation[Op.home] == home) o.seq,
      ];
      final waiting = await waitingOf(flat);
      server.refuseCreate = (403, 'cannot_create_homes');

      await state.syncWithServer(throwing: true);

      expect(
        [
          for (final h in state.serverSync.homesRefused)
            (h.home, h.name, h.code),
        ],
        [(flat, 'Flat', 'cannot_create_homes')],
      );
      expect([
        for (final op in server.pushed)
          if (op['h'] == flat) op,
      ], isEmpty);
      expect(await waitingOf(flat), waiting, reason: 'nothing lost');
      expect(await repo.refusedChanges(), isEmpty);
      expect(server.rowsOf(serverHome), contains(('rooms.room', attic)));
      expect(await waitingOf(serverHome), isEmpty);

      server.refuseCreate = null;
      await state.syncWithServer(throwing: true);

      expect(state.serverSync.homesRefused, isEmpty);
      expect(server.homes.keys, contains(flat));
      expect(server.rowsOf(flat), await phoneRows({flat}));
      expect(server.rejected, isEmpty);
      expect(await repo.outgoing(), isEmpty);
    });
  });

  group('keep the server\'s homes', () {
    test('the phone\'s homes go, the server\'s come; the example home of the '
        'guide stays on the phone', () async {
      await TwoHomes.create(repo);
      final example = await repo.createExampleHome(readGuideFiles().guide);
      server.addHome(serverHome, 'Server house');
      await state.refresh();
      await signedIn();

      await state.keepServerHomes(address);

      expect((await repo.homes()).map((h) => h.name), ['Server house']);
      expect((await repo.exampleHome())?.id, example);
      expect(server.creations, isEmpty);
      expect(server.pushed, isEmpty);
      expect(await repo.storedSyncMode(), SyncMode.server);
    });

    test('a server out of reach removes nothing', () async {
      await TwoHomes.create(repo);
      server.addHome(serverHome, 'Server house');
      await state.refresh();
      await signedIn();
      final before = await dumpOf(repo);
      server.offline = true;

      await expectLater(
        state.keepServerHomes(address),
        throwsA(isA<ServerHttpException>()),
      );

      expect(await dumpOf(repo), before);
      expect(await repo.storedSyncMode(), SyncMode.alone);
    });
  });

  test('the example home of the guide never leaves the phone: no creation, '
      'no row, no file of it', () async {
    final real = await repo.createHome(name: 'House');
    await repo.createRoom(real, name: 'Kitchen');
    final example = await repo.createExampleHome(readGuideFiles().guide);
    await repo.fillExample(readGuideFiles().guide, example, upTo: 3);
    await state.refresh();
    await signedIn();

    await state.sendHomesToServer(address);

    expect(server.created.keys, [real]);
    expect(server.homes.keys, isNot(contains(example)));
    expect([
      for (final op in server.pushed)
        if (op['h'] == example) op,
    ], isEmpty);
    expect(server.log.where((l) => l.contains(example)), isEmpty);
    expect((await repo.exampleHome())?.id, example);
    expect(await repo.isExampleHome(example), isTrue);
  });

  test('the queue of a home sent is one put per row, the home row left out, '
      'a row after the rows it names', () async {
    final home = await repo.createHome(name: 'House');
    final room = await repo.createRoom(home, name: 'Cellar');
    final item = await repo.createItem(home, roomId: room, name: 'Boiler');
    // The room edited after the item: all its fields now have a clock
    // newer than the item's, and it must still go first.
    await repo.updateRoom(room, const RoomInput(name: 'Basement'));
    await repo.queueHomesForServer({home});
    final out = [for (final o in await repo.outgoing()) o.operation];
    final ids = [for (final op in out) op[Op.id]];
    expect(ids, isNot(contains(home)));
    expect(ids.toSet().length, ids.length, reason: 'one put per row');
    expect(ids.indexOf(room), lessThan(ids.indexOf(item)));
    final kinds = {for (final op in out) op[Op.kind]};
    expect(kinds, {Op.put});
  });

  test('parents first, not only by creation: a task made with no item, then '
      'an item, then the task tied to it, reaches the server with no '
      'refusal', () async {
    final home = await repo.createHome(name: 'House');
    final room = await repo.createRoom(home, name: 'Cellar');
    final task = await repo.createTask(home, const TaskInput(title: 'Service'));
    final item = await repo.createItem(home, roomId: room, name: 'Boiler');
    await repo.updateTask(task, TaskInput(title: 'Service', itemId: item));
    await state.refresh();
    await signedIn();

    await state.sendHomesToServer(address);

    expect(server.rejected, isEmpty, reason: 'the item went before the task');
    expect(server.rows[home]![('tasks.task', task)]!['item_id']![0], item);
    expect(await repo.outgoing(), isEmpty);
    expect(await repo.refusedChanges(), isEmpty);
  });
}
