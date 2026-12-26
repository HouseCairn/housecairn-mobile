// SPDX-License-Identifier: AGPL-3.0-only

// The bar of To do, Home, "+", Stock and More, the sheet of the "+", the tiles
// of Home and the pages of a room and of a task in the order of the web
// (docs/adr/0022, web ADR 0104).

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoModalPopupRoute;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/design/page.dart';
import 'package:housecairn_mobile/design/widgets.dart' show HcSectionHeading;
import 'package:housecairn_mobile/ui/equipment_screen.dart' show EquipmentList;
import 'package:housecairn_mobile/ui/budget_screens.dart';
import 'package:housecairn_mobile/ui/item_screens.dart';
import 'package:housecairn_mobile/ui/project_screens.dart';
import 'package:housecairn_mobile/ui/report_screens.dart';
import 'package:housecairn_mobile/ui/stock_screens.dart';
import 'package:housecairn_mobile/ui/task_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'screens_2b_test.dart' show type;
import 'support/app.dart';
import 'support/sync_fixture.dart' show dumpOf;

/// The heading of a section, which draws its text in capitals.
Finder heading(String text) =>
    find.byWidgetPredicate((w) => w is HcSectionHeading && w.text == text);

const _words = {
  'en': (
    todo: 'To do',
    home: 'Home',
    add: 'Add',
    stock: 'Stock',
    more: 'More',
    entries: [
      ('task', 'A task', 'To do once or on a schedule'),
      ('report', 'A problem to report', 'Something is broken or leaking'),
      ('item', 'A piece of equipment', 'Boiler, ventilation, washing machine…'),
      ('project', 'A project', 'Several tasks and a budget'),
      (
        'article',
        'Something to restock',
        'Filter, batteries, bulbs… for the home',
      ),
    ],
    alsoHere: 'Also in this home',
    toDoHere: 'To do here',
    partOf: 'Part of the project',
    needs: 'What you need',
    soon: 'Soon',
    upToDate: 'Up to date',
    overdue: '1 overdue',
  ),
  'fr': (
    todo: 'À faire',
    home: 'Maison',
    add: 'Ajouter',
    stock: 'Stock',
    more: 'Plus',
    entries: [
      ('task', 'Une tâche', 'À faire une fois ou régulièrement'),
      ('report', 'Un problème à signaler', 'Quelque chose est cassé ou fuit'),
      ('item', 'Un équipement', 'Chaudière, VMC, lave-linge…'),
      ('project', 'Un projet', 'Plusieurs tâches et un budget'),
      (
        'article',
        'Un article à racheter',
        'Filtres, piles, ampoules… pour le logement',
      ),
    ],
    alsoHere: 'Dans ce logement aussi',
    toDoHere: 'À faire ici',
    partOf: 'Fait partie du projet',
    needs: 'Il faut',
    soon: 'Bientôt',
    upToDate: 'À jour',
    overdue: '1 en retard',
  ),
};

