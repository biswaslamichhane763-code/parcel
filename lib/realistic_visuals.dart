import 'dart:math';

import 'package:flutter/material.dart';

import 'game.dart'; // Cell, Parcel (needs Parcel.cellsAt(turns))

// ---------------------------------------------------------------------------
// CARDBOARD BOX (one grid cell = one box)
// ---------------------------------------------------------------------------

const _kraftLight = [
  Color(0xFFE0B676),
  Color(0xFFD9AC68),
  Color(0xFFE4BD80),
  Color(0xFFD6A55F),
];
const _kraftDark = [
  Color(0xFFB88646),
  Color(0xFFB07E3E),
  Color(0xFFBC8D4E),
  Color(0xFFAA783A),
];

void paintBox(
  Canvas canvas,
  Rect cellRect,
  int variant, {
  CargoType type = CargoType.standard,
}) {
  final v = variant % 4;
  final r = cellRect.deflate(cellRect.width * 0.05);
  final rr = RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.07));

  // soft drop shadow
  canvas.drawRRect(
    rr.shift(Offset(0, r.height * 0.05)),
    Paint()
      ..color = Colors.black.withValues(alpha: .35)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r.width * 0.05),
  );

  // cardboard body
  final light = type == CargoType.heavy
      ? const Color(0xFFAF8250)
      : type == CargoType.fragile
      ? const Color(0xFFE9C994)
      : _kraftLight[v];
  final dark = type == CargoType.heavy
      ? const Color(0xFF73502F)
      : type == CargoType.fragile
      ? const Color(0xFFBF925A)
      : _kraftDark[v];
  canvas.drawRRect(
    rr,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [light, dark],
      ).createShader(r),
  );

  // corrugation grain (very faint horizontal lines)
  final grain = Paint()
    ..color = Colors.brown.shade900.withValues(alpha: .06)
    ..strokeWidth = 1;
  canvas.save();
  canvas.clipRRect(rr);
  for (double y = r.top + 3; y < r.bottom; y += max(3, r.height / 12)) {
    canvas.drawLine(Offset(r.left, y), Offset(r.right, y), grain);
  }

  // top flap seam (two flaps meeting in the middle)
  final midY = r.center.dy;
  canvas.drawLine(
    Offset(r.left, midY),
    Offset(r.right, midY),
    Paint()
      ..color = Colors.brown.shade900.withValues(alpha: .35)
      ..strokeWidth = max(1.2, r.height * 0.025),
  );
  canvas.drawLine(
    Offset(r.left, midY + r.height * 0.03),
    Offset(r.right, midY + r.height * 0.03),
    Paint()
      ..color = Colors.white.withValues(alpha: .18)
      ..strokeWidth = 1,
  );

  // packing tape (vertical, over the seam)
  final tapeW = r.width * 0.22;
  final tape = Rect.fromLTWH(r.center.dx - tapeW / 2, r.top, tapeW, r.height);
  canvas.drawRect(
    tape,
    Paint()
      ..shader = LinearGradient(
        colors: [
          const Color(0xFFEBD7A6).withValues(alpha: .82),
          const Color(0xFFF6E8C0).withValues(alpha: .9),
          const Color(0xFFE2CB96).withValues(alpha: .82),
        ],
      ).createShader(tape),
  );
  canvas.drawLine(
    Offset(tape.left, tape.top),
    Offset(tape.left, tape.bottom),
    Paint()..color = Colors.black.withValues(alpha: .08),
  );
  canvas.drawLine(
    Offset(tape.right, tape.top),
    Offset(tape.right, tape.bottom),
    Paint()..color = Colors.black.withValues(alpha: .08),
  );

  // per-variant print
  switch (v) {
    case 1:
      _shippingLabel(canvas, r);
      break;
    case 2:
      _shippingLabel(canvas, r);
      break;
    case 3:
      _upArrows(
        canvas,
        Offset(r.left + r.width * .22, r.top + r.height * .55),
        r.width * .16,
      );
      break;
    default:
      _text(
        canvas,
        'THIS SIDE',
        Offset(r.left + r.width * .08, r.bottom - r.height * .28),
        r.width * .11,
        Colors.brown.shade800.withValues(alpha: .7),
        r.width * .5,
      );
  }
  canvas.restore();

  // edge bevel: light top-left, dark bottom-right
  canvas.drawRRect(
    rr,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: .45),
          Colors.brown.shade900.withValues(alpha: .6),
        ],
      ).createShader(r),
  );
}

