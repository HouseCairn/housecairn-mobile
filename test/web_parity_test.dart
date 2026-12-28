// SPDX-License-Identifier: AGPL-3.0-only

// The rendering of the app against the web application on the same phone:
// 390 x 844 logical pixels (an iPhone), in French, with the data of the web's
// demonstration (`manage.py load_demo_data --language fr`). The web side is
// measured in a headless browser at 390 x 844 CSS pixels by
// tool/web_parity.py, which writes test/parity/web_fr_390.json; this test
// measures the same things on the app's render tree and fails when one
// drifts beyond a small tolerance (docs/adr/0011, "Same rendering as the
// web"). A CSS pixel of the web and a logical pixel of Flutter are the same
// unit on a phone (a point on iOS, a dp on Android).
//
// To look at the screens, write them as images in build/parity/:
//   flutter test --update-goldens --dart-define=PARITY_CAPTURE=true \
//     test/web_parity_test.dart

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/core/clock.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/design/theme.dart';
import 'package:housecairn_mobile/design/tokens.dart';
import 'package:housecairn_mobile/design/widgets.dart';
import 'package:housecairn_mobile/ui/contractor_screens.dart';
import 'package:housecairn_mobile/ui/homes_screen.dart';
import 'package:housecairn_mobile/ui/item_screens.dart';
import 'package:housecairn_mobile/ui/budget_parts.dart';
import 'package:housecairn_mobile/ui/messages.dart';
import 'package:housecairn_mobile/ui/project_screens.dart';
import 'package:housecairn_mobile/ui/report_screens.dart';
import 'package:housecairn_mobile/ui/rooms.dart';
import 'package:housecairn_mobile/ui/stock_screens.dart';
import 'package:housecairn_mobile/ui/occurrence_screen.dart';
import 'package:housecairn_mobile/ui/task_list_screen.dart';
import 'package:housecairn_mobile/ui/task_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/app.dart';
import 'support/fakes.dart';
import 'support/goldens.dart';
import 'support/lot2b.dart';
import 'support/lot3b.dart' show openSection;
import 'support/parity_pin.dart';

const capture = bool.fromEnvironment('PARITY_CAPTURE');

/// The French demonstration home of the web application
/// (`src/housecairn/homes/management/commands/load_demo_data.py`).
class Demo {
  late String home;
  late String utility;
  late String boiler;
  late String machine;
  late String descaling;
  late String plumber;
  late String filter;
  late String shop;
  late String paintProject;
  late String openReport;
  late String doneOccurrence;

  /// The day the web was measured on: the rows' dates are relative to it
  /// (`today` of test/parity/web_fr_390.json).
  Demo(this.webToday);

  final DateTime webToday;