void main() {
  for (final MapEntry(key: locale, value: w) in _words.entries) {
    group('the sheet of the "+" ($locale)', () {
      testWidgets('lists the five entries of the web, in its order, with their '
          'line', (tester) async {
        await onPhone(tester);
        await pumpApp(tester, locale: locale);
        await tester.tap(destination(w.add));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('add-sheet')), findsOneWidget);
        expect(find.byKey(const Key('add-sheet-title')), findsOneWidget);
        final rows = [
          for (final (key, _, _) in w.entries)
            tester.getTopLeft(find.byKey(Key('add-entry-$key'))).dy,
        ];
        expect(rows, [...rows]..sort(), reason: 'the web\'s order');
        for (final (key, title, text) in w.entries) {
          final row = find.byKey(Key('add-entry-$key'));
          expect(
            find.descendant(of: row, matching: find.text(title)),
            findsOneWidget,
          );
          expect(
            find.descendant(of: row, matching: find.text(text)),
            findsOneWidget,
          );
        }
      });

      for (final (section, open) in [
        ('To do', (_Words x) => x.todo),
        ('Home', (_Words x) => x.home),
        ('Stock', (_Words x) => x.stock),
        ('More', (_Words x) => x.more),
      ]) {
        testWidgets('opens the form of each entry over $section, and Back '
            'returns there', (tester) async {
          await onPhone(tester, height: 900);
          await pumpApp(tester, locale: locale);
          await tester.tap(destination(open(w)));
          await tester.pumpAndSettle();
          final forms = {
            'task': find.byType(TaskScreen),
            'report': find.byType(ReportFormScreen),
            'item': find.byType(ItemFormScreen),
            'project': find.byType(ProjectFormScreen),
            'article': find.byType(ArticleFormScreen),
          };
          for (final (key, _, _) in w.entries) {
            await tester.tap(destination(w.add));
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(Key('add-entry-$key')));
            await tester.pumpAndSettle();
            expect(find.byKey(const Key('add-sheet')), findsNothing);
            expect(forms[key], findsOneWidget, reason: key);
            expect(tester.takeException(), isNull, reason: key);
            await back(tester);
            expect(forms[key], findsNothing, reason: key);
            expect(
              find.widgetWithText(HcLargeTitle, open(w)),
              findsOneWidget,
              reason: '$key: back on $section',
            );
          }
        });
      }

      testWidgets('closes with its button and changes nothing', (tester) async {
        await onPhone(tester);
        final state = await pumpApp(tester, locale: locale);
        final before = await dumpOf(state.repository);
        await tester.tap(destination(w.add));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('add-sheet-close')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('add-sheet')), findsNothing);
        expect(await dumpOf(state.repository), before);
      });
    });

    group('Home ($locale)', () {
      testWidgets('shows a tile per room with its state and its next task, '
          'and the rows to equipment, projects and budget', (tester) async {
        await onPhone(tester, height: 1400);
        late String late, soon, fine, none;
        final state = await pumpApp(
          tester,
          locale: locale,
          seed: (r) async {
            final home = await r.createHome(name: 'Cottage');
            late = await r.createRoom(home, name: 'Kitchen');
            soon = await r.createRoom(home, name: 'Hall', position: 1);
            fine = await r.createRoom(home, name: 'Cellar', position: 2);
            none = await r.createRoom(home, name: 'Attic', position: 3);
            Future<void> task(String room, String title, int days) =>
                r.createTask(
                  home,
                  TaskInput(
                    title: title,
                    roomId: room,
                    dueOn: r.today().addDays(days),
                  ),
                );
            await task(late, 'Clean the hood', -3);
            await task(late, 'Descale the kettle', 40);
            await task(soon, 'Test the alarm', 5);
            await task(fine, 'Bleed the radiators', 40);
            // Without a date, hidden until a later day: not counted.
            await r.createTask(
              home,
              TaskInput(title: 'Sort the boxes', roomId: none),
            );
          },
        );
        await tester.tap(destination(w.home));
        await tester.pumpAndSettle();
        expect(state.homes, isNotEmpty);
        Finder pill(String room, String text) => find.descendant(
          of: find.byKey(Key('room-tile-$room')),
          matching: find.text(text),
        );
        expect(pill(late, w.overdue), findsOneWidget);
        expect(pill(soon, w.soon), findsOneWidget);
        expect(pill(fine, w.upToDate), findsOneWidget);
        // A room with nothing dated counts as up to date and says so, as on
        // the web.
        for (final text in [w.overdue, w.soon]) {
          expect(pill(none, text), findsNothing, reason: 'no dated task');
        }
        expect(pill(none, w.upToDate), findsOneWidget);
        expect(find.byKey(Key('room-next-$late')), findsOneWidget);
        expect(
          tester.widget<Text>(find.byKey(Key('room-next-$late'))).data,
          contains('Clean the hood'),
          reason: 'the nearest one, not the first made',
        );
        expect(
          tester.widget<Text>(find.byKey(Key('room-next-$none'))).data,
          locale == 'en' ? 'Nothing planned' : 'Rien de prévu',
        );
        // The rooms and the arrears of the whole home, in one line under
        // the title.
        expect(find.byKey(const Key('home-overdue')), findsOneWidget);
        expect(
          tester.widget<Text>(find.byKey(const Key('home-overdue'))).data,
          locale == 'en' ? '4 rooms · 1 overdue' : '4 pièces · 1 en retard',
        );
        // The views as chips: Projects and Costs are their own screens.
        for (final (key, screen) in [
          ('home-projects', find.byType(ProjectsScreen)),
          ('home-budget', find.byType(BudgetScreen)),
        ]) {
          await tester.ensureVisible(find.byKey(Key(key)));
          await tester.tap(find.byKey(Key(key)));
          await tester.pumpAndSettle();
          expect(screen, findsOneWidget, reason: key);
          await back(tester);
          expect(screen, findsNothing, reason: key);
        }
        await tester.ensureVisible(find.byKey(const Key('home-equipment')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('home-equipment')));
        await tester.pumpAndSettle();
        expect(find.byType(EquipmentList), findsOneWidget);
      });

      testWidgets('without a late task shows no pill under the title', (
        tester,
      ) async {
        await onPhone(tester);
        await pumpApp(tester, locale: locale);
        await tester.tap(destination(w.home));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('home-overdue')), findsNothing);
      });
    });

    group('Stock ($locale)', () {
      testWidgets('counts the articles to buy on its icon, nothing at zero', (
        tester,
      ) async {
        await onPhone(tester);
        final state = await pumpApp(tester, locale: locale);
        expect(find.byKey(const Key('nav-stock-badge')), findsNothing);
        final home = state.current!.id;
        for (final name in ['Filter', 'Bulb']) {
          await state.repository.addArticle(
            home,
            ArticleInput(name: name, unit: 'piece', threshold: '2'),
          );
        }
        await state.refresh();
        await tester.pumpAndSettle();
        final badge = find.byKey(const Key('nav-stock-badge'));
        expect(badge, findsOneWidget);
        expect(
          find.descendant(of: badge, matching: find.text('2')),
          findsOneWidget,
        );
        // Said once: the label is that of the destination, the count its
        // hint, and no node repeats the word (web: one aria-label).
        final handle = tester.ensureSemantics();
        final spoken = tester.getSemantics(find.byKey(const Key('nav-stock')));
        expect(spoken.label.split('\n').first, w.stock);
        expect(
          RegExp(w.stock).allMatches(spoken.label).length,
          1,
          reason: spoken.label,
        );
        expect(spoken.hint, locale == 'en' ? '2 to buy' : '2 à racheter');
        handle.dispose();
        await tester.tap(destination(w.stock));
        await tester.pumpAndSettle();
        // In To buy and in the list of all the stock.
        expect(find.text('Filter'), findsWidgets);
      });
    });

    group('the badge of Stock past 99 ($locale)', () {
      testWidgets('reads 99+ and says the exact count', (tester) async {
        await onPhone(tester);
        final state = await pumpApp(tester, locale: locale);
        final home = state.current!.id;
        for (var i = 0; i < 100; i++) {
          await state.repository.addArticle(
            home,
            ArticleInput(name: 'Article $i', unit: 'piece', threshold: '2'),
          );
        }
        await state.refresh();
        await tester.pumpAndSettle();
        final badge = find.byKey(const Key('nav-stock-badge'));
        expect(
          find.descendant(of: badge, matching: find.text('99+')),
          findsOneWidget,
        );
        final handle = tester.ensureSemantics();
        final spoken = tester.getSemantics(find.byKey(const Key('nav-stock')));
        expect(spoken.hint, locale == 'en' ? '100 to buy' : '100 à racheter');
        handle.dispose();
      });
    });

    group('the sheet of the "+" on iOS ($locale)', () {
      testWidgets('opens as the sheet of iOS, an entry opens its form, '
          'Close and Back return', (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        try {
          await onPhone(tester, height: 900);
          await pumpApp(tester, locale: locale);
          await tester.tap(destination(w.add));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('add-sheet')), findsOneWidget);
          expect(
            ModalRoute.of(tester.element(find.byKey(const Key('add-sheet')))),
            isA<CupertinoModalPopupRoute<Object?>>(),
          );
          // Close, then nothing is left on screen.
          await tester.tap(find.byKey(const Key('add-sheet-close')));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('add-sheet')), findsNothing);
          // An entry opens its form, Back returns to To do.
          await tester.tap(destination(w.add));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('add-entry-report')));
          await tester.pumpAndSettle();
          expect(find.byType(ReportFormScreen), findsOneWidget);
          // The form of a report leaves by its own button on iOS: Back of
          // the system, as the swipe from the edge, returns to the section.
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.byType(ReportFormScreen), findsNothing);
          expect(find.widgetWithText(HcLargeTitle, w.todo), findsOneWidget);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    });

    group('a form that makes a record goes on to its page ($locale)', () {
      for (final (entry, title, name, page) in [
        ('article', 'article-name', 'Fuse 10 A', ArticleScreen),
        ('project', 'project-title', 'New fence', ProjectScreen),
      ]) {
        testWidgets('$entry: saving opens its page, Back returns to the '
            'section', (tester) async {
          await onPhone(tester, height: 900);
          await pumpApp(tester, locale: locale);
          await tester.tap(destination(w.add));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(Key('add-entry-$entry')));
          await tester.pumpAndSettle();
          await type(tester, title, name);
          await tester.tap(
            find.text(locale == 'en' ? 'Save' : 'Enregistrer').last,
          );
          await tester.pumpAndSettle();
          expect(find.byType(page), findsOneWidget);
          await back(tester);
          expect(find.byType(page), findsNothing);
          expect(find.widgetWithText(HcLargeTitle, w.todo), findsOneWidget);
        });
      }
    });

    group('the pages of a room and of a task ($locale)', () {
      testWidgets('a room shows what is to do first, then its projects, '
          'items, memory, stock and photos', (tester) async {
        await onPhone(tester, height: 3000);
        late String room;
        late String home;
        await pumpApp(
          tester,
          locale: locale,
          seed: (r) async {
            home = await r.createHome(name: 'Cottage');
            room = await r.createRoom(home, name: 'Kitchen');
            // Memory is drawn when something is noted in it.
            await r.updateRoom(
              room,
              const RoomInput(name: 'Kitchen', paintColour: 'Warm white'),
            );
            await r.createItem(home, roomId: room, name: 'Oven');
            await r.createTask(
              home,
              TaskInput(title: 'Clean the oven', roomId: room),
            );
            await r.createProject(
              home,
              ProjectInput(
                title: 'Repaint the kitchen',
                status: 'planned',
                roomIds: [room],
              ),
            );
            await r.createProject(
              home,
              ProjectInput(
                title: 'Old idea',
                status: 'abandoned',
                roomIds: [room],
              ),
            );
          },
        );
        await tester.tap(destination(w.home));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key('room-tile-$room')));
        await tester.pumpAndSettle();
        double top(Finder f) => tester.getTopLeft(f.first).dy;
        expect(heading(w.toDoHere), findsOneWidget);
        expect(find.textContaining('Repaint the kitchen'), findsOneWidget);
        expect(find.text('Old idea'), findsNothing, reason: 'not going on');
        final order = [
          top(find.text('Clean the oven')),
          top(find.textContaining('Repaint the kitchen')),
          top(find.text('Oven')),
          top(find.byKey(const Key('room-memory'))),
        ];
        expect(order, [...order]..sort(), reason: 'the web\'s order');
      });

      testWidgets('a task names its project above its title, and shows what '
          'you need before how to do it', (tester) async {
        await onPhone(tester, height: 3000);
        late String home;
        late String task;
        await pumpApp(
          tester,
          locale: locale,
          seed: (r) async {
            home = await r.createHome(name: 'Cottage');
            task = await r.createTask(
              home,
              const TaskInput(
                title: 'Sand the walls',
                procedure: 'Use grit 120',
              ),
            );
            final project = await r.createProject(
              home,
              const ProjectInput(title: 'Repaint the kitchen'),
            );
            await r.attachTask(project, task);
          },
        );
        Navigator.of(tester.element(find.byType(NavigationBar))).push(
          MaterialPageRoute<void>(
            builder: (_) => TaskScreen(homeId: home, taskId: task),
          ),
        );
        await tester.pumpAndSettle();
        final link = find.byKey(const Key('task-project-link'));
        expect(link, findsOneWidget);
        expect(find.textContaining(w.partOf), findsOneWidget);
        // A band under the head of the page, before what you need.
        expect(
          tester.getTopLeft(link).dy,
          greaterThan(tester.getTopLeft(find.text('Sand the walls').last).dy),
          reason: 'under the title',
        );
        expect(
          tester.getTopLeft(link).dy,
          lessThan(tester.getTopLeft(heading(w.needs)).dy),
          reason: 'before what you need',
        );
        await tester.tap(link);
        await tester.pumpAndSettle();
        expect(find.byType(ProjectScreen), findsOneWidget);
        await back(tester);
        // What you need, then how to do it.
        final procedure = find.byKey(const Key('task-procedure-text'));
        expect(procedure, findsOneWidget);
        expect(
          tester.getTopLeft(heading(w.needs)).dy,
          lessThan(tester.getTopLeft(procedure).dy),
        );
      });
    });
  }
}

typedef _Words = ({
  String todo,
  String home,
  String add,
  String stock,
  String more,
  List<(String, String, String)> entries,
  String alsoHere,
  String toDoHere,
  String partOf,
  String needs,
  String soon,
  String upToDate,
  String overdue,
});