void _shippingLabel(Canvas canvas, Rect r) {
  final l = Rect.fromLTWH(
    r.left + r.width * .08,
    r.top + r.height * .12,
    r.width * .3,
    r.height * .3,
  );
  canvas.drawRect(l, Paint()..color = const Color(0xFFF7F5EE));
  canvas.drawRect(
    l,
    Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.black.withValues(alpha: .25),
  );
  final p = Paint()..color = Colors.black.withValues(alpha: .7);
  var x = l.left + l.width * .1;
  var i = 0;
  while (x < l.right - l.width * .1) {
    final w = (i % 3 == 0) ? 1.6 : 0.8;
    canvas.drawRect(
      Rect.fromLTWH(x, l.top + l.height * .15, w, l.height * .4),
      p,
    );
    x += w + 1.1;
    i++;
  }
  final line = Paint()
    ..color = Colors.black.withValues(alpha: .35)
    ..strokeWidth = 1;
  canvas.drawLine(
    Offset(l.left + 2, l.top + l.height * .72),
    Offset(l.right - 2, l.top + l.height * .72),
    line,
  );
  canvas.drawLine(
    Offset(l.left + 2, l.top + l.height * .86),
    Offset(l.right - l.width * .3, l.top + l.height * .86),
    line,
  );
}

void _text(
  Canvas canvas,
  String s,
  Offset at,
  double size,
  Color color,
  double maxW,
) {
  final tp = TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(
        fontFamily: 'Roboto',
        color: color,
        fontSize: size,
        fontWeight: FontWeight.w900,
        letterSpacing: .6,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: maxW);
  tp.paint(canvas, at);
}

void _glass(Canvas canvas, Offset c, double s) {
  final p = Paint()
    ..color = const Color(0xFFB3261E)
    ..style = PaintingStyle.stroke
    ..strokeWidth = max(1.2, s * .12)
    ..strokeCap = StrokeCap.round;
  final path = Path()
    ..moveTo(c.dx - s * .5, c.dy - s * .6)
    ..lineTo(c.dx + s * .5, c.dy - s * .6)
    ..lineTo(c.dx, c.dy + s * .1)
    ..close()
    ..moveTo(c.dx, c.dy + s * .1)
    ..lineTo(c.dx, c.dy + s * .7)
    ..moveTo(c.dx - s * .35, c.dy + s * .7)
    ..lineTo(c.dx + s * .35, c.dy + s * .7);
  canvas.drawPath(path, p);
}

void _upArrows(Canvas canvas, Offset c, double s) {
  final p = Paint()
    ..color = Colors.brown.shade800.withValues(alpha: .75)
    ..style = PaintingStyle.stroke
    ..strokeWidth = max(1.3, s * .14)
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  for (final dx in [-s * .55, s * .55]) {
    final path = Path()
      ..moveTo(c.dx + dx, c.dy + s * .6)
      ..lineTo(c.dx + dx, c.dy - s * .5)
      ..moveTo(c.dx + dx - s * .35, c.dy - s * .15)
      ..lineTo(c.dx + dx, c.dy - s * .6)
      ..lineTo(c.dx + dx + s * .35, c.dy - s * .15);
    canvas.drawPath(path, p);
  }
}

/// Drop-in replacement for your existing ParcelPainter.
/// Same call shape: ParcelPainter(cells, cellSize, variant).paint(canvas, size)
class ParcelPainter extends CustomPainter {
  ParcelPainter(
    this.cells,
    this.cell,
    this.variant, {
    this.type = CargoType.standard,
  });
  final List<Cell> cells;
  final double cell;
  final int variant;
  final CargoType type;

