// SPDX-License-Identifier: AGPL-3.0-only

import 'package:decimal/decimal.dart';
import 'package:material_ui/material_ui.dart';

import '../design/icons.dart';
import '../design/info.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../design/values.dart';
import '../design/widgets.dart';
import '../domain/budget.dart' as budget;
import '../l10n/app_localizations.dart';
import 'parts.dart';
import 'stock_format.dart';

/// [value] in [currency], in the language of the phone (never `double`).
String moneyIn(BuildContext context, String currency, Decimal value) =>
    formatMoney(
      Localizations.localeOf(context).toLanguageTag(),
      currency,
      value,
    );

String projectStatusLabel(AppLocalizations l10n, String status) =>
    switch (status) {
      'in_progress' => l10n.projectInProgress,
      'planned' => l10n.projectPlanned,
      'done' => l10n.projectFinished,
      'abandoned' => l10n.projectAbandoned,
      _ => l10n.projectIdea,
    };

/// The tone of the pill of a project, as the web's
/// `projects/project_detail.html` has it: `info` whatever the status.
HcPillTone projectStatusTone(String status) => HcPillTone.info;

List<(String, String)> projectStatusChoices(AppLocalizations l10n) => [
  for (final s in const ['idea', 'planned', 'in_progress', 'done', 'abandoned'])
    (s, projectStatusLabel(l10n, s)),
];

String natureLabel(AppLocalizations l10n, String nature) => switch (nature) {
  budget.material => l10n.natureMaterial,
  budget.labour => l10n.natureLabour,
  budget.rental => l10n.natureRental,
  _ => l10n.natureOther,
};

List<(String, String)> natureChoices(AppLocalizations l10n) => [
  for (final n in budget.natures) (n, natureLabel(l10n, n)),
];

String quoteStatusLabel(AppLocalizations l10n, String status) =>
    switch (status) {
      'received' => l10n.quoteReceived,
      'accepted' => l10n.quoteAccepted,
      'rejected' => l10n.quoteRejected,
      _ => l10n.quoteRequested,
    };

List<(String, String)> quoteStatusChoices(AppLocalizations l10n) => [
  for (final s in budget.quoteStatuses) (s, quoteStatusLabel(l10n, s)),
];

/// The gap in words, never by colour alone (`projects/_gap.html`); nothing
/// when nothing is planned, committed nor paid.
class GapPill extends StatelessWidget {
  const GapPill(this.amounts, this.currency, {super.key});

  final budget.Amounts amounts;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final a = amounts;
    if (a.planned == budget.zero &&
        a.committed == budget.zero &&
        a.paid == budget.zero) {
      return const SizedBox.shrink();
    }
    return switch (a.state) {
      'over' => HcPill(
        l10n.overBudgetBy(moneyIn(context, currency, a.overBy)),
        tone: HcPillTone.warning,
      ),
      'under' => HcPill(
        l10n.amountLeft(moneyIn(context, currency, a.gap)),
        tone: HcPillTone.success,
      ),
      _ => HcPill(l10n.onBudget, tone: HcPillTone.info),
    };
  }
}

List<Widget> gapPills(budget.Amounts amounts, String currency) => [
  if (amounts.planned != budget.zero ||
      amounts.committed != budget.zero ||
      amounts.paid != budget.zero)
    GapPill(amounts, currency),
];

/// The amounts of a row of a budget table (`budget/_row_amounts.html`), as
/// the stacked table of the web reads on a phone: one fact per column.
class AmountFacts extends StatelessWidget {
  const AmountFacts(
    this.amounts,
    this.currency, {
    super.key,
    this.toPay,
    this.lines = false,
    this.committed = true,
  });

  final budget.Amounts amounts;
  final String currency;

  /// Shows Still to pay too (the table of the projects).
  final bool? toPay;

  /// Shows Committed. Off for the upkeep: committed is the sum of
  /// the accepted quotes of a budget line of a project, so a task of the
  /// upkeep has none. Only the rows go, and the gauge says paid rather than
  /// committed; the amounts and the gauge are worked out as before.
  final bool committed;

  /// The columns of the budget lines of a project
  /// (`projects/project_detail.html`): Planned, Committed, Paid and Gap,
  /// the gap being its pill.
  final bool lines;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String m(Decimal v) => moneyIn(context, currency, v);
    final a = amounts;
    if (lines) {
      return HcValueList(
        dense: true,
        children: [
          HcValueRow(l10n.amountPlanned, m(a.planned), dense: true),
          HcValueRow(l10n.amountCommitted, m(a.committed), dense: true),
          HcValueRow(l10n.amountPaid, m(a.paid), dense: true),
          if (gapPills(a, currency).isNotEmpty)
            HcValueRow(
              l10n.amountGap,
              '',
              dense: true,
              child: GapPill(a, currency),
            ),
        ],
      );
    }
    final used = budget.usedPercent(a);
    // Two by two, the label small above the figure, as a row of the web's
    // stacked table; the gauge takes the whole line.
    return HcFigureGrid(
      cells: [
        HcFigureCell(l10n.amountPlanned, value: m(a.planned)),
        if (committed)
          HcFigureCell(l10n.amountCommitted, value: m(a.committed)),
        HcFigureCell(l10n.amountPaid, value: m(a.paid)),
        if (toPay ?? false) HcFigureCell(l10n.stillToPay, value: m(a.toPay)),
        if (gapPills(a, currency).isNotEmpty)
          HcFigureCell(
            l10n.whereItStands,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: GapPill(a, currency),
            ),
          ),
        if (used != null)
          HcFigureCell(
            '',
            wide: true,
            child: HcProgress(
              key: const Key('amount-gauge'),
              percent: used,
              // The same share either way: in the upkeep, used is paid.
              text: committed ? l10n.percentUsed(used) : l10n.percentPaid(used),
              label: committed ? l10n.amountUsed : l10n.amountPaid,
            ),
          ),
      ],
    );
  }
}

