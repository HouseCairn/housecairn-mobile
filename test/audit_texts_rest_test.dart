// SPDX-License-Identifier: AGPL-3.0-only

// What the audit of the texts left for the phone, and the follow-up of the
// web pull request that says where a postponed task went: Postpone says
// where the task went and takes it back, a home that is only viewed says so
// on every screen, the Done message is the web's, and nothing moves for a
// person who asked for no animation.

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart' hide testWidgets;
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/design/page.dart';
import 'package:housecairn_mobile/sync/server_transport.dart';
import 'package:housecairn_mobile/ui/state.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'screens_2b_test.dart' show reveal;
import 'support/app.dart';
import 'support/arb.dart';
import 'support/fakes.dart';
import 'support/lot3c.dart';
import 'support/platform_override.dart';
import 'support/screens_2b.dart';

void main() {
  setUpAll(initializeDateFormatting);

  for (final locale in labels.keys) {
    final m = arbMessages(locale);

    Future<(AppState, Lot3c)> start(WidgetTester tester) async {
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
      return (state, data);
    }

    testWidgets('the Done message is the one of the web, $locale', (
      tester,
    ) async {
      final (state, data) = await start(tester);
      final entry = (await state.repository.todayEntries(homeId: data.main))
          .firstWhere((e) => e.task.title == 'Main smoke alarm');
      final row = find.byKey(Key('today-${entry.occurrence.id}'));
      await reveal(tester, row);
      await tester.tap(
        find.descendant(
          of: row,
          matching: find.bySemanticsLabel(m['actionDone']!),
        ),
      );
      await tester.pumpAndSettle();
      final bar = find.byType(SnackBar);
      expect(bar, findsOneWidget);
      // `Done: %(title)s` / `Fait : %(title)s`, and Undo / Annuler.
      expect(
        find.descendant(
          of: bar,
          matching: find.text(
            locale == 'en'
                ? 'Done: Main smoke alarm'
                : 'Fait : Main smoke alarm',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: bar, matching: find.text(m['undo']!)),
        findsOneWidget,
      );
    });

    testWidgets('Postpone says where the task went and Undo puts it back, '
        '$locale', (tester) async {
      final (state, data) = await start(tester);
      final repository = state.repository;
      final entry = (await repository.todayEntries(homeId: data.main))
          .firstWhere((e) => e.task.title == 'Main smoke alarm');
      final before = entry.occurrence;
      final row = find.byKey(Key('today-${entry.occurrence.id}'));
      await reveal(tester, row);
      await tester.tap(
        find.descendant(of: row, matching: find.text('Main smoke alarm')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('task-postpone')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      final today = repository.today();
      var open = (await repository.openOccurrencesOf(entry.task.id))
          .firstWhere((o) => o.id == before.id);
      expect(open.status, 'postponed');
      expect(open.dueOn, today.addDays(1).iso);

      // `Postponed to %(date)s: %(title)s` / `Reportée au %(date)s : %(title)s`
      final bar = find.byType(SnackBar);
      expect(bar, findsOneWidget);
      final texts = tester
          .widgetList<Text>(
            find.descendant(of: bar, matching: find.byType(Text)),
          )
          .map((t) => t.data)
          .whereType<String>()
          .toList();
      final said = texts.firstWhere((t) => t.contains('Main smoke alarm'));
      expect(
        said,
        locale == 'en'
            ? startsWith('Postponed to ')
            : startsWith('Reportée au '),
      );
      expect(
        said,
        endsWith(locale == 'en' ? ': Main smoke alarm' : ' : Main smoke alarm'),
      );

      await tester.tap(
        find.descendant(of: bar, matching: find.text(m['undo']!)),
      );
      await tester.pumpAndSettle();
      open = (await repository.openOccurrencesOf(entry.task.id))
          .firstWhere((o) => o.id == before.id);
      expect(open.status, before.status);
      expect(open.dueOn, before.dueOn);
      expect(open.postponedFrom, before.postponedFrom);
    });

    testWidgets('a postponement moved again since is not taken back, '
        '$locale', (tester) async {
      final (state, data) = await start(tester);
      final repository = state.repository;
      final entry = (await repository.todayEntries(homeId: data.main))
          .firstWhere((e) => e.task.title == 'Main smoke alarm');
      final today = repository.today();
      final first = await repository.postpone(
        entry.occurrence.id,
        today.addDays(2),
      );
      await repository.postpone(entry.occurrence.id, today.addDays(4));
      await expectLater(
        repository.unpostpone(entry.occurrence.id, first),
        throwsA(
          isA<Refused>().having((r) => r.reason, 'reason', Refusal.nextChanged),
        ),
      );
    });

    testWidgets('a home that is only viewed says so, a home that is '
        'changed does not, $locale', (tester) async {
      final (state, data) = await start(tester);
      expect(find.byKey(const Key('view-only-banner')), findsNothing);
      await state.repository.serverState.writeServerState(
        ServerSyncState(
          homes: [
            ServerHome(
              id: data.main,
              name: 'Main home',
              role: 'read_only',
              members: const [],
            ),
          ],
        ).encode(),
      );
      await state.refresh();
      await tester.pumpAndSettle();
      final banner = find.byKey(const Key('view-only-banner'));
      expect(banner, findsOneWidget);
      expect(
        find.descendant(of: banner, matching: find.text(m['viewOnlyBanner']!)),
        findsOneWidget,
      );
      expect(
        m['viewOnlyBanner'],
        locale == 'en'
            ? 'View only: you can see this home, not change it.'
            : 'Consultation : vous voyez ce logement sans pouvoir le modifier.',
      );
      expect(
        m['errReadOnlyHome'],
        locale == 'en'
            ? 'You can view this home but not change it. Ask a manager of '
                  'the home.'
            : 'Vous pouvez consulter ce logement, pas le modifier. Demandez '
                  'à un gestionnaire.',
      );
    });
  }

  testWidgets('the title of a page does not fade when animations are off', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    for (final off in [false, true]) {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: off),
          child: MaterialApp(
            home: HcScaffold(
              title: 'Title',
              body: ListView(
                children: [for (var i = 0; i < 40; i++) Text('line $i')],
              ),
            ),
          ),
        ),
      );
      final fade = tester.widget<AnimatedOpacity>(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byType(AnimatedOpacity),
        ),
      );
      expect(fade.duration, off ? Duration.zero : kThemeAnimationDuration);
    }
  });
}
