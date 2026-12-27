// SPDX-License-Identifier: AGPL-3.0-only

// Golden files of the last screens brought to the language of the mock-up
// (docs/adr/0025): the rows of Projects with their progress, the card of
// Costs in two figures, the forms with their fold *More details*, and the
// screens of settings that carry the icon of their kind. At 390 px, in English
// and French, at the size of the text of the phone and at twice that size;
// each is also checked for the tap target, label and contrast guidelines (but
// the article fold, for the contrast: see its comment).
// Regenerate after a deliberate change:
//   flutter test --update-goldens test/goldens_refonte11_test.dart
// and review every changed image in the pull request.

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/ui/budget_screens.dart';
import 'package:housecairn_mobile/ui/contractor_screens.dart';
import 'package:housecairn_mobile/ui/project_screens.dart';
import 'package:housecairn_mobile/ui/report_screens.dart';
import 'package:housecairn_mobile/ui/server_screens.dart';
import 'package:housecairn_mobile/ui/stock_screens.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/goldens.dart';
import 'support/lot2b.dart' show openScreen;

/// What the screens show: a home with a kitchen, a project with a task done
/// and one to do, a budget line, a yearly budget, a contractor and a report.
class _Data {
  late String home, kitchen, project, contractor, report, article;

  static Future<_Data> seed(Repository r) async {
    final data = _Data();
    data.home = await r.createHome(name: 'Cottage');
    data.kitchen = await r.createRoom(
      data.home,
      name: 'Kitchen',
      kind: 'kitchen',
    );
    data.project = await r.createProject(
      data.home,
      ProjectInput(
        title: 'Repaint the kitchen',
        status: 'in_progress',
        priority: 'high',
        roomIds: [data.kitchen],
      ),
    );
    await r.createLine(
      data.project,
      const LineInput(label: 'Paint and tools', planned: '890'),
    );
    final done = await r.addProjectTask(
      data.project,
      const TaskInput(title: 'Buy the paint'),
    );
    await r.addProjectTask(
      data.project,
      const TaskInput(title: 'Paint the walls'),
    );
    final open = await r.openOccurrencesOf(done);
    await r.complete(open.first.id);
    await r.setEnvelope(data.home, r.today().year, '4000');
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
    for (final scale in [1.0, 2.0]) {
      final name = '${locale}_390_x${scale.round()}';

      /// One screen: opened, drawn, compared with its golden file and checked
      /// for the guidelines.
      void screen(
        String page,
        Future<void> Function(WidgetTester, _Data) open, {
        bool contrast = true,
      }) {
        testWidgets('$page, $name', (tester) async {
          final semantics = tester.ensureSemantics();
          await onPhone(tester, width: 390, height: 844, textScale: scale);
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
            matchesGoldenFile('goldens/r11_${page}_$name.png'),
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
      screen('costs', (tester, data) async {
        await openScreen(tester, const BudgetScreen());
      });
      screen('report_fold', (tester, data) async {
        await openScreen(
          tester,
          ReportScreen(homeId: data.home, reportId: data.report),
        );
        await openFold(tester, 'report-more-actions');
      });
      screen('contractor_fold', (tester, data) async {
        await openScreen(
          tester,
          ContractorScreen(homeId: data.home, contractorId: data.contractor),
        );
        await openFold(tester, 'contractor-more-actions');
      });
      screen('contractor_form', (tester, data) async {
        await openScreen(
          tester,
          ContractorFormScreen(
            homeId: data.home,
            contractorId: data.contractor,
          ),
        );
      });
      screen('article_fold', (tester, data) async {
        await openScreen(
          tester,
          ArticleScreen(homeId: data.home, articleId: data.article),
        );
        await openFold(tester, 'article-more-actions');
        // The scroll to the fold leaves the Quantity field cut at the top of
        // the screen; the contrast check of the framework measures the
        // visible slice of that field and reads 2.43:1. Not an add link, and
        // the colours themselves are pairs of tokens checked by
        // design_rules_test.
      }, contrast: false);
      screen('server', (tester, data) async {
        await openScreen(tester, const ServerAddressScreen());
      });
    }
  }
}
