// SPDX-License-Identifier: AGPL-3.0-only

// "Who are you?" (lot 5b2e, docs/plan.md lot 5): after a space is started,
// joined without a member, or recovered, this phone has no member; the
// person picks one of the family or adds one by first name, and what this
// phone then marks done names it (`completed_by_id`). A member already
// chosen is kept by a new start.

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/design/theme.dart';
import 'package:housecairn_mobile/l10n/app_localizations.dart';
import 'package:housecairn_mobile/sync/family/family_space.dart';
import 'package:housecairn_mobile/sync/operation.dart';
import 'package:housecairn_mobile/ui/family_screens.dart';
import 'package:material_ui/material_ui.dart';

import 'support/family_fixture.dart';
import 'support/memory_relay.dart';

FamilyContext contextOf(Member m, MemoryRelay relay) => FamilyContext(
  crypto: crypto,
  relay: relay,
  relayAddress: 'https://relay.example.com',
  repo: m.phone.repo,
  deviceId: m.id,
  keys: m.keys,
  now: now,
);

Widget app(Widget child, {String locale = 'en'}) => MaterialApp(
  theme: housecairnTheme(),
  locale: Locale(locale),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  home: child,
);

const sam = '8f0c1d2e-3a4b-4c5d-9e6f-708192a3b4c5';

/// A `family.member` row another phone sent.
Future<void> memberArrives(Repository repo, String id, String name) =>
    repo.applyOperations([
      {
        Op.type: 'family.member',
        Op.id: id,
        Op.kind: Op.put,
        Op.clock: '0193a1b2c3d40001',
        Op.device: 'AQEBAQEBAQEBAQEBAQEBAQ==',
        Op.schema: 14,
        Op.fields: {'name': name},
      },
    ]);

/// A task due today, marked done on [repo]: the id its occurrence names in
/// `completed_by_id`.
Future<String?> doneBy(Repository repo) async {
  final home = await repo.createHome(name: 'Main home');
  final task = await repo.createTask(
    home,
    TaskInput(title: 'Filter', dueOn: repo.today()),
  );
  final first = (await repo.openOccurrencesOf(task)).single.id;
  await repo.complete(first);
  return (await repo.occurrence(first))!.completedById;
}

