// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housecairn_mobile/app.dart';
import 'package:housecairn_mobile/core/app_lock.dart';
import 'package:housecairn_mobile/core/crypto.dart';
import 'package:housecairn_mobile/core/document_source.dart';
import 'package:housecairn_mobile/core/notifier.dart';
import 'package:housecairn_mobile/core/open_facts.dart';
import 'package:housecairn_mobile/core/code_camera.dart';
import 'package:housecairn_mobile/core/photo_source.dart';
import 'package:housecairn_mobile/data/repository.dart';
import 'package:housecairn_mobile/design/icons.dart';
import 'package:housecairn_mobile/design/widgets.dart';
import 'package:housecairn_mobile/domain/guide.dart';
import 'package:housecairn_mobile/domain/photos.dart';
import 'package:housecairn_mobile/domain/templates.dart';
import 'package:housecairn_mobile/core/store.dart';
import 'package:housecairn_mobile/subscription/billing.dart';
import 'package:housecairn_mobile/sync/crypto/keys.dart';
import 'package:housecairn_mobile/sync/family/family_link.dart';
import 'package:housecairn_mobile/sync/mode.dart';
import 'package:housecairn_mobile/ui/rooms.dart' show RoomScreen;
import 'package:housecairn_mobile/ui/item_screens.dart' show ItemScreen;
import 'package:housecairn_mobile/ui/sections.dart';
import 'package:housecairn_mobile/ui/state.dart';
import 'package:housecairn_mobile/ui/task_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'fixture.dart';

/// A phone of 360 logical pixels by 760, the narrowest width of the spec,
/// or of [width].
Future<void> onPhone(
  WidgetTester tester, {
  double textScale = 1,
  double width = 360,
  double height = 760,
}) async {
  tester.view.physicalSize = Size(width * 3, height * 3);
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Starts the app in [locale] on a repository of its own, after [seed] has
/// written its data (none: the first home is made at start). The way to use
/// the app is "alone" unless [firstStart] is set: then none is stored, as on
/// a new install, and the app asks (lot 2c); with homes in [seed] it is the
/// install of a build of lot 2.
Future<AppState> pumpApp(
  WidgetTester tester, {
  String locale = 'en',
  Future<void> Function(Repository repository)? seed,
  PhotoSource? photoSource,
  CodeCamera Function()? codeCamera,
  DocumentSource? documentSource,
  Notifier? notifier,
  UrlOpener? openUrl,
  FileOpener? openFile,
  TextSharer? shareText,
  OpenFactsHttp Function()? openFactsHttp,
  bool firstStart = false,
  Store? store,
  RelayClients? relayClients,
  InstallMark? installMark,
  AppLock? appLock,
  Repository? again,
  Crypto Function()? crypto,
  Future<Uint8List?> Function()? pickBackup,
  StoreBilling? billing,
  String familyRelay = 'https://relay.example.com',
}) async {
  // [again]: the app opened a second time over the same phone (its
  // database), as after the app was closed; the way stays as it was.
  final repository = again ?? await openRepository();
  if (again == null) addTearDown(repository.db.close);
  if (seed != null) await seed(repository);
  if (!firstStart && again == null) {
    await repository.setSyncMode(SyncMode.alone);
  }
  final state = AppState(
    repository,
    photoSource: photoSource,
    codeCamera: codeCamera,
    documentSource: documentSource,
    notifier: notifier,
    // Never a real host: a lookup reads the fake given, else gets no answer.
    openFactsHttp: openFactsHttp ?? () => const NoOpenFacts(),
    lookupPoll: Duration.zero,
    // Synchronous, so that the widget tests do not wait for an isolate.
    photoProcessor: (bytes) async => processPhoto(bytes),
    // Read at once: the asset bundle needs a real event loop.
    loadTemplates: () async =>
        parseTemplates(File('assets/task_templates.yaml').readAsStringSync()),
    loadGuide: () async => readGuideFiles(),
    openUrl: openUrl ?? (_) async => true,
    openFile:
        openFile ?? (_, {required name, required type, origin}) async => true,
    shareText: shareText ?? (_, {origin}) async => true,
    store: store,
    relayClients: relayClients,
    installMark: installMark,
    appLock: appLock,
    crypto: crypto,
    // Never the picker of the system: a test gives the file, or none.
    pickBackup: pickBackup ?? () async => null,
    appVersion: () async => '0.7.0',
    billing: billing,
    familyRelay: familyRelay,
  );
  // The app closed and opened again is a new tree: nothing of the first
  // run (its opening, its screens) is kept.
  if (again != null) await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(HousecairnApp(state: state, locale: Locale(locale)));
  await tester.pumpAndSettle();
  return state;
}

/// The open databases out of reach: every read is offline (no test reaches
/// a real host, docs/adr/0015-barcode-lookup.md).
class NoOpenFacts implements OpenFactsHttp {
  const NoOpenFacts();

  @override
  Future<Uint8List> get(
    Uri url, {
    required String accept,
    required int maxBytes,
  }) async => throw const OpenFactsUnreachable('offline');
}

/// The guide and its glossary, read at once from `design/` (the asset bundle
/// needs a real event loop).
GuideContent readGuideFiles() => GuideContent(
  parseGuide(File('design/guide.json').readAsStringSync()),
  parseGlossary(File('design/glossary.json').readAsStringSync()),
);

/// The first start up to its second step: the first home is named (its
/// default name) and made, and the three ways are shown (docs/adr/0022).
Future<AppState> pumpWays(
  WidgetTester tester, {
  String locale = 'en',
  Future<void> Function(Repository repository)? seed,
}) async {
  final state = await pumpApp(
    tester,
    locale: locale,
    firstStart: true,
    seed: seed,
  );
  await nameFirstHome(tester);
  return state;
}

/// Continue on the first screen of the first start: the home is made with
/// the name in the field, and the ways follow.
Future<void> nameFirstHome(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('first-home-continue')));
  await tester.pumpAndSettle();
}

