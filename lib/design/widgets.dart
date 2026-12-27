// SPDX-License-Identifier: AGPL-3.0-only

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import 'carnet.dart';
import 'icons.dart';
import 'page.dart';
import 'theme.dart';
import 'tokens.dart';

export 'carnet.dart';
export 'page.dart';
export 'secret_field.dart';

/// The components of the web application (`static/css/components.css`,
/// `tasks.css`), for the screens of the app. A screen uses these, or the
/// themed Material widgets (buttons, fields, the bar, the undo bar), and no
/// colour or size of its own (test/design_rules_test.dart).

/// The heading of a group of rows (`h2`): small capitals, muted, or in the
/// danger colour for what is overdue (`.section-overdue`).
class HcSectionHeading extends StatelessWidget {
  const HcSectionHeading(
    this.text, {
    super.key,
    this.danger = false,
    this.count,
  });

  final String text;
  final bool danger;

  /// A count after the heading, in a pill (To buy, 4); spoken after the text.
  final int? count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      HcSpace.s1,
      HcSpace.s6,
      HcSpace.s1,
      HcSpace.s2,
    ),
    child: Semantics(
      header: true,
      child: Row(
        children: [
          Flexible(
            child: Text(
              text.toUpperCase(),
              semanticsLabel: count == null ? text : '$text, $count',
              style: HcText.sectionHeading.copyWith(
                color: danger ? HcColors.danger : HcColors.textMuted,
              ),
            ),
          ),
          if (count != null) ...[
            const SizedBox(width: HcSpace.s2),
            ExcludeSemantics(child: HcPill('$count', tone: HcPillTone.danger)),
          ],
        ],
      ),
    ),
  );
}

/// A list in a card (`.card-list`, `.task-list`): white, a border, large
/// corners, a line between rows.
class HcCardList extends StatelessWidget {
  const HcCardList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: HcColors.surface,
      border: Border.all(color: HcColors.border),
      borderRadius: BorderRadius.circular(HcRadius.lg),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(HcRadius.lg),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0) const Divider(),
              child,
            ],
          ],
        ),
      ),
    ),
  );
}

/// A card (`.card`): white, a border, large corners, padding.
class HcCard extends StatelessWidget {
  const HcCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: HcColors.surface,
      border: Border.all(color: HcColors.border),
      borderRadius: BorderRadius.circular(HcRadius.lg),
    ),
    child: Padding(padding: const EdgeInsets.all(HcSpace.s4), child: child),
  );
}

/// A row of a list (`.row`): a title, a line of text, pills, and at the end
/// a chevron when it opens a screen. The whole row is the touch target.
class HcRow extends StatelessWidget {
  const HcRow({
    super.key,
    required this.title,
    this.text,
    this.pills = const [],
    this.moreText,
    this.bar,
    this.leading,
    this.trailing,
    this.onTap,
    this.onLongPress,
  });

  final String title;
  final String? text;
  final List<Widget> pills;

  /// A thin gauge between the text and the pills (the progress of a project,
  /// the web's `progress` in a `.row-body`).
  final Widget? bar;

  /// A second line of text, under the pills (`.row-text` after `.pill`).
  final String? moreText;
  final Widget? leading;

  /// Defaults to a chevron when the row opens something.
  final Widget? trailing;
  final VoidCallback? onTap;

  /// The long press of Android that starts a selection of rows (web
  /// `design/patterns.md`, Platform adaptations, row 12).
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final end =
        trailing ??
        (onTap == null
            ? null
            : const HcIcon(
                HcIcons.chevron,
                size: HcComponent.chevronSize,
                color: HcColors.textMuted,
              ));
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: HcComponent.rowMinHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: HcSpace.s4,
            vertical: HcSpace.s3,
          ),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: HcSpace.s3),
              ],
              Expanded(
                child: _RowBody(
                  title: title,
                  text: text,
                  pills: pills,
                  moreText: moreText,
                  bar: bar,
                ),
              ),
              if (end != null) ...[const SizedBox(width: HcSpace.s3), end],
            ],
          ),
        ),
      ),
    );
  }
}

class _RowBody extends StatelessWidget {
  const _RowBody({
    required this.title,
    this.text,
    this.pills = const [],
    this.moreText,
    this.bar,
  });