  Future<void> seed(Repository r) async {
    // The clock of the tests stands on the day of the web's measure, and
    // moves a second between two tasks, as the web's demonstration creates
    // them one after the other (rows of one day come in the order created).
    final clock = r.clock as FixedClock;
    clock.advance(
      Duration(days: webToday.difference(asDateTime(r.today())).inDays),
    );
    home = await r.createHome(name: "Maison d'exemple");
    final rooms = <String, String>{};
    for (final (i, (kind, name)) in [
      ('living', 'Salon'),
      ('kitchen', 'Cuisine'),
      ('bathroom', 'Salle de bain'),
      ('hallway', 'Entrée'),
      ('utility', 'Buanderie'),
      ('outdoor', 'Jardin'),
    ].indexed) {
      rooms[name] = await r.createRoom(
        home,
        name: name,
        kind: kind,
        position: i,
      );
    }
    utility = rooms['Buanderie']!;
    boiler = await r.createItem(home, roomId: utility, name: 'Chaudière');
    // The espresso machine of the web's demonstration (`load_demo_data.py`,
    // scenario A), the item its descaling task is on.
    machine = await r.createItem(
      home,
      roomId: rooms['Cuisine']!,
      name: 'Machine expresso',
    );
    plumber = await r.createContractor(
      home,
      name: "Plombier d'exemple",
      trade: 'plumber',
      phone: '+33 1 99 00 12 34',
    );
    final today = r.today();
    for (final (title, room, days) in [
      ('Tester le détecteur de fumée', 'Entrée', -3),
      ('Nettoyer le filtre de la VMC', 'Salle de bain', 0),
      ('Détartrage', 'Cuisine', 0),
      ('Entretien annuel de la chaudière', 'Buanderie', 6),
    ]) {
      final id = await r.createTask(
        home,
        TaskInput(
          title: title,
          dueOn: today.addDays(days),
          roomId: rooms[room],
          itemId: title == 'Détartrage' ? machine : null,
        ),
      );
      if (title == 'Détartrage') descaling = id;
      clock.advance(const Duration(seconds: 1));
    }
    // The two tasks of the web's demonstration beyond the week of Today, and
    // those tool/web_parity.py's instance adds (lot 3c): one done two days ago
    // with its cost and a note, one skipped, one in season (the month of the
    // day, beyond the week) and one hidden until its date gets closer.
    // The people of the history are left out: they come with lot 5.
    for (final (title, room, days) in [
      // The two tasks of the bathroom project of the demonstration, which the
      // project of the app below does not link: the lists show the rows alone.
      ('Choisir le carrelage', 'Salle de bain', 10),
      ('Nettoyer les gouttières', 'Jardin', 12),
      ('Purger les radiateurs', 'Salon', 20),
      ("Déposer l'ancienne baignoire", 'Salle de bain', 30),
    ]) {
      await r.createTask(
        home,
        TaskInput(
          title: title,
          dueOn: today.addDays(days),
          roomId: rooms[room],
        ),
      );
      clock.advance(const Duration(seconds: 1));
    }
    final changed = await r.createTask(
      home,
      TaskInput(
        title: 'Changer la pile du détecteur',
        dueOn: today.addDays(-4),
        roomId: rooms['Entrée'],
      ),
    );
    doneOccurrence = (await r.openOccurrencesOf(changed)).single.id;
    await r.complete(doneOccurrence, on: today.addDays(-2));
    await r.updateOccurrence(
      doneOccurrence,
      actualCost: '12.50',
      note: 'Pile neuve',
    );
    final extinguishers = await r.createTask(
      home,
      TaskInput(
        title: 'Faire vérifier les extincteurs',
        dueOn: today.addDays(-9),
        roomId: rooms['Cuisine'],
      ),
    );
    await r.skip((await r.openOccurrencesOf(extinguishers)).single.id);
    await r.createTask(
      home,
      TaskInput(
        title: 'Traiter la terrasse',
        dueOn: today.addDays(20),
        roomId: rooms['Jardin'],
        season: 'custom',
        seasonStartMonth: webToday.month,
        seasonEndMonth: webToday.month,
      ),
    );
    await r.createTask(
      home,
      TaskInput(
        title: 'Ramoner le conduit',
        dueOn: today.addDays(30),
        roomId: rooms['Salon'],
        hideDaysBefore: 10,
      ),
    );
    // The stock added to the web's demonstration by tool/web_parity.py's
    // instance (its docstring): three articles, a supplier, movements.
    filter = await r.addArticle(
      home,
      const ArticleInput(
        name: 'Filtre de VMC',
        unit: 'piece',
        threshold: '2',
        unitPrice: '12.50',
        storageLocation: 'Garage, étagère 2',
        manufacturerReference: 'F-100',
      ),
    );
    // The water filter of the demonstration's scenario A: in stock for the
    // espresso machine, taken by its descaling task.
    final waterFilter = await r.addArticle(
      home,
      ArticleInput(
        name: 'Filtre à eau',
        unit: 'piece',
        threshold: '1',
        unitPrice: '7.90',
        storageLocation: 'Cuisine, placard du haut',
        itemIds: [machine],
      ),
    );
    await r.recordMovement(
      waterFilter,
      kind: 'entry',
      quantity: '2',
      on: today.addDays(-30),
    );
    await r.addMaterial(descaling, waterFilter, '1');
    shop = await r.addSupplier(
      filter,
      const SupplierInput(
        name: "Magasin d'exemple",
        reference: 'EX-42',
        lastPrice: '12.50',
      ),
    );
    await r.recordMovement(filter, kind: 'entry', quantity: '3');
    await r.recordMovement(filter, kind: 'exit', quantity: '2');
    final battery = await r.addArticle(
      home,
      const ArticleInput(
        name: 'Pile 9 V',
        unit: 'piece',
        threshold: '2',
        storageLocation: 'Entrée, tiroir',
      ),
    );
    await r.recordMovement(battery, kind: 'entry', quantity: '4');
    final paint = await r.addArticle(
      home,
      const ArticleInput(
        name: 'Peinture blanche',
        unit: 'litre',
        storageLocation: 'Garage',
      ),
    );
    await r.recordMovement(paint, kind: 'entry', quantity: '2.5');
    // The projects of the web's demonstration (`load_demo_data.py`), and the
    // open report tool/web_parity.py's instance adds (lot 3b).
    paintProject = await r.createProject(
      home,
      ProjectInput(
        title: 'Repeindre le salon',
        goal: "Murs et plafond, avant l'hiver.",
        status: 'planned',
        estimatedMinutes: 960,
        roomIds: [rooms['Salon']!],
      ),
    );
    for (final (label, nature, planned) in [
      ('Peinture et sous-couche', 'material', '240'),
      ('Peintre (plafond)', 'labour', '650'),
    ]) {
      await r.createLine(
        paintProject,
        LineInput(label: label, nature: nature, planned: planned, paid: '0'),
      );
    }
    await r.createProject(
      home,
      ProjectInput(
        title: 'Refaire la salle de bain',
        priority: 'low',
        roomIds: [rooms['Salle de bain']!],
      ),
    );
    openReport = await r.createReport(
      home,
      title: 'Le robinet de la cuisine fuit',
      roomId: rooms['Cuisine'],
      place: 'Cuisine',
    );
  }
}

/// What is measured on a screen, by the names of the web measures.
typedef Measures = Map<String, Object?>;

Rect rectOf(WidgetTester tester, Finder finder) => tester.getRect(finder);

/// The size a text is drawn at: its style's size through the text scaler.
double drawnSize(WidgetTester tester, Finder text) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: text, matching: find.byType(RichText)).first,
  );
  final size =
      paragraph.text.style?.fontSize ??
      (paragraph.text as TextSpan).children!.first.style!.fontSize!;
  return paragraph.textScaler.scale(size);
}

