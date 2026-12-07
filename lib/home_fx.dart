import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _rust = Color(0xFFB95F3B);
const _ink = Color(0xFF382E29);
const _gold = Color(0xFFE9AF55);
const _sage = Color(0xFF6F8D73);
const _tau = 2 * pi;

double _seg(double t, double a, double b) =>
    ((t - a) / (b - a)).clamp(0.0, 1.0);

void _star(Canvas c, Offset o, double r, Paint p) {
  if (r <= 0) return;
  final path = Path();
  for (var i = 0; i < 8; i++) {
    final a = i * pi / 4 - pi / 2;
    final rr = i.isEven ? r : r * .28;
    final pt = o + Offset(cos(a), sin(a)) * rr;
    if (i == 0) {
      path.moveTo(pt.dx, pt.dy);
    } else {
      path.lineTo(pt.dx, pt.dy);
    }
  }
  path.close();
  c.drawPath(path, p);
}

void _text(
  Canvas c,
  String s,
  Offset center,
  double size,
  Color color, {
  double spacing = 1,
}) {
  final tp = TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(
        fontFamily: 'Roboto',
        color: color,
        fontSize: size,
        fontWeight: FontWeight.w900,
        letterSpacing: spacing,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
}

// ───────────────────────── Backdrop ─────────────────────────

class HomeBackdrop extends StatelessWidget {
  const HomeBackdrop({super.key, required this.loop});
  final Animation<double> loop;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: loop,
    builder: (_, _) => CustomPaint(painter: _BackdropPainter(loop.value)),
  );
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.t);
  final double t;

  static const _boxes = <List<double>>[
    [.08, 1, .0, 34, .3],
    [.85, 2, .2, 26, -.4],
    [.30, 1, .45, 22, .6],
    [.65, 2, .6, 38, -.2],
    [.92, 1, .85, 20, .5],
    [.15, 2, .75, 28, -.6],
    [.50, 1, .1, 18, .2],
  ];
  static const _sparks = <List<double>>[
    [.10, .06, .0, 9],
    [.88, .10, .3, 7],
    [.22, .30, .6, 6],
    [.75, .27, .15, 10],
    [.05, .50, .8, 7],
    [.95, .46, .45, 8],
    [.40, .62, .25, 6],
    [.70, .70, .7, 9],
    [.12, .80, .5, 8],
    [.88, .88, .1, 7],
    [.50, .95, .9, 6],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final mix = (sin(t * _tau * 2) + 1) / 2;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(const Color(0xFFFBF0DC), const Color(0xFFFFE6BE), mix)!,
            Color.lerp(const Color(0xFFF3DDB8), const Color(0xFFF6CFA0), mix)!,
            Color.lerp(const Color(0xFFEBC896), const Color(0xFFEFA97E), mix)!,
          ],
        ).createShader(rect),
    );

    // rotating sunburst behind the hero
    final center = Offset(size.width / 2, 150);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(t * _tau);
    final ray = Paint()..color = Colors.white.withValues(alpha: .16);
    const rays = 14;
    for (var i = 0; i < rays; i++) {
      final a = i * _tau / rays;
      const half = _tau / rays / 4;
      final p = Path()
        ..moveTo(0, 0)
        ..lineTo(cos(a - half) * 520, sin(a - half) * 520)
        ..lineTo(cos(a + half) * 520, sin(a + half) * 520)
        ..close();
      canvas.drawPath(p, ray);
    }
    canvas.restore();

    // breathing glow
    final glowR = 230 + 24 * sin(t * _tau * 6);
    canvas.drawCircle(
      center,
      glowR,
      Paint()
        ..shader = RadialGradient(
          colors: [_gold.withValues(alpha: .45), _gold.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: center, radius: glowR)),
    );

    // drifting parcels
    for (final b in _boxes) {
      final p = (t * b[1] * 2 + b[2]) % 1.0;
      final y = size.height + 50 - p * (size.height + 100);
      final x = size.width * b[0] + sin(p * _tau) * 14;
      final s = b[3];
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(b[4] + p * 1.5);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: s, height: s),
          const Radius.circular(5),
        ),
        Paint()..color = _rust.withValues(alpha: .14),
      );
      canvas.drawLine(
        Offset(-s / 2, 0),
        Offset(s / 2, 0),
        Paint()
          ..color = _rust.withValues(alpha: .2)
          ..strokeWidth = 3,
      );
      canvas.restore();
    }

    // twinkling stars
    for (final s in _sparks) {
      final k = pow(max(0.0, sin(t * _tau * 6 + s[2] * _tau)), 3).toDouble();
      _star(
        canvas,
        Offset(size.width * s[0], size.height * s[1]),
        s[3] * k,
        Paint()
          ..color = Color.lerp(_gold, Colors.white, .4)!.withValues(alpha: .9),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BackdropPainter old) => old.t != t;
}