/// A card with a title and the amounts under it.
class AmountCard extends StatelessWidget {
  const AmountCard({
    super.key,
    required this.title,
    required this.amounts,
    required this.currency,
    this.subtitle,
    this.toPay = false,
    this.lines = false,
    this.committed = true,
    this.chevron = false,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final budget.Amounts amounts;
  final String currency;
  final bool toPay;

  /// The amounts of a budget line of a project ([AmountFacts.lines]).
  final bool lines;

  /// Shows Committed ([AmountFacts.committed]).
  final bool committed;

  /// Draws the chevron of a row after the title: the card opens something
  /// (the form of a budget line of a project, as the web's `.row-link`).
  final bool chevron;

  /// Opens what the card is about; the whole card is the target.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = Padding(
      padding: const EdgeInsets.all(HcSpace.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!chevron || onTap == null)
            Text(title, style: HcText.cardTitle)
          else
            Row(
              children: [
                Expanded(child: Text(title, style: HcText.cardTitle)),
                const HcIcon(
                  HcIcons.chevron,
                  size: HcComponent.chevronSize,
                  color: HcColors.textMuted,
                ),
              ],
            ),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: HcSpace.s1),
              child: Text(subtitle!, style: HcText.bodySmall),
            ),
          const SizedBox(height: HcSpace.s2),
          AmountFacts(
            amounts,
            currency,
            toPay: toPay,
            lines: lines,
            committed: committed,
          ),
        ],
      ),
    );
    return onTap == null ? body : InkWell(onTap: onTap, child: body);
  }
}

/// The help under a field.
Widget fieldHelp(String text) => Padding(
  padding: const EdgeInsets.only(bottom: HcSpace.s3),
  child: Text(text, style: HcText.bodySmall),
);

/// What the person typed in an amount field, as the plain text the data
/// layer reads (`1200.50`), in the language of the phone ([amountInput]).
String fieldAmount(BuildContext context, TextEditingController controller) =>
    amountInput(
      Localizations.localeOf(context).toLanguageTag(),
      controller.text,
    );

/// An optional amount of money in a field, written and read in the language
/// of the phone (`1 200,00` in French, `1,200.00` in English; a comma or a
/// point is read as the decimal in French; in English a comma only groups
/// thousands, and any other comma is refused with the web's message about
/// the decimal mark; spaces are ignored). The stored value does not change:
/// read it with [fieldAmount]. [parse] says what an amount is (money by
/// default), [invalid] what is said of one that is not.
Widget hcAmount(
  BuildContext context,
  String label,
  TextEditingController controller, {
  Key? key,
  Decimal? Function(String) parse = budget.parseMoney,
  String? invalid,
  String? hint,
}) {
  final l10n = AppLocalizations.of(context);
  final message = invalid ?? l10n.errMoneyInvalid;
  final locale = Localizations.localeOf(context).toLanguageTag();
  return hcText(
    label,
    controller,
    key: key,
    hint: hint,
    keyboard: const TextInputType.numberWithOptions(decimal: true),
    sentences: false,
    validator: (value) {
      final text = amountInput(locale, value ?? '');
      if (isDecimalCommaMisuse(text)) return l10n.errDecimalMark;
      return text.isEmpty || parse(text) != null ? null : message;
    },
  );
}

/// Chips to choose several among [choices].
Widget choiceChips(
  String label,
  List<(String, String)> choices,
  Set<String> chosen,
  void Function(String id, bool on) onChanged, {
  required String keyPrefix,
}) => HcField(
  label: label,
  child: Wrap(
    spacing: HcSpace.s2,
    runSpacing: HcSpace.s2,
    children: [
      for (final (id, name) in choices)
        FilterChip(
          key: Key('$keyPrefix-$id'),
          label: Text(name),
          selected: chosen.contains(id),
          onSelected: (on) => onChanged(id, on),
        ),
    ],
  ),
);

/// The years of the budget, the latest first, to choose one.
class YearChoice extends StatelessWidget {
  const YearChoice({
    super.key,
    required this.years,
    required this.year,
    required this.onChanged,
  });

  final List<int> years;
  final int year;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return hcChoice<int>(
      l10n.budgetYear,
      year,
      [for (final y in years) (y, '$y')],
      onChanged,
      key: const Key('budget-year'),
    );
  }
}

/// The rule of a figure of the budget, on demand (docs/writing.md,
/// principle 3): a muted [label] ("How it is counted" by default) and the ⓘ
/// that opens [text] in a sheet titled [subject].
class BudgetRule extends StatelessWidget {
  const BudgetRule({
    super.key,
    required this.subject,
    required this.text,
    this.label,
  });

  final String subject;
  final String text;
  final String? label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Flexible(
        child: Text(
          label ?? AppLocalizations.of(context).howCounted,
          style: HcText.bodySmall.copyWith(color: HcColors.textMuted),
        ),
      ),
      HcInfoButton(subject: subject, text: text),
    ],
  );
}

/// A small line of text under a table.
Widget smallNote(String text) => Padding(
  padding: const EdgeInsets.only(top: HcSpace.s2),
  child: Text(
    text,
    style: HcText.bodySmall.copyWith(color: HcColors.textMuted),
  ),
);
