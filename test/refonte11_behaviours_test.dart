// SPDX-License-Identifier: AGPL-3.0-only

// The behaviours of the last screens brought to the mock-up and the web
// (docs/adr/0025), each checked on its own: the form of a contractor and its
// fold, the row of a project, the card of the year of Projects against that
// of Costs, See the costs in the fold, the sections that are not drawn empty,
// the sentence of the year under the gauge of Costs, and putting an existing
// task in a project.

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/design/values.dart';
import 'package:housecairn_mobile/design/widgets.dart';
import 'package:housecairn_mobile/l10n/app_localizations_en.dart';
import 'package:housecairn_mobile/ui/budget_screens.dart';
import 'package:housecairn_mobile/ui/contractor_screens.dart';
import 'package:housecairn_mobile/ui/project_screens.dart';
import 'package:housecairn_mobile/ui/stock_screens.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/arb.dart';
import 'support/goldens.dart';
import 'support/lot2b.dart' show openScreen;

/// What the screens show: a home with a kitchen, a project with a line, a task
/// done and one to do, a yearly budget of [envelope] (none when empty), and an
/// article.
class _Data {
  late String home, kitchen, project, bare, task, article, contractor;

  static Future<_Data> seed(
    Repository r, {
    String? envelope = '4000',
    bool archived = false,
    bool freeTask = false,
  }) async {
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
      const LineInput(label: 'Paint and tools', planned: '890', paid: '600'),
    );
    data.task = await r.addProjectTask(
      data.project,
      const TaskInput(title: 'Buy the paint'),
    );
    await r.addProjectTask(
      data.project,
      const TaskInput(title: 'Paint the walls'),
    );
    final open = await r.openOccurrencesOf(data.task);
    await r.complete(open.first.id);
    // A project with nothing in it, and an article with nothing around it.
    data.bare = await r.createProject(
      data.home,
      const ProjectInput(title: 'Bare project', status: 'idea'),
    );
    data.article = await r.addArticle(
      data.home,
      ArticleInput(name: 'Sandpaper 120', unit: 'piece', threshold: '2'),
    );
    data.contractor = await r.createContractor(
      data.home,
      name: 'Main plumber',
      trade: 'plumber',
      phone: '+33 1 23 45 67 89',
    );
    if (freeTask) {
      await r.createTask(
        data.home,
        const TaskInput(title: 'Clean the gutters'),
      );
    }
    if (envelope != null) {
      await r.setEnvelope(data.home, r.today().year, envelope);
    }
    if (archived) {
      await r.createHome(name: 'Other');
      await r.archiveHome(data.home);
    }
    return data;
  }
}