Finder destination(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

/// Taps the back button of the app bar: the one of material_ui, which
/// `WidgetTester.pageBack` does not know, or on iOS the chevron with the
/// title of the previous page (`HcBackButton`).
Future<void> back(WidgetTester tester) async {
  final ios = find.byKey(const Key('ios-back'));
  await tester.tap(
    ios.evaluate().isNotEmpty
        ? ios
        : find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == 'BackButton',
          ),
  );
  await tester.pumpAndSettle();
}

/// An icon of the app's own set ([HcIcons]).
Finder hcIcon(HcIcons icon) =>
    find.byWidgetPredicate((w) => w is HcIcon && w.icon == icon);

/// A heading of a group of rows, by its text (it shows in capitals).
Finder heading(String text) =>
    find.byWidgetPredicate((w) => w is HcSectionHeading && w.text == text);

/// Taps the add button of key [key], after its list: scrolls the list of the
/// screen until it shows.
Future<void> tapAdd(WidgetTester tester, String key) async {
  final button = find.byKey(Key(key));
  // The vertical list of the screen: a text field has a scrollable of its own,
  // along its line.
  final list = find
      .byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      )
      .last;
  await tester.scrollUntilVisible(button, 200, scrollable: list);
  // The button at the top edge of the list, as far as the list goes: above
  // the bottom bar at large text sizes (a drag past the end would only bounce
  // on iOS).
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

/// [text] in a row of the list All stock (not the section To buy above it).
Finder inList(String text) => find.descendant(
  of: find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith('article-') &&
        (w.key! as ValueKey<String>).value != 'article-add',
  ),
  matching: find.text(text),
);

/// Opens the form of a new task as the "+" of the bar does: the bar, then the
/// entry Task of its sheet (Today has no add button of its own any more).
Future<void> openNewTask(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('nav-add')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('add-entry-task')));
  await tester.pumpAndSettle();
}

/// The round Done button of a row of a list of tasks (`HcDoneCircle`), which
/// has no label on screen: [row] is the row, or any ancestor of it.
Finder doneOf(Finder row) =>
    find.descendant(of: row, matching: find.byType(HcDoneCircle));

/// Unfolds the fold Other actions of the page of a room, which starts closed,
/// when it is not open yet: its buttons are built only then.
Future<void> openRoomActions(WidgetTester tester) async {
  if (find.byKey(const Key('room-report')).evaluate().isNotEmpty) return;
  final fold = find.byKey(const Key('room-more-actions'));
  if (fold.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      fold,
      200,
      scrollable: find
          .descendant(
            of: find.byType(RoomScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
  }
  await tester.ensureVisible(fold);
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(of: fold, matching: find.byType(InkWell)).first,
  );
  await tester.pumpAndSettle();
}

/// The scrollable of the list of the task form (not the one of a field).
Finder _taskFormList() => find
    .descendant(
      of: find.byType(TaskFormScreen),
      matching: find.byType(Scrollable),
    )
    .first;

/// Shows [finder] in the task form, by scrolling its list.
Future<void> seeInTaskForm(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 200, scrollable: _taskFormList());
  await tester.pumpAndSettle();
}