  @override
  void paint(Canvas canvas, Size size) {
    for (final c in cells) {
      paintBox(
        canvas,
        Rect.fromLTWH(c.x * cell, c.y * cell, cell, cell),
        variant + c.x + c.y * 2,
        type: type,
      );
      if (type == CargoType.heavy) {
        final r = Rect.fromLTWH(
          c.x * cell + cell * .1,
          c.y * cell + cell * .1,
          cell * .8,
          cell * .8,
        );
        canvas.drawLine(
          r.topLeft,
          r.bottomRight,
          Paint()
            ..color = const Color(0xFF704B2C).withValues(alpha: .38)
            ..strokeWidth = max(1, cell * .055),
        );
        canvas.drawLine(
          r.topRight,
          r.bottomLeft,
          Paint()
            ..color = const Color(0xFF704B2C).withValues(alpha: .38)
            ..strokeWidth = max(1, cell * .055),
        );
      }
    }
    if (type != CargoType.standard && cells.isNotEmpty) {
      final c = cells.first;
      final r = Rect.fromLTWH(
        c.x * cell + cell * .48,
        c.y * cell + cell * .08,
        cell * .43,
        cell * .43,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(cell * .06)),
        Paint()..color = const Color(0xFFFFF8E8),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(cell * .06)),
        Paint()
          ..color = type == CargoType.fragile
              ? const Color(0xFFB3261E)
              : const Color(0xFF39332E)
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1, cell * .025),
      );
      if (type == CargoType.fragile) {
        _glass(canvas, r.center, cell * .17);
      } else {
        final weight = Path()
          ..moveTo(r.left + r.width * .2, r.bottom - r.height * .2)
          ..lineTo(r.right - r.width * .2, r.bottom - r.height * .2)
          ..lineTo(r.right - r.width * .3, r.top + r.height * .4)
          ..lineTo(r.left + r.width * .3, r.top + r.height * .4)
          ..close();
        canvas.drawPath(weight, Paint()..color = const Color(0xFF39332E));
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(r.center.dx, r.top + r.height * .37),
            width: r.width * .32,
            height: r.height * .32,
          ),
          3.14,
          3.14,
          false,
          Paint()
            ..color = const Color(0xFF39332E)
            ..style = PaintingStyle.stroke
            ..strokeWidth = max(1, cell * .025),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant ParcelPainter old) => true;
}

/// Drop-in replacement for ParcelTile (tray item / drag feedback).
class ParcelTile extends StatelessWidget {
  const ParcelTile({
    super.key,
    required this.parcel,
    required this.turns,
    this.selected = false,
    this.stop,
  });
  final Parcel parcel;
  final int turns;
  final bool selected;
  final int? stop;

  @override
  Widget build(BuildContext context) {
    final cells = parcel.cellsAt(turns);
    final width = cells.map((c) => c.x).reduce(max) + 1;
    final height = cells.map((c) => c.y).reduce(max) + 1;
    const size = 24.0;
    return Semantics(
      label: 'Parcel ${parcel.id}, ${parcel.type.label} cargo',
      button: true,
      child: Container(
        width: max(82, width * size + 22),
        height: 96,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFF4D9) : const Color(0xFFF7EBD5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xFFB95F3B) : const Color(0xFFC4A77C),
            width: selected ? 3 : 1,
          ),
        ),
        child: Stack(
          children: [
            Center(
              child: CustomPaint(
                size: Size(width * size, height * size),
                painter: ParcelPainter(
                  cells,
                  size,
                  parcel.id.hashCode.abs() % 4,
                  type: parcel.type,
                ),
              ),
            ),
            if (stop != null)
              Positioned(
                right: 4,
                top: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8E8),
                    border: Border.all(color: const Color(0xFF75513B)),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    'STOP $stop',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF382E29),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

void paintStopLabel(Canvas canvas, Rect cell, int stop) {
  final badge = Rect.fromLTWH(
    cell.left + 3,
    cell.top + 3,
    cell.width - 6,
    cell.height * .43,
  );
  final rounded = RRect.fromRectAndRadius(badge, const Radius.circular(3));
  canvas.drawRRect(rounded, Paint()..color = const Color(0xFFFFF8E8));
  canvas.drawRRect(
    rounded,
    Paint()
      ..color = const Color(0xFF75513B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1,
  );
  final text = TextPainter(
    text: TextSpan(
      text: 'STOP $stop',
      style: TextStyle(
        fontFamily: 'Roboto',
        color: const Color(0xFF382E29),
        fontSize: cell.width * .20,
        fontWeight: FontWeight.w900,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: badge.width - 2);
  text.paint(
    canvas,
    Offset(badge.center.dx - text.width / 2, badge.center.dy - text.height / 2),
  );
}

/// Blocked cell: a steel plate with hazard stripes and bolts.
void paintBlockedCell(Canvas canvas, Rect cell) {
  final r = cell.deflate(cell.width * 0.05);
  final rr = RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.08));
  canvas.drawRRect(
    rr,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF7C858A), Color(0xFF4A5256)],
      ).createShader(r),
  );
  canvas.save();
  canvas.clipRRect(rr);
  final stripe = Paint()..color = const Color(0xFFE9AF55).withValues(alpha: .9);
  final w = r.width * .16;
  for (double x = -r.height; x < r.width + r.height; x += w * 2.4) {
    final path = Path()
      ..moveTo(r.left + x, r.bottom)
      ..lineTo(r.left + x + w, r.bottom)
      ..lineTo(r.left + x + w + r.height, r.top)
      ..lineTo(r.left + x + r.height, r.top)
      ..close();
    canvas.drawPath(path, stripe);
  }
  canvas.restore();
  final bolt = Paint()..color = const Color(0xFF2B3134);
  for (final o in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
    final c = Offset(
      o.dx + (o.dx == r.left ? 1 : -1) * r.width * .12,
      o.dy + (o.dy == r.top ? 1 : -1) * r.height * .12,
    );
    canvas.drawCircle(c, r.width * .05, bolt);
  }
  canvas.drawRRect(
    rr,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = Colors.black.withValues(alpha: .5),
  );
}