// ───────────────────────── Hero scene ─────────────────────────

/// A truck driving along a road while parcels drop into it. Tap to honk.
class HeroScene extends StatefulWidget {
  const HeroScene({super.key, required this.intro});
  final Animation<double> intro;
  @override
  State<HeroScene> createState() => _HeroSceneState();
}

class _HeroSceneState extends State<HeroScene> with TickerProviderStateMixin {
  late final AnimationController _scene = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
  )..repeatIfEnabled();
  late final AnimationController _honk = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  );

  @override
  void dispose() {
    _scene.dispose();
    _honk.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.heavyImpact();
        SystemSound.play(SystemSoundType.click);
        _honk.forward(from: 0);
      },
      child: AnimatedBuilder(
        animation: Listenable.merge([_scene, _honk, widget.intro]),
        builder: (_, _) => CustomPaint(
          painter: _ScenePainter(_scene.value, _honk.value, widget.intro.value),
          size: Size.infinite,
        ),
      ),
    ),
  );
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.t, this.honk, this.intro);
  final double t, honk, intro;

  static const _kraft = [
    Color(0xFFD8A361),
    Color(0xFFB97A3F),
    Color(0xFFE9C27D),
  ];
  static const _slots = [
    (x: 30.0, size: 38.0, y: 0.0),
    (x: 72.0, size: 38.0, y: 0.0),
    (x: 51.0, size: 34.0, y: 38.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final w = size.width, h = size.height;
    final roadTop = h - 30;
    _sky(canvas, w, h);
    _hills(canvas, w, roadTop);
    _clouds(canvas, w);
    _road(canvas, w, h, roadTop);

    final arrive = Curves.easeOutCubic.transform(_seg(intro, 0, .55));
    final dx = -(1 - arrive) * (w / 2 + 140);
    final bob = arrive < 1 ? 0.0 : sin(t * _tau * 14) * 1.1;
    final jump = sin(honk * pi) * 16;
    final left = w / 2 - 90 + dx;
    const wheelR = 13.0;
    final wheelCY = roadTop - wheelR + 2 - jump;
    final base = roadTop - 22 - bob - jump;
    final floorY = base - 10;

    // shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(left + 88, roadTop + 7),
        width: 176 * (1 - jump / 60),
        height: 10,
      ),
      Paint()..color = Colors.black.withValues(alpha: .22),
    );

    // speed lines
    final streak = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.5;
    for (var i = 0; i < 4; i++) {
      final p = (t * 9 + i * .25) % 1.0;
      final y = roadTop - 14 - i * 11.0;
      final x = left - 10 - p * 80;
      streak.color = Colors.white.withValues(alpha: (1 - p) * .6);
      canvas.drawLine(Offset(x, y), Offset(x - 22, y), streak);
    }

    canvas.save();
    canvas.translate(left, 0);

    // exhaust puffs
    for (var i = 0; i < 4; i++) {
      final p = (t * 7 + i / 4) % 1.0;
      canvas.drawCircle(
        Offset(124 - p * 12, floorY - 58 - p * 34),
        3 + p * 8,
        Paint()..color = Colors.white.withValues(alpha: (1 - p) * .55),
      );
    }

    // chassis
    canvas.drawRRect(
      RRect.fromLTRBR(-4, floorY, 182, base, const Radius.circular(4)),
      Paint()..color = const Color(0xFF2B211C),
    );

    // bed back wall
    final bed = RRect.fromLTRBR(
      0,
      floorY - 36,
      118,
      floorY,
      const Radius.circular(5),
    );
    canvas.drawRRect(bed, Paint()..color = const Color(0xFF9C5A3C));
    final slat = Paint()
      ..color = Colors.black.withValues(alpha: .12)
      ..strokeWidth = 2;
    for (var x = 18.0; x < 118; x += 20) {
      canvas.drawLine(Offset(x, floorY - 34), Offset(x, floorY - 2), slat);
    }

    // parcels
    for (var i = 0; i < 3; i++) {
      final land = .14 + .17 * i;
      final start = land - .12;
      if (t < start) continue;
      final slot = _slots[i];
      final fall = _seg(t, start, land);
      var dy = -150 * (1 - Curves.easeInQuad.transform(fall));
      final since = t - land;
      final squash = (since >= 0 && since < .05)
          ? sin(since / .05 * pi) * .2
          : 0.0;
      final lift = _seg(t, .78 + i * .025, .93);
      final out = Curves.easeInCubic.transform(lift);
      dy -= out * 110;
      final alpha = 1 - lift;
      if (alpha <= 0) continue;
      final bottom = Offset(slot.x + out * 50, floorY - 2 - slot.y + dy);
      _box(
        canvas,
        bottom,
        slot.size * (1 + out * .25),
        _kraft[i],
        squash,
        alpha,
      );
      if (since >= 0 && since < .09) {
        final k = since / .09;
        for (var j = 0; j < 6; j++) {
          final a = pi + j * pi / 5;
          final o =
              Offset(slot.x, floorY - 2 - slot.y) +
              Offset(cos(a), sin(a)) * (10 + k * 26);
          canvas.drawCircle(
            o,
            2.4 * (1 - k),
            Paint()..color = _gold.withValues(alpha: 1 - k),
          );
        }
      }
    }

    // bed front wall
    final front = RRect.fromLTRBR(
      0,
      floorY - 20,
      118,
      floorY,
      const Radius.circular(5),
    );
    canvas.drawRRect(
      front,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFE2764A), Color(0xFFA9482A)],
        ).createShader(front.outerRect),
    );
    canvas.drawRect(
      Rect.fromLTWH(4, floorY - 17, 110, 2),
      Paint()..color = Colors.white.withValues(alpha: .35),
    );

    // headlight beam
    final flick = .8 + .2 * sin(t * _tau * 20);
    final beam = Path()
      ..moveTo(180, floorY - 22)
      ..lineTo(290, floorY - 40)
      ..lineTo(290, floorY + 2)
      ..close();
    canvas.drawPath(
      beam,
      Paint()
        ..shader = LinearGradient(
          colors: [
            _gold.withValues(alpha: .5 * flick),
            _gold.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTWH(180, floorY - 40, 110, 42)),
    );

    // cab
    final cab = Path()
      ..moveTo(122, floorY)
      ..lineTo(122, floorY - 54)
      ..lineTo(154, floorY - 54)
      ..quadraticBezierTo(166, floorY - 52, 171, floorY - 34)
      ..lineTo(182, floorY - 28)
      ..lineTo(182, floorY)
      ..close();
    canvas.drawPath(
      cab,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF08A58), Color(0xFFB95F3B)],
        ).createShader(Rect.fromLTWH(122, floorY - 54, 60, 54)),
    );
    final win = RRect.fromLTRBR(
      130,
      floorY - 48,
      156,
      floorY - 30,
      const Radius.circular(5),
    );
    canvas.drawRRect(win, Paint()..color = const Color(0xFFBFE3F0));
    canvas.drawLine(
      Offset(136, floorY - 46),
      Offset(142, floorY - 32),
      Paint()
        ..color = Colors.white.withValues(alpha: .7)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(Offset(177, floorY - 18), 4.5, Paint()..color = _gold);
    canvas.drawCircle(
      Offset(177, floorY - 18),
      8,
      Paint()..color = _gold.withValues(alpha: .35 * flick),
    );
    canvas.drawRect(
      Rect.fromLTWH(120, floorY - 62, 5, 10),
      Paint()..color = const Color(0xFF2B211C),
    );

    // wheels
    for (final wx in const [26.0, 90.0, 150.0]) {
      final c = Offset(wx, wheelCY);
      canvas.drawCircle(c, wheelR, Paint()..color = const Color(0xFF1E1714));
      canvas.drawCircle(c, 7, Paint()..color = const Color(0xFFD9C7A8));
      final spoke = Paint()
        ..color = const Color(0xFF6B5B50)
        ..strokeWidth = 2;
      final ang = t * _tau * 10;
      for (var k = 0; k < 4; k++) {
        final a = ang + k * pi / 2;
        canvas.drawLine(c, c + Offset(cos(a), sin(a)) * 6.5, spoke);
      }
      canvas.drawCircle(c, 2, Paint()..color = const Color(0xFF2B211C));
    }

    // "delivered" celebration
    final tt = _seg(t, .8, .96);
    if (tt > 0 && tt < 1) {
      final a = sin(tt * pi).clamp(0.0, 1.0);
      _text(
        canvas,
        'DELIVERED!',
        Offset(70, floorY - 96 - tt * 22),
        13,
        _sage.withValues(alpha: a),
        spacing: 1.5,
      );
      final sp = Paint()..color = _gold.withValues(alpha: a);
      _star(canvas, Offset(14, floorY - 80 - tt * 16), 7, sp);
      _star(canvas, Offset(128, floorY - 90 - tt * 26), 9, sp);
      _star(canvas, Offset(100, floorY - 122 - tt * 10), 5, sp);
    }

    // honk bubble + sound waves
    if (honk > 0 && honk < 1) {
      final s = Curves.easeOutBack.transform(min(1.0, honk * 4));
      final a = honk < .7 ? 1.0 : (1 - honk) / .3;
      final bc = Offset(150, floorY - 92 - honk * 10);
      final bubble = RRect.fromRectAndRadius(
        Rect.fromCenter(center: bc, width: 98 * s, height: 28 * s),
        Radius.circular(14 * s),
      );
      canvas.drawRRect(
        bubble,
        Paint()..color = Colors.white.withValues(alpha: a),
      );
      canvas.drawRRect(
        bubble,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = _ink.withValues(alpha: a),
      );
      _text(canvas, 'BEEP BEEP!', bc, 12 * s, _ink.withValues(alpha: a));
      for (var k = 0; k < 2; k++) {
        canvas.drawArc(
          Rect.fromCircle(
            center: Offset(182, floorY - 20),
            radius: 14 + k * 12 + honk * 26,
          ),
          -.7,
          1.4,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round
            ..color = _gold.withValues(alpha: a * (1 - k * .4)),
        );
      }
    }
    canvas.restore();
  }

  void _box(
    Canvas c,
    Offset bottom,
    double size,
    Color color,
    double squash,
    double alpha,
  ) {
    final bw = size * (1 + squash), bh = size * (1 - squash);
    final rect = Rect.fromLTWH(bottom.dx - bw / 2, bottom.dy - bh, bw, bh);
    final r = RRect.fromRectAndRadius(rect, const Radius.circular(4));
    c.save();
    c.clipRRect(r);
    c.drawRect(rect, Paint()..color = color.withValues(alpha: alpha));
    c.drawRect(
      Rect.fromLTWH(rect.left, rect.bottom - bh * .2, bw, bh * .2),
      Paint()..color = Colors.black.withValues(alpha: .14 * alpha),
    );
    c.drawRect(
      Rect.fromLTWH(rect.center.dx - bw * .1, rect.top, bw * .2, bh),
      Paint()..color = const Color(0xFFF7EBD5).withValues(alpha: .85 * alpha),
    );
    c.drawRect(
      Rect.fromLTWH(rect.left, rect.top, bw, 3),
      Paint()..color = Colors.white.withValues(alpha: .35 * alpha),
    );
    c.restore();
    c.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = _ink.withValues(alpha: .35 * alpha),
    );
  }

  void _sky(Canvas c, double w, double h) {
    final rect = Rect.fromLTWH(0, 0, w, h);
    c.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF9ED3E6), Color(0xFFCFE9EC), Color(0xFFFBE3BE)],
          stops: [0, .55, 1],
        ).createShader(rect),
    );
    final sun = Offset(w * .74, h * .36);
    final pulse = 1 + .06 * sin(t * _tau * 2);
    c.drawCircle(
      sun,
      62 * pulse,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFE7A3).withValues(alpha: .9),
            const Color(0xFFFFE7A3).withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: sun, radius: 62 * pulse)),
    );
    c.drawCircle(sun, 24, Paint()..color = const Color(0xFFFFD873));
    c.drawCircle(sun, 18, Paint()..color = const Color(0xFFFFE9A8));
  }

  void _hills(Canvas c, double w, double roadTop) {
    final layers = [
      (
        k: 1,
        amp: 16.0,
        up: 46.0,
        freq: 1.2,
        color: _rust.withValues(alpha: .14),
      ),
      (k: 2, amp: 9.0, up: 20.0, freq: 2.4, color: _sage.withValues(alpha: .3)),
    ];
    for (final l in layers) {
      final path = Path()..moveTo(0, roadTop);
      for (double x = 0; x <= w; x += 6) {
        final y =
            roadTop -
            l.up -
            l.amp * sin(x / w * _tau * l.freq + t * _tau * l.k);
        path.lineTo(x, y);
      }
      path
        ..lineTo(w, roadTop)
        ..close();
      c.drawPath(path, Paint()..color = l.color);
    }
  }

  void _clouds(Canvas c, double w) {
    final span = w + 200;
    for (final cl in const [
      (.2, 22.0, 1.0, 1),
      (.6, 52.0, .7, 2),
      (.9, 12.0, .85, 1),
    ]) {
      final x = ((cl.$1 * span - t * span * cl.$4) % span) - 100;
      final s = cl.$3;
      final y = cl.$2;
      final p = Paint()..color = Colors.white.withValues(alpha: .8);
      c.drawCircle(Offset(x, y), 12 * s, p);
      c.drawCircle(Offset(x + 14 * s, y - 7 * s), 15 * s, p);
      c.drawCircle(Offset(x + 30 * s, y), 11 * s, p);
      c.drawRRect(
        RRect.fromLTRBR(
          x - 10 * s,
          y,
          x + 38 * s,
          y + 11 * s,
          Radius.circular(6 * s),
        ),
        p,
      );
    }
  }

  void _road(Canvas c, double w, double h, double roadTop) {
    c.drawRect(
      Rect.fromLTRB(0, roadTop, w, h),
      Paint()..color = const Color(0xFF4A3F39),
    );
    c.drawRect(
      Rect.fromLTWH(0, roadTop, w, 3),
      Paint()..color = const Color(0xFF6B5B50),
    );
    const period = 52.0;
    final off = (t * 6 * period) % period;
    final dash = Paint()
      ..color = const Color(0xFFF7EBD5).withValues(alpha: .85);
    final y = roadTop + (h - roadTop) * .6;
    for (var x = -off; x < w; x += period) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, 28, 3),
          const Radius.circular(2),
        ),
        dash,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ScenePainter old) => true;
}

