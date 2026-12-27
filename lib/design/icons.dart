// SPDX-License-Identifier: AGPL-3.0-only

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// The outline icons of the web application
/// (`src/housecairn/templates/components/icon.html`): a 24 px grid, a stroke
/// of 2 px with round ends, in the colour of the text. Each icon is the same
/// list of shapes as the web one, drawn by [HcIcon]; the app has no icon font
/// of its own for them.
enum HcIcons {
  today([_P('M4 12.5l5 5L20 6.5')]),
  rooms([
    _P('M6 20V4.5L16 6v14'),
    _P('M3.5 20h17'),
    _P('M16 8h2.5V20'),
    _C(13, 13, 0.8),
  ]),
  projects([_R(3, 4, 5, 16, 1.5), _R(10, 4, 5, 10, 1.5), _R(17, 4, 4, 7, 1.5)]),
  budget([_P('M4 19V9'), _P('M10 19V5'), _P('M16 19v-7'), _P('M21 19H3')]),
  more([_C(5.5, 12, 1.2), _C(12, 12, 1.2), _C(18.5, 12, 1.2)]),
  home([
    _P('M3 11.5 12 4l9 7.5'),
    _P('M5.5 10v9.5h13V10'),
    _P('M10 19.5v-5h4v5'),
  ]),
  homes([
    _P('M4 20V9l6-4 6 4v11'),
    _P('M16 20V12l4 2.5V20'),
    _P('M2.5 20h19'),
    _P('M8 20v-4h4v4'),
  ]),
  chevron([_P('M9 6l6 6-6 6')]),
  info([_C(12, 12, 9), _P('M12 11v5.5'), _C(12, 7.8, 0.6)]),

  /// Reports in More (`flag`).
  flag([_P('M5.5 21V4'), _P('M5.5 5h12l-2.5 4 2.5 4h-12')]),

  /// QR labels in More (`qr`), and the scan of a label.
  qr([
    _R(4, 4, 6, 6, 1),
    _R(14, 4, 6, 6, 1),
    _R(4, 14, 6, 6, 1),
    _P('M14 14h2.5v2.5H14z'),
    _P('M19 14v.01'),
    _P('M14 19.5v.01'),
    _P('M17 19h3v-2.5'),
  ]),

  /// Contractors in More (`hardhat`).
  hardhat([
    _P('M5 15.5a7 7 0 0 1 14 0'),
    _P('M3 15.5h18V18H3z'),
    _P('M12 8.5v3.5'),
  ]),

  /// The links of About (`core/about_links.py`): `globe`, `book`, `code`,
  /// `puzzle`, `plug`, `phone` and `phone-download`.
  globe([
    _C(12, 12, 9),
    _P('M3 12h18'),
    _P(
      'M12 3c2.5 2.6 3.8 5.6 3.8 9S14.5 18.4 12 21c-2.5-2.6-3.8-5.6-3.8-9'
      'S9.5 5.6 12 3z',
    ),
  ]),
  book([
    _P('M5 4.5h10.5a2.5 2.5 0 0 1 2.5 2.5v13H7.5A2.5 2.5 0 0 1 5 17.5z'),
    _P('M5 17.5A2.5 2.5 0 0 1 7.5 15H18'),
  ]),
  code([_P('m8 8-4 4 4 4'), _P('m16 8 4 4-4 4'), _P('m13.5 5-3 14')]),
  puzzle([
    _P('M4 9h3.5a2 2 0 1 1 4 0H15v3.5a2 2 0 1 1 0 4V20H4z'),
    _P('M15 9V4h5v5z'),
  ]),
  plug([
    _P('M9 3v5'),
    _P('M15 3v5'),
    _P('M6.5 8h11v3.5a5.5 5.5 0 0 1-11 0z'),
    _P('M12 17v4'),
  ]),
  phone([_R(7, 2.5, 10, 19, 2), _P('M11 18.5h2')]),
  phoneDownload([
    _R(7, 2.5, 10, 19, 2),
    _P('M12 7v6'),
    _P('m9.5 10.5 2.5 2.5 2.5-2.5'),
    _P('M10 17.5h4'),
  ]),

  /// Not in the web set, which has no icon for this entry of More: the same
  /// 24 px grid and 2 px stroke, in the same simple shape. (The bell of the
  /// reminders is the web's `bell`.)
  templates([_R(5, 4, 14, 17, 2), _P('M9 9h6'), _P('M9 13h6'), _P('M9 17h4')]),
  reminders([
    _P('M6 17.5V11a6 6 0 0 1 12 0v6.5'),
    _P('M4.5 17.5h15'),
    _P('M10 20.5h4'),
  ]),

