// SPDX-License-Identifier: AGPL-3.0-only

import 'package:material_ui/material_ui.dart';

import '../data/repository.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../l10n/app_localizations.dart';
import 'guide_screens.dart';
import 'home_selector.dart';
import 'open_task_row.dart';
import 'state.dart';
import 'report_screens.dart';
import 'task_list_screen.dart';
import 'stock_screens.dart' show StockScreen;
import 'help_button.dart';

/// Today (docs/spec.md, "Screens of v1"): overdue, today, coming up within a
/// week, and without a date, each with its count as the web's headings, of
/// the current home or of All homes, where each row names its home. Done is
/// one tap, with an undo bar; skip and postpone from the menu of the same
/// row. With [homeId], the Today of the example home of the guide, which is
/// never the current home (web ADR 0084): its banner instead of the
/// selector.
///
/// When it has nothing to show, a card offers the guide (`tasks/today.html`).
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key, this.homeId});

  /// The example home, opened from a step of the guide; `null` for the
  /// section, on the current home or All homes.
  final String? homeId;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  List<TodayEntry>? _entries;
  List<TodayEntry> _season = const [];
  TodaySummary? _summary;
  int _toBuy = 0;

  /// The first task due soon that needs an article to buy, named in the line.
  String? _toBuyFor;
  int _reports = 0;
  int _revision = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.of(context);
    if (state.revision != _revision) {
      _revision = state.revision;
      _load(state);
    }
  }

  Future<void> _load(AppState state) async {
    final homeId =
        widget.homeId ?? (state.todayAllHomes ? null : state.current?.id);
    final entries = await state.repository.todayEntries(homeId: homeId);
    final season = await state.repository.seasonEntries(homeId: homeId);
    final current = widget.homeId ?? state.current?.id;
    final reports = current == null
        ? 0
        : await state.repository.reportsWaiting(current);
    final summary = await state.repository.todaySummary(homeId: homeId);
    final toBuyRows = current == null
        ? const <ToBuyRow>[]
        : await state.repository.toBuyRows(current);
    final toBuy = toBuyRows.length;
    final toBuyFor = toBuyRows
        .where((row) => row.needs.isNotEmpty)
        .firstOrNull
        ?.needs
        .first
        .title;
    if (mounted) {
      setState(() {
        // A task of a season that is on, without a date, is in the section In
        // season and not in No date (`today_sections`).
        final seasonal = {for (final e in season) e.occurrence.id};
        _entries = [
          for (final e in entries)
            if (!seasonal.contains(e.occurrence.id)) e,
        ];
        _season = season;
        _reports = reports;
        _summary = summary;
        _toBuy = toBuy;
        _toBuyFor = toBuyFor;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    final entries = _entries;
    final today = state.repository.today();
    final example = widget.homeId;
    final named = example == null && state.todayAllHomes;
    // The home of the page: the example home, or the current one.
    final home = example ?? state.current?.id;
    final week = today.addDays(todaySummaryDays);
    final groups = <String, List<TodayEntry>>{
      l10n.todayOverdue: [],
      l10n.todayThisWeek: [],
      l10n.todayLater: [],
      l10n.todayNoDate: [],
      l10n.seasonSection: _season,
    };
    for (final entry in entries ?? const <TodayEntry>[]) {
      final due = entry.dueOn;
      final group = due == null
          ? l10n.todayNoDate
          : due < today
          ? l10n.todayOverdue
          : due <= week
          ? l10n.todayThisWeek
          : l10n.todayLater;
      groups[group]!.add(entry);
    }
    final summary = _summary;
    return HcScaffold(
      title: l10n.navToday,
      brand: example == null,
      brandBar: example == null ? const HomeSwitch(withAllHomes: true) : null,
      belowTitle: example == null ? null : ExampleHomeBanner(homeId: example),
      actions: const [HelpButton(page: HelpPages.today)],
      body: entries == null
          ? const SizedBox.shrink()
          : HcScreenList(
              children: [
                // The state of the home in one sentence (`tasks/_summary.html`):
                // not across homes, which have no single state.
                if (home != null && !named && summary != null)
                  Padding(
                    padding: const EdgeInsets.only(top: HcSpace.s2),
                    child: HcStateBanner(
                      key: const Key('today-summary'),
                      title: summary.late > 0
                          ? l10n.summaryOverdue(summary.late)
                          : l10n.summaryUpToDate,
                      line: l10n.summaryWeek(summary.week),
                      shareOnTime: summary.shareOnTime,
                      late: summary.late > 0,
                    ),
                  ),
                // What is to buy, one line that opens Stock
                // (`tasks/_to_buy_notice.html`).
                if (home != null && !named && _toBuy > 0 && example == null)
                  Padding(
                    padding: const EdgeInsets.only(top: HcSpace.s3),
                    child: HcNotice(
                      key: const Key('today-to-buy'),
                      text: _toBuyFor == null
                          ? l10n.toBuyLine(_toBuy)
                          : l10n.toBuyBefore(_toBuy, _toBuyFor!),
                      onTap: () =>
                          Navigator.of(context)
                              .push(hcRoute(const StockScreen())),
                    ),
                  ),
                if (entries.isEmpty && _season.isEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: HcSpace.s4),
                    child: HcEmpty(l10n.todayEmpty),
                  ),
                  // Under Nothing to do for now, as on the web; not on the
                  // example home, whose banner leads back to the guide.
                  if (example == null) const GuideTodayCard(),
                ],
                for (final MapEntry(key: heading, value: rows)
                    in groups.entries)
                  if (rows.isNotEmpty) ...[
                    HcSectionHeading(
                      heading,
                      danger: heading == l10n.todayOverdue,
                    ),
                    HcCardList(
                      children: [
                        for (final entry in rows)
                          OpenTaskRow(
                            entry: entry,
                            today: today,
                            namesHome: named,
                          ),
                      ],
                    ),
                  ],
                // The other views of the section and the report of a
                // problem come after what is to do: nothing here is the
                // first gesture of a day (the "+" adds a task).
                if (home != null)
                  Padding(
                    padding: const EdgeInsets.only(top: HcSpace.s6),
                    child: TodayReports(count: _reports, homeId: home),
                  ),
                if (home != null && !named)
                  Padding(
                    padding: const EdgeInsets.only(top: HcSpace.s3),
                    child: HcTabs(
                      key: const Key('today-tabs'),
                      labels: [l10n.navToday, l10n.tasksTabAll],
                      current: 0,
                      onSelect: (_) =>
                          Navigator.of(context)
                              .push(hcRoute(TaskListScreen(homeId: home))),
                    ),
                  ),
              ],
            ),
    );
  }
}
