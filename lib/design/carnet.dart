// SPDX-License-Identifier: AGPL-3.0-only

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'icons.dart';
import 'theme.dart';
import 'tokens.dart';
import 'widgets.dart';

/// The components of the validated mock-up (web `components.css`: `.summary`,
/// `.notice`, `.chip`, `.tile`, `.task-done`), for the screens of the phone:
/// the state banner of To do, the line of what is to buy, the round Done
/// button, the views of Home as chips, and the tile of a room.

/// A view of Home or of another page of a section, as a chip (`.chip`): a
/// pill with a border, filled when it is the view on screen.
class HcViewChip {
  const HcViewChip({
    required this.label,
    required this.onTap,
    this.selected = false,
    this.chipKey,
  });

  final String label;
  final VoidCallback onTap;
  final bool selected;
  final Key? chipKey;
}

/// The views of a section as a row of chips that scrolls sideways when they
/// do not fit (the last one is cut by the edge, which says there is more).
class HcViewChips extends StatelessWidget {
  const HcViewChips({super.key, required this.chips});

  final List<HcViewChip> chips;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: HcSpace.s3),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final (i, chip) in chips.indexed) ...[
            if (i > 0) const SizedBox(width: HcSpace.s2),
            Semantics(
              selected: chip.selected,
              button: true,
              child: Material(
                color: chip.selected ? HcColors.primary : HcColors.surface,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: chip.selected
                        ? HcColors.primary
                        : HcColors.borderStrong,
                  ),
                ),
                child: InkWell(
                  key: chip.chipKey,
                  customBorder: const StadiumBorder(),
                  onTap: chip.selected ? null : chip.onTap,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: HcLayout.touchTargetLg,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: HcSpace.s4,
                      ),
                      child: Center(
                        widthFactor: 1,
                        child: Text(
                          chip.label,
                          style: HcText.buttonSmall.copyWith(
                            color: chip.selected
                                ? HcColors.textInverse
                                : HcColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// The state of the home in one sentence (`.summary`): a ring that says how
/// much of what is open is not late, a title, and a line under it. The
/// ring is the sand of the brand on slate, the arrears in the danger tone.
class HcStateBanner extends StatelessWidget {
  const HcStateBanner({
    super.key,
    required this.title,
    required this.line,
    required this.shareOnTime,
    this.late = false,
  });

  final String title;
  final String line;

  /// 0 to 1: the share of the open tasks that are not late.
  final double shareOnTime;
  final bool late;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: '$title. $line',
    excludeSemantics: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: HcColors.primary,
        borderRadius: BorderRadius.circular(HcRadius.xl),
      ),
      child: Padding(
        padding: const EdgeInsets.all(HcSpace.s4),
        child: Row(
          children: [
            SizedBox.square(
              dimension: HcLayout.touchTargetLg,
              child: CustomPaint(
                painter: _RingPainter(
                  share: shareOnTime.clamp(0.0, 1.0),
                  track: HcColors.stone,
                  value: late ? HcColors.sand : HcColors.sage,
                ),
              ),
            ),
            const SizedBox(width: HcSpace.s3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: HcText.cardTitle.copyWith(
                      color: HcColors.textInverse,
                    ),
                  ),
                  Text(
                    line,
                    style: HcText.rowText.copyWith(color: HcColors.sageSoft),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.share, required this.track, required this.value});

  final double share;
  final Color track;
  final Color value;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width / 9;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arc, 0, math.pi * 2, false, paint..color = track);
    if (share > 0) {
      canvas.drawArc(
        arc,
        -math.pi / 2,
        math.pi * 2 * share,
        false,
        paint..color = value,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.share != share || old.track != track || old.value != value;
}

/// What is to buy, in one line under the state of the home (`.notice`):
/// the icon of Stock, a sentence, a chevron. The whole line opens Stock.
class HcNotice extends StatelessWidget {
  const HcNotice({
    super.key,
    required this.text,
    required this.onTap,
    this.icon = HcIcons.bag,
  });

  final String text;
  final VoidCallback onTap;
  final HcIcons icon;

  @override
  Widget build(BuildContext context) => Material(
    color: HcColors.noticeFill,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(HcRadius.lg),
      side: const BorderSide(color: HcColors.noticeBorder),
    ),
    child: InkWell(
      customBorder: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(HcRadius.lg),
      ),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: HcLayout.touchTargetLg),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: HcSpace.s4,
            vertical: HcSpace.s3,
          ),
          child: Row(
            children: [
              HcIcon(icon, color: HcColors.textSand),
              const SizedBox(width: HcSpace.s3),
              Expanded(
                child: Text(
                  text,
                  style: HcText.rowTitle.copyWith(fontWeight: HcFont.bold),
                ),
              ),
              const SizedBox(width: HcSpace.s3),
              const HcIcon(
                HcIcons.chevron,
                size: HcComponent.chevronSize,
                color: HcColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Done in one tap as a round button (`.task-done`): a ring with a tick,
/// stronger when the task is due or late, lighter when it is further away.
/// The label is spoken, the circle shows no text.
class HcDoneCircle extends StatelessWidget {
  const HcDoneCircle({
    super.key,
    required this.label,
    required this.onPressed,
    this.strong = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool strong;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: InkResponse(
      onTap: onPressed,
      radius: HcLayout.touchTargetLg / 2,
      child: SizedBox.square(
        dimension: HcLayout.touchTargetLg,
        child: Center(
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: strong ? HcColors.primary : HcColors.borderStrong,
                width: strong ? HcComponent.borderWidth * 2 : 1.5,
              ),
            ),
            child: SizedBox.square(
              dimension: HcLayout.touchTarget,
              child: Center(
                child: HcIcon(
                  HcIcons.check,
                  color: strong ? HcColors.primary : HcColors.textMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The icon of a kind of room in a square (`.tile-icon`), tinted by the
/// state of the room: sage when it is up to date, warning soon, danger late.
class HcRoomIcon extends StatelessWidget {
  const HcRoomIcon({super.key, required this.kind, this.tone});

  final String kind;

  /// `null` for a room with nothing dated.
  final HcPillTone? tone;

  @override
  Widget build(BuildContext context) {
    final t = tone ?? HcPillTone.neutral;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.background,
        borderRadius: BorderRadius.circular(HcRadius.sm),
      ),
      child: SizedBox.square(
        dimension: HcLayout.touchTarget - HcSpace.s1 - HcSpace.s1,
        child: Center(
          child: HcIcon(HcIcons.forRoom(kind), color: t.foreground),
        ),
      ),
    );
  }
}

/// The icon of what a screen is about. A title has it in the square of a
/// tile, in the sage of a state that is fine (`.page-title .tile-icon`); a
/// row of a list has it alone, in the primary colour, without a square
/// (`.row-icon`).
class HcTitleIcon extends StatelessWidget {
  const HcTitleIcon(this.icon, {super.key, this.tone, this.small = false});

  final HcIcons icon;
  final HcPillTone? tone;

  /// The icon of a row: simple, in the primary colour, no tile.
  final bool small;

  @override
  Widget build(BuildContext context) {
    if (small) return HcIcon(icon, color: HcColors.primary);
    final t = tone ?? HcPillTone.neutral;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.background,
        borderRadius: BorderRadius.circular(HcRadius.sm),
      ),
      child: SizedBox.square(
        dimension: HcLayout.touchTarget - HcSpace.s1 - HcSpace.s1,
        child: Center(child: HcIcon(icon, color: t.foreground)),
      ),
    );
  }
}

/// The tiles of Home in a grid (`.tile-grid`): two columns on a phone, one
/// when the text is large or the screen narrow, more on a tablet. Tiles of a
/// row share one height.
class HcTileGrid extends StatelessWidget {
  const HcTileGrid({super.key, required this.children});

  final List<Widget> children;

  static const _minTile = 150.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(1);
      var columns = (constraints.maxWidth / _minTile).floor().clamp(1, 5);
      if (scale > 1.3) columns = math.min(columns, 1);
      final rows = <Widget>[];
      for (var start = 0; start < children.length; start += columns) {
        final end = math.min(start + columns, children.length);
        rows.add(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = start; i < start + columns; i++) ...[
                  if (i > start) const SizedBox(width: HcSpace.s3),
                  Expanded(
                    child: i < end ? children[i] : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        );
        if (end < children.length) rows.add(const SizedBox(height: HcSpace.s3));
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: rows,
      );
    },
  );
}

/// A band that leads to another record (`.band`): a sage ground, an icon, a
/// line in bold with a smaller one under it, a chevron. The project of a
/// room or of a task.
class HcBand extends StatelessWidget {
  const HcBand({
    super.key,
    required this.title,
    this.text,
    required this.onTap,
    this.icon = HcIcons.projects,
  });

  final String title;
  final String? text;
  final VoidCallback onTap;
  final HcIcons icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: HcSpace.s3),
    child: Material(
      color: HcColors.sageSoft,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(HcRadius.lg),
      ),
      child: InkWell(
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HcRadius.lg),
        ),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: HcLayout.touchTargetLg),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: HcSpace.s4,
              vertical: HcSpace.s3,
            ),
            child: Row(
              children: [
                HcIcon(icon, color: HcColors.primary),
                const SizedBox(width: HcSpace.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: HcText.rowTitle),
                      if (text != null && text!.isNotEmpty)
                        Text(text!, style: HcText.rowText),
                    ],
                  ),
                ),
                const SizedBox(width: HcSpace.s3),
                const HcIcon(
                  HcIcons.chevron,
                  size: HcComponent.chevronSize,
                  color: HcColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// The title of a record page with the icon of what it is in front
/// (`.page-title`): the kind of a room.
class HcIconTitle extends StatelessWidget {
  const HcIconTitle({super.key, required this.title, required this.icon});

  final String title;
  final Widget icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      HcSpace.s1,
      HcSpace.s2,
      HcSpace.s1,
      HcSpace.s2,
    ),
    child: Row(
      children: [
        icon,
        const SizedBox(width: HcSpace.s3),
        Expanded(
          child: Semantics(
            header: true,
            child: HcWholeWords(
              title,
              key: const Key('page-title'),
              style: HcText.pageTitle,
            ),
          ),
        ),
      ],
    ),
  );
}

/// The "+" of the bottom bar: a round button of the primary colour that stands
/// out above the bar, as the mock-up's (`.fab`). It takes the place of an icon
/// in the bar and does not push the label down; the tap is the one of its
/// destination.
class HcAddButton extends StatelessWidget {
  const HcAddButton({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: HcLayout.addButtonSlot,
    width: HcLayout.addButton,
    child: OverflowBox(
      maxHeight: HcLayout.addButton,
      child: Transform.translate(
        offset: const Offset(0, -HcLayout.addButtonRaise),
        child: DecoratedBox(
          key: const Key('nav-add-button'),
          decoration: const BoxDecoration(
            color: HcColors.primary,
            shape: BoxShape.circle,
            boxShadow: HcShadow.lg,
          ),
          child: const SizedBox.square(
            dimension: HcLayout.addButton,
            child: Center(
              child: HcIcon(HcIcons.add, color: HcColors.textInverse),
            ),
          ),
        ),
      ),
    ),
  );
}