  /// The icons of the web set that the settings and the danger links use
  /// (`components/icon.html`), the same shapes.
  trash([
    _P('M4.5 7h15'),
    _P('M9.5 7V4.5h5V7'),
    _P('M6.5 7l1 13h9l1-13'),
    _P('M10 11v5'),
    _P('M14 11v5'),
  ]),
  sliders([
    _P('M4 7h9'),
    _P('M17 7h3'),
    _C(15, 7, 2),
    _P('M4 17h3'),
    _P('M11 17h9'),
    _C(9, 17, 2),
  ]),
  users([
    _C(9, 8.5, 3),
    _P('M3 19.5c.5-3.2 2.9-4.8 6-4.8s5.5 1.6 6 4.8'),
    _P('M15.5 5.7a3 3 0 0 1 0 5.6'),
    _P('M17 14.9c2.2.4 3.7 1.9 4 4.6'),
  ]),
  user([_C(12, 8, 3.5), _P('M5 20c.6-3.7 3.4-5.5 7-5.5s6.4 1.8 7 5.5')]),
  key([
    _C(8, 15, 3.5),
    _P('m10.5 12.5 8-8'),
    _P('m15.5 7.5 2.5 2.5'),
    _P('m18 5 2 2'),
  ]),
  server([
    _R(3.5, 4, 17, 6.5, 1.5),
    _R(3.5, 13.5, 17, 6.5, 1.5),
    _P('M7 7.25h.01'),
    _P('M7 16.75h.01'),
  ]),
  shield([
    _P('M12 3 5 6v5.5c0 4.2 2.8 7.4 7 9.5 4.2-2.1 7-5.3 7-9.5V6l-7-3z'),
    _P('m9 12 2.2 2.2L15.5 10'),
  ]),
  download([_P('M12 4v11'), _P('m7.5 11 4.5 4.5 4.5-4.5'), _P('M5 19.5h14')]),
  upload([_P('M12 15V4'), _P('m7.5 8 4.5-4.5L16.5 8'), _P('M5 19.5h14')]),
  edit([_P('M4 20h4L19 9a2.1 2.1 0 0 0-3-3L5 17z'), _P('m14.5 7.5 3 3')]),
  link([
    _P('M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1'),
    _P('M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1'),
  ]),
  camera([_P('M4 8h3l1.5-2.5h7L17 8h3v11H4z'), _C(12, 13, 3.5)]),
  mail([_R(3.5, 5.5, 17, 13, 2), _P('m4 7 8 6 8-6')]),
  cloud([
    _P('M7 18.5a4.5 4.5 0 0 1-.5-9 6 6 0 0 1 11.5 1.5 3.8 3.8 0 0 1-.5 7.5z'),
  ]),
  device([_R(3.5, 5, 17, 11, 1.5), _P('M9 20h6'), _P('M12 16v4')]),
  history([
    _P('M4 12a8 8 0 1 0 2.5-5.8'),
    _P('M4 4.5v4h4'),
    _P('M12 8v4.5l3 1.5'),
  ]),
  clock([_C(12, 12, 9), _P('M12 7v5l3.5 2')]),
  list([
    _P('M9 6.5h11'),
    _P('M9 12h11'),
    _P('M9 17.5h11'),
    _P('M4.5 6.5h.01'),
    _P('M4.5 12h.01'),
    _P('M4.5 17.5h.01'),
  ]),

  /// Not in the web set, whose list of files is of names alone: a file
  /// attached to a task that is not a photo (lot 4d), in the same stroke.
  file([_P('M6 3h8l5 5v13H6Z'), _P('M14 3v5h5')]),

  /// Not in the web set, which writes "+" in text: the same stroke.
  add([_P('M12 5v14'), _P('M5 12h14')]),

  /// The stock of the bar and of the sheet of the Add button (`stock`), the
  /// tasks (`tasks`) and the equipment (`item`) of that sheet.
  stock([
    _P('M4 8.5 12 4l8 4.5v7L12 20l-8-4.5z'),
    _P('M4 8.5 12 13l8-4.5'),
    _P('M12 13v7'),
  ]),

  /// The bag of the line that says what is to buy in To do (`shop` of the
  /// mock-up).
  bag([
    _P('M5 8h14l-1.2 11.2a1 1 0 0 1-1 .8H7.2a1 1 0 0 1-1-.8z'),
    _P('M9 8a3 3 0 0 1 6 0'),
  ]),
  tasks([
    _P('M4 6.5 5.8 8.3 8.5 5'),
    _P('M11 6.5h9'),
    _P('M4 12.5l1.8 1.8L8.5 11'),
    _P('M11 12.5h9'),
    _P('M4 18.5l1.8 1.8 2.7-3.3'),
    _P('M11 18.5h9'),
  ]),
  item([
    _P(
      'M14.5 6.5a4 4 0 0 0-5 5L4 17l3 3 5.5-5.5a4 4 0 0 0 5-5l-2.5 2.5-2.5-.5-.5-2.5z',
    ),
  ]),