/// The text style a drawn text has: weight and size through the text scaler.
({double size, int weight, double line}) drawnStyle(
  WidgetTester tester,
  Finder text,
) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: text, matching: find.byType(RichText)).first,
  );
  final style =
      paragraph.text.style ??
      (paragraph.text as TextSpan).children!.first.style!;
  final size = paragraph.textScaler.scale(style.fontSize!);
  return (
    size: size,
    weight: (style.fontWeight ?? FontWeight.w400).value,
    line: size * (style.height ?? 1),
  );
}

/// A text drawn with one of the app's row styles.
Finder withStyle(TextStyle style) =>
    find.byWidgetPredicate((w) => w is Text && w.style == style);

/// The rows `tool/web_parity.py` reads as `.task-row`: a task row, or a line
/// of the history (an `HcRow` keyed `history-<id>`).
Finder taskRows() => find.byWidgetPredicate(
  (w) =>
      w is HcTaskRow ||
      (w is HcRow &&
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('history-')),
);

/// What a list shows, section by section, as `tool/web_parity.py` reads the
/// web's `section` elements: the heading (in capitals, with its count), then
/// for each row its title, its place, its pills and its height.
List<Map<String, Object?>> sectionsOf(WidgetTester tester) {
  String text(Finder f) => tester.widget<Text>(f.first).data ?? '';
  Map<String, Object?> rowOf(Element row) {
    final within = find.byWidget(row.widget);
    final title = find.descendant(
      of: within,
      matching: withStyle(HcText.rowTitle),
    );
    final rowText = find.descendant(
      of: within,
      matching: withStyle(HcText.rowText),
    );
    return {
      'title': text(title),
      'text': rowText.evaluate().isEmpty ? '' : text(rowText),
      'pills': [
        for (final pill
            in find
                .descendant(of: within, matching: find.byType(HcPill))
                .evaluate())
          tester.widget<HcPill>(find.byWidget(pill.widget)).label,
      ],
      'height': tester.getRect(within).height,
      'title_lines':
          (tester.getSize(title).height /
                  (HcFont.sizeBase * HcComponent.rowLineHeight))
              .round(),
    };
  }

  final headings = find.byType(HcSectionHeading).evaluate().toList();
  final lists = find
      .byType(HcCardList)
      .evaluate()
      .where(
        (l) => find
            .descendant(of: find.byWidget(l.widget), matching: taskRows())
            .evaluate()
            .isNotEmpty,
      )
      .toList();
  if (lists.isEmpty) return [];
  // A list with no heading (all the tasks, the history): its rows are one
  // section without a title, as `tool/web_parity.py` reads it.
  if (headings.isEmpty) {
    return [
      {
        'heading': '',
        'rows': [for (final row in taskRows().evaluate()) rowOf(row)],
      },
    ];
  }
  return [
    for (var i = 0; i < headings.length && i < lists.length; i++)
      {
        'heading': text(
          find.descendant(
            of: find.byWidget(headings[i].widget),
            matching: find.byType(Text),
          ),
        ),
        'rows': [
          for (final row
              in find
                  .descendant(
                    of: find.byWidget(lists[i].widget),
                    matching: taskRows(),
                  )
                  .evaluate())
            rowOf(row),
        ],
      },
  ];
}

