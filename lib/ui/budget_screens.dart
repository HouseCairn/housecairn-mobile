// SPDX-License-Identifier: AGPL-3.0-only

import 'package:decimal/decimal.dart';
import 'package:material_ui/material_ui.dart';

import '../data/repository.dart';
import '../design/info.dart';
import '../design/icons.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../design/values.dart';
import '../design/widgets.dart';
import '../domain/budget.dart' as budget;
import '../l10n/app_localizations.dart';
import 'budget_parts.dart';
import 'home_selector.dart';
import 'messages.dart';
import 'parts.dart';
import 'project_screens.dart';
import 'state.dart';
import 'help_button.dart';
import 'task_form_screen.dart';

/// Budget (`budget/overview.html`, `rooms.html`, `projects.html`,
/// `tasks.html`): the tabs Summary, Rooms, Projects and Upkeep of the web,
/// for one year of the current home, in its currency. Every figure is worked
/// out by lib/domain/budget.dart, as the web does; two homes are never added.
class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  int _tab = 0;
  int? _year;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = AppScope.of(context);
    final home = state.current;
    return HcScaffold(
      // The `h1` of each tab of the web: Budget, Budget by room, by project,
      // of the upkeep.
      title: switch (_tab) {
        1 => l10n.budgetByRoom,
        2 => l10n.budgetByProject,
        3 => l10n.budgetOfUpkeep,
        _ => l10n.navCosts,
      },
      // The icon changes with the view, as on the web.
      icon: switch (_tab) {
        1 => HcIcons.rooms,
        2 => HcIcons.projects,
        3 => HcIcons.tasks,
        _ => HcIcons.budget,
      },
      belowTitle: const HomeSelector(),
      actions: const [HelpButton(page: HelpPages.budget)],
      body: home == null
          ? const SizedBox.shrink()
          : DataView<budget.Ledger>(
              key: ValueKey('${home.id}|$_tab|$_year'),
              load: (r) => r.ledger(home.id),
              builder: (context, ledger) {
                final years = ledger.years();
                final year = years.contains(_year) ? _year! : ledger.today.year;
                final tabs = HcTabs(
                  key: const Key('budget-tabs'),
                  labels: [
                    l10n.budgetSummary,
                    l10n.budgetRooms,
                    l10n.budgetProjects,
                    l10n.budgetUpkeep,
                  ],
                  current: _tab,
                  onSelect: (i) => setState(() => _tab = i),
                );
                final choice = YearChoice(
                  years: years,
                  year: year,
                  onChanged: (y) => setState(() => _year = y),
                );
                return HcScreenList(
                  children: [
                    tabs,
                    ...switch (_tab) {
                      1 => _rooms(context, ledger, year, choice),
                      2 => _projects(context, ledger),
                      3 => _upkeep(context, ledger, year, choice),
                      _ => _summary(context, ledger, year, choice, home.id),
                    },
                    const SizedBox(height: HcSpace.s5),
                  ],
                );
              },
            ),
    );
  }

  List<Widget> _summary(
    BuildContext context,
    budget.Ledger ledger,
    int year,
    Widget choice,
    String homeId,
  ) {
    final l10n = AppLocalizations.of(context);
    final c = ledger.currency;
    String m(Decimal v) => moneyIn(context, c, v);
    final e = budget.envelope(ledger, year);
    final writable = AppScope.of(context).current?.archivedAt == null;
    final r = budget.rolling(ledger);
    return [
      choice,
      HcCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The `h2` of the card, in small capitals as every `h2` of the
            // web, with its margins.
            HcSectionHeading(
              l10n.envelopeYear(year),
              key: const Key('envelope-heading'),
            ),
            if (e.envelope == null)
              Text(l10n.envelopeNoneSummary, style: HcText.bodySmall),
            // Two figures, the label small above each, then the gauge with
            // its phrase under it and the year in one sentence, as the web's
            // card (`budget/overview.html`).
            HcFigureGrid(
              large: true,
              cells: [
                HcFigureCell(
                  e.envelope == null ? l10n.amountPlanned : l10n.envelope,
                  value: m(e.setAside),
                ),
                HcFigureCell(
                  l10n.left,
                  value: e.left < budget.zero
                      ? l10n.overBy(m(e.leftOver))
                      : m(e.left),
                ),
              ],
            ),
            if (e.percent != null)
              Padding(
                padding: const EdgeInsets.only(top: HcSpace.s3),
                child: HcProgress(
                  key: const Key('envelope-gauge'),
                  percent: e.left < budget.zero ? e.percent! : e.gaugeValue,
                  text: e.left < budget.zero
                      ? l10n.percentSpentOver(e.percent!)
                      : l10n.percentSpent(e.percent!),
                  label: l10n.spentAgainst,
                  textBelow: true,
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: HcSpace.s3),
              child: Text(
                l10n.envelopeInYear(
                  year,
                  m(e.upkeep.planned),
                  m(e.projects.engaged),
                  m(e.total.paid),
                ),
                key: const Key('envelope-year-sentence'),
                style: HcText.bodySmall,
              ),
            ),
            // A folded section, as the forms (`details.form-section`).
            HcFoldSection(
              key: const Key('envelope-details'),
              title: l10n.detailsOfYear,
              children: [
                HcValueList(
                  children: [
                    if (e.envelope != null) ...[
                      HcValueRow(l10n.plannedAll, m(e.total.planned)),
                      HcValueRow(
                        l10n.leftToPlan,
                        e.leftToPlan! < budget.zero
                            ? l10n.plansExceed(m(e.leftToPlan!))
                            : m(e.leftToPlan!),
                      ),
                    ],
                    HcValueRow(l10n.amountPaid, m(e.total.paid)),
                    HcValueRow(
                      l10n.budgetProjects,
                      l10n.plannedPaid(
                        m(e.projects.planned),
                        m(e.projects.paid),
                      ),
                    ),
                    HcValueRow(
                      l10n.budgetUpkeep,
                      l10n.plannedPaid(m(e.upkeep.planned), m(e.upkeep.paid)),
                    ),
                  ],
                ),
                BudgetRule(
                  key: const Key('rule-spent'),
                  subject: l10n.spent,
                  text: l10n.spentInfo,
                ),
              ],
            ),
          ],
        ),
      ),
      if (writable)
        HcAddLink(
          key: const Key('budget-envelope-set'),
          label: l10n.envelopeSet,
          onPressed: () =>
              Navigator.of(context)
                  .push(hcRoute(EnvelopeFormScreen(homeId: homeId))),
        ),
      HcSectionHeading(l10n.byNature(year)),
      HcCardList(
        children: [
          for (final line in budget.byNature(ledger, year))
            AmountCard(
              key: Key('nature-${line.label}'),
              title: natureLabel(l10n, line.label),
              amounts: line.amounts,
              currency: c,
            ),
        ],
      ),
      BudgetRule(
        key: const Key('rule-nature'),
        subject: l10n.byNature(year),
        text: l10n.natureInfo,
      ),
      HcSectionHeading(l10n.byYear),
      HcCardList(
        children: [
          for (final line in budget.byYear(ledger))
            AmountCard(
              key: Key('year-${line.year}'),
              title: '${line.year}',
              subtitle:
                  '${l10n.envelope} : '
                  '${line.envelope == null ? '—' : m(line.envelope!)}',
              amounts: line.total,
              currency: c,
            ),
        ],
      ),
      HcSectionHeading(l10n.last12Months),
      HcCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The period on one line; why the projects are not in it is in
            // the ⓘ.
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.rollingExplained(
                      formatDay(context, r.since),
                      formatDay(context, r.until),
                    ),
                    style: HcText.bodySmall,
                  ),
                ),
                HcInfoButton(
                  key: const Key('rule-rolling'),
                  subject: l10n.last12Months,
                  text: l10n.rollingInfo,
                ),
              ],
            ),
            HcValueList(
              children: [
                HcValueRow(l10n.amountPlanned, m(r.upkeep.planned)),
                HcValueRow(l10n.amountPaid, m(r.upkeep.paid)),
                if (gapPills(r.upkeep, c).isNotEmpty)
                  HcValueRow(
                    l10n.whereItStands,
                    '',
                    child: GapPill(r.upkeep, c),
                  ),
              ],
            ),
            if (r.missing > 0) smallNote(l10n.missingCosts(r.missing)),
          ],
        ),
      ),
    ];
  }

  List<Widget> _rooms(
    BuildContext context,
    budget.Ledger ledger,
    int year,
    Widget choice,
  ) {
    final l10n = AppLocalizations.of(context);
    final report = budget.byRoom(ledger, year);
    return [
      choice,
      // What the tab counts, under the year, on demand.
      BudgetRule(
        key: const Key('rule-rooms'),
        subject: l10n.budgetByRoom,
        text: l10n.roomsInfo(year),
      ),
      if (report.lines.isEmpty) ...[
        HcEmpty(l10n.roomsBudgetEmpty),
        ..._addTask(context, 'budget-rooms-add-task'),
      ] else
        HcCardList(
          children: [
            for (final line in report.lines)
              AmountCard(
                key: Key('budget-room-${line.id ?? 'none'}'),
                title: line.id == null ? l10n.noRoom : line.label,
                amounts: line.amounts,
                currency: ledger.currency,
              ),
            AmountCard(
              key: const Key('budget-rooms-total'),
              title: l10n.total,
              amounts: report.total,
              currency: ledger.currency,
            ),
          ],
        ),
    ];
  }

  List<Widget> _projects(BuildContext context, budget.Ledger ledger) {
    final l10n = AppLocalizations.of(context);
    final c = ledger.currency;
    final report = budget.byProject(ledger);
    final home = AppScope.of(context).current!;
    return [
      BudgetRule(
        key: const Key('rule-projects'),
        subject: l10n.budgetByProject,
        text: l10n.projectsInfo,
      ),
      if (report.lines.isEmpty) ...[
        HcEmpty(l10n.projectsEmptyShort),
        if (home.archivedAt == null)
          HcAddButton(
            key: const Key('budget-projects-add'),
            label: l10n.addProject,
            primary: false,
            gap: HcSpace.s2,
            onPressed: () =>
                Navigator.of(context)
                    .push(hcRoute(ProjectFormScreen(homeId: home.id))),
          ),
      ] else
        HcCardList(
          children: [
            for (final line in report.lines)
              AmountCard(
                key: Key('budget-project-${line.id}'),
                title: line.label,
                subtitle: [
                  projectStatusLabel(l10n, line.extra['status']! as String),
                  l10n.countedIn(line.extra['year']! as int),
                  if (line.extra['tasks_planned'] != budget.zero)
                    l10n.plannedByTasks(
                      moneyIn(
                        context,
                        c,
                        line.extra['tasks_planned']! as Decimal,
                      ),
                    ),
                ].join(' · '),
                amounts: line.amounts,
                currency: c,
                toPay: true,
                onTap: () => Navigator.of(context).push(
                  hcRoute(ProjectScreen(homeId: home.id, projectId: line.id!)),
                ),
              ),
            AmountCard(
              key: const Key('budget-projects-total'),
              title: l10n.total,
              amounts: report.total,
              currency: c,
              toPay: true,
            ),
          ],
        ),
    ];
  }

  List<Widget> _upkeep(
    BuildContext context,
    budget.Ledger ledger,
    int year,
    Widget choice,
  ) {
    final l10n = AppLocalizations.of(context);
    final c = ledger.currency;
    String m(Decimal v) => moneyIn(context, c, v);
    final report = budget.byTask(ledger, year);
    return [
      choice,
      BudgetRule(
        key: const Key('rule-upkeep'),
        subject: l10n.budgetOfUpkeep,
        text: l10n.upkeepInfo(year),
      ),
      if (report.lines.isEmpty) ...[
        HcEmpty(l10n.upkeepEmpty),
        ..._addTask(context, 'budget-upkeep-add-task'),
      ] else
        HcCardList(
          children: [
            for (final line in report.lines)
              Padding(
                key: Key('budget-task-${line.id}'),
                padding: const EdgeInsets.all(HcSpace.s4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(line.label, style: HcText.cardTitle),
                    const SizedBox(height: HcSpace.s2),
                    HcValueList(
                      dense: true,
                      children: [
                        if (line.extra['estimate'] case final Decimal estimate)
                          HcValueRow(
                            l10n.estimateEachTime,
                            m(estimate),
                            dense: true,
                          ),
                        if (line.extra['stock_estimate'] case final Decimal s
                            when s != budget.zero)
                          HcValueRow(
                            l10n.materialsFromStock,
                            m(s),
                            dense: true,
                          ),
                        if (line.extra['annual_cost'] case final Decimal a)
                          HcValueRow(l10n.costAYear, m(a), dense: true),
                        HcValueRow(
                          l10n.paidInAll,
                          m(line.extra['total_paid']! as Decimal),
                          dense: true,
                        ),
                      ],
                    ),
                    // No Committed nor Used: a task of the upkeep has no
                    // accepted quote, so its Used is its Paid.
                    AmountFacts(line.amounts, c, committed: false),
                    if ((line.extra['missing_costs']! as int) > 0)
                      smallNote(
                        l10n.missingCosts(line.extra['missing_costs']! as int),
                      ),
                    if ((line.extra['unpriced_materials']! as int) > 0)
                      smallNote(
                        l10n.unpricedMaterials(
                          line.extra['unpriced_materials']! as int,
                        ),
                      ),
                  ],
                ),
              ),
            AmountCard(
              key: const Key('budget-tasks-total'),
              title: l10n.total,
              amounts: report.total,
              currency: c,
              committed: false,
            ),
          ],
        ),
      if ((report.note['unlisted'] ?? 0) > 0)
        smallNote(l10n.unlistedTasks(report.note['unlisted']!)),
      if (report.lines.any((line) => line.extra['annual_cost'] != null))
        BudgetRule(
          key: const Key('rule-cost-a-year'),
          subject: l10n.costAYear,
          label: l10n.costAYear,
          text: l10n.costAYearInfo,
        ),
    ];
  }

  /// The button of an empty tab of the budget (docs/writing.md, principle
  /// 6): a new task, to give it an estimate. None in an archived home.
  List<Widget> _addTask(BuildContext context, String key) {
    final home = AppScope.of(context).current!;
    if (home.archivedAt != null) return const [];
    return [
      HcAddButton(
        key: Key(key),
        label: AppLocalizations.of(context).addTask,
        primary: false,
        gap: HcSpace.s2,
        onPressed: () =>
            Navigator.of(context)
                .push(hcRoute(TaskFormScreen(homeId: home.id))),
      ),
    ];
  }
}