  /// Not in the web set, whose date and list fields are drawn by the browser:
  /// the field of a date, the field of a list and the button that removes a
  /// date (design lot D5), in the same stroke.
  calendar([_R(4, 5, 16, 15, 2), _P('M4 10h16'), _P('M8 3v4'), _P('M16 3v4')]),

  /// The help link of the bar (`components/icon.html`, `help`).
  help([
    _C(12, 12, 9),
    _P('M9.5 9.5a2.5 2.5 0 1 1 3.6 2.2c-.7.4-1.1.9-1.1 1.8'),
    _C(12, 17, 0.6),
  ]),
  chevronDown([_P('M6 9l6 6 6-6')]),

  /// The magnifier of a search field (`components/icon.html`, `search`).
  search([_C(11, 11, 6.5), _P('m16 16 4.5 4.5')]),
  clear([_P('M7 7l10 10'), _P('M17 7L7 17')]),

  /// Not in the web set, which has no app lock: a padlock, and the tick of
  /// the choice that is on, in the same stroke (lot 8).
  lock([_R(5, 11, 14, 9, 2), _P('M8 11V8a4 4 0 0 1 8 0v3')]),
  check([_P('M4 12.5l5 5L20 6.5')]),

  /// The icon of a kind of room on its tile and its page (`room-<kind>` of
  /// `components/icon.html`); [HcIcons.forRoom] picks one by its code.
  roomKitchen([_R(4, 3, 16, 18, 2), _P('M4 10h16M8 6.5h1M8 13v4')]),
  roomBathroom([
    _P('M4 12h16v3a4 4 0 0 1-4 4H8a4 4 0 0 1-4-4z'),
    _P('M6 12V6a2 2 0 0 1 4 0'),
    _P('M7 19l-1 2M17 19l1 2'),
  ]),
  roomLiving([
    _P('M4 13v-3a2 2 0 0 1 2-2h12a2 2 0 0 1 2 2v3'),
    _P('M3 13h18v4H3zM5 17v2M19 17v2'),
  ]),
  roomBedroom([
    _P('M3 18V8M3 14h18v4M21 18v-4a3 3 0 0 0-3-3h-7v3'),
    _C(7, 11, 1.6),
  ]),
  roomHallway([_R(6, 3, 12, 18, 1), _C(14.5, 12, 0.9)]),
  roomOffice([_R(3, 5, 18, 11, 1.5), _P('M8 20h8M12 16v4')]),
  roomUtility([_R(4, 3, 16, 18, 2), _C(12, 13, 4.5), _P('M7 6.5h2')]),
  roomGarage([_P('M3 10l9-6 9 6v10H3z'), _P('M7 20v-7h10v7M7 16h10')]),
  roomCellar([_P('M4 19h4v-4h4v-4h4V7h4'), _P('M4 19h16')]),
  roomAttic([_P('M3 20 12 5l9 15z'), _P('M9.5 20v-5h5v5')]),
  roomOutdoor([
    _P('M12 21v-8'),
    _P('M12 13c-4 0-6-3-6-7 4 0 6 3 6 7zM12 13c4 0 6-3 6-7-4 0-6 3-6 7z'),
  ]),
  roomOther([
    _R(4, 4, 7, 7, 1.5),
    _R(13, 4, 7, 7, 1.5),
    _R(4, 13, 7, 7, 1.5),
    _R(13, 13, 7, 7, 1.5),
  ]);

  const HcIcons(this.shapes);

  /// The icon of the room kind [code] (`rooms/models.py` `RoomKind`); the
  /// grid of four squares for a kind this version does not know.
  static HcIcons forRoom(String code) => switch (code) {
    'kitchen' => roomKitchen,
    'bathroom' => roomBathroom,
    'living' => roomLiving,
    'bedroom' => roomBedroom,
    'hallway' => roomHallway,
    'office' => roomOffice,
    'utility' => roomUtility,
    'garage' => roomGarage,
    'cellar' => roomCellar,
    'attic' => roomAttic,
    'outdoor' => roomOutdoor,
    _ => roomOther,
  };

  final List<Object> shapes;
}