// ---------------------------------------------------------------------------
// CARGO FLOOR (call this from EndlessBoardPainter instead of the grey grid)
// ---------------------------------------------------------------------------

void paintCargoFloor(Canvas canvas, Size size, int cols, int rows) {
  final cell = size.width / cols;
  // plywood floor planks
  final plankColors = [
    const Color(0xFF8A6A47),
    const Color(0xFF7F6040),
    const Color(0xFF917050),
  ];
  for (var y = 0; y < rows; y++) {
    canvas.drawRect(
      Rect.fromLTWH(0, y * cell, size.width, cell),
      Paint()..color = plankColors[y % plankColors.length],
    );
    // wood grain
    final g = Paint()
      ..color = Colors.black.withValues(alpha: .07)
      ..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      final yy = y * cell + cell * i / 4;
      canvas.drawLine(Offset(0, yy), Offset(size.width, yy), g);
    }
    // plank joint
    canvas.drawLine(
      Offset(0, y * cell),
      Offset(size.width, y * cell),
      Paint()
        ..color = Colors.black.withValues(alpha: .35)
        ..strokeWidth = 1.5,
    );
  }
  // faint cell guides so the player still sees the grid
  final guide = Paint()
    ..color = Colors.white.withValues(alpha: .10)
    ..strokeWidth = 1;
  for (var x = 1; x < cols; x++) {
    canvas.drawLine(Offset(x * cell, 0), Offset(x * cell, size.height), guide);
  }
  // inner shadow from walls
  final shadow = Paint()
    ..shader = const LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [
        Color(0x66000000),
        Colors.transparent,
        Colors.transparent,
        Color(0x66000000),
      ],
      stops: [0, .08, .92, 1],
    ).createShader(Offset.zero & size);
  canvas.drawRect(Offset.zero & size, shadow);
  final topShadow = Paint()
    ..shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0x80000000), Colors.transparent],
      stops: [0, .12],
    ).createShader(Offset.zero & size);
  canvas.drawRect(Offset.zero & size, topShadow);
}

// ---------------------------------------------------------------------------
// TRUCK (side view, facing right: cab + chassis + wheels.
// The cargo container on the back IS the play area.)
// ---------------------------------------------------------------------------

class TruckFrame extends StatelessWidget {
  const TruckFrame({
    super.key,
    required this.width,
    required this.height,
    required this.child,
    this.paintId = 'original',
    this.warehouseId = 'original',
  });
  final double width; // board width
  final double height; // board height
  final Widget child;
  final String paintId;
  final String warehouseId;

  static const wall = 8.0;
  static const topRail = 10.0;
  static const floorBeam = 12.0;
  static const cabW = 86.0;
  static const cabH = 98.0;
  static const gap = 3.0;
  static const under = 36.0;

  /// Extra size the truck adds around the board (for sizing the board).
  static const extraWidth = wall * 2 + gap + cabW; // 105
  static const extraHeight = topRail + floorBeam + under; // 58

  @override
  Widget build(BuildContext context) {
    final contW = width + wall * 2;
    final contH = height + topRail + floorBeam;
    final bodyH = max(contH, cabH);
    return SizedBox(
      width: contW + gap + cabW,
      height: bodyH + under,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: WarehouseScenery(warehouseId)),
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: _TruckPainter(
                boardW: width,
                boardH: height,
                paintId: paintId,
              ),
            ),
          ),
          Positioned(
            left: wall,
            top: bodyH - contH + topRail,
            width: width,
            height: height,
            child: ClipRect(child: child),
          ),
        ],
      ),
    );
  }
}