// ───────────────────────── Title ─────────────────────────

class AnimatedTitle extends StatelessWidget {
  const AnimatedTitle({super.key, required this.loop, required this.intro});
  final Animation<double> loop;
  final Animation<double> intro;

  Widget _letter(String ch, int idx, Color c) {
    final p = ((intro.value - .1 - idx * .045) / .35).clamp(0.0, 1.0);
    final s = Curves.elasticOut.transform(p);
    final wave = sin(loop.value * _tau * 6 + idx * .6) * 3;
    return Transform.translate(
      offset: Offset(0, wave - (1 - p) * 40),
      child: Transform.scale(
        scale: s,
        child: Text(
          ch,
          style: TextStyle(
            fontSize: 42,
            fontWeight: FontWeight.w900,
            color: c,
            height: .95,
            letterSpacing: -1,
          ),
        ),
      ),
    );
  }

  Widget _lines(Color c) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [for (var i = 0; i < 6; i++) _letter('PARCEL'[i], i, c)],
      ),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [for (var i = 0; i < 5; i++) _letter('STACK'[i], 6 + i, c)],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([loop, intro]),
    builder: (_, _) {
      final phase = (loop.value * 8) % 1.0;
      final s = -.2 + 1.4 * _seg(phase, 0, .5);
      double cl(double v) => v.clamp(0.0, 1.0);
      return Stack(
        alignment: Alignment.center,
        children: [
          Transform.translate(
            offset: const Offset(0, 5),
            child: _lines(const Color(0x33382E29)),
          ),
          ShaderMask(
            shaderCallback: (r) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_ink, _rust],
            ).createShader(r),
            child: _lines(Colors.white),
          ),
          ShaderMask(
            shaderCallback: (r) => LinearGradient(
              begin: const Alignment(-1, -.4),
              end: const Alignment(1, .4),
              colors: const [
                Color(0x00FFFFFF),
                Color(0xE6FFFFFF),
                Color(0x00FFFFFF),
              ],
              stops: [cl(s - .14), cl(s), cl(s + .14)],
            ).createShader(r),
            child: _lines(Colors.white),
          ),
        ],
      );
    },
  );
}

