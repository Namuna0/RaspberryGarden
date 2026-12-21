import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// ホームの画面の演出。全ての層は一つの時計（秒）を使い、描画だけを更新する。
abstract class _HomePainting extends CustomPainter {
  _HomePainting(this.clock) : super(repaint: clock);
  final ValueListenable<double> clock;
  double get time => clock.value;
}

/// ゆっくり舞い落ちる花びら。同じ花びらが画面の端で入れ替わるように、位置は経過時間から求める。
class HomePetals extends _HomePainting {
  HomePetals(super.clock, {required this.light, required this.deep});

  /// 花びらの明るい側と濃い側の色（スキンの色）。
  final Color light;
  final Color deep;

  static final _petal = Path()
    ..moveTo(0, 1)
    ..cubicTo(-.54, .46, -.96, -.77, -.25, -.98)
    ..quadraticBezierTo(-.05, -1, 0, -.7)
    ..quadraticBezierTo(.16, -1, .37, -.92)
    ..cubicTo(.92, -.57, .5, .59, 0, 1);

  late final _paint = Paint()
    ..shader = ui.Gradient.linear(
      const Offset(-.55, -.92),
      const Offset(.3, 1),
      [Colors.white, light, deep],
      const [0, .55, 1],
    );

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, t = time;
    final k = (size.shortestSide / 390).clamp(.76, 1.45);
    for (var i = 0; i < 14; i++) {
      final f = i * .6827 % 1;
      final phase = i * 3.781;
      final fall = (i * .317 + t * (.028 + .03 * f)) % 1;
      final x0 = i * .731 + .23 * fall + .085 * math.sin(phase + fall * 8.5);
      final p = Offset(w * ((x0 % 1) * 1.24 - .12), h * (1.16 * fall - .08));
      final roll = phase + t * (.8 + .6 * f);
      final length = k * (3.5 + 6 * f + (i % 7 == 0 ? 5 : 0));
      _paint.color = Colors.black.withValues(alpha: .62);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(roll * .58 + .45 * math.sin(roll));
      canvas.scale(length * (.13 + .87 * math.cos(roll).abs()), length);
      canvas.drawPath(_petal, _paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant HomePetals old) =>
      clock != old.clock || light != old.light || deep != old.deep;
}

/// 庭にまたたく小さな光（四つの角の星）。場所は決まっていて、明るさだけがゆっくり変わる。
class HomeSparkles extends _HomePainting {
  HomeSparkles(super.clock, {required this.color});

  final Color color;

  static Path _star(double r) {
    final w = .32 * r;
    return Path()
      ..moveTo(0, -r)
      ..quadraticBezierTo(w * .2, -w * .2, r, 0)
      ..quadraticBezierTo(w * .2, w * .2, 0, r)
      ..quadraticBezierTo(-w * .2, w * .2, -r, 0)
      ..quadraticBezierTo(-w * .2, -w * .2, 0, -r);
  }

  static final _unit = _star(1);

  @override
  void paint(Canvas canvas, Size size) {
    final t = time;
    final k = (size.shortestSide / 390).clamp(.8, 1.4);
    final paint = Paint();
    for (var i = 0; i < 16; i++) {
      final x = (i * .6180339 + .13) % 1;
      final y = (i * .3819660 + .07 * (i % 3)) % 1;
      final twinkle = math.sin(t * (.7 + .23 * (i % 5)) + i * 2.4);
      final glow = twinkle * twinkle;
      if (glow < .04) continue;
      final r = k * (2.2 + 3.2 * ((i * .37) % 1)) * (.6 + .4 * glow);
      paint.color = (i % 4 == 0 ? color : Colors.white).withValues(
        alpha: .85 * glow,
      );
      canvas.save();
      canvas.translate(size.width * x, size.height * (.06 + .8 * y));
      canvas.scale(r);
      canvas.drawPath(_unit, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant HomeSparkles old) =>
      clock != old.clock || color != old.color;
}

/// アイコンの輪の飾り。アイコンの中心を通る細い線と、ゆっくり回る目盛り、アイコンのあいだでまたたく星。
class HomeRingLines extends _HomePainting {
  HomeRingLines(
    super.clock, {
    required this.radius,
    required this.gap,
    required this.count,
    required this.color,
  });

  /// 輪の半径（アイコンの中心まで）。
  final double radius;

  /// 輪の線から、内と外の目盛りまでの距離。
  final double gap;

  /// アイコンの数（星はそのあいだに置く）。
  final int count;
  final Color color;

  static final _star = Path()
    ..moveTo(0, -1)
    ..quadraticBezierTo(.12, -.12, 1, 0)
    ..quadraticBezierTo(.12, .12, 0, 1)
    ..quadraticBezierTo(-.12, .12, -1, 0)
    ..quadraticBezierTo(-.12, -.12, 0, -1);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), t = time;
    final line = Paint()..style = PaintingStyle.stroke;
    canvas.drawCircle(
      c,
      radius,
      line
        ..strokeWidth = 5
        ..color = color.withValues(alpha: .22),
    );
    canvas.drawCircle(
      c,
      radius,
      line
        ..strokeWidth = 1.3
        ..color = Colors.white.withValues(alpha: .9),
    );
    // 内と外の目盛りは、逆向きにゆっくり回る
    for (final (r, turn, ticks) in [
      (radius - gap, t * .05, 72),
      (radius + gap, -t * .035, 96),
    ]) {
      line
        ..strokeWidth = 1.1
        ..color = Colors.white.withValues(alpha: .7);
      for (var i = 0; i < ticks; i++) {
        final a = turn + i * 2 * math.pi / ticks;
        final long = i % 6 == 0;
        final dir = Offset(math.cos(a), math.sin(a));
        if (long) line.color = color.withValues(alpha: .75);
        canvas.drawLine(
          c + dir * (r - (long ? 4 : 1.5)),
          c + dir * (r + (long ? 4 : 1.5)),
          line,
        );
        if (long) line.color = Colors.white.withValues(alpha: .7);
      }
    }
    final fill = Paint();
    for (var i = 0; i < count; i++) {
      final a = -math.pi / 2 + (i + .5) * 2 * math.pi / count;
      final twinkle = .55 + .45 * math.sin(t * 1.7 + i * 1.9);
      fill.color = (i.isEven ? Colors.white : color).withValues(
        alpha: .95 * twinkle,
      );
      canvas.save();
      canvas.translate(
        c.dx + radius * math.cos(a),
        c.dy + radius * math.sin(a),
      );
      canvas.scale(3 + 3.2 * twinkle);
      canvas.drawPath(_star, fill);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant HomeRingLines old) =>
      clock != old.clock ||
      radius != old.radius ||
      gap != old.gap ||
      count != old.count ||
      color != old.color;
}

/// 入口のアイコンの台座。レースのような波形の縁と金の輪の中に、つやのある宝石の丸を描く。
class HomeMedalFace extends CustomPainter {
  const HomeMedalFace({
    required this.light,
    required this.deep,
    required this.rim,
    required this.paper,
  });

