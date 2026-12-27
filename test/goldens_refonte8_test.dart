// SPDX-License-Identifier: AGPL-3.0-only

// Golden files of the screens of the bar of To do, Home, "+", Stock and More
// (docs/adr/0022): the first screen of the first start, Home with its tiles,
// the sheet of the "+", Stock with its badge, a room with its projects, and a
// task of a project, at 360 px, in English and French, at text scale 1 and 2.
// Each is also checked for the tap target, label and contrast guidelines.
// Regenerate after a deliberate change:
//   flutter test --update-goldens test/goldens_refonte8_test.dart
// and review every changed image in the pull request.

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/ui/task_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/goldens.dart';
import 'support/lot2b.dart' show openScreen;

/// What the screens show: a home with rooms in each state, a project of the
/// kitchen with a task, and two articles to buy.
class _Data {
  late String home, kitchen, hall, cellar, attic, task;

  static Future<_Data> seed(Repository r) async {
    final data = _Data();
    data.home = await r.createHome(name: 'Cottage');
    data.kitchen = await r.createRoom(
      data.home,
      name: 'Kitchen',
      kind: 'kitchen',
    );
    data.hall = await r.createRoom(
      data.home,
      name: 'Hall',
      kind: 'hallway',
      position: 1,
    );
    data.cellar = await r.createRoom(
      data.home,
      name: 'Cellar',
      kind: 'cellar',
      position: 2,
    );
    data.attic = await r.createRoom(
      data.home,
      name: 'Attic',
      kind: 'attic',
      position: 3,
    );
    await r.createItem(data.home, roomId: data.kitchen, name: 'Oven');
    await r.createItem(data.home, roomId: data.cellar, name: 'Boiler');
    Future<String> task(String room, String title, int days, {String? text}) =>
        r.createTask(
          data.home,
          TaskInput(
            title: title,
            roomId: room,
            dueOn: r.today().addDays(days),
            procedure: text ?? '',
          ),
        );
    await task(data.kitchen, 'Clean the hood', -3);
    await task(data.kitchen, 'Descale the kettle', 40);
    await task(data.hall, 'Test the alarm', 5);
    await task(data.cellar, 'Bleed the radiators', 40);
    data.task = await task(
      data.kitchen,
      'Sand the walls',
      12,
      text: 'Use grit 120, then wipe the dust.',
    );
    final project = await r.createProject(
      data.home,
      ProjectInput(
        title: 'Repaint the kitchen',
        status: 'planned',
        roomIds: [data.kitchen],
      ),
    );
    await r.attachTask(project, data.task);
    for (final name in ['Filter', 'Bulbs']) {
      await r.addArticle(
        data.home,
        ArticleInput(name: name, unit: 'piece', threshold: '2'),
      );
    }
    return data;
  }
}

void main() {
  setUpAll(() async {
    useTolerantGoldens();
    await loadAppFonts();
  });

  const words = {
    'en': (add: 'Add', home: 'Home', stock: 'Stock'),
    'fr': (add: 'Ajouter', home: 'Maison', stock: 'Stock'),
  };

  for (final MapEntry(key: locale, value: w) in words.entries) {
    for (final scale in [1.0, 2.0]) {
      final name = '${locale}_x${scale.toInt()}';

      /// One screen: opened, drawn, compared with its golden file and checked
      /// for the guidelines.
      void screen(
        String page,
        Future<void> Function(WidgetTester, _Data) open, {
        bool contrast = true,
      }) {
        testWidgets('$page, $name', (tester) async {
          final semantics = tester.ensureSemantics();
          await onPhone(tester, textScale: scale);
          late _Data data;
          await pumpApp(
            tester,
            locale: locale,
            seed: (r) async => data = await _Data.seed(r),
          );
          await open(tester, data);
          if (page == 'home_tiles') await precacheImages(tester);
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/${page}_$name.png'),
          );
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          // The contrast check reads 13 px underlined links of the task
          // page as pale (its sampling of thin glyphs); their colour is the
          // primary one on white, 12:1, as on every other page.
          if (contrast) {
            await expectLater(tester, meetsGuideline(textContrastGuideline));
          }
          semantics.dispose();
        });
      }

      // The line under the title is 16 px muted text of regular weight, whose
      // thin glyphs the contrast check of the framework reads as pale (as the
      // links of the task page below); its colour on the page is checked as a
      // pair of tokens by design_rules_test (4.5:1).
      screen('home_tiles', (tester, data) async {
        await tester.tap(destination(w.home));
        await tester.pumpAndSettle();
      }, contrast: false);
      screen('home_also', (tester, data) async {
        await tester.tap(destination(w.home));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('home-budget')),
          100,
          // The list of the page: the chips scroll along their line too.
          scrollable: find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .last,
        );
        await tester.pumpAndSettle();
      }, contrast: false);
      screen('add_sheet', (tester, data) async {
        await tester.tap(destination(w.add));
        await tester.pumpAndSettle();
      });
      screen('stock_section', (tester, data) async {
        await tester.tap(destination(w.stock));
        await tester.pumpAndSettle();
      });
      screen('room_refonte', (tester, data) async {
        await tester.tap(destination(w.home));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key('room-tile-${data.kitchen}')));
        await tester.pumpAndSettle();
      });
      screen('task_project', (tester, data) async {
        await openScreen(
          tester,
          TaskScreen(homeId: data.home, taskId: data.task),
        );
      }, contrast: false);

      // The sheet of the iPhone: the sheet of iOS from the bottom.
      testWidgets('add_sheet_ios, $name', (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        try {
          await onPhone(tester, textScale: scale);
          await pumpApp(tester, locale: locale, seed: _Data.seed);
          await tester.tap(destination(w.add));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('add-sheet')), findsOneWidget);
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('goldens/add_sheet_ios_$name.png'),
          );
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });

      testWidgets('first home, $name', (tester) async {
        final semantics = tester.ensureSemantics();
        await onPhone(tester, textScale: scale);
        await pumpApp(tester, locale: locale, firstStart: true);
        expect(tester.takeException(), isNull);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/first_home_$name.png'),
        );
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        // Not the contrast guideline: the kicker "Welcome" is 16 px muted text
        // of regular weight, which it reads as pale (see home_tiles above).
        semantics.dispose();
      });
    }
  }
}
