// SPDX-License-Identifier: AGPL-3.0-only

// What the review of the ninth refonte found between the phone and the
// validated mock-up, and what was aligned (docs/adr/0023): Stock says what
// the list is made of and shares it as text, its low-stock tab has a name of
// its own, Bought is on the line a task needs, the band of a project in a room
// says what it plans and how many tasks it has, the first start has the big
// cairn and a way to see an example home, the bar has the round "+" and the
// badge of To do, the bar of a root names the home, and the date of a row has
// no year in the year of today.

import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/ui/guide_screens.dart';
import 'package:housecairn_mobile/ui/messages.dart' show formatDayInRow;
import 'package:housecairn_mobile/ui/rooms.dart';
import 'package:housecairn_mobile/ui/state.dart' show AppState;
import 'package:housecairn_mobile/ui/task_screen.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/lot2b.dart' show openRooms, openScreen, openStock;

class _Data {
  late String home, kitchen, task, article, project, farTask;

  static Future<_Data> seed(Repository r) async {
    final data = _Data();
    data.home = await r.createHome(name: 'Cottage');
    data.kitchen = await r.createRoom(
      data.home,
      name: 'Kitchen',
      kind: 'kitchen',
    );
    Future<String> task(String title, int days) => r.createTask(
      data.home,
      TaskInput(
        title: title,
        roomId: data.kitchen,
        dueOn: r.today().addDays(days),
      ),
    );
    await task('Descale the kettle', -2);
    data.task = await task('Sand the walls', 12);
    data.farTask = await task('Change the hood filter', 400);
    data.project = await r.createProject(
      data.home,
      ProjectInput(
        title: 'Repaint the kitchen',
        status: 'planned',
        roomIds: [data.kitchen],
      ),
    );
    await r.createLine(
      data.project,
      const LineInput(label: 'Paint and tools', planned: '890'),
    );
    await r.attachTask(data.project, data.task);
    data.article = await r.addArticle(
      data.home,
      ArticleInput(
        name: 'Sandpaper 120',
        unit: 'piece',
        threshold: '2',
        roomIds: [data.kitchen],
      ),
    );
    await r.saveMaterial(data.task, data.article, '4');
    return data;
  }
}