Measures measure(
  WidgetTester tester, {
  String? rowTitle,
  String? add,
  bool done = false,
  bool field = false,
}) {
  final m = <String, Object?>{};
  // The title is the `h1` at the top of the content (HcLargeTitle, lot D4),
  // or, on the page of a task, under its pills (design lot D2). Once
  // scrolled to the end of a long screen (measureLong), the title is away:
  // the measure taken at the top has it.
  final large = find.byKey(const Key('page-title'));
  final inPage = withStyle(HcText.pageTitle);
  if (large.evaluate().isNotEmpty) {
    m['h1_font'] = drawnSize(tester, large.last);
  } else if (inPage.evaluate().isNotEmpty) {
    m['h1_font'] = drawnSize(tester, inPage.first);
  }
  m['nav_height'] = rectOf(tester, find.byType(NavigationBar)).height;
  if (rowTitle != null) {
    m['row_title_font'] = drawnSize(tester, find.text(rowTitle).first);
  }
  // The styles of the rows, of the headings and of the pills, wherever the
  // screen has them: the size, the weight and the line height are the web's.
  for (final (name, finder) in [
    ('row_title', withStyle(HcText.rowTitle)),
    ('row_text', withStyle(HcText.rowText)),
    (
      'pill',
      find.descendant(of: find.byType(HcPill), matching: find.byType(Text)),
    ),
    (
      'h2',
      find.descendant(
        of: find.byType(HcSectionHeading),
        matching: find.byType(Text),
      ),
    ),
  ]) {
    if (finder.evaluate().isEmpty) continue;
    final style = drawnStyle(tester, finder.first);
    m['${name}_font'] = style.size;
    m['${name}_weight'] = style.weight;
    if (name.startsWith('row_')) m['${name}_line'] = style.line;
  }
  final rows = taskRows();
  if (rows.evaluate().isNotEmpty) {
    m['row_height'] = rectOf(tester, rows.first).height;
  }
  m['sections'] = sectionsOf(tester);
  final cards = find.byType(HcCardList);
  if (cards.evaluate().isNotEmpty) {
    m['content_left'] = rectOf(tester, cards.first).left;
  } else if (find.byType(HcCard).evaluate().isNotEmpty) {
    m['content_left'] = rectOf(tester, find.byType(HcCard).first).left;
  } else if (find.byType(HcField).evaluate().isNotEmpty) {
    // A form: the web's `.card` holds the fields, the app has them on the page.
    m['content_left'] = rectOf(tester, find.byType(HcField).first).left;
  }
  if (done) {
    final button = find.widgetWithText(FilledButton, 'Fait').first;
    final r = rectOf(tester, button);
    m['done_button'] = {'w': r.width, 'h': r.height};
    m['done_font'] = drawnSize(tester, find.text('Fait').first);
  }
  if (add != null) {
    final label = find.text(add);
    final button = find
        .ancestor(
          of: label,
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        )
        .first;
    final floating = find
        .ancestor(of: label, matching: find.byType(FloatingActionButton))
        .evaluate()
        .isNotEmpty;
    final r = floating
        ? rectOf(
            tester,
            find
                .ancestor(
                  of: label,
                  matching: find.byType(FloatingActionButton),
                )
                .first,
          )
        : rectOf(tester, button);
    m['add_button'] = {'x': r.left, 'w': r.width, 'h': r.height};
    m['add_font'] = drawnSize(tester, label);
    m['add_in_flow'] =
        !floating &&
        find
            .ancestor(of: label, matching: find.byType(Scrollable))
            .evaluate()
            .isNotEmpty;
    // The gap to the list above it, as the web's margin between the two.
    final above = [
      for (final e in [
        ...cards.evaluate(),
        ...find.byType(HcEmpty).evaluate(),
        // The line of the hidden tasks, which the web's button follows.
        ...find.byKey(const Key('tasks-hidden')).evaluate(),
      ])
        if (tester.getRect(find.byElementPredicate((x) => x == e)).bottom <=
            r.top + 0.5)
          tester.getRect(find.byElementPredicate((x) => x == e)).bottom,
    ];
    m['add_gap'] = above.isEmpty || floating
        ? null
        : r.top - above.reduce((a, b) => a > b ? a : b);
  }
  if (field) {
    final decorator = find.byType(InputDecorator).first;
    m['field_height'] = rectOf(tester, decorator).height;
    // A search field has no label above it (a screen reader reads it).
    if (find.byType(HcField).evaluate().isNotEmpty) {
      final label = find.descendant(
        of: find.byType(HcField).first,
        matching: find.byType(Text),
      );
      m['label_font'] = drawnSize(tester, label.first);
    }
  }
  return m;
}

/// A screen of the app, how it opens, and what to measure on it.
typedef Screen = ({
  String name,
  Future<void> Function(WidgetTester, Demo) open,
  FutureOr<Measures> Function(WidgetTester) measure,
});

/// Measures a screen longer than the phone in two places: at the top, then
/// scrolled to [add] (a list builds only what is near the screen); a measure
/// taken at the top wins.
Future<Measures> measureLong(
  WidgetTester tester, {
  required String add,
  bool field = false,
}) async {
  final top = measure(tester, field: field);
  await tester.scrollUntilVisible(
    find.text(add),
    300,
    scrollable: find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .last,
  );
  await tester.pumpAndSettle();
  final bottom = measure(tester, add: add);
  // Back to the top, for the capture.
  await tester.fling(
    find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .last,
    const Offset(0, 4000),
    4000,
  );
  await tester.pumpAndSettle();
  return {
    for (final key in {...top.keys, ...bottom.keys})
      key: top[key] ?? bottom[key],
  };
}

/// Measures a list longer than the phone on a view tall enough to build it
/// whole (a list builds only what is near the screen, and the sections of
/// a long list would be measured by halves), then puts the phone back.
Future<Measures> measureTall(
  WidgetTester tester, {
  required String add,
  bool field = false,
  bool done = false,
  String? rowTitle,
}) async {
  final size = tester.view.physicalSize;
  tester.view.physicalSize = Size(size.width, size.height * 4);
  await tester.pumpAndSettle();
  final m = measure(
    tester,
    add: add,
    field: field,
    done: done,
    rowTitle: rowTitle,
  );
  tester.view.physicalSize = size;
  await tester.pumpAndSettle();
  return m;
}