  final String title;
  final String? text;
  final List<Widget> pills;
  final String? moreText;
  final Widget? bar;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      // A word of a title is never cut in two (Signalements, Intervenants on
      // 320 px at twice the size): the title comes down until it fits.
      HcWholeWords(title, style: HcText.rowTitle),
      if (text != null && text!.isNotEmpty) ...[
        const SizedBox(height: HcComponent.rowTextGap),
        Text(text!, style: HcText.rowText),
      ],
      if (bar != null) ...[const SizedBox(height: HcSpace.s2), bar!],
      if (pills.isNotEmpty) ...[
        const SizedBox(height: HcSpace.s1),
        Wrap(spacing: HcSpace.s2, runSpacing: HcSpace.s1, children: pills),
      ],
      if (moreText != null && moreText!.isNotEmpty) ...[
        const SizedBox(height: HcComponent.rowTextGap),
        Text(moreText!, style: HcText.rowText),
      ],
    ],
  );
}

/// A task in a list (`.task-row`): the row, which opens the task, and Done
/// as a round button at its end ([HcDoneCircle]), in one tap; overdue, the
/// round button is the strong one (the row is not tinted). [strongDone] says
/// the task is due or late.
/// [onLongPress] opens the other actions of the row (skip, postpone).
class HcTaskRow extends StatelessWidget {
  const HcTaskRow({
    super.key,
    required this.title,
    this.text,
    this.pill,
    this.extraPills = const [],
    this.overdue = false,
    this.strongDone = false,
    required this.doneLabel,
    this.onDone,
    this.onTap,
    this.onLongPress,
    this.longPressHint,
    this.actions = const {},
  });

  final String title;
  final String? text;
  final Widget? pill;

  /// Pills after [pill], on the same line when they fit.
  final List<Widget> extraPills;
  final bool overdue;
  final bool strongDone;
  final String doneLabel;
  final VoidCallback? onDone;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// What the long press does, for screen readers ("Postpone or skip").
  final String? longPressHint;

  /// The other actions of the row by their label, for screen readers (the
  /// long press has no equivalent for them).
  final Map<String, VoidCallback> actions;

  // The row is never tinted, late or not: a tinted row hides the fill of its
  // late pill, whose text then looks pushed to the right of the title. What
  // marks a late task is the pill, the strong Done circle and the section.
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: HcColors.surface,
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            onLongPressHint: onLongPress == null ? null : longPressHint,
            customSemanticsActions: {
              for (final MapEntry(key: label, value: run) in actions.entries)
                CustomSemanticsAction(label: label): run,
            },
            child: InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: HcComponent.rowMinHeight,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    HcSpace.s4,
                    HcSpace.s3,
                    HcSpace.s2,
                    HcSpace.s3,
                  ),
                  child: _RowBody(
                    title: title,
                    text: text,
                    pills: [?pill, ...extraPills],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (onDone != null)
          HcDoneCircle(
            label: doneLabel,
            onPressed: onDone,
            strong: strongDone || overdue,
          ),
        const SizedBox(width: HcSpace.s3),
      ],
    ),
  );
}

/// The tone of a [HcPill] (`.pill-*`).
enum HcPillTone {
  neutral(HcColors.primary, HcColors.sageSoft),
  success(HcColors.success, HcColors.successSoft),
  danger(HcColors.danger, HcColors.dangerSoft),
  warning(HcColors.warning, HcColors.warningSoft),
  info(HcColors.info, HcColors.infoSoft),
  sand(HcColors.textSand, HcColors.sandSoft),
  ghost(HcColors.textMuted, null);

  const HcPillTone(this.foreground, this.background);

  final Color foreground;

  /// `null`: no fill, a border (`.pill-ghost`).
  final Color? background;
}

/// A pill (`.pill`): a short state, such as the date of a task.
class HcPill extends StatelessWidget {
  const HcPill(
    this.label, {
    super.key,
    this.tone = HcPillTone.neutral,
    this.wholeWords = false,
  });

  final String label;
  final HcPillTone tone;

  /// A word of the label is never cut in two (À racheter on 320 px at twice
  /// the size): the label comes down in size until it fits. Reads the width of
  /// its line, so not where intrinsic sizes are asked.
  final bool wholeWords;