void main() {
  setUpAll(initializeDateFormatting);

  for (final locale in ['en', 'fr']) {
    String t(String en, String fr) => locale == 'en' ? en : fr;

    Future<(AppState, _Data)> start(WidgetTester tester) async {
      await onPhone(tester, width: 390, height: 1400);
      late _Data data;
      final state = await pumpApp(
        tester,
        locale: locale,
        seed: (r) async => data = await _Data.seed(r),
      );
      await state.choose(data.home);
      await tester.pumpAndSettle();
      return (state, data);
    }

    testWidgets('Stock says what To buy is made of, its tab is Running low, '
        '$locale', (tester) async {
      await start(tester);
      await openStock(tester);
      expect(
        find.text(
          t(
            'What is missing, and what the tasks of the next 30 days ask for.',
            'Ce qui manque, et ce que demandent les tâches des 30 prochains '
                'jours.',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('stock-tabs')),
          matching: find.text(t('Running low', 'Bientôt épuisé')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('stock-tabs')),
          matching: find.text(t('To buy', 'À racheter')),
        ),
        findsNothing,
      );
    });

    testWidgets('Share the list shows the text and hands it to the system, '
        '$locale', (tester) async {
      String? shared;
      await onPhone(tester, width: 390, height: 1400);
      late _Data data;
      final state = await pumpApp(
        tester,
        locale: locale,
        seed: (r) async => data = await _Data.seed(r),
        shareText: (text, {origin}) async {
          shared = text;
          return true;
        },
      );
      await state.choose(data.home);
      await tester.pumpAndSettle();
      await openStock(tester);
      final row = (await state.repository.toBuyRows(data.home))
          .singleWhere((r) => r.article.id == data.article);
      final text = [
        t(
          'To buy for the home (Cottage)',
          'À racheter pour la maison (Cottage)',
        ),
        '- Sandpaper 120 × ${row.proposed}',
      ].join('\n');
      await tester.ensureVisible(find.byKey(const Key('to-buy-share')));
      await tester.tap(find.byKey(const Key('to-buy-share')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('share-list-sheet')), findsOneWidget);
      expect(
        tester
            .widget<SelectableText>(find.byKey(const Key('share-list-text')))
            .data,
        text,
      );
      expect(shared, isNull);
      await tester.tap(find.byKey(const Key('share-list-send')));
      await tester.pumpAndSettle();
      expect(shared, text);
      expect(find.byKey(const Key('share-list-sheet')), findsNothing);
    });

    testWidgets('Close leaves the list as it was, $locale', (tester) async {
      var shared = false;
      await onPhone(tester, width: 390, height: 1400);
      late _Data data;
      final state = await pumpApp(
        tester,
        locale: locale,
        seed: (r) async => data = await _Data.seed(r),
        shareText: (text, {origin}) async => shared = true,
      );
      await state.choose(data.home);
      await tester.pumpAndSettle();
      await openStock(tester);
      await tester.ensureVisible(find.byKey(const Key('to-buy-share')));
      await tester.tap(find.byKey(const Key('to-buy-share')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('share-list-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('share-list-sheet')), findsNothing);
      expect(shared, isFalse);
    });

    testWidgets('the line a task needs has Bought while the stock is short, '
        'beside Remove, $locale', (tester) async {
      final (state, data) = await start(tester);
      await openScreen(
        tester,
        TaskScreen(homeId: data.home, taskId: data.task),
      );
      final bought = find.byKey(Key('material-bought-${data.article}'));
      await tester.ensureVisible(bought);
      expect(bought, findsOneWidget);
      expect(
        find.byKey(Key('material-remove-${data.article}')),
        findsOneWidget,
      );
      final before = await state.repository.stockLevel(data.article);
      await tester.tap(bought);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bought-sheet')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('bought-quantity')), '5');
      await tester.tap(find.byKey(const Key('bought-save')));
      await tester.pumpAndSettle();
      expect(
        await state.repository.stockLevel(data.article),
        before + Decimal.fromInt(5),
      );
      // Enough in stock now: nothing to buy on the line, Remove stays.
      expect(find.byKey(Key('material-bought-${data.article}')), findsNothing);
      expect(
        find.byKey(Key('material-remove-${data.article}')),
        findsOneWidget,
      );
    });

    testWidgets('the band of a project in a room says what it plans and how '
        'many tasks it has, $locale', (tester) async {
      final (_, data) = await start(tester);
      await openScreen(
        tester,
        RoomScreen(homeId: data.home, roomId: data.kitchen),
      );
      final band = find.byKey(Key('room-project-${data.project}'));
      await tester.ensureVisible(band);
      expect(
        find.descendant(of: band, matching: find.textContaining('890')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: band,
          matching: find.textContaining(t('1 task', '1 tâche')),
        ),
        findsOneWidget,
      );
    });

    testWidgets('the bar has the round "+" and the badge of To do, '
        '$locale', (tester) async {
      await start(tester);
      expect(find.byKey(const Key('nav-add-button')), findsOneWidget);
      final size = tester.getSize(find.byKey(const Key('nav-add-button')));
      expect(size.width, size.height);
      // One task is late: its number is on the icon of To do.
      expect(
        find.descendant(
          of: find.byKey(const Key('nav-today-badge')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      // One article is to buy: its number is on the icon of Stock.
      expect(
        find.descendant(
          of: find.byKey(const Key('nav-stock-badge')),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('the bar of a root names the home, $locale', (tester) async {
      final (_, data) = await start(tester);
      expect(
        tester.widget<Text>(find.byKey(const Key('home-switch-name'))).data,
        'Cottage',
      );
      // One home: said, not offered as a choice.
      expect(find.byKey(const Key('home-selector')), findsNothing);
      expect(find.byKey(const Key('brand-name')), findsNothing);
      await openRooms(tester, t('Home', 'Maison'));
      expect(find.byKey(const Key('home-switch-name')), findsOneWidget);
      expect(data.home, isNotEmpty);
    });

    testWidgets('a date of a row has no year this year, and has it another '
        'year, $locale', (tester) async {
      final (state, data) = await start(tester);
      final today = state.repository.today();
      String shown(int days, DateFormat f) {
        final day = today.addDays(days);
        return f.format(DateTime(day.year, day.month, day.day));
      }

      // The row of the task 12 days away, as the mock-up writes it.
      final nearDay = today.addDays(12);
      final nearFormat = nearDay.year == today.year
          ? DateFormat.MMMEd(locale)
          : DateFormat.yMMMEd(locale);
      expect(find.text(shown(12, nearFormat)), findsOneWidget);
      // The same function, a year on: the year is written.
      final context = tester.element(find.byType(Scaffold).first);
      final later = formatDayInRow(context, today.addDays(400), today);
      expect(later, shown(400, DateFormat.yMMMEd(locale)));
      expect(later, contains('${today.addDays(400).year}'));
      expect(
        formatDayInRow(context, today, today),
        isNot(contains('${today.year}')),
      );
      expect(data.farTask, isNotEmpty);
    });
  }

  testWidgets('the first start has the big cairn and a way to an example '
      'home', (tester) async {
    await onPhone(tester, width: 390, height: 844);
    final state = await pumpApp(tester, firstStart: true);
    final mark = tester.getSize(find.byKey(const Key('first-home-mark')));
    expect(mark.width, greaterThanOrEqualTo(150));
    expect(mark.height, greaterThanOrEqualTo(120));
    expect(find.text('See an example home'), findsOneWidget);
    expect(await state.repository.exampleHome(), isNull);
    await tester.tap(find.byKey(const Key('first-home-example')));
    await tester.pumpAndSettle();
    // The example home exists, filled in, and the guide is open over the
    // first start, which still waits for the first home.
    final example = await state.repository.exampleHome();
    expect(example, isNotNull);
    // Filled in up to the last scenario: the project of scenario 5 is there.
    expect(await state.repository.projects(example!.id), isNotEmpty);
    expect(find.byType(GuideScreen), findsOneWidget);
    expect(state.firstStart, isTrue);
    expect((await state.repository.homes()), isEmpty);
  });
}
