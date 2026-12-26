// SPDX-License-Identifier: AGPL-3.0-only

import 'package:cupertino_ui/cupertino_ui.dart' show showCupertinoModalPopup;
import 'package:material_ui/material_ui.dart';

import '../design/icons.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../l10n/app_localizations.dart';
import 'item_screens.dart' show ItemFormScreen, ItemScreen;
import 'project_screens.dart' show ProjectFormScreen, ProjectScreen;
import 'report_screens.dart' show ReportFormScreen;
import 'stock_screens.dart' show ArticleFormScreen, ArticleScreen;
import 'task_screen.dart' show TaskScreen;

/// What the "+" of the bar can add, in the order of the web's sheet
/// (`core/add_menu.py`, web ADR 0104): a task, a problem to report, a piece
/// of equipment, a project, something to restock. Each entry is the form that
/// already exists.
enum AddEntry {
  task(HcIcons.tasks),
  report(HcIcons.flag),
  item(HcIcons.item),
  project(HcIcons.projects),
  article(HcIcons.stock);

  const AddEntry(this.icon);

  final HcIcons icon;

  /// The words of the entry: its name and the line under it.
  (String, String) words(AppLocalizations l10n) => switch (this) {
    task => (l10n.addEntryTask, l10n.addEntryTaskText),
    report => (l10n.addEntryReport, l10n.addEntryReportText),
    item => (l10n.addEntryItem, l10n.addEntryItemText),
    project => (l10n.addEntryProject, l10n.addEntryProjectText),
    article => (l10n.addEntryArticle, l10n.addEntryArticleText),
  };
}

/// The sheet of the "+": the sheet of iOS from the bottom on an iPhone, the
/// bottom sheet of Material on Android (docs/adr/0022). It gives back the
/// entry chosen, or `null` when it is closed with its button, a swipe down, a
/// tap outside or the back of the system.
Future<AddEntry?> showAddSheet(BuildContext context) {
  Widget sheet(BuildContext context) => const _AddSheet();
  if (hcCupertino(Theme.of(context).platform)) {
    return showCupertinoModalPopup<AddEntry>(
      context: context,
      builder: (BuildContext context) =>
          Material(type: MaterialType.transparency, child: sheet(context)),
    );
  }
  return showModalBottomSheet<AddEntry>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: HcColors.surface,
    builder: sheet,
  );
}

class _AddSheet extends StatelessWidget {
  const _AddSheet();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final height = MediaQuery.sizeOf(context).height;
    return ColoredBox(
      key: const Key('add-sheet'),
      color: HcColors.surface,
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: height * 0.85),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(HcSpace.s4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    l10n.navAdd,
                    key: const Key('add-sheet-title'),
                    style: HcText.cardTitle,
                  ),
                ),
                const SizedBox(height: HcSpace.s2),
                HcCardList(
                  children: [
                    for (final entry in AddEntry.values)
                      HcRow(
                        key: Key('add-entry-${entry.name}'),
                        leading: HcIcon(entry.icon, color: HcColors.primary),
                        title: entry.words(l10n).$1,
                        text: entry.words(l10n).$2,
                        onTap: () => Navigator.of(context).pop(entry),
                      ),
                  ],
                ),
                const SizedBox(height: HcSpace.s4),
                OutlinedButton(
                  key: const Key('add-sheet-close'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.addSheetClose),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the form of [entry] for [homeId] on [navigator], the one of the
/// section on screen, so that Back returns to where the person was. A form
/// that makes a record goes on to its page, as the add buttons of the lists
/// do (design guide, After a form).
Future<void> openAddEntry(
  NavigatorState navigator,
  AddEntry entry,
  String homeId,
) async {
  switch (entry) {
    case AddEntry.task:
      await navigator.push(hcRoute(TaskScreen(homeId: homeId)));
    case AddEntry.report:
      await navigator.push(hcRoute(ReportFormScreen(homeId: homeId)));
    case AddEntry.item:
      final id = await navigator.push(
        hcRouteOf<String?>(ItemFormScreen(homeId: homeId, chooseRoom: true)),
      );
      if (id == null || !navigator.mounted) return;
      await navigator.push(hcRoute(ItemScreen(homeId: homeId, itemId: id)));
    case AddEntry.project:
      final id = await navigator.push(
        hcRouteOf<String?>(ProjectFormScreen(homeId: homeId)),
      );
      if (id == null || !navigator.mounted) return;
      await navigator.push(
        hcRoute(ProjectScreen(homeId: homeId, projectId: id)),
      );
    case AddEntry.article:
      final id = await navigator.push(
        hcRouteOf<String?>(ArticleFormScreen(homeId: homeId)),
      );
      if (id == null || !navigator.mounted) return;
      await navigator.push(
        hcRoute(ArticleScreen(homeId: homeId, articleId: id)),
      );
  }
}