  @override
  Widget build(BuildContext context) {
    final style = HcText.pill.copyWith(color: tone.foreground);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone.background,
        border: tone.background == null
            ? Border.all(color: HcColors.borderStrong)
            : null,
        borderRadius: BorderRadius.circular(HcRadius.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: HcComponent.pillPaddingX,
          vertical: HcComponent.pillPaddingY,
        ),
        child: wholeWords
            ? HcWholeWords(label, style: style)
            : Text(label, style: style),
      ),
    );
  }
}

/// The empty state of a list (`.empty`): a dashed frame, centred muted text.
class HcEmpty extends StatelessWidget {
  const HcEmpty(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const _DashedFrame(),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: HcSpace.s4,
        vertical: HcSpace.s6,
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: HcText.body.copyWith(color: HcColors.textMuted),
      ),
    ),
  );
}

class _DashedFrame extends CustomPainter {
  const _DashedFrame();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = HcColors.borderStrong
      ..style = PaintingStyle.stroke
      ..strokeWidth = HcComponent.borderWidth;
    final frame = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(HcComponent.borderWidth / 2),
          const Radius.circular(HcRadius.lg),
        ),
      );
    for (final metric in frame.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += HcSpace.s2) {
        canvas.drawPath(metric.extractPath(d, d + HcSpace.s1), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedFrame old) => false;
}

/// A form field with its label above it, as on the web (`label`, then the
/// field), instead of a label inside the field.
class HcField extends StatelessWidget {
  const HcField({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: HcSpace.s3),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: HcText.fieldLabel),
        const SizedBox(height: HcSpace.s1),
        child,
      ],
    ),
  );
}

/// The action of an app bar (Save): a text button in the small size of the
/// web (`.button-small`), so that it leaves room for the back button and the
/// title.
class HcBarAction extends StatelessWidget {
  const HcBarAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.besideBrand = false,
  });

  final String label;
  final VoidCallback onPressed;

  /// In the bar of a section root, next to the brand and the help button:
  /// it leaves the cairn of the brand its room (the name of the brand goes
  /// first when the bar is tight, as [HcBrand] says).
  final bool besideBrand;

  // Its text grows with the text size of the phone up to 1.3 times, as the
  // buttons of the navigation bar of iOS do: larger, it would push the back
  // button and the title out of the bar.
  //
  // The label is the web's, word for word ("Send the report"): never cut, it
  // is drawn smaller when it does not fit next to the back button.
  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxWidth: besideBrand
          ? MediaQuery.sizeOf(context).width -
                HcLayout.logoIcon -
                HcSpace.s4 * 2 -
                HcComponent.appbarMinHeight
          : MediaQuery.sizeOf(context).width - HcComponent.appbarMinHeight * 2,
    ),
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: TextButton(
        style: TextButton.styleFrom(textStyle: HcText.buttonSmall),
        onPressed: onPressed,
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
      ),
    ),
  );
}

/// The style of a small button (`.button-small`): text at 14, padding of 8
/// and 12, the touch target of the theme (48) kept.
ButtonStyle hcSmallButtonStyle() => OutlinedButton.styleFrom(
  padding: const EdgeInsets.symmetric(
    horizontal: HcSpace.s3,
    vertical: HcSpace.s2,
  ),
  textStyle: HcText.buttonSmall,
);

/// The style of the button of an action that destroys (`.button-danger`).
ButtonStyle hcDangerStyle() => FilledButton.styleFrom(
  backgroundColor: HcColors.danger,
  foregroundColor: HcColors.textInverse,
);

/// The deletion of a record, at the end of its form or page: the web's
/// `.danger-link` (design/patterns.md of the web, Forms), a line in the danger
/// colour with a bin, not a second big button. The confirmation it opens has
/// the one danger button.
class HcDeleteButton extends StatelessWidget {
  const HcDeleteButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) =>
      HcDangerLink(label: label, onPressed: onPressed);
}

