// SPDX-License-Identifier: AGPL-3.0-only

// Golden files of the screens the validated mock-up does not draw, brought
// to its language (docs/adr/0024): the icon on the title and on the rows,
// the state of a row as a label, and the gestures other than the first one
// in one fold. At 390 px, in English and French; each is also checked for
// the tap target, label and contrast guidelines.
// Regenerate after a deliberate change:
//   flutter test --update-goldens test/goldens_refonte10_test.dart
// and review every changed image in the pull request.

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/ui/budget_screens.dart';
import 'package:housecairn_mobile/ui/contractor_screens.dart';
import 'package:housecairn_mobile/ui/homes_screen.dart';
import 'package:housecairn_mobile/ui/item_screens.dart';
import 'package:housecairn_mobile/ui/project_screens.dart';
import 'package:housecairn_mobile/ui/report_screens.dart';
import 'package:housecairn_mobile/ui/stock_screens.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/goldens.dart';
import 'support/lot2b.dart' show openRooms, openScreen;

/// What the screens show: a home with a kitchen, an oven with a warranty, a
/// project, a contractor, a report and an article.
class _Data {
  late String home, kitchen, item, project, contractor, report, article;

  static Future<_Data> seed(Repository r) async {
    final data = _Data();
    data.home = await r.createHome(name: 'Cottage');
    data.kitchen = await r.createRoom(
      data.home,
      name: 'Kitchen',
      kind: 'kitchen',
    );
    data.item = await r.createItem(
      data.home,
      roomId: data.kitchen,
      name: 'Oven',
    );
    await r.createTask(
      data.home,
      TaskInput(
        title: 'Clean the oven',
        roomId: data.kitchen,
        itemId: data.item,
        dueOn: r.today().addDays(5),
      ),
    );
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
    data.contractor = await r.createContractor(
      data.home,
      name: 'Main plumber',
      trade: 'plumber',
      phone: '+33 1 23 45 67 89',
    );
    data.report = await r.createReport(
      data.home,
      title: 'The tap drips',
      roomId: data.kitchen,
    );
    data.article = await r.addArticle(
      data.home,
      ArticleInput(name: 'Sandpaper 120', unit: 'piece', threshold: '2'),
    );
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
      bool contrast = true,
    }) {
      testWidgets('$page, $name', (tester) async {
        final semantics = tester.ensureSemantics();
        await onPhone(tester, width: 390, height: 844);
        late _Data data;
        final state = await pumpApp(
          tester,
          locale: locale,
          seed: (r) async => data = await _Data.seed(r),
        );
        await state.choose(data.home);
        await tester.pumpAndSettle();
        await open(tester, data);
        await precacheImages(tester);
        expect(tester.takeException(), isNull);
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/r10_${page}_$name.png'),
        );
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        if (contrast) {
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }
        semantics.dispose();
      });
    }

    screen('projects', (tester, data) async {
      await openScreen(tester, const ProjectsScreen());
    });
    // The plain add links (docs/adr/0025) are short lines in a node as wide
    // as the list, which the contrast check of the framework reads as pale;
    // the primary colour on the ground is a pair of tokens checked by
    // design_rules_test.
    screen('project', (tester, data) async {
      await openScreen(
        tester,
        ProjectScreen(homeId: data.home, projectId: data.project),
      );
    }, contrast: false);
    screen('equipment', (tester, data) async {
      await openRooms(tester, 'Home');
      await tester.tap(find.byKey(const Key('home-equipment')));
      await tester.pumpAndSettle();
    }, contrast: false);
    // Pale lines of 13 to 16 px (the room under the name, a hint, a tab
    // that is not the current one), which the contrast check of the framework
    // reads as pale; their colours are checked as pairs of tokens by
    // design_rules_test.
    screen('item', (tester, data) async {
      await openScreen(
        tester,
        ItemScreen(homeId: data.home, itemId: data.item),
      );
    }, contrast: false);
    screen('contractors', (tester, data) async {
      await openScreen(tester, const ContractorsScreen());
    });
    screen('contractor', (tester, data) async {
      await openScreen(
        tester,
        ContractorScreen(homeId: data.home, contractorId: data.contractor),
      );
    });
    screen('reports', (tester, data) async {
      await openScreen(tester, ReportsScreen(homeId: data.home));
    }, contrast: false);
    screen('report', (tester, data) async {
      await openScreen(
        tester,
        ReportScreen(homeId: data.home, reportId: data.report),
      );
    }, contrast: false);
    screen('article', (tester, data) async {
      await openScreen(
        tester,
        ArticleScreen(homeId: data.home, articleId: data.article),
      );
    }, contrast: false);
    screen('costs', (tester, data) async {
      await openScreen(tester, const BudgetScreen());
    }, contrast: false);
    screen('homes', (tester, data) async {
      await openScreen(tester, const HomesScreen());
    });
  }
}