void main() {
  final l10n = AppLocalizationsEn();

  setUpAll(() async {
    useTolerantGoldens();
    await loadAppFonts();
  });

  Future<_Data> open(
    WidgetTester tester,
    Widget Function(_Data data) screen, {
    String locale = 'en',
    String? envelope = '4000',
    bool archived = false,
    bool freeTask = false,
    double height = 3000,
  }) async {
    await onPhone(tester, width: 390, height: height);
    late _Data data;
    final state = await pumpApp(
      tester,
      locale: locale,
      seed: (r) async => data = await _Data.seed(
        r,
        envelope: envelope,
        archived: archived,
        freeTask: freeTask,
      ),
    );
    if (!archived) {
      await state.choose(data.home);
      await tester.pumpAndSettle();
    }
    await openScreen(tester, screen(data));
    return data;
  }

  /// The texts of the card whose heading has [key], in reading order.
  List<String> cardTexts(WidgetTester tester, String key) => [
    for (final t in tester.widgetList<Text>(
      find.descendant(
        of: find.ancestor(
          of: find.byKey(Key(key)),
          matching: find.byType(HcCard),
        ),
        matching: find.byType(Text),
      ),
    ))
      t.data ?? '',
  ];

  /// What the card shows under the label Left.
  String leftOf(WidgetTester tester, String key) {
    final texts = cardTexts(tester, key);
    final at = texts.indexOf(l10n.left);
    expect(at, isNonNegative, reason: 'the card has the label Left: $texts');
    return texts[at + 1];
  }

  group('the card of the year of Projects is the card of Costs', () {
    for (final (name, envelope, over) in [
      ('with what is left', '4000', false),
      ('with the overspend', '500', true),
    ]) {
      testWidgets('Left is the same on both screens, $name', (tester) async {
        await open(tester, (d) => const ProjectsScreen(), envelope: envelope);
        final inProjects = leftOf(tester, 'projects-envelope-heading');
        // Costs, on the same data (the same phone, the same home).
        Navigator.of(
          tester.element(find.byType(ProjectsScreen)),
        ).push(MaterialPageRoute<void>(builder: (_) => const BudgetScreen()));
        await tester.pumpAndSettle();
        final inCosts = leftOf(tester, 'envelope-heading');
        expect(inProjects, inCosts);
        if (over) {
          // 500 of budget, 600 paid: over by 100, not by what the plans
          // (890) exceed.
          expect(inProjects, startsWith('Over by'));
          expect(inProjects, contains('100'));
          expect(inProjects, isNot(contains('390')));
          expect(find.textContaining('over the yearly budget'), findsNothing);
        } else {
          // 4000 of budget, 600 paid: 3400 left, not the 3110 of the plans.
          expect(inProjects, matches(RegExp(r'3\D?400')));
          expect(inProjects, isNot(matches(RegExp(r'3\D?110'))));
        }
      });
    }

    testWidgets('no card without a yearly budget', (tester) async {
      await open(tester, (d) => const ProjectsScreen(), envelope: null);
      expect(find.byKey(const Key('projects-envelope-heading')), findsNothing);
    });
  });

  group('the fold of the contractor form', () {
    Future<void> toggleFold(WidgetTester tester) async {
      final fold = find.byKey(const Key('contractor-more-details'));
      await tester.ensureVisible(fold);
      await tester.tap(
        find.descendant(of: fold, matching: find.byType(InkWell)).first,
      );
      await tester.pumpAndSettle();
    }

    for (final (field, bad, refusal) in [
      ('contractor-phone', 'call me', l10n.errPhoneInvalid),
      ('contractor-email', 'not an address', l10n.errEmailInvalid),
    ]) {
      testWidgets('a refused $field typed, the fold closed, Save opens the '
          'fold and shows the refusal', (tester) async {
        await open(
          tester,
          (d) => ContractorFormScreen(homeId: d.home),
          height: 844,
        );
        await tester.enterText(
          find.byKey(const Key('contractor-name')),
          'Acme Heating',
        );
        // The fold starts closed on a new contractor: its fields are not
        // built. Open it, type the refused value, close it again.
        expect(find.byKey(Key(field)), findsNothing);
        await toggleFold(tester);
        await tester.enterText(find.byKey(Key(field)), bad);
        await toggleFold(tester);
        expect(find.byKey(Key(field)), findsNothing);
        expect(find.text(refusal), findsNothing);

        await tester.tap(find.text(l10n.save));
        await tester.pumpAndSettle();

        expect(find.byKey(Key(field)), findsOneWidget);
        expect(find.text(refusal), findsOneWidget);
        // Not saved: the form is still there.
        expect(find.byType(ContractorFormScreen), findsOneWidget);
      });
    }

    testWidgets('an accepted value saves with the fold closed', (tester) async {
      await open(
        tester,
        (d) => ContractorFormScreen(homeId: d.home),
        height: 844,
      );
      await tester.enterText(
        find.byKey(const Key('contractor-name')),
        'Acme Heating',
      );
      await tester.tap(find.text(l10n.save));
      await tester.pumpAndSettle();
      expect(find.byType(ContractorFormScreen), findsNothing);
    });

    testWidgets('editing a contractor with a phone opens the fold', (
      tester,
    ) async {
      await open(
        tester,
        (d) => ContractorFormScreen(homeId: d.home, contractorId: d.contractor),
        height: 844,
      );
      expect(find.byKey(const Key('contractor-phone')), findsOneWidget);
      expect(find.text('+33 1 23 45 67 89'), findsOneWidget);
    });

    testWidgets('a new contractor keeps the fold closed', (tester) async {
      await open(
        tester,
        (d) => ContractorFormScreen(homeId: d.home),
        height: 844,
      );
      expect(find.byKey(const Key('contractor-phone')), findsNothing);
      expect(find.text(l10n.moreDetails), findsOneWidget);
    });
  });

  group('the row of a project', () {
    testWidgets('says room, tasks done and what is planned; the gauge reads '
        'the tasks done; a high priority is a warning pill', (tester) async {
      final semantics = tester.ensureSemantics();
      final data = await open(
        tester,
        (d) => const ProjectsScreen(),
        locale: 'fr',
      );
      // A room, "1/2", then what is planned, joined by the middle dot.
      final row = find.byKey(Key('project-${data.project}'));
      expect(row, findsOneWidget);
      final text = tester
          .widgetList<Text>(
            find.descendant(of: row, matching: find.byType(Text)),
          )
          .map((t) => t.data ?? '')
          .firstWhere((t) => t.contains('·'));
      expect(text, matches(RegExp(r'^Kitchen · 1/2 · Prévu .+$')));

      // The gauge says "1/2" to a screen reader, not an empty phrase.
      final gauge = find.descendant(of: row, matching: find.byType(HcProgress));
      expect(gauge, findsOneWidget);
      expect(tester.widget<HcProgress>(gauge).semanticValue, '1/2');
      expect(tester.getSemantics(gauge).value, '1/2');

      // The pill of a high priority is in the tone warning.
      final pill = tester.widget<HcPill>(
        find.descendant(of: row, matching: find.byType(HcPill)).first,
      );
      expect(pill.label, 'Priorité haute');
      expect(pill.tone, HcPillTone.warning);
      semantics.dispose();
    });

    testWidgets('a project with no task has no gauge', (tester) async {
      final data = await open(tester, (d) => const ProjectsScreen());
      expect(
        find.descendant(
          of: find.byKey(Key('project-${data.bare}')),
          matching: find.byType(HcProgress),
        ),
        findsNothing,
      );
    });
  });

  group('See the costs in the fold of Projects', () {
    testWidgets('is there with a budget of the year, and opens Costs', (
      tester,
    ) async {
      await open(tester, (d) => const ProjectsScreen());
      // Folded: not built.
      expect(find.byKey(const Key('projects-see-costs')), findsNothing);
      await openFold(tester, 'projects-more-actions');
      final link = find.byKey(const Key('projects-see-costs'));
      expect(link, findsOneWidget);
      expect(find.text(l10n.seeTheCosts), findsOneWidget);
      await tester.ensureVisible(link);
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(find.byType(BudgetScreen), findsOneWidget);
    });

    testWidgets('is not there without a budget of the year', (tester) async {
      await open(tester, (d) => const ProjectsScreen(), envelope: null);
      await openFold(tester, 'projects-more-actions');
      expect(find.byKey(const Key('envelope-set')), findsOneWidget);
      expect(find.byKey(const Key('projects-see-costs')), findsNothing);
      expect(find.text(l10n.seeTheCosts), findsNothing);
    });
  });

  group('no section is drawn empty', () {
    final projectHeads = [
      l10n.tasksHeading,
      l10n.budgetHeading,
      l10n.quotes,
      l10n.inspiration,
      l10n.projectFiles,
    ];
    final articleHeads = [
      l10n.recordMovement,
      l10n.articleCompatible,
      l10n.articleTasks,
      l10n.suppliers,
      l10n.movements,
    ];
    // The heading draws its text in capitals: found by the text it was given.
    Finder heading(String text) =>
        find.byWidgetPredicate((w) => w is HcSectionHeading && w.text == text);

    testWidgets('a project that is read only and empty has no section title '
        'and no add link', (tester) async {
      await open(
        tester,
        (d) => ProjectScreen(homeId: d.home, projectId: d.bare),
        archived: true,
      );
      for (final title in projectHeads) {
        expect(heading(title), findsNothing, reason: title);
      }
      expect(find.byType(HcSectionHeading), findsNothing);
      for (final key in [
        'project-task-add',
        'line-add',
        'quote-add',
        'link-add',
      ]) {
        expect(find.byKey(Key(key)), findsNothing, reason: key);
      }
    });

    testWidgets('a project that can be written has the title and the add '
        'link of each section', (tester) async {
      await open(
        tester,
        (d) => ProjectScreen(homeId: d.home, projectId: d.bare),
      );
      for (final title in [
        l10n.tasksHeading,
        l10n.budgetHeading,
        l10n.quotes,
        l10n.inspiration,
      ]) {
        expect(heading(title), findsOneWidget, reason: title);
      }
      for (final key in [
        'project-task-add',
        'line-add',
        'quote-add',
        'link-add',
      ]) {
        expect(find.byKey(Key(key)), findsOneWidget, reason: key);
      }
      // No file yet: its section waits for the first one.
      expect(heading(l10n.projectFiles), findsNothing);
    });

    testWidgets('a stock item that is read only and empty has no section '
        'title and no add link', (tester) async {
      await open(
        tester,
        (d) => ArticleScreen(homeId: d.home, articleId: d.article),
        archived: true,
      );
      for (final title in articleHeads) {
        expect(heading(title), findsNothing, reason: title);
      }
      expect(find.byType(HcSectionHeading), findsNothing);
      expect(find.byKey(const Key('supplier-add')), findsNothing);
    });

    testWidgets('a stock item that can be written has the title of the '
        'movement and of the suppliers, and the add link', (tester) async {
      await open(
        tester,
        (d) => ArticleScreen(homeId: d.home, articleId: d.article),
      );
      expect(heading(l10n.recordMovement), findsOneWidget);
      expect(heading(l10n.suppliers), findsOneWidget);
      expect(find.byKey(const Key('supplier-add')), findsOneWidget);
      // Nothing around it yet: no empty list is titled.
      for (final title in [
        l10n.articleCompatible,
        l10n.articleTasks,
        l10n.movements,
      ]) {
        expect(heading(title), findsNothing, reason: title);
      }
    });
  });

  group('the sentence of the year under the gauge of Costs', () {
    testWidgets('says the year, the upkeep planned, what the projects commit '
        'or pay and what is paid, under the gauge', (tester) async {
      await open(tester, (d) => const BudgetScreen());
      final sentence = find.byKey(const Key('envelope-year-sentence'));
      expect(sentence, findsOneWidget);
      final text = tester.widget<Text>(sentence).data!;
      expect(
        text,
        matches(messagePattern(arbMessages('en')['envelopeInYear']!)),
      );
      // The year of the phone, 600 paid on the project and nothing on upkeep.
      expect(text, startsWith('In ${DateTime.now().year}:'));
      expect(text, contains('600'));
      final gauge = tester.getBottomLeft(
        find.byKey(const Key('envelope-gauge')),
      );
      expect(tester.getTopLeft(sentence).dy, greaterThanOrEqualTo(gauge.dy));
    });
  });

  group('putting an existing task in the project', () {
    testWidgets('is in the fold of the project, opens the list of the tasks '
        'free and puts the chosen one in the project', (tester) async {
      await open(
        tester,
        (d) => ProjectScreen(homeId: d.home, projectId: d.project),
        freeTask: true,
      );
      expect(find.byKey(const Key('project-task-attach')), findsNothing);
      await openFold(tester, 'project-more-actions');
      final attach = find.byKey(const Key('project-task-attach'));
      expect(attach, findsOneWidget);
      expect(find.text(l10n.attachTask), findsOneWidget);
      await tester.ensureVisible(attach);
      await tester.tap(attach);
      await tester.pumpAndSettle();
      expect(find.text('Clean the gutters'), findsOneWidget);
      // Only the tasks that are in no project are offered: the ones of this
      // project stay as the single row behind the list.
      expect(find.text('Buy the paint'), findsOneWidget);
      await tester.tap(find.text('Clean the gutters'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(ProjectScreen),
          matching: find.text('Clean the gutters'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('is not offered when no task is free', (tester) async {
      await open(
        tester,
        (d) => ProjectScreen(homeId: d.home, projectId: d.project),
      );
      expect(find.byKey(const Key('project-more-actions')), findsNothing);
    });
  });
}