/// The button that adds to a list, after it, as on the web (`.button`,
/// `.button-block`): primary or secondary, the width of the column or of its
/// label, a gap of `--hc-space-3` above it. Not a floating button: the web
/// has none, and a floating button covers the last row.
class HcAddButton extends StatelessWidget {
  const HcAddButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.primary = true,
    this.block = true,
    this.gap = HcSpace.s3,
    this.icon,
  });

  final String label;
  final VoidCallback onPressed;

  /// An icon before the label (the plus of Add a task here).
  final HcIcons? icon;
  final bool primary;
  final bool block;

  /// The space above: 12 after a list, 8 after an empty state (the web's
  /// margins, measured in test/web_parity_test.dart).
  final double gap;

  @override
  Widget build(BuildContext context) {
    final child = Text(label, textAlign: TextAlign.center);
    final glyph = icon;
    final button = glyph == null
        ? (primary
              ? FilledButton(onPressed: onPressed, child: child)
              : OutlinedButton(onPressed: onPressed, child: child))
        : (primary
              ? FilledButton.icon(
                  onPressed: onPressed,
                  icon: HcIcon(glyph),
                  label: child,
                )
              : OutlinedButton.icon(
                  onPressed: onPressed,
                  icon: HcIcon(glyph),
                  label: child,
                ));
    return Padding(
      padding: EdgeInsets.only(top: gap),
      child: block
          ? button
          : Align(alignment: AlignmentDirectional.centerStart, child: button),
    );
  }
}

/// The list of a screen: the margins of `.content`, and room at the end for
/// the undo bar.
class HcScreenList extends StatelessWidget {
  const HcScreenList({super.key, required this.children});

  final List<Widget> children;

  // The title of the screen ([HcScaffold]) is its first line, as the `h1` of
  // a page of the web (design/patterns.md, Header).
  @override
  Widget build(BuildContext context) {
    final title = HcPageTitle.of(context);
    final below = HcPageTitle.belowOf(context);
    final icon = HcPageTitle.iconOf(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        HcSpace.s4,
        HcSpace.s2,
        HcSpace.s4,
        HcSpace.s12 + HcSpace.s12,
      ),
      children: [
        if (title != null)
          HcLargeTitle(title, icon: icon == null ? null : HcTitleIcon(icon)),
        // The selector of the home, a compact line under the `h1` of a
        // section root.
        ?below,
        ...children,
      ],
    );
  }
}

/// A banner of the page (`.undo-banner`, `tasks.css`): sage-soft on a
/// border, the text at the left and its action at the right on the same
/// line, 12 px (`space-3`) under it. The text takes the room the action does
/// not (the action at most three fifths of the line); from a text size of
/// 1.3 the action goes under the text.
class HcBanner extends StatelessWidget {
  const HcBanner({super.key, required this.child, required this.action});

  final Widget child;
  final Widget action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: HcSpace.s3),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: HcColors.sageSoft,
        border: Border.all(color: HcColors.border),
        borderRadius: BorderRadius.circular(HcRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: HcSpace.s4,
          vertical: HcSpace.s2,
        ),
        // Side by side up to a text size of 1.3, as the field pairs (ADR
        // 0011); beyond, the action under the text, which would break its
        // words in the share it has left.
        child: MediaQuery.textScalerOf(context).scale(1) > 1.3
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  child,
                  const SizedBox(height: HcSpace.s2),
                  action,
                ],
              )
            : LayoutBuilder(
                builder: (context, constraints) => Row(
                  children: [
                    Expanded(child: child),
                    const SizedBox(width: HcSpace.s3),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth * 3 / 5,
                      ),
                      child: action,
                    ),
                  ],
                ),
              ),
      ),
    ),
  );
}

/// The tabs of a section (`components/tabs.html`, `.tabs-fit`): sister
/// screens side by side, each a target of 48, the current one in bold with
/// the accent line under it; a line under the whole bar.
class HcTabs extends StatelessWidget {
  const HcTabs({
    super.key,
    required this.labels,
    required this.current,
    required this.onSelect,
  });