void main() {
  late MemoryRelay relay;
  late Member a;
  late Member b;

  setUp(() async {
    relay = MemoryRelay(crypto);
    a = await Member.open(1);
    b = await Member.open(2);
    addTearDown(a.phone.repo.db.close);
    addTearDown(b.phone.repo.db.close);
  });

  /// Shows "Who are you?" on [repo] and returns the member chosen.
  Future<String?> whoAreYou(
    WidgetTester tester,
    Repository repo,
    Future<void> Function() act,
  ) async {
    String? chosen;
    await tester.pumpWidget(
      app(WhoAreYouScreen(repo: repo, onChosen: (id) => chosen = id)),
    );
    await tester.pumpAndSettle();
    await act();
    await tester.pumpAndSettle();
    return chosen;
  }

  test('addMember writes a family.member row with no home, sent as a change '
      'of this phone; an empty or too long name is refused', () async {
    final repo = a.phone.repo;
    final before = (await repo.outgoing()).length;
    final id = await repo.addMember('  Robin ');
    expect([for (final m in await repo.members()) m.name], ['Robin']);
    final sent = (await repo.outgoing()).skip(before).single.operation;
    expect(sent[Op.type], 'family.member');
    expect(sent[Op.id], id);
    expect(sent.containsKey(Op.home), isFalse);
    expect(sent[Op.fields], {'name': 'Robin'});
    expect(
      () => repo.addMember('   '),
      throwsA(
        isA<Refused>().having((e) => e.reason, 'reason', Refusal.titleRequired),
      ),
    );
    expect(
      () => repo.addMember('x' * 61),
      throwsA(
        isA<Refused>().having((e) => e.reason, 'reason', Refusal.tooLong),
      ),
    );
  });

  testWidgets('start: no member yet, the person adds one by first name, and '
      'what this phone marks done names it', (tester) async {
    final family = contextOf(a, relay);
    await family.start();
    expect(await family.needsOwnMember(), isTrue);
    final l10n = await AppLocalizations.delegate.load(const Locale('en'));

    final chosen = await whoAreYou(tester, a.phone.repo, () async {
      // Empty: refused with a clear error, nothing chosen.
      await tester.tap(find.byKey(const Key('who-add')));
      await tester.pumpAndSettle();
      expect(find.text(l10n.whoAreYouNameRequired), findsOneWidget);
      await tester.enterText(find.byKey(const Key('who-new-name')), 'Robin');
      await tester.tap(find.byKey(const Key('who-add')));
    });
    final own = await a.phone.repo.ownMember();
    expect(own, isNotNull);
    expect(chosen, own);
    expect(await family.needsOwnMember(), isFalse);
    expect(await doneBy(a.phone.repo), own);
  });

  test('a new start keeps the member this phone already chose', () async {
    final family = contextOf(a, relay);
    final id = await a.phone.repo.addMember('Robin');
    await a.phone.repo.setOwnMember(id);
    await family.start();
    expect(await a.phone.repo.ownMember(), id);
  });

  testWidgets('join without a member in the add record: none kept, the '
      'person picks an existing member', (tester) async {
    final (device, _) = await contextOf(a, relay).start();
    a.attach(device);
    final (joining, request) = await claim(relay, a, b);
    await a.family.admit(request, typed: request.code);
    final joined = await joining.join(now: now);
    final family = contextOf(b, relay);
    await family.keepOwnMember(joined);
    expect(await b.phone.repo.ownMember(), isNull);
    expect(await family.needsOwnMember(), isTrue);

    await memberArrives(b.phone.repo, sam, 'Sam');
    final chosen = await whoAreYou(
      tester,
      b.phone.repo,
      () => tester.tap(find.byKey(const Key('who-member-$sam'))),
    );
    expect(chosen, sam);
    expect(await b.phone.repo.ownMember(), sam);
    expect(await doneBy(b.phone.repo), sam);
  });

  testWidgets('recover: the recovered phone has no member, then the person '
      'picks one', (tester) async {
    final (_, code) = await contextOf(a, relay).start();
    final c = await Member.open(3);
    addTearDown(c.phone.repo.db.close);
    final family = contextOf(c, relay);
    final recovered = await FamilyDevice.recover(
      crypto,
      relay,
      code,
      id: c.id,
      keys: c.keys,
      now: now,
    );
    await family.keepOwnMember(recovered);
    expect(await c.phone.repo.ownMember(), isNull);

    await memberArrives(c.phone.repo, sam, 'Sam');
    await whoAreYou(
      tester,
      c.phone.repo,
      () => tester.tap(find.byKey(const Key('who-member-$sam'))),
    );
    expect(await c.phone.repo.ownMember(), sam);
    expect(await doneBy(c.phone.repo), sam);
  });

  test('the same first name on two phones makes two distinct members', () async {
    final first = await a.phone.repo.addMember('Robin');
    final second = await a.phone.repo.addMember('Robin');
    expect(second, isNot(first));
    expect([for (final m in await a.phone.repo.members()) m.name], [
      'Robin',
      'Robin',
    ]);
  });

  testWidgets('the screen lists the existing members before the field for a '
      'new first name', (tester) async {
    await memberArrives(a.phone.repo, sam, 'Sam');
    await tester.pumpWidget(
      app(WhoAreYouScreen(repo: a.phone.repo, onChosen: (_) {})),
    );
    await tester.pumpAndSettle();
    final row = tester.getTopLeft(find.byKey(const Key('who-member-$sam')));
    final field = tester.getTopLeft(find.byKey(const Key('who-new-name')));
    expect(row.dy, lessThan(field.dy));
    expect(find.text('Sam'), findsOneWidget);
  });
}