final screens = <Screen>[
  (
    name: 'today',
    open: (tester, demo) async {},
    measure: (t) => measureTall(
      t,
      rowTitle: 'Tester le détecteur de fumée',
      add: 'Ajouter une tâche',
      done: true,
    ),
  ),
  (
    name: 'task_form',
    open: (tester, demo) => openScreen(tester, TaskScreen(homeId: demo.home)),
    measure: (t) => measure(t, field: true),
  ),
  (
    name: 'tasks',
    open: (tester, demo) =>
        openScreen(tester, TaskListScreen(homeId: demo.home)),
    measure: (t) =>
        measureTall(t, add: 'Ajouter une tâche', field: true, done: true),
  ),
  (
    name: 'history',
    open: (tester, demo) async {
      await openScreen(tester, TaskListScreen(homeId: demo.home));
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('tasks-status')),
          matching: find.text('Faites'),
        ),
      );
      await tester.pumpAndSettle();
    },
    measure: (t) => measure(t, field: true),
  ),
  (
    name: 'occurrence_form',
    open: (tester, demo) => openScreen(
      tester,
      OccurrenceScreen(homeId: demo.home, occurrenceId: demo.doneOccurrence),
    ),
    measure: (t) => measure(t, field: true),
  ),
  (
    name: 'homes',
    open: (tester, demo) => openScreen(tester, const HomesScreen()),
    measure: (t) =>
        measure(t, rowTitle: "Maison d'exemple", add: 'Ajouter un logement'),
  ),
  (
    name: 'rooms',
    open: (tester, demo) => openRooms(tester, 'Pièces'),
    measure: (t) => measure(t, rowTitle: 'Salon', add: 'Ajouter une pièce'),
  ),
  (
    name: 'room',
    open: (tester, demo) =>
        openScreen(tester, RoomScreen(homeId: demo.home, roomId: demo.utility)),
    // Taller than the phone since the record has its QR label button, as
    // the web's (`labels/_tools.html`).
    measure: (t) => measureTall(t, add: 'Ajouter une tâche'),
  ),
  (
    name: 'room_form',
    open: (tester, demo) =>
        openScreen(tester, RoomFormScreen(homeId: demo.home)),
    measure: (t) => measure(t, field: true),
  ),
  (
    name: 'item',
    open: (tester, demo) =>
        openScreen(tester, ItemScreen(homeId: demo.home, itemId: demo.machine)),
    measure: (t) => measure(t, add: 'Ajouter une tâche'),
  ),
  (
    name: 'item_form',
    open: (tester, demo) => openScreen(
      tester,
      ItemFormScreen(homeId: demo.home, roomId: demo.utility),
    ),
    measure: (t) => measure(t, field: true),
  ),
  (
    name: 'contractors',
    open: (tester, demo) => openScreen(tester, const ContractorsScreen()),
    measure: (t) => measure(
      t,
      rowTitle: "Plombier d'exemple",
      // The app says Artisans since the shared lexicon; the pinned web
      // reference (test/parity/web_fr_390.json) still says "Ajouter un
      // intervenant". Only this finder differs: the measures are compared as
      // before. Remove this note when the reference is measured again at a
      // web release that says Artisans.
      add: 'Ajouter un artisan',
    ),
  ),
  (
    name: 'contractor_form',
    open: (tester, demo) =>
        openScreen(tester, ContractorFormScreen(homeId: demo.home)),
    measure: (t) => measure(t, field: true),
  ),
  (
    name: 'stock',
    open: (tester, demo) async {
      await openStock(tester);
    },
    measure: (t) =>
        measure(t, rowTitle: 'Filtre de VMC', add: 'Ajouter un article'),
  ),
  // The Equipment tab (every item of the home), which the web has since
  // v0.4.0: measured alone at the pinned release (`tool/web_parity.py --only
  // equipment`), the other screens keeping the measure the reference names
  // in `carried`.
  (
    name: 'equipment',
    open: (tester, demo) async {
      await openRooms(tester, 'Pièces');
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('rooms-tabs')),
          matching: find.text('Équipements'),
        ),
      );
      await tester.pumpAndSettle();
    },
    measure: (t) => measure(
      t,
      rowTitle: 'Chaudière',
      add: 'Ajouter un équipement',
      field: true,
    ),
  ),
  (
    name: 'article',
    open: (tester, demo) => openScreen(
      tester,
      ArticleScreen(homeId: demo.home, articleId: demo.filter),
    ),
    measure: (t) => measureLong(t, add: 'Ajouter un fournisseur', field: true),
  ),
  (
    name: 'article_form',
    open: (tester, demo) =>
        openScreen(tester, ArticleFormScreen(homeId: demo.home)),
    measure: (t) => measure(t, field: true),
  ),
  (
    name: 'supplier_form',
    open: (tester, demo) => openScreen(
      tester,
      SupplierFormScreen(homeId: demo.home, articleId: demo.filter),
    ),
    measure: (t) => measure(t, field: true),
  ),
  (
    name: 'projects',
    open: (tester, demo) => openSection(tester, 'Projets'),
    measure: (t) => measure(t, add: 'Ajouter un projet'),
  ),
  (
    name: 'project',
    open: (tester, demo) => openScreen(
      tester,
      ProjectScreen(homeId: demo.home, projectId: demo.paintProject),
    ),
    measure: (t) => measure(t),
  ),
  (
    name: 'project_form',
    open: (tester, demo) =>
        openScreen(tester, ProjectFormScreen(homeId: demo.home)),
    measure: (t) => measure(t, field: true),
  ),
  (
    name: 'budget',
    open: (tester, demo) => openSection(tester, 'Budget'),
    measure: (t) => measure(t),
  ),
  (
    name: 'reports',
    open: (tester, demo) =>
        openScreen(tester, ReportsScreen(homeId: demo.home)),
    measure: (t) => measure(t, add: 'Signaler un problème'),
  ),
  (
    name: 'report_form',
    open: (tester, demo) =>
        openScreen(tester, ReportFormScreen(homeId: demo.home)),
    measure: (t) => measure(t, field: true),
  ),
];

/// Tolerances, in logical pixels: a font size is exact; a box may differ by
/// the rounding of the web's line boxes.
const fontTolerance = 0.01;
const boxTolerance = 1.5;