// ───────────────────────── Small building blocks ─────────────────────────

/// Fades and springs a child up from below, staggered by [start].
class Reveal extends StatelessWidget {
  const Reveal({
    super.key,
    required this.controller,
    required this.start,
    required this.child,
  });
  final Animation<double> controller;
  final double start;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final anim = CurvedAnimation(
      parent: controller,
      curve: Interval(start, min(1.0, start + .4), curve: Curves.easeOutBack),
    );
    return AnimatedBuilder(
      animation: anim,
      builder: (_, _) => Opacity(
        opacity: anim.value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, 40 * (1 - anim.value)),
          child: child,
        ),
      ),
    );
  }
}

/// Squishes its child while pressed.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.onTap, required this.child});
  final VoidCallback onTap;
  final Widget child;
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => _set(true),
    onTapUp: (_) => _set(false),
    onTapCancel: () => _set(false),
    onTap: widget.onTap,
    child: AnimatedScale(
      scale: _down ? .94 : 1,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOut,
      child: widget.child,
    ),
  );
}

class StatChip extends StatelessWidget {
  const StatChip({
    super.key,
    required this.loop,
    required this.icon,
    required this.prefix,
    required this.value,
    required this.color,
    this.suffix = '',
    this.phase = 0,
  });
  final Animation<double> loop;
  final IconData icon;
  final String prefix, suffix;
  final int value;
  final Color color;
  final double phase;