class WarehouseScenery extends CustomPainter {
  const WarehouseScenery(this.id);
  final String id;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = switch (id) {
      'night' => [const Color(0xFF1B2D39), const Color(0xFF344A55)],
      'mountain' => [const Color(0xFF9DB6BD), const Color(0xFF617D75)],
      'riverside' => [const Color(0xFF9CBFC3), const Color(0xFF6A9099)],
      'desert' => [const Color(0xFFF6D29B), const Color(0xFFD9A066)],
      'snowy' => [const Color(0xFFDCEBF5), const Color(0xFFF7FBFF)],
      'pine' => [const Color(0xFFB9D8B5), const Color(0xFF557A55)],
      'sunset' => [const Color(0xFFFF9E6B), const Color(0xFF8E4D7A)],
      'city' => [const Color(0xFF8FB2D6), const Color(0xFF5C6F8A)],
      _ => [const Color(0xFFE7D9C2), const Color(0xFFC5B79E)],
    };
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ).createShader(Offset.zero & size),
    );
    if (id == 'night') {
      for (final x in [size.width * .1, size.width * .5, size.width * .9]) {
        canvas.drawCircle(
          Offset(x, 4),
          22,
          Paint()..color = const Color(0xFFFFE2A0).withValues(alpha: .28),
        );
      }
    } else if (id == 'mountain') {
      final ridge = Path()
        ..moveTo(0, size.height * .7)
        ..lineTo(size.width * .24, size.height * .12)
        ..lineTo(size.width * .43, size.height * .53)
        ..lineTo(size.width * .7, size.height * .08)
        ..lineTo(size.width, size.height * .6)
        ..close();
      canvas.drawPath(ridge, Paint()..color = const Color(0xFF4A6B68));
    } else if (id == 'riverside') {
      for (var y = size.height * .65; y < size.height; y += 9) {
        canvas.drawLine(
          Offset(0, y),
          Offset(size.width, y),
          Paint()
            ..color = const Color(0xFFD1E5DE).withValues(alpha: .45)
            ..strokeWidth = 2,
        );
      }
    } else if (id == 'desert') {
      canvas.drawCircle(
        Offset(size.width * .82, size.height * .2),
        18,
        Paint()..color = const Color(0xFFFFF3C4),
      );
      final dunes = Path()
        ..moveTo(0, size.height * .75)
        ..quadraticBezierTo(
          size.width * .25,
          size.height * .5,
          size.width * .5,
          size.height * .72,
        )
        ..quadraticBezierTo(
          size.width * .75,
          size.height * .9,
          size.width,
          size.height * .62,
        )
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(dunes, Paint()..color = const Color(0xFFC98C4E));
    } else if (id == 'snowy') {
      final hills = Path()
        ..moveTo(0, size.height * .7)
        ..lineTo(size.width * .3, size.height * .25)
        ..lineTo(size.width * .55, size.height * .6)
        ..lineTo(size.width * .8, size.height * .2)
        ..lineTo(size.width, size.height * .55)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(hills, Paint()..color = const Color(0xFFB9CCDA));
      final flake = Paint()..color = Colors.white.withValues(alpha: .9);
      final rng = Random(7);
      for (var i = 0; i < 40; i++) {
        canvas.drawCircle(
          Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height),
          1 + rng.nextDouble() * 1.8,
          flake,
        );
      }
    } else if (id == 'pine') {
      final tree = Paint()..color = const Color(0xFF2F5A3A);
      for (var x = 10.0; x < size.width; x += 34) {
        final h = size.height * (.35 + (x % 3) * .06);
        final base = size.height * .78;
        canvas.drawPath(
          Path()
            ..moveTo(x, base - h)
            ..lineTo(x - 14, base)
            ..lineTo(x + 14, base)
            ..close(),
          tree,
        );
      }
    } else if (id == 'sunset') {
      canvas.drawCircle(
        Offset(size.width * .5, size.height * .62),
        size.height * .22,
        Paint()..color = const Color(0xFFFFD27A).withValues(alpha: .9),
      );
      for (var y = size.height * .68; y < size.height; y += 8) {
        canvas.drawLine(
          Offset(0, y),
          Offset(size.width, y),
          Paint()
            ..color = const Color(0xFFFFC59A).withValues(alpha: .35)
            ..strokeWidth = 2,
        );
      }
    } else if (id == 'city') {
      final building = Paint()..color = const Color(0xFF3E4C63);
      final window = Paint()..color = const Color(0xFFFFE08A);
      var x = 0.0;
      var i = 0;
      while (x < size.width) {
        final w = 22.0 + (i * 7) % 16;
        final h = size.height * (.3 + ((i * 37) % 40) / 100);
        final top = size.height * .85 - h;
        canvas.drawRect(Rect.fromLTWH(x, top, w - 3, h), building);
        for (var wy = top + 6; wy < size.height * .8; wy += 10) {
          for (var wx = x + 4; wx < x + w - 7; wx += 7) {
            if ((wx + wy).toInt() % 3 != 0) {
              canvas.drawRect(Rect.fromLTWH(wx, wy, 3, 4), window);
            }
          }
        }
        x += w;
        i++;
      }
    } else {
      for (var x = 24.0; x < size.width; x += 44) {
        canvas.drawLine(
          Offset(x, 0),
          Offset(x, size.height),
          Paint()
            ..color = const Color(0xFF9B8B72).withValues(alpha: .3)
            ..strokeWidth = 2,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant WarehouseScenery old) => old.id != id;
}

void _drawWheel(Canvas canvas, Offset c, double r) {
  canvas.drawCircle(c, r, Paint()..color = const Color(0xFF141414));
  canvas.drawCircle(
    c,
    r * .92,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFF2C2C2C),
  );
  final rim = Rect.fromCircle(center: c, radius: r * .62);
  canvas.drawCircle(
    c,
    r * .62,
    Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xFFE8ECEE), Color(0xFF8A949A)],
      ).createShader(rim),
  );
  canvas.drawCircle(
    c,
    r * .62,
    Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.black.withValues(alpha: .45),
  );
  canvas.drawCircle(c, r * .22, Paint()..color = const Color(0xFF3B4247));
  for (var i = 0; i < 6; i++) {
    final a = i * pi / 3;
    canvas.drawCircle(
      c + Offset(cos(a), sin(a)) * r * .4,
      r * .06,
      Paint()..color = const Color(0xFF2B3134),
    );
  }
}

