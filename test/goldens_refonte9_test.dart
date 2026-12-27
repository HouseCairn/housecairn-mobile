// SPDX-License-Identifier: AGPL-3.0-only

// Golden files of the screens of the validated mock-up that were read against
// it at 390 px, the width of the mock-up's phone (docs/adr/0023): To do with
// a late task, a room with its fold of other actions closed and open, a task
// of a project, the first start, and Stock with the sheet of Bought, in
// English and French. Each is also checked for the tap target, label and
// contrast guidelines.
// Regenerate after a deliberate change:
//   flutter test --update-goldens test/goldens_refonte9_test.dart
// and review every changed image in the pull request.

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/ui/rooms.dart';
import 'package:housecairn_mobile/ui/task_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/goldens.dart';
import 'support/lot2b.dart' show openRooms, openScreen, openStock;

/// What the screens show: a home with a late task, a kitchen with a project,
/// an item, a memory and an article to buy, and a task of the project that
/// needs an article.
class _Data {
  late String home, kitchen, task, article;

  static Future<_Data> seed(Repository r) async {
    final data = _Data();
    data.home = await r.createHome(name: 'Cottage');
    data.kitchen = await r.createRoom(
      data.home,
      name: 'Kitchen',
      kind: 'kitchen',
    );
    final hall = await r.createRoom(
      data.home,
      name: 'Hall',
      kind: 'hallway',
      position: 1,
    );
    await r.updateRoom(
      data.kitchen,
      const RoomInput(
        name: 'Kitchen',
        kind: 'kitchen',
        paintColour: 'Warm white',
        floorCovering: 'Tiles',
      ),
    );
    await r.createItem(data.home, roomId: data.kitchen, name: 'Oven');
    Future<String> task(
      String room,
      String title,
      int days, {
      String? repeat,
      String text = '',
    }) => r.createTask(
      data.home,
      TaskInput(
        title: title,
        roomId: room,
        dueOn: r.today().addDays(days),
        procedure: text,
        repeatMode: repeat == null ? 'once' : 'fixed',
        repeatUnit: repeat ?? 'month',
        repeatInterval: 3,
      ),
    );
    await task(hall, 'Test the smoke alarms', -3, repeat: 'month');
    await task(data.kitchen, 'Descale the kettle', 3, repeat: 'month');
    await task(data.kitchen, 'Change the hood filter', 40);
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
    // What the project plans, in the band of the room.
    await r.createLine(
      project,
      const LineInput(label: 'Paint and tools', planned: '890'),
    );
    await r.attachTask(project, data.task);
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
  setUpAll(() async {
    useTolerantGoldens();
    await loadAppFonts();
  });

  for (final locale in ['en', 'fr']) {
    final name = '${locale}_390';

    /// One screen: opened, drawn, compared with its golden file and checked
    /// for the guidelines.
    void screen(
      String page,
      Future<void> Function(WidgetTester, _Data) open, {
      bool firstStart = false,
      bool contrast = true,
    }) {
      testWidgets('$page, $name', (tester) async {
        final semantics = tester.ensureSemantics();
        await onPhone(tester, width: 390, height: 844);
        late _Data data;
        final state = await pumpApp(
          tester,
          locale: locale,
          firstStart: firstStart,
          // The first start has no home yet.
          seed: firstStart ? null : (r) async => data = await _Data.seed(r),
        );
        if (!firstStart) {
          await state.choose(data.home);
          await tester.pumpAndSettle();
        }
        if (!firstStart) await open(tester, data);
        await precacheImages(tester);
        expect(tester.takeException(), isNull);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/r9_${page}_$name.png'),
        );
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        // The kicker of the first start is 16 px muted text of regular weight,
        // which the contrast check of the framework reads as pale; its colour
        // is checked as a pair of tokens by design_rules_test (4.5:1).
        if (contrast) {
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }
        semantics.dispose();
      });
    }

    screen('today', (tester, data) async {});
    screen('room', (tester, data) async {
      await openScreen(
        tester,
        RoomScreen(homeId: data.home, roomId: data.kitchen),
      );
    });
    screen('room_actions', (tester, data) async {
      await openScreen(
        tester,
        RoomScreen(homeId: data.home, roomId: data.kitchen),
      );
      await openRoomActions(tester);
      await tester.scrollUntilVisible(
        find.byKey(const Key('room-report')),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
    });
    // The line under the title of Home is 16 px muted text, which the contrast
    // check of the framework reads as pale (its colours are checked as a pair
    // by design_rules_test).
    screen('house', (tester, data) async {
      await openRooms(tester, 'Home');
    }, contrast: false);
    screen('stock', (tester, data) async {
      await openStock(tester);
    });
    screen('share_sheet', (tester, data) async {
      await openStock(tester);
      await tester.tap(find.byKey(const Key('to-buy-share')));
      await tester.pumpAndSettle();
    });
    screen('task', (tester, data) async {
      await openScreen(
        tester,
        TaskScreen(homeId: data.home, taskId: data.task),
      );
    });
    screen(
      'first_home',
      (tester, data) async {},
      firstStart: true,
      contrast: false,
    );
    screen('bought_sheet', (tester, data) async {
      await openStock(tester);
      await tester.tap(find.byKey(Key('bought-${data.article}')));
      await tester.pumpAndSettle();
    });

    testWidgets('bought_sheet_ios, $name', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        await onPhone(tester, width: 390, height: 844);
        late _Data data;
        final state = await pumpApp(
          tester,
          locale: locale,
          seed: (r) async => data = await _Data.seed(r),
        );
        await state.choose(data.home);
        await tester.pumpAndSettle();
        await openStock(tester);
        await tester.tap(find.byKey(Key('bought-${data.article}')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('bought-sheet')), findsOneWidget);
        expect(tester.takeException(), isNull);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/r9_bought_sheet_ios_$name.png'),
        );
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }
}