  @override
  Widget build(BuildContext context) {
    final hsl = HSLColor.fromColor(color);
    final light = hsl
        .withLightness((hsl.lightness + .12).clamp(0.0, 1.0))
        .toColor();
    final dark = hsl
        .withLightness((hsl.lightness - .16).clamp(0.0, 1.0))
        .toColor();
    return AnimatedBuilder(
      animation: loop,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, -2 * max(0.0, sin(loop.value * _tau * 6 + phase))),
        child: child,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [light, color],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.white.withValues(alpha: .6),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(color: dark, offset: const Offset(0, 4)),
            BoxShadow(
              color: color.withValues(alpha: .4),
              blurRadius: 12,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedBuilder(
              animation: loop,
              builder: (_, child) => Transform.rotate(
                angle: .25 * sin(loop.value * _tau * 6 + phase),
                child: Transform.scale(
                  scale: 1 + .15 * max(0.0, sin(loop.value * _tau * 6 + phase)),
                  child: child,
                ),
              ),
              child: Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 15, color: dark),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: value.toDouble()),
                duration: const Duration(milliseconds: 1400),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => Text(
                  '$prefix${v.round()}$suffix',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    shadows: [
                      Shadow(color: Color(0x55000000), offset: Offset(0, 1.5)),
                    ],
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

class PlayButton extends StatelessWidget {
  const PlayButton({
    super.key,
    required this.loop,
    required this.subtitle,
    required this.onTap,
  });
  final Animation<double> loop;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: () {
      HapticFeedback.mediumImpact();
      onTap();
    },
    child: AnimatedBuilder(
      animation: loop,
      builder: (_, _) {
        final t = loop.value;
        final pulse = sin(t * _tau * 6);
        // every 3s the whole button does a little "tap me" wiggle
        final ph = (t * 8) % 1.0;
        final wig = ph > .82
            ? sin((ph - .82) / .18 * pi * 4) * (1 - (ph - .82) / .18)
            : 0.0;
        return Transform.rotate(
          angle: wig * .03,
          child: Transform.scale(
            scale: 1 + .02 * pulse + (wig.abs() * .015),
            child: SizedBox(
              height: 82,
              child: Stack(
                children: [
                  // chunky 3D lip
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 6,
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFF6E2A15),
                        borderRadius: BorderRadius.circular(26),
                        boxShadow: [
                          BoxShadow(
                            color: _rust.withValues(alpha: .5),
                            blurRadius: 18 + 6 * pulse,
                            offset: const Offset(0, 9),
                          ),
                          BoxShadow(
                            color: _gold.withValues(alpha: .3 + .2 * pulse),
                            blurRadius: 24,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    bottom: 6,
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(26),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color.lerp(
                              const Color(0xFFFF9A63),
                              const Color(0xFFF2824F),
                              (pulse + 1) / 2,
                            )!,
                            const Color(0xFFC4532F),
                          ],
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .7),
                          width: 2.5,
                        ),
                      ),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(painter: _PlayBgPainter(t)),
                          ),
                          // glossy top highlight
                          Positioned(
                            left: 14,
                            right: 14,
                            top: 5,
                            height: 16,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.white.withValues(alpha: .45),
                                    Colors.white.withValues(alpha: 0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: CustomPaint(painter: _ShinePainter(t, 0)),
                          ),
                          Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 50,
                                    height: 50,
                                    child: Stack(
                                      alignment: Alignment.center,
                                      clipBehavior: Clip.none,
                                      children: [
                                        Positioned.fill(
                                          child: CustomPaint(
                                            painter: _RipplePainter(t),
                                          ),
                                        ),
                                        Container(
                                          width: 50,
                                          height: 50,
                                          decoration: const BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient: LinearGradient(
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              colors: [
                                                Colors.white,
                                                Color(0xFFF4DCC4),
                                              ],
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Color(0x55000000),
                                                offset: Offset(0, 4),
                                                blurRadius: 6,
                                              ),
                                            ],
                                          ),
                                          child: Transform.translate(
                                            offset: Offset(2 + 3 * pulse, 0),
                                            child: Transform.scale(
                                              scale: 1 + .08 * pulse,
                                              child: const Icon(
                                                Icons.play_arrow_rounded,
                                                size: 36,
                                                color: _rust,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          for (var i = 0; i < 4; i++)
                                            Transform.translate(
                                              offset: Offset(
                                                0,
                                                -5 *
                                                    max(
                                                      0.0,
                                                      sin(
                                                        t * _tau * 12 - i * 1.1,
                                                      ),
                                                    ),
                                              ),
                                              child: Text(
                                                'PLAY'[i],
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 30,
                                                  fontWeight: FontWeight.w900,
                                                  letterSpacing: 3,
                                                  height: 1,
                                                  shadows: [
                                                    Shadow(
                                                      color: Color(0x66000000),
                                                      offset: Offset(0, 4),
                                                      blurRadius: 3,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(
                                            alpha: .22,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Text(
                                          subtitle.toUpperCase(),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            letterSpacing: 1.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(width: 6),
                                  for (var i = 0; i < 3; i++)
                                    Opacity(
                                      opacity:
                                          (.25 +
                                                  .75 *
                                                      max(
                                                        0.0,
                                                        sin(
                                                          t * _tau * 12 -
                                                              i * 1.0,
                                                        ),
                                                      ))
                                              .clamp(0.0, 1.0),
                                      child: const Icon(
                                        Icons.chevron_right_rounded,
                                        color: Colors.white,
                                        size: 24,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Parcels and sparkles floating up inside the PLAY button.
class _PlayBgPainter extends CustomPainter {
  _PlayBgPainter(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 9; i++) {
      final p = (t * 8 + i * .113) % 1.0;
      final x = size.width * ((i * .137 + .05) % 1.0);
      final y = size.height + 12 - p * (size.height + 24);
      final s = 8.0 + (i % 3) * 3;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p * pi * (i.isEven ? 1 : -1));
      final a = sin(p * pi) * .3;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: s, height: s),
          const Radius.circular(2),
        ),
        Paint()..color = Colors.white.withValues(alpha: a),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _PlayBgPainter old) => old.t != t;
}

/// Rising embers for the Daily card.
class _EmberPainter extends CustomPainter {
  _EmberPainter(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 12; i++) {
      final p = (t * 10 + i * .31) % 1.0;
      final x =
          size.width * (.3 + .7 * ((i * .618) % 1.0)) + sin(p * 7 + i) * 7;
      final y = size.height + 6 - p * (size.height + 12);
      canvas.drawCircle(
        Offset(x, y),
        3 * (1 - p) + .8,
        Paint()
          ..color = Color.lerp(
            const Color(0xFFFFF1B0),
            const Color(0xFFFF5A1F),
            p,
          )!.withValues(alpha: (1 - p) * .9),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _EmberPainter old) => old.t != t;
}

/// Little cargo blocks tumbling down the Endless card.
class _BlocksPainter extends CustomPainter {
  _BlocksPainter(this.t);
  final double t;
  static const _cols = [
    Color(0xFFE9AF55),
    Color(0xFFD8A361),
    Color(0xFFE2764A),
  ];
  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 10; i++) {
      final p = (t * 6 + i * .1) % 1.0;
      final x = size.width * ((i * .173 + .08) % 1.0);
      final y = -10 + p * (size.height + 20);
      final s = 7.0 + (i % 3) * 3;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p * pi * (i.isEven ? 1.5 : -1.5));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: s, height: s),
          const Radius.circular(2),
        ),
        Paint()..color = _cols[i % 3].withValues(alpha: .28),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BlocksPainter old) => old.t != t;
}

class _RipplePainter extends CustomPainter {
  _RipplePainter(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    for (var i = 0; i < 2; i++) {
      final p = (t * 6 + i * .5) % 1.0;
      canvas.drawCircle(
        c,
        24 + p * 16,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Colors.white.withValues(alpha: (1 - p) * .65),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RipplePainter old) => old.t != t;
}

/// A diagonal light band that sweeps across, then rests.
class _ShinePainter extends CustomPainter {
  _ShinePainter(this.t, this.offset);
  final double t, offset;
  @override
  void paint(Canvas canvas, Size size) {
    final phase = (t * 8 + offset) % 1.0;
    final k = _seg(phase, 0, .55);
    if (k <= 0 || k >= 1) return;
    final x = -80 + (size.width + 160) * Curves.easeInOut.transform(k);
    final path = Path()
      ..moveTo(x, 0)
      ..lineTo(x + 46, 0)
      ..lineTo(x + 46 - 30, size.height)
      ..lineTo(x - 30, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white.withValues(alpha: .28));
  }

  @override
  bool shouldRepaint(covariant _ShinePainter old) => old.t != t;
}

enum CardAnim { flame, orbit }

class FeatureCard extends StatelessWidget {
  const FeatureCard({
    super.key,
    required this.loop,
    required this.anim,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.colors,
    required this.dark,
    required this.onTap,
    this.phase = 0,
    this.trailing,
    this.badgeIcon,
  });
  final Animation<double> loop;
  final CardAnim anim;
  final IconData? badgeIcon;
  final IconData icon;
  final String title, subtitle, badge;
  final List<Color> colors;
  final bool dark;
  final VoidCallback onTap;
  final double phase;

  /// Small extra action shown in the card's top row, before the badge.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : _ink;
    return Pressable(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedBuilder(
        animation: loop,
        builder: (_, _) {
          final t = loop.value;
          final badgeScale = 1 + .06 * sin(t * _tau * 12 + phase);
          Widget iconWidget;
          if (anim == CardAnim.flame) {
            final f = (sin(t * _tau * 24) + sin(t * _tau * 36 + 1)) / 2;
            iconWidget = Transform.rotate(
              angle: .09 * sin(t * _tau * 30),
              child: Transform.scale(
                scale: 1 + .1 * f,
                child: Icon(
                  icon,
                  size: 24,
                  color: Color.lerp(
                    const Color(0xFFFF6A2B),
                    const Color(0xFFFFC23E),
                    (f + 1) / 2,
                  ),
                ),
              ),
            );
          } else {
            iconWidget = Transform.scale(
              scale: 1 + .1 * sin(t * _tau * 6),
              child: Icon(icon, size: 22, color: _gold),
            );
          }
          final hsl = HSLColor.fromColor(colors.last);
          final lip = hsl
              .withLightness((hsl.lightness - .14).clamp(0.0, 1.0))
              .toColor();
          return Container(
            clipBehavior: Clip.antiAlias,
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: colors,
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: dark ? .14 : .55),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(color: lip, offset: const Offset(0, 4)),
                BoxShadow(
                  color: colors.last.withValues(alpha: .35),
                  blurRadius: 14,
                  offset: const Offset(0, 9),
                ),
              ],
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: anim == CardAnim.flame
                        ? _EmberPainter(t)
                        : _BlocksPainter(t),
                  ),
                ),
                Positioned(
                  right: -18,
                  bottom: -24,
                  child: Transform.rotate(
                    angle: -.3 + .08 * sin(t * _tau * 4 + phase),
                    child: Icon(
                      icon,
                      size: 78,
                      color: (dark ? _gold : Colors.white).withValues(
                        alpha: .16,
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: CustomPaint(painter: _ShinePainter(t, phase / _tau)),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 40,
                          height: 40,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              if (anim == CardAnim.orbit)
                                Positioned.fill(
                                  child: CustomPaint(painter: _OrbitPainter(t)),
                                ),
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(
                                    alpha: dark ? .12 : .42,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Center(child: iconWidget),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        if (trailing != null) ...[
                          trailing!,
                          const SizedBox(width: 6),
                        ],
                        Transform.scale(
                          scale: badgeScale,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: dark ? _gold : _ink,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (badgeIcon != null) ...[
                                  Icon(
                                    badgeIcon,
                                    size: 12,
                                    color: dark ? _ink : Colors.white,
                                  ),
                                  const SizedBox(width: 3),
                                ],
                                Text(
                                  badge,
                                  style: TextStyle(
                                    color: dark ? _ink : Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontSize: 16,
                        height: 1.1,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg.withValues(alpha: .78),
                        fontSize: 11,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// A gold spark circling the icon.
class _OrbitPainter extends CustomPainter {
  _OrbitPainter(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 1;
    for (var i = 0; i < 8; i++) {
      final a = t * _tau * 12 - i * .22;
      canvas.drawCircle(
        c + Offset(cos(a), sin(a)) * r,
        3.2 - i * .35,
        Paint()..color = _gold.withValues(alpha: 1 - i / 8),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OrbitPainter old) => old.t != t;
}

enum MiniAnim { pulse, sway, spin }

class MiniTile extends StatelessWidget {
  const MiniTile({
    super.key,
    required this.loop,
    required this.anim,
    required this.icon,
    required this.label,
    required this.onTap,
    this.detail,
  });
  final Animation<double> loop;
  final MiniAnim anim;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Small secondary line under the label, e.g. "12 / 30".
  final String? detail;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: () {
      HapticFeedback.selectionClick();
      onTap();
    },
    child: Container(
      height: 58,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .82),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD9BC92).withValues(alpha: .9),
            offset: const Offset(0, 3),
          ),
          BoxShadow(
            color: _rust.withValues(alpha: .12),
            blurRadius: 10,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: _rust.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: AnimatedBuilder(
                animation: loop,
                builder: (_, child) {
                  final t = loop.value;
                  switch (anim) {
                    case MiniAnim.pulse:
                      return Transform.scale(
                        scale: 1 + .12 * sin(t * _tau * 6),
                        child: child,
                      );
                    case MiniAnim.sway:
                      return Transform.translate(
                        offset: Offset(2.5 * sin(t * _tau * 6), 0),
                        child: Transform.rotate(
                          angle: .08 * sin(t * _tau * 6),
                          child: child,
                        ),
                      );
                    case MiniAnim.spin:
                      return Transform.rotate(
                        angle: t * _tau * 2,
                        child: child,
                      );
                  }
                },
                child: Icon(icon, color: _rust, size: 22),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                  ),
                ),
                if (detail != null)
                  Text(
                    detail!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _ink.withValues(alpha: .55),
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: _ink.withValues(alpha: .35),
            size: 20,
          ),
        ],
      ),
    ),
  );
}

/// Tests switch this off so `pumpAndSettle` can finish.
bool loopAnimationsEnabled = true;

extension LoopController on AnimationController {
  /// Repeats forever unless looping animations are disabled.
  void repeatIfEnabled() {
    if (loopAnimationsEnabled) repeat();
  }
}

extension IntroController on AnimationController {
  /// Plays the entrance animation (skipped to the end when animations are off).
  void playIntro() {
    if (loopAnimationsEnabled) {
      forward();
    } else {
      value = 1;
    }
  }
}