/// Opens the folded section of key [key] of the task form (Repeat, Who,
/// Time and budget, How to do it), when it is not open yet.
Future<void> unfoldTaskSection(WidgetTester tester, String key) async {
  final section = find.byKey(Key(key));
  await seeInTaskForm(tester, section);
  if (tester.state<State<HcFoldSection>>(section).mounted &&
      find
          .descendant(of: section, matching: find.byIcon(Icons.arrow_right))
          .evaluate()
          .isNotEmpty) {
    await tester.tap(
      find.descendant(of: section, matching: find.byIcon(Icons.arrow_right)),
    );
    await tester.pumpAndSettle();
  }
}

/// Saves the task form: its button is at the end of the form.
Future<void> saveTask(WidgetTester tester) async {
  final button = find.byKey(const Key('task-save'));
  await seeInTaskForm(tester, button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

/// Scrolls the list of More until [target] is built and on screen: More is
/// longer than a phone since it has the web's QR labels.
Future<void> scrollMoreTo(WidgetTester tester, Finder target) async {
  final list = find
      .descendant(
        of: find.byType(MoreScreen),
        matching: find.byType(Scrollable),
      )
      .first;
  for (var i = 0; i < 20 && target.evaluate().isEmpty; i++) {
    await tester.drag(list, const Offset(0, -150));
    await tester.pumpAndSettle();
  }
  await tester.ensureVisible(target.first);
  await tester.pumpAndSettle();
}

/// The recovery code on screen, its eight groups joined by hyphens (each group
/// is a text of its own, so that none is cut in two).
String shownRecoveryCode(WidgetTester tester) => [
  for (var i = 1; i <= 8; i++)
    tester
        .widget<Text>(find.byKey(Key('recovery-code-group-$i')))
        .data!
        .replaceAll('-', ''),
].join('-');

/// The step of the recovery code, done as a person does: the code is read on
/// screen, and the two groups asked are typed back as written down. Leaves
/// the screen by the button "I wrote it down".
Future<void> writeCodeDown(WidgetTester tester) async {
  final code = shownRecoveryCode(tester);
  final groups = code.split('-');
  for (final i in [1, 2]) {
    final field = find.byKey(Key('recovery-check-$i'));
    final label = tester
        .widget<HcField>(
          find.ancestor(of: field, matching: find.byType(HcField)),
        )
        .label;
    final number = int.parse(RegExp(r'\d+').firstMatch(label)!.group(0)!);
    await tester.enterText(field, groups[number - 1]);
  }
  await tester.tap(find.byKey(const Key('recovery-code-written')));
  await tester.pumpAndSettle();
}

/// Unfolds the fold More actions of an item (docs/adr/0024), which starts
/// closed: its buttons are built only when it is open.
Future<void> openItemActions(WidgetTester tester) async {
  if (find.byKey(const Key('item-report')).evaluate().isNotEmpty) return;
  final fold = find.byKey(const Key('item-more-actions'));
  await tester.scrollUntilVisible(
    fold,
    200,
    scrollable: find
        .descendant(
          of: find.byType(ItemScreen),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.ensureVisible(fold);
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(of: fold, matching: find.byType(InkWell)).first,
  );
  await tester.pumpAndSettle();
}

/// Unfolds the fold More actions of a screen (docs/adr/0024, 0025) by its
/// key; its buttons are built only when it is open. Does nothing when it is
/// already open.
Future<void> openFold(WidgetTester tester, String key) async {
  final fold = find.byKey(Key(key));
  await tester.scrollUntilVisible(
    fold,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(fold);
  await tester.pumpAndSettle();
  if (find
      .descendant(of: fold, matching: find.byIcon(Icons.arrow_drop_down))
      .evaluate()
      .isNotEmpty) {
    return;
  }
  await tester.tap(
    find.descendant(of: fold, matching: find.byType(InkWell)).first,
  );
  await tester.pumpAndSettle();
}