class _TruckPainter extends CustomPainter {
  _TruckPainter({
    required this.boardW,
    required this.boardH,
    required this.paintId,
  });
  final double boardW, boardH;
  final String paintId;

  @override
  void paint(Canvas canvas, Size size) {
    const wall = TruckFrame.wall;
    const topRail = TruckFrame.topRail;
    const floorBeam = TruckFrame.floorBeam;
    const cabW = TruckFrame.cabW;
    const cabH = TruckFrame.cabH;

    final contW = boardW + wall * 2;
    final contH = boardH + topRail + floorBeam;
    final bodyH = max(contH, cabH);
    final contTop = bodyH - contH;
    final cabX = contW + TruckFrame.gap;
    final cabTop = bodyH - cabH;
    final cabColors = switch (paintId) {
      'midnight' => [
        const Color(0xFF4F7898),
        const Color(0xFF263D60),
        const Color(0xFF192D47),
      ],
      'forest' => [
        const Color(0xFF6F9672),
        const Color(0xFF3B6745),
        const Color(0xFF294A34),
      ],
      'safety' => [
        const Color(0xFFFFB453),
        const Color(0xFFE8781B),
        const Color(0xFFAA4B13),
      ],
      'sunshine' => [
        const Color(0xFFFFE27A),
        const Color(0xFFF2C12E),
        const Color(0xFFB88A12),
      ],
      'candy' => [
        const Color(0xFFFFA8CF),
        const Color(0xFFE85D9C),
        const Color(0xFFA83468),
      ],
      'royal' => [
        const Color(0xFFA683D8),
        const Color(0xFF6B3FA8),
        const Color(0xFF452473),
      ],
      'arctic' => [
        const Color(0xFFFFFFFF),
        const Color(0xFFD9E2E8),
        const Color(0xFF9AA8B2),
      ],
      'stealth' => [
        const Color(0xFF5A5F66),
        const Color(0xFF2A2D31),
        const Color(0xFF121315),
      ],
      _ => [
        const Color(0xFFDD4B3E),
        const Color(0xFFB02A20),
        const Color(0xFF86201A),
      ],
    };

    // ---- ground shadow
    canvas.drawOval(
      Rect.fromLTWH(4, bodyH + TruckFrame.under - 6, size.width - 8, 8),
      Paint()..color = Colors.black.withValues(alpha: .25),
    );

    // ---- wheels (drawn first so the body tucks over their tops)
    const r = 20.0;
    final wy = bodyH + 13;
    final x1 = contW * .2 + 10;
    final x2 = x1 + 46;
    final xf = cabX + cabW * .68;
    for (final x in [x1, x2, xf]) {
      _drawWheel(canvas, Offset(x, wy), r);
    }

    // ---- chassis + fuel tank
    canvas.drawRect(
      Rect.fromLTWH(6, bodyH, size.width - 12, 9),
      Paint()..color = const Color(0xFF2B3134),
    );
    canvas.drawRect(
      Rect.fromLTWH(6, bodyH, size.width - 12, 2),
      Paint()..color = Colors.white.withValues(alpha: .15),
    );
    final tankX = (x2 + xf) / 2 - 24;
    final tank = RRect.fromRectAndRadius(
      Rect.fromLTWH(tankX, bodyH + 8, 48, 15),
      const Radius.circular(7),
    );
    canvas.drawRRect(
      tank,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFE3E8EA), Color(0xFF7A858B)],
        ).createShader(tank.outerRect),
    );
    final strap = Paint()
      ..color = Colors.black.withValues(alpha: .35)
      ..strokeWidth = 1.5;
    canvas.drawLine(
      Offset(tankX + 12, bodyH + 8),
      Offset(tankX + 12, bodyH + 23),
      strap,
    );
    canvas.drawLine(
      Offset(tankX + 36, bodyH + 8),
      Offset(tankX + 36, bodyH + 23),
      strap,
    );

    // rear bumper (ICC bar)
    canvas.drawRect(
      Rect.fromLTWH(0, bodyH, 6, 17),
      Paint()..color = const Color(0xFFD32F2F),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, bodyH + 5, 6, 3),
      Paint()..color = Colors.white,
    );

    // ---- coupling between container and cab
    canvas.drawRect(
      Rect.fromLTWH(contW - 1, bodyH - 30, TruckFrame.gap + 2, 22),
      Paint()..color = const Color(0xFF22292C),
    );

    // ---- CARGO CONTAINER (cutaway: the interior is the board)
    final cont = Rect.fromLTWH(0, contTop, contW, contH);
    final contRR = RRect.fromRectAndRadius(cont, const Radius.circular(6));
    final metallicMix = paintId == 'original' ? 1.0 : .68;
    canvas.drawRRect(
      contRR,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(cabColors[0], const Color(0xFFEFF3F5), metallicMix)!,
            Color.lerp(cabColors[1], const Color(0xFFB5BEC3), metallicMix)!,
            Color.lerp(cabColors[2], const Color(0xFF8E989D), metallicMix)!,
          ],
        ).createShader(cont),
    );
    // dark interior behind the board
    canvas.drawRect(
      Rect.fromLTWH(wall, contTop + topRail, boardW, boardH),
      Paint()..color = const Color(0xFF1E2224),
    );

    // corner posts (left/right walls)
    for (final x0 in [0.0, contW - wall]) {
      final post = Rect.fromLTWH(x0, contTop, wall, contH);
      canvas.drawRect(
        post,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFF8C969B), Color(0xFFD7DDE0), Color(0xFF8C969B)],
          ).createShader(post),
      );
    }
    // rear door lock rods + handles (left wall)
    final rod = Paint()
      ..color = const Color(0xFF3B4247)
      ..strokeWidth = 1.5;
    final rodTop = contTop + topRail + 4;
    final rodBot = contTop + contH - floorBeam - 4;
    for (final f in [.32, .68]) {
      canvas.drawLine(Offset(wall * f, rodTop), Offset(wall * f, rodBot), rod);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(1, (rodTop + rodBot) / 2 - 6, wall - 2, 12),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFF2B3134),
    );

    // top rail with corrugation + amber marker lights
    final top = Rect.fromLTWH(0, contTop, contW, topRail);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        top,
        topLeft: const Radius.circular(6),
        topRight: const Radius.circular(6),
      ),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF7F9FA), Color(0xFF9BA5AA)],
        ).createShader(top),
    );
    final cor = Paint()
      ..color = Colors.black.withValues(alpha: .12)
      ..strokeWidth = 1;
    for (double x = 8; x < contW - 6; x += 6) {
      canvas.drawLine(
        Offset(x, contTop + 2),
        Offset(x, contTop + topRail - 2),
        cor,
      );
    }
    for (final f in [.25, .5, .75]) {
      canvas.drawCircle(
        Offset(contW * f, contTop + topRail / 2),
        2.6,
        Paint()..color = const Color(0xFFFFA000),
      );
    }

    // floor beam with cross-members + rivets
    final fb = Rect.fromLTWH(0, contTop + contH - floorBeam, contW, floorBeam);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        fb,
        bottomLeft: const Radius.circular(6),
        bottomRight: const Radius.circular(6),
      ),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF7B868C), Color(0xFF444D52)],
        ).createShader(fb),
    );
    canvas.drawLine(
      fb.topLeft,
      fb.topRight,
      Paint()
        ..color = Colors.white.withValues(alpha: .35)
        ..strokeWidth = 1,
    );
    for (double x = 10; x < contW - 6; x += 14) {
      canvas.drawCircle(
        Offset(x, fb.center.dy + 1),
        1.4,
        Paint()..color = Colors.black.withValues(alpha: .45),
      );
    }

    // tail light (left wall, near the bottom)
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(1, fb.top - 18, wall - 2, 13),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFFE53935),
    );

    canvas.drawRRect(
      contRR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.black.withValues(alpha: .45),
    );

    // ---- CAB (faces right)
    canvas.save();
    canvas.translate(cabX, cabTop);
    const cw = cabW;
    const ch = cabH;

    // exhaust stack behind the cab
    final stack = RRect.fromRectAndRadius(
      const Rect.fromLTWH(5, -20, 6, 44),
      const Radius.circular(2),
    );
    canvas.drawRRect(
      stack,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF8A949A), Color(0xFFF1F4F5), Color(0xFF8A949A)],
        ).createShader(stack.outerRect),
    );
    canvas.drawRect(
      const Rect.fromLTWH(4, -22, 8, 3),
      Paint()..color = const Color(0xFF2B3134),
    );

    final cab = Path()
      ..moveTo(0, ch)
      ..lineTo(0, 8)
      ..quadraticBezierTo(0, 0, 8, 0)
      ..lineTo(cw * .58, 0)
      ..lineTo(cw * .88, ch * .42)
      ..lineTo(cw, ch * .46)
      ..lineTo(cw, ch - 6)
      ..quadraticBezierTo(cw, ch, cw - 6, ch)
      ..close();
    canvas.drawPath(
      cab,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: cabColors,
        ).createShader(const Rect.fromLTWH(0, 0, cw, ch)),
    );
    canvas.drawPath(
      cab,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.black.withValues(alpha: .5),
    );
    // roof clearance lights
    for (var i = 0; i < 3; i++) {
      canvas.drawRect(
        Rect.fromLTWH(cw * .16 + i * 10, 2, 6, 3),
        Paint()..color = const Color(0xFFFFA000),
      );
    }

    // door
    final door = RRect.fromRectAndRadius(
      Rect.fromLTWH(cw * .10, ch * .06, cw * .74, ch * .88),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      door,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.black.withValues(alpha: .35),
    );

    // window
    final win = Path()
      ..moveTo(cw * .16, ch * .11)
      ..lineTo(cw * .56, ch * .11)
      ..lineTo(cw * .80, ch * .40)
      ..lineTo(cw * .16, ch * .40)
      ..close();
    canvas.drawPath(
      win,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFA9CBDD), Color(0xFF3E6378)],
        ).createShader(Rect.fromLTWH(cw * .16, ch * .11, cw * .64, ch * .3)),
    );
    final glare = Path()
      ..moveTo(cw * .28, ch * .11)
      ..lineTo(cw * .36, ch * .11)
      ..lineTo(cw * .46, ch * .40)
      ..lineTo(cw * .38, ch * .40)
      ..close();
    canvas.drawPath(
      glare,
      Paint()..color = Colors.white.withValues(alpha: .28),
    );
    canvas.drawPath(
      win,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFF22292C),
    );

    // door handle
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cw * .66, ch * .50, 12, 4),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFFD9DFE2),
    );

    // brand on door
    final brand = TextPainter(
      text: const TextSpan(
        text: 'PARCEL\nSTACK',
        style: TextStyle(
          fontFamily: 'Roboto',
          color: Colors.white,
          fontSize: 8,
          height: 1.05,
          fontWeight: FontWeight.w900,
          letterSpacing: .6,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    brand.paint(canvas, Offset(cw * .18, ch * .60));

    // side mirror
    canvas.drawLine(
      Offset(cw * .78, ch * .32),
      Offset(cw * .83, ch * .32),
      Paint()
        ..color = const Color(0xFF22292C)
        ..strokeWidth = 1.5,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cw * .83, ch * .24, 6, 17),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFF22292C),
    );

    // headlight + indicator
    final hl = RRect.fromRectAndRadius(
      Rect.fromLTWH(cw - 10, ch * .60, 10, 15),
      const Radius.circular(3),
    );
    canvas.drawRRect(
      hl,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFFF8D6), Color(0xFFFFE082)],
        ).createShader(hl.outerRect),
    );
    canvas.drawRRect(
      hl,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = Colors.black.withValues(alpha: .4),
    );
    canvas.drawRect(
      Rect.fromLTWH(cw - 10, ch * .79, 10, 5),
      Paint()..color = const Color(0xFFFFA000),
    );

    // front bumper
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cw - 14, ch - 13, 18, 11),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFFB9C1C5),
    );

    // cab step
    canvas.drawRect(
      Rect.fromLTWH(cw * .30, ch - 3, cw * .25, 3),
      Paint()..color = const Color(0xFF2B3134),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TruckPainter old) =>
      old.boardW != boardW || old.boardH != boardH;
}