/// An icon of [HcIcons], [size] logical pixels square, in [color] or the
/// colour of the [IconTheme]. Decorative, as on the web: the text next to it,
/// or the tooltip of its button, carries the meaning.
class HcIcon extends StatelessWidget {
  const HcIcon(this.icon, {super.key, this.size, this.color});

  final HcIcons icon;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final side = size ?? theme.size ?? HcComponent.iconSize;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: side,
        child: CustomPaint(
          painter: _IconPainter(
            icon,
            color ?? theme.color ?? DefaultTextStyle.of(context).style.color!,
          ),
        ),
      ),
    );
  }
}

sealed class _Shape {
  const _Shape();
}

/// A path of the web icon: M, L, H, V, C, S, A (circular, unrotated) and Z,
/// absolute or relative.
class _P extends _Shape {
  const _P(this.d);

  final String d;

  Path toPath() {
    final path = Path();
    final tokens = RegExp(r'[MmLlHhVvCcSsAaZz]|-?\d*\.?\d+')
        .allMatches(d)
        .map((m) => m.group(0)!)
        .toList();
    var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0;
    // The second control point of the curve just drawn, which S reflects.
    Offset? control;
    var command = 'M';
    var i = 0;
    double next() => double.parse(tokens[i++]);
    while (i < tokens.length) {
      if (RegExp(r'[A-Za-z]').hasMatch(tokens[i])) command = tokens[i++];
      final relative = command == command.toLowerCase();
      final previous = control;
      control = null;
      switch (command.toUpperCase()) {
        case 'M':
          final nx = next(), ny = next();
          x = relative ? x + nx : nx;
          y = relative ? y + ny : ny;
          startX = x;
          startY = y;
          path.moveTo(x, y);
          // Pairs after a moveto are linetos (SVG).
          command = relative ? 'l' : 'L';
        case 'L':
          final nx = next(), ny = next();
          x = relative ? x + nx : nx;
          y = relative ? y + ny : ny;
          path.lineTo(x, y);
        case 'H':
          final nx = next();
          x = relative ? x + nx : nx;
          path.lineTo(x, y);
        case 'V':
          final ny = next();
          y = relative ? y + ny : ny;
          path.lineTo(x, y);
        case 'C':
          final x1 = next(), y1 = next(), x2 = next(), y2 = next();
          final nx = next(), ny = next();
          final ox = relative ? x : 0.0, oy = relative ? y : 0.0;
          path.cubicTo(ox + x1, oy + y1, ox + x2, oy + y2, ox + nx, oy + ny);
          x = ox + nx;
          y = oy + ny;
          control = Offset(ox + x2, oy + y2);
        case 'S':
          // Its first control point is the reflection of the second one of
          // the curve before, or the current point after another command.
          final x2 = next(), y2 = next(), nx = next(), ny = next();
          final ox = relative ? x : 0.0, oy = relative ? y : 0.0;
          final first = previous == null
              ? Offset(x, y)
              : Offset(2 * x - previous.dx, 2 * y - previous.dy);
          path.cubicTo(first.dx, first.dy, ox + x2, oy + y2, ox + nx, oy + ny);
          x = ox + nx;
          y = oy + ny;
          control = Offset(ox + x2, oy + y2);
        case 'A':
          // rx ry rotation large-arc sweep x y; the arcs of the icons are
          // circles, so the rotation is 0 and rx equals ry.
          final r = next();
          next();
          next();
          final large = next() != 0, sweep = next() != 0;
          final nx = next(), ny = next();
          x = relative ? x + nx : nx;
          y = relative ? y + ny : ny;
          path.arcToPoint(
            Offset(x, y),
            radius: Radius.circular(r),
            largeArc: large,
            clockwise: sweep,
          );
        case 'Z':
          path.close();
          x = startX;
          y = startY;
        default:
          throw FormatException('Unsupported command', command);
      }
    }
    return path;
  }
}

class _C extends _Shape {
  const _C(this.cx, this.cy, this.r);

  final double cx, cy, r;
}

class _R extends _Shape {
  const _R(this.x, this.y, this.width, this.height, this.rx);

  final double x, y, width, height, rx;
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.icon, this.color);

  final HcIcons icon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = HcComponent.iconStroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final shape in icon.shapes) {
      switch (shape) {
        case _P():
          canvas.drawPath(shape.toPath(), paint);
        case _C(:final cx, :final cy, :final r):
          canvas.drawCircle(Offset(cx, cy), r, paint);
        case _R(:final x, :final y, :final width, :final height, :final rx):
          canvas.drawRRect(
            RRect.fromLTRBR(x, y, x + width, y + height, Radius.circular(rx)),
            paint,
          );
      }
    }
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.icon != icon || old.color != color;
}