  final List<String> labels;
  final int current;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: HcSpace.s3),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: HcColors.border)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => _tabs(
          // The rule of HcWholeWords for every tab at once: a word of a tab
          // is never cut in two (text at twice the size on a narrow phone);
          // all the tabs come down together, in the bold of the current one.
          hcWholeWordsScaler(context, labels, [
            HcText.tab,
            HcText.tabCurrent,
          ], constraints.maxWidth / labels.length - 2 * HcSpace.s1),
        ),
      ),
    ),
  );

  Widget _tabs(TextScaler scaler) => Row(
    children: [
      for (final (i, label) in labels.indexed)
        Expanded(
          child: Semantics(
            selected: i == current,
            button: true,
            child: InkWell(
              onTap: i == current ? null : () => onSelect(i),
              child: Container(
                constraints: const BoxConstraints(
                  minHeight: HcLayout.touchTargetLg,
                ),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(
                  horizontal: HcSpace.s1,
                  vertical: HcSpace.s2,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: i == current
                          ? HcColors.accent
                          : Colors.transparent,
                      // 3 px on the web (`.tab`).
                      width: HcComponent.borderWidth * 3,
                    ),
                  ),
                ),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: i == current ? HcText.tabCurrent : HcText.tab,
                  textScaler: scaler,
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// A folded section of a form, the web's `details.form-section`: a triangle
/// and a title (16/700) that open or fold what is optional. It starts open
/// when one of its fields has a value ([open]).
class HcFoldSection extends StatefulWidget {
  const HcFoldSection({
    super.key,
    required this.title,
    required this.children,
    this.open = false,
  });

  final String title;
  final List<Widget> children;
  final bool open;

  @override
  State<HcFoldSection> createState() => _HcFoldSectionState();
}

class _HcFoldSectionState extends State<HcFoldSection> {
  late bool _open = widget.open;

  // A fold opens when something asks it to (a folded field that is refused),
  // and never closes by itself.
  @override
  void didUpdateWidget(HcFoldSection old) {
    super.didUpdateWidget(old);
    if (widget.open && !old.open) _open = true;
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: HcSpace.s3),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: HcColors.surface,
        border: Border.all(color: HcColors.border),
        borderRadius: BorderRadius.circular(HcRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _open,
            child: InkWell(
              borderRadius: BorderRadius.circular(HcRadius.lg),
              onTap: () => setState(() => _open = !_open),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: HcComponent.rowMinHeight,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: HcSpace.s4,
                    vertical: HcSpace.s3,
                  ),
                  child: Row(
                    children: [
                      ExcludeSemantics(
                        child: Icon(
                          _open ? Icons.arrow_drop_down : Icons.arrow_right,
                          color: HcColors.text,
                        ),
                      ),
                      const SizedBox(width: HcSpace.s1),
                      Expanded(
                        child: Text(widget.title, style: HcText.cardTitle),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_open)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                HcSpace.s4,
                0,
                HcSpace.s4,
                HcSpace.s4,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: widget.children,
              ),
            ),
        ],
      ),
    ),
  );
}

/// A link in a line of text, as the web's `a`: primary, underlined, a touch
/// target of the height of a row.
class HcLink extends StatelessWidget {
  const HcLink(this.text, {super.key, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    child: InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: HcLayout.touchTargetLg),
        child: Align(
          widthFactor: 1,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            text,
            style: HcText.rowText.copyWith(
              color: HcColors.primary,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
      ),
    ),
  );
}

/// A row of an [HcColumnTable]: its head (the `th` of the row) and its
/// cells; [onTap] opens what the row is about.
class HcTableRow {
  const HcTableRow({
    required this.head,
    required this.cells,
    this.key,
    this.onTap,
  });

  final Key? key;
  final String head;
  final List<String> cells;
  final VoidCallback? onTap;
}

/// A table read column by column (web design guide, Tables on a phone: a
/// comparison of projects side by side): it stays a table, at least
/// [HcComponent.columnTableMinWidth] wide, in an area that scrolls on its own
/// so that the page keeps its width, named for screen readers by [label]
/// (the `caption` of the web, `role="region"` and `aria-labelledby`). Heads
/// and cells are those of `components.css`: a padding of 8, a line under
/// each, the heads in the muted colour. A row is one target of 48 px at
/// least, which opens it (the web's link is the title of the row).
class HcColumnTable extends StatelessWidget {
  const HcColumnTable({
    super.key,
    required this.label,
    required this.head,
    required this.rows,
  });

  final String label;
  final List<String> head;
  final List<HcTableRow> rows;

  static const _line = BorderSide(
    color: HcColors.border,
    width: HcComponent.borderWidth,
  );

  Widget _cell(String text, TextStyle style, {bool header = false}) =>
      Semantics(
        header: header,
        child: Padding(
          padding: const EdgeInsets.all(HcSpace.s2),
          child: Text(text, style: style),
        ),
      );

  /// The widths of the columns as a browser lays out a table whose width is
  /// given (`table-layout: auto`): each column takes the widest of its cells
  /// on one line, and the room left over is shared in proportion to them.
  List<double> _widths(BuildContext context, double width) {
    final scaler = MediaQuery.textScalerOf(context);
    double measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final w = painter.width;
      painter.dispose();
      return w + HcSpace.s2 * 2;
    }

    final natural = [
      for (final (i, h) in head.indexed)
        [
          measure(h, HcText.tableHead),
          for (final r in rows)
            i == 0
                ? measure(r.head, HcText.tableHead)
                : measure(
                    i - 1 < r.cells.length ? r.cells[i - 1] : '',
                    HcText.tableCell,
                  ),
        ].reduce((a, b) => a > b ? a : b),
    ];
    final total = natural.fold(0.0, (a, b) => a + b);
    if (total >= width) return natural;
    return [for (final w in natural) w * width / total];
  }

  @override
  Widget build(BuildContext context) {
    final columns = head.length;
    Widget line(
      List<Widget> cells,
      List<double> widths, {
      VoidCallback? onTap,
      Key? key,
    }) {
      final row = Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (final (i, cell) in cells.indexed)
            SizedBox(width: widths[i], child: cell),
        ],
      );
      final drawn = DecoratedBox(
        decoration: const BoxDecoration(border: Border(bottom: _line)),
        child: onTap == null
            ? row
            : ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: HcLayout.touchTargetLg,
                ),
                child: row,
              ),
      );
      if (onTap == null) return drawn;
      return Semantics(
        button: true,
        child: InkWell(key: key, onTap: onTap, child: drawn),
      );
    }

    return Semantics(
      container: true,
      label: label,
      explicitChildNodes: true,
      child: LayoutBuilder(
        builder: (context, box) {
          final width = box.maxWidth > HcComponent.columnTableMinWidth
              ? box.maxWidth
              : HcComponent.columnTableMinWidth;
          final widths = _widths(context, width);
          return SingleChildScrollView(
            key: const Key('column-table-scroll'),
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: widths.fold<double>(0, (a, b) => a + b),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  line([
                    for (final h in head)
                      _cell(h, HcText.tableHead, header: true),
                  ], widths),
                  for (final r in rows)
                    line(
                      [
                        Padding(
                          padding: const EdgeInsets.all(HcSpace.s2),
                          child: Text(
                            r.head,
                            style: HcText.tableHead.copyWith(
                              color: HcColors.primary,
                              decoration: r.onTap == null
                                  ? null
                                  : TextDecoration.underline,
                            ),
                          ),
                        ),
                        for (final c in r.cells.take(columns - 1))
                          _cell(c, HcText.tableCell),
                      ],
                      widths,
                      onTap: r.onTap,
                      key: r.key,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A secondary add under a list, as the web's `.add-link`: a plain link with
/// a plus, in the primary colour, not a second big button (the one boxed
/// button of a screen is its main action).
class HcAddLink extends StatelessWidget {
  const HcAddLink({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: HcSpace.s1),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: HcLayout.touchTargetLg,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const HcIcon(HcIcons.add, size: 20, color: HcColors.primary),
                const SizedBox(width: HcSpace.s2),
                Flexible(
                  child: Text(
                    label,
                    style: HcText.rowText.copyWith(
                      color: HcColors.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// The deletion offered under an edit form, as the web's `.danger-link`: a
/// line in the danger colour with a bin, centred, not a second big button.
class HcDangerLink extends StatelessWidget {
  const HcDangerLink({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: HcSpace.s2, bottom: HcSpace.s4),
    child: Semantics(
      button: true,
      child: InkWell(
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: HcLayout.touchTargetLg),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const HcIcon(HcIcons.trash, size: 20, color: HcColors.danger),
              const SizedBox(width: HcSpace.s2),
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: HcText.rowText.copyWith(
                    color: HcColors.danger,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
