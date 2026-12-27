// SPDX-License-Identifier: AGPL-3.0-only

import 'package:material_ui/material_ui.dart';

import '../data/repository.dart';
import '../design/widgets.dart';
import '../domain/day.dart';
import '../domain/recurrence.dart' as recurrence;
import '../l10n/app_localizations.dart';
import 'choices.dart';
import 'messages.dart';
import 'occurrence_actions.dart';
import 'task_screen.dart';

enum _RowAction { skip, postpone }

/// A row of a list of open tasks (`tasks/_occurrence_row.html`): the task,
/// its home on All homes, its date and how often it repeats in pills, Done
/// as a round button in one tap, and skip and postpone on a long press (and
/// as actions for screen readers); the page of the task has them as buttons.
class OpenTaskRow extends StatelessWidget {
  const OpenTaskRow({
    super.key,
    required this.entry,
    required this.today,
    this.namesHome = false,
  });

  final TodayEntry entry;
  final Day today;
  final bool namesHome;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final due = entry.dueOn;
    final place = [
      if (namesHome) entry.home.name,
      ?entry.roomName,
      ?entry.itemName,
    ];
    void skip() => markSkipped(context, entry.occurrence.id, entry.task.title);
    void postpone() =>
        postponeOccurrence(context, entry.occurrence.id, entry.task.title);
    Future<void> menu() async {
      final action = await showDialog<_RowAction>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(entry.task.title),
          children: [
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(_RowAction.postpone),
              child: Text(l10n.actionPostpone),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(_RowAction.skip),
              child: Text(l10n.actionSkip),
            ),
          ],
        ),
      );
      switch (action) {
        case _RowAction.skip:
          skip();
        case _RowAction.postpone:
          postpone();
        case null:
      }
    }

    final task = entry.task;
    return HcTaskRow(
      key: Key('today-${entry.occurrence.id}'),
      title: task.title,
      // The room and the item under the title, as the web's row; on All
      // homes, the home first.
      text: place.isEmpty ? null : place.join(' · '),
      pill: duePill(
        context,
        due,
        today,
        postponed: entry.occurrence.status == 'postponed',
      ),
      // After the date, how often the task comes back, and a ghost pill
      // when it comes from a report with a photo.
      extraPills: [
        if (task.repeatMode != recurrence.once)
          HcPill(
            everyLabel(l10n, task.repeatInterval, task.repeatUnit),
            key: Key('today-repeat-${entry.occurrence.id}'),
            tone: HcPillTone.success,
          ),
        if (entry.hasReportPhoto)
          HcPill(
            l10n.reportPhotoPill,
            key: Key('today-photo-${entry.occurrence.id}'),
            tone: HcPillTone.ghost,
          ),
      ],
      overdue: due != null && due < today,
      strongDone: due != null && due <= today,
      doneLabel: l10n.actionDone,
      onDone: () => markDone(context, entry.occurrence.id, entry.task.title),
      onTap: () => Navigator.of(
        context,
      ).push(hcRoute(TaskScreen(homeId: entry.home.id, taskId: entry.task.id))),
      onLongPress: menu,
      longPressHint: l10n.taskRowLongPressHint,
      actions: {l10n.actionPostpone: postpone, l10n.actionSkip: skip},
    );
  }
}