/// The measures the app keeps apart from the web on purpose, with the
/// reason, and the value the app must have instead (docs/adr/0011).
const adaptations = <String, ({double app, String why})>{
  // 48, the touch target of Android and of the app (accessibility), where
  // the web's buttons are 44 high plus their border (45.19).
  'add_button.h': (app: 48, why: 'touch target of 48 dp'),
  // NavigationBar of 64 dp, plus the line above it; the web's bar is 64 px
  // with its line and the safe area, which the app's Scaffold adds itself.
  'nav_height': (app: 64, why: 'bar of the platform'),
  // Fields are 48 high, the touch target, where the web's are 50 (padding
  // and a line height of 1.5); the text inside has the same size.
  'field_height': (app: 48, why: 'touch target of 48 dp'),
};

/// Words the app already says as the shared lexicon does, ahead of the web
/// release this reference was measured on: the reference is a measure of
/// that release and is not edited by hand. Remove an entry when the measure
/// is taken again at a web release that says the new word.
const _aheadOfTheWeb = <String, String>{'Ignorée': 'Passée'};

/// Measures one side lacks on purpose, `<screen>.<measure>`, with the reason.
const absences = <String, String>{
  'rooms.label_font':
      'the web has a search field above the rooms; the app has no search yet',
  'stock.label_font': 'the search field of the web has a label only for screen readers, and the app\'s has none above it: this test reads the labels drawn above fields',
  'tasks.label_font': 'the web reference was recorded with a select above the list; the search field has no label drawn above it, on either side now',
  'history.label_font': 'the web reference was recorded with a select above the list; the search field has no label drawn above it, on either side now',
  'room_form.h2_font':
      'the memory of the room is in this form, a screen of its own on the web',
  'room_form.h2_weight':
      'the memory of the room is in this form, a screen of its own on the web',
  'item_form.h2_font': 'the links and the contract are in this form, screens of their own on the web',
  'item_form.h2_weight': 'the links and the contract are in this form, screens of their own on the web',
  'projects.label_font': 'the web has a search field and filters above the projects; the app has the tabs only',
  'projects.field_height': 'the web has a search field and filters above the projects; the app has the tabs only',
  'project.label_font': 'the web adds a line, a quote or a task by forms on the page; the app opens a form',
  'project.field_height': 'the web adds a line, a quote or a task by forms on the page; the app opens a form',
  'budget.label_font':
      'the web chooses the year in a select; the app by the arrows of the year',
  'budget.field_height':
      'the web chooses the year in a select; the app by the arrows of the year',
  'reports.pill_font':
      'the web filters the reports by links in pills; the app by tabs',
  'reports.pill_weight':
      'the web filters the reports by links in pills; the app by tabs',
};

/// Measures of one screen the app keeps apart from the web on purpose,
/// `<screen>.<measure>`, with the value the app must have and the reason.
const screenAdaptations = <String, ({double app, String why})>{
  'projects.add_gap': (
    app: 12,
    why:
        'the web\'s button sits right under "Compare the checked projects", '
        'which the app does not have: 12 under the list, as on other screens',
  ),
};

/// Rows whose title takes a second line in the app, with the reason: the
/// row has the menu of skip and postpone (48 dp, the touch target) that the
/// web's row does not have, so the title has 36 dp less. The height must be
/// the web's plus one line of the title.
const menuWraps = <String>{'Entretien annuel de la chaudière'};