  /// 宝石の明るい側と濃い側の色。
  final Color light;
  final Color deep;

  /// 縁の飾りの色と、縁の地の色。
  final Color rim;
  final Color paper;

  static const _lobes = 12;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.shortestSide / 2;
    // 影
    canvas.drawCircle(
      c + Offset(0, r * .1),
      r * .86,
      Paint()
        ..color = deep.withValues(alpha: .38)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .16),
    );
    // 波形の縁（丸を12個並べる）と、その上の小さな白い粒
    final lace = Paint()..color = rim;
    for (var i = 0; i < _lobes; i++) {
      final a = i * 2 * math.pi / _lobes;
      canvas.drawCircle(
        c + Offset(math.cos(a), math.sin(a)) * (r * .8),
        r * .2,
        lace,
      );
    }
    canvas.drawCircle(c, r * .86, Paint()..color = paper);
    final dot = Paint()..color = paper;
    for (var i = 0; i < _lobes; i++) {
      final a = i * 2 * math.pi / _lobes;
      canvas.drawCircle(
        c + Offset(math.cos(a), math.sin(a)) * (r * .92),
        r * .035,
        dot,
      );
    }
    canvas.drawCircle(
      c,
      r * .79,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .035
        ..color = rim,
    );
    // 宝石
    final jewel = Rect.fromCircle(center: c, radius: r * .7);
    canvas.drawCircle(
      c,
      r * .7,
      Paint()
        ..shader = ui.Gradient.linear(jewel.topLeft, jewel.bottomRight, [
          light,
          deep,
        ]),
    );
    // つや（上半分の白い光）と、内側の細い輪
    canvas.save();
    canvas.clipPath(Path()..addOval(jewel));
    canvas.drawOval(
      Rect.fromCenter(
        center: c - Offset(0, r * .62),
        width: r * 1.5,
        height: r * 1.05,
      ),
      Paint()..color = Colors.white.withValues(alpha: .3),
    );
    canvas.restore();
    canvas.drawCircle(
      c,
      r * .63,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .02
        ..color = Colors.white.withValues(alpha: .65),
    );
  }

  @override
  bool shouldRepaint(covariant HomeMedalFace old) =>
      light != old.light ||
      deep != old.deep ||
      rim != old.rim ||
      paper != old.paper;
}

/// ホームの登場の演出の、魔法陣の中心から広がる光の輪（2重）。演出を終えたら描かない。
class HomeIntroBurst extends CustomPainter {
  HomeIntroBurst(this.intro, {required this.center, required this.reach})
    : super(repaint: intro);

  /// 登場の演出の進み（0 から 1）。
  final Animation<double> intro;
  final Offset center;

  /// 光の輪が広がる半径。
  final double reach;

  @override
  void paint(Canvas canvas, Size size) {
    final v = intro.value;
    if (v <= 0 || v >= 1) return;
    // 控えめに：細く、淡く
    for (final (begin, end, width) in [(.1, .6, 4.0), (.2, .72, 1.5)]) {
      final p = ((v - begin) / (end - begin)).clamp(0.0, 1.0);
      if (p <= 0 || p >= 1) continue;
      final r = reach * Curves.easeOutCubic.transform(p);
      final a = math.sin(math.pi * p);
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * (1 - p) + .5
          ..color = Colors.white.withValues(alpha: .22 * a)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }
    // まん中の光
    final glow = math.sin(math.pi * ((v - .08) / .6).clamp(0.0, 1.0));
    if (glow > 0) {
      canvas.drawCircle(
        center,
        reach * .5,
        Paint()
          ..shader = ui.Gradient.radial(center, reach * .5, [
            Colors.white.withValues(alpha: .15 * glow),
            Colors.white.withValues(alpha: 0),
          ]),
      );
    }
  }

  @override
  bool shouldRepaint(covariant HomeIntroBurst old) =>
      intro != old.intro || center != old.center || reach != old.reach;
}