void main() {
  final reference = jsonDecode(
    File('test/parity/web_fr_390.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final web = reference['screens'] as Map<String, dynamic>;
  final webToday = DateTime.parse(reference['today'] as String);
  final results = <String, Measures>{};

  setUpAll(() async {
    useTolerantGoldens();
    await loadAppFonts();
  });

  tearDownAll(() {
    final out = Directory('build/parity')..createSync(recursive: true);
    File('${out.path}/app_fr_390.json')
        .writeAsStringSync(const JsonEncoder.withIndent(' ').convert(results));
  });

  test('the reference names the release each screen was measured at', () {
    final pin =
        (jsonDecode(File('tool/web_alignment.json').readAsStringSync())
                as Map<String, dynamic>)['elements']['web_parity']
            as Map<String, dynamic>;
    final measured = reference['web'] as Map<String, dynamic>;
    expect(
      (measured['release'], measured['commit']),
      (pin['release'], pin['commit']),
    );
    final carried = reference['carried'] as Map<String, dynamic>?;
    final kept = {...?(carried?['screens'] as List?)?.cast<String>()};
    // A screen carried from an earlier release is one the reference has, and
    // never the Equipment tab, which that release did not have.
    expect(web.keys.toSet().containsAll(kept), isTrue);
    expect(kept, isNot(contains('equipment')));
    expect(carried?['commit'], isNot(pin['commit']));
    // Every screen of this test has its measure.
    expect(web.keys.toSet(), containsAll(screens.map((s) => s.name)));
  });

  group('pills of state', () {
    final pills = (jsonDecode(
      File('test/parity/web_pills_fr_390.json').readAsStringSync(),
    ) as Map<String, dynamic>);
    final measured = pills['pills'] as Map<String, dynamic>;

    test('the measure is of the web release the app is aligned on', () {
      final web = pills['web'] as Map<String, dynamic>;
      expect(
        parityReleases(),
        contains((web['release'], web['commit'])),
        reason:
            'the pin of web_parity moved: measure again with '
            'tool/web_parity_pills.py',
      );
    });

    // `rgb(r, g, b)` or `rgba(r, g, b, a)` of a computed style, as a colour
    // (`null`: transparent).
    Color? cssColor(String css) {
      final parts = RegExp(r'\d+(\.\d+)?')
          .allMatches(css)
          .map((m) => double.parse(m[0]!))
          .toList();
      if (parts.length == 4 && parts[3] == 0) return null;
      return Color.fromARGB(
        255,
        parts[0].round(),
        parts[1].round(),
        parts[2].round(),
      );
    }

    HcPillTone tone(String key) {
      final [kind, status] = key.split('.');
      return kind == 'reports'
          ? reportStatusTone(status)
          : projectStatusTone(status);
    }

    // What the pill draws: the colour of its text, of its fill and of its
    // border (a ghost pill has no fill and a border).
    Future<void> expectDrawnAs(
      WidgetTester tester,
      Finder pill,
      Map<String, dynamic> web,
      String what,
    ) async {
      final text = tester.widget<Text>(
        find.descendant(of: pill, matching: find.byType(Text)),
      );
      final box = tester.widget<DecoratedBox>(
        find.descendant(of: pill, matching: find.byType(DecoratedBox)).first,
      );
      final decoration = box.decoration as BoxDecoration;
      final border = decoration.border;
      expect(
        text.style!.color,
        cssColor(web['color'] as String),
        reason: '$what: colour of the text',
      );
      expect(
        decoration.color,
        cssColor(web['background'] as String),
        reason: '$what: fill',
      );
      final webBorder = web['border_width'] != '0px';
      expect(border != null, webBorder, reason: '$what: border');
      if (border != null) {
        expect(
          (border as Border).top.color,
          cssColor(web['border_color'] as String),
          reason: '$what: colour of the border',
        );
      }
    }

    for (final entry in measured.entries) {
      testWidgets('${entry.key}: a pill of the colours of the web', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: housecairnTheme(),
            home: Scaffold(
              body: Center(child: HcPill('x', tone: tone(entry.key))),
            ),
          ),
        );
        await expectDrawnAs(
          tester,
          find.byType(HcPill),
          entry.value as Map<String, dynamic>,
          entry.key,
        );
      });
    }

    testWidgets('the screens give their pill the tone of the web', (
      tester,
    ) async {
      await onPhone(tester, width: 390, height: 844);
      final demo = Demo(webToday);
      final state = await pumpApp(
        tester,
        locale: 'fr',
        seed: demo.seed,
        notifier: FakeNotifier(),
      );
      await state.choose(demo.home);
      await tester.pumpAndSettle();
      await openScreen(
        tester,
        ReportScreen(homeId: demo.home, reportId: demo.openReport),
      );
      await expectDrawnAs(
        tester,
        find.byType(HcPill),
        measured['reports.open'] as Map<String, dynamic>,
        'the open report',
      );
      await openScreen(
        tester,
        ProjectScreen(homeId: demo.home, projectId: demo.paintProject),
      );
      await expectDrawnAs(
        tester,
        find.byType(HcPill).first,
        measured['projects.planned'] as Map<String, dynamic>,
        'the planned project',
      );
    });
  });

  // Screens the app draws as the web of a later release does, which the pinned
  // measure does not know: measured again when the pin moves to a release that
  // has them (docs/adr/0022).
  const ahead = {
    'rooms':
        'Home has room tiles since web ADR 0104; the pinned measure is the '
        'list of rooms',
    // The screens of the validated mock-up (docs/adr/0023), which the web has
    // drawn since its #274, after the pinned v0.7.0: the rows of tasks end in
    // a round Done button, Today starts with the state of the home and has
    // sections by week, Stock starts with what is to buy, a room is a page of
    // bands and rows. Each is checked by the tests of its own screen
    // (navigation_refonte, screens_3c, record_pages, task_page, screens_3a)
    // until the pin moves to the release that has them.
    'today':
        'To do has the state banner, sections by week and the round Done '
        'button of the mock-up; the pinned measure has the button Fait',
    'tasks':
        'The list of all the tasks has the rows of To do, with the round Done '
        'button; the pinned measure has the button Fait',
    'room':
        'A room is the page of the mock-up (its rows of To do, bands, a fold '
        'of other actions); the pinned measure is the page of its sections',
    'item':
        'The tasks of an item are the rows of To do, with the round Done '
        'button; the pinned measure has the button Fait',
    'stock':
        'Stock has its line of introduction and the section To buy above All '
        'stock; the pinned measure has the list only',
    // The screens drawn as the web has drawn them since its #278 and #285
    // (docs/adr/0025): the actions of a stock item in one fold, the empty
    // lists not drawn. Checked until the pin moves by refonte11_behaviours_test
    // ('no section is drawn empty': a stock item that is read only and empty
    // has no section title, one that can be written has the movement and the
    // suppliers with their add link) and by the tests of the screen
    // (record_pages, screens_3a).
    'article':
        'A stock item has its other gestures in one fold and no empty lists; '
        'the pinned measure has the action row and the empty lists',
  };

  for (final screen in screens) {
    testWidgets(
      '${screen.name} renders as the web at 390 px',
      skip: ahead.containsKey(screen.name),
      (tester) async {
        await onPhone(tester, width: 390, height: 844);
        final demo = Demo(webToday);
        final state = await pumpApp(
          tester,
          locale: 'fr',
          seed: demo.seed,
          notifier: FakeNotifier(),
        );
        await state.choose(demo.home);
        await tester.pumpAndSettle();
        await screen.open(tester, demo);
        final app = results[screen.name] = await screen.measure(tester);
        if (capture) {
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('../build/parity/app_${screen.name}.png'),
          );
        }
        final w = web[screen.name] as Map<String, dynamic>;
        final failures = <String>[];
        // A measure taken on one side only is a failure, unless `absences`
        // names it with its reason: a screen that lacks what the web has, or
        // has what the web lacks, is not the same screen.
        void compare(
          String key,
          Object? appValue,
          Object? webValue,
          double tol,
        ) {
          if (appValue == null && webValue == null) return;
          final absent = absences['${screen.name}.$key'];
          if (appValue == null || webValue == null) {
            if (absent == null) {
              failures.add(
                '$key: measured on one side only (app $appValue, web $webValue)',
              );
            }
            return;
          }
          if (absent != null) {
            failures.add(
              '$key: listed in `absences` ($absent) but measured on both sides',
            );
            return;
          }
          final expected =
              screenAdaptations['${screen.name}.$key']?.app ??
              adaptations[key]?.app ??
              (webValue as num).toDouble();
          final actual = (appValue as num).toDouble();
          if ((actual - expected).abs() > tol) {
            failures.add(
              '$key: app $actual, expected $expected (web $webValue)',
            );
          }
        }

        for (final key in [
          'h1_font',
          'h2_font',
          'row_title_font',
          'row_text_font',
          'pill_font',
          'done_font',
          'add_font',
          'label_font',
        ]) {
          compare(key, app[key], w[key], fontTolerance);
        }
        for (final key in [
          'h2_weight',
          'row_title_weight',
          'row_text_weight',
          'pill_weight',
        ]) {
          compare(key, app[key], w[key], 0);
        }
        for (final key in ['row_title_line', 'row_text_line']) {
          compare(key, app[key], w[key], fontTolerance);
        }
        for (final key in [
          'nav_height',
          'content_left',
          'field_height',
          'row_height',
        ]) {
          compare(key, app[key], w[key], boxTolerance);
        }
        if (w['done_button'] != null) {
          final a = app['done_button']! as Map<String, Object?>;
          final b = w['done_button'] as Map<String, dynamic>;
          compare('done_button.h', a['h'], b['h'], boxTolerance);
          compare('done_button.w', a['w'], b['w'], 4);
        }
        if (w['add_button'] != null) {
          expect(app['add_button'], isNotNull, reason: 'no add button');
          final a = app['add_button']! as Map<String, Object?>;
          final b = w['add_button'] as Map<String, dynamic>;
          compare('add_button.x', a['x'], b['x'], boxTolerance);
          // A label's width depends on the shaping of the font (a variable font on
          // the web, static weights in the app): 4 px.
          compare('add_button.w', a['w'], b['w'], 4);
          compare('add_button.h', a['h'], b['h'], boxTolerance);
          compare('add_gap', app['add_gap'], w['add_gap'], boxTolerance);
          if (app['add_in_flow'] != true) {
            failures.add('add_button: floating, the web has it after the list');
          }
        }
        // What the list shows, section by section: the words and the heights.
        final webSections = w['sections'] as List<dynamic>;
        final appSections = app['sections']! as List<Map<String, Object?>>;
        if (webSections.length != appSections.length) {
          failures.add(
            'sections: ${appSections.length} in the app, ${webSections.length} on the web',
          );
        } else {
          for (final (i, ws) in webSections.indexed) {
            final as = appSections[i];
            if (as['heading'] != ws['heading']) {
              failures.add(
                'section $i heading: app "${as['heading']}", web "${ws['heading']}"',
              );
            }
            final webRows = ws['rows'] as List<dynamic>;
            final appRows = as['rows']! as List<Map<String, Object?>>;
            if (webRows.length != appRows.length) {
              failures.add(
                'section $i: ${appRows.length} rows in the app, ${webRows.length} on the web',
              );
              continue;
            }
            for (final (k, wr) in webRows.indexed) {
              final ar = appRows[k];
              for (final field in ['title', 'text']) {
                if (ar[field] != wr[field]) {
                  failures.add(
                    'section $i row $k $field: app "${ar[field]}", web "${wr[field]}"',
                  );
                }
              }
              final webPills = [
                for (final pill in wr['pills'] as List)
                  _aheadOfTheWeb.entries.fold<String>(
                    pill as String,
                    (text, e) => text.replaceFirst(e.key, e.value),
                  ),
              ];
              if (ar['pills'].toString() != webPills.toString()) {
                failures.add(
                  'section $i row $k pills: app ${ar['pills']}, web ${wr['pills']}',
                );
              }
              final wraps = menuWraps.contains(wr['title']);
              if (wraps && ar['title_lines'] != 2) {
                failures.add(
                  'section $i row $k: listed in `menuWraps`, but its title has ${ar['title_lines']} line(s)',
                );
              }
              // Rows after the first have the border of the list above them.
              compare(
                'section $i row $k height',
                ar['height'],
                (wr['height'] as num) +
                    (wraps ? HcFont.sizeBase * HcComponent.rowLineHeight : 0),
                boxTolerance,
              );
            }
          }
        }
        expect(failures, isEmpty, reason: failures.join('\n'));
      },
    );
  }
}
