import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

const _turn = 2 * math.pi;
const _cream = Color(0xFFFFFCEB);
const _gold = Color(0xFFBF884D);

double reveal(double time, double from, double to) =>
    Curves.easeOutCubic.transform(((time - from) / (to - from)).clamp(0.0, 1.0));

/// 全ての層は一つの時計を使い、描画だけを更新する。
abstract class _TimedPainting extends CustomPainter {
  _TimedPainting(this.clock) : super(repaint: clock);
  final ValueListenable<double> clock;
  double get time => clock.value;

  @override
  bool shouldRepaint(covariant _TimedPainting oldDelegate) => clock != oldDelegate.clock;
}

// 光のにじみは色ごとに一度だけ作り、位置と大きさは描くときに変える（毎フレーム作り直さない）。
final _glows = <Color, ui.Shader>{};
final _glowPaint = Paint();

void _light(Canvas canvas, Offset center, double radius, Color color, [double opacity = 1]) {
  if (radius <= 0 || opacity <= 0) return;
  _glowPaint
    ..shader = _glows.putIfAbsent(
      color,
      () => ui.Gradient.radial(Offset.zero, 1, [color, color.withValues(alpha: 0)]),
    )
    ..color = Colors.black.withValues(alpha: opacity.clamp(0.0, 1.0));
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.scale(radius);
  canvas.drawCircle(Offset.zero, 1, _glowPaint);
  canvas.restore();
}

void _diamond(Canvas canvas, Offset center, double r, Color color) {
  final x = center.dx;
  final y = center.dy;
  final w = .74 * r;
  canvas.drawPath(
    Path()
      ..moveTo(x, y - r)
      ..quadraticBezierTo(x + w * .11, y - r * .12, x + w, y)
      ..quadraticBezierTo(x + w * .11, y + r * .12, x, y + r)
      ..quadraticBezierTo(x - w * .11, y + r * .12, x - w, y)
      ..quadraticBezierTo(x - w * .11, y - r * .12, x, y - r),
    Paint()..color = color,
  );
}

class MorningLight extends _TimedPainting {
  MorningLight(super.clock, this.seal, this.diameter, this.logo, this.logoWidth);
  final Offset seal;
  final double diameter;
  final Offset logo;
  final double logoWidth;

  static final _sky = Paint();
  static Size? _skySize;

  @override
  bool shouldRepaint(MorningLight oldDelegate) =>
      super.shouldRepaint(oldDelegate) ||
      oldDelegate.seal != seal ||
      oldDelegate.diameter != diameter ||
      oldDelegate.logo != logo ||
      oldDelegate.logoWidth != logoWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time;
    final w = size.width, h = size.height;
    final sky = Offset.zero & size;
    if (_skySize != size) {
      _skySize = size;
      _sky.shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x98FFF8F9), Color(0x5AFFF6EB), Color(0x14FFE8EC), Color(0x5A9D4362)],
        stops: [0, .34, .72, 1],
      ).createShader(sky);
    }
    canvas.drawRect(sky, _sky);

    // 林の向こうから差し込む、幅と速さの違う光の帯。
    canvas.save();
    canvas.translate(w * .12, 0);
    canvas.rotate(-.35 - .082 * math.sin(t * .39));
    for (var i = 0; i < 4; i++) {
      final x = h * (i * .092 + .023 * math.sin(i * 4.6 + t * .56));
      final width = h * (i.isEven ? .092 : .028);
      final beam = Rect.fromLTRB(x - width, -h * .3, x + width, h * 1.3);
      canvas.drawRect(
        beam,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0x00FFFBE3), Color(0x44FFFBE3), Color(0x00FFFBE3)],
          ).createShader(beam),
      );
    }
    canvas.restore();
    _light(
      canvas,
      Offset(w * (.17 + .07 * math.sin(t * .4)), h * .18),
      size.shortestSide * .64,
      const Color(0x9EFFF4CD),
    );
    _light(canvas, seal, diameter * .68, const Color(0xD3FFF8F4));
    canvas.save();
    canvas.translate(logo.dx, logo.dy);
    canvas.scale(1, .52);
    _light(canvas, Offset.zero, logoWidth * .89, const Color(0xEFFFFCF9));
    canvas.restore();
    if (t < 1.8) {
      canvas.drawColor(_cream.withValues(alpha: .9 * (1 - reveal(t, 0, 1.8))), BlendMode.srcOver);
    }
  }
}

/// 花の円紋とは逆向きに回る細い軌道と光点。
class AstralRing extends _TimedPainting {
  AstralRing(super.clock, this.center, this.diameter);
  final Offset center;
  final double diameter;

  @override
  bool shouldRepaint(AstralRing oldDelegate) =>
      super.shouldRepaint(oldDelegate) ||
      center != oldDelegate.center ||
      diameter != oldDelegate.diameter;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time;
    final enter = reveal(t, .45, 2.4);
    if (enter == 0) return;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    final r = diameter * (.36 + .11 * enter);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8
      ..color = Colors.white.withValues(alpha: .82 * enter);
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: r),
      -math.pi / 2,
      _turn * enter,
      false,
      pen,
    );
    // 一周ごとに中心から細い光の輪が広がる。
    final wave = (t - 2.4) % 5.8 / 1.85;
    if (wave < 1) {
      final progress = Curves.easeOut.transform(wave);
      pen.color = _cream.withValues(alpha: .8 * (1 - progress));
      canvas.drawCircle(Offset.zero, r * progress, pen);
      for (var i = 0; i < 18; i++) {
        final point = Offset.fromDirection(i * _turn / 18 + progress * .42, r * progress);
        _diamond(canvas, point, (i.isEven ? 5 : 9) * math.sin(wave * math.pi), pen.color);
      }
    }
    canvas.rotate(-.118 * t);
    pen
      ..strokeWidth = .7
      ..color = const Color(0xFFD79D5D).withValues(alpha: .75 * enter);
    for (var i = 0; i < 12; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: r * 1.018),
        .029,
        .465 * enter,
        false,
        pen,
      );
      canvas.drawCircle(Offset(r * 1.018, 0), 2.2, pen);
      _diamond(canvas, Offset(r, 0), i % 3 == 0 ? 10 : 4, _cream.withValues(alpha: enter));
      canvas.rotate(_turn / 12);
    }
    for (var i = 0; i < 3; i++) {
      final point = Offset.fromDirection(i * _turn / 3 + t * .63, r);
      final pulse = (1 + math.sin(t * 3 + i * 2)) * .5;
      _light(canvas, point, 10 + 12 * pulse, const Color(0xFFFFEBAC), enter);
      _diamond(canvas, point, 6 + 7 * pulse, Colors.white.withValues(alpha: enter));
    }
    canvas.restore();
  }
}

/// 同じ花びらが画面端で入れ替わるように、初期位置と風を経過時間から求める。
class GardenBreeze extends _TimedPainting {
  GardenBreeze(super.clock);
  static final _petal = Path()
    ..moveTo(0, 1)
    ..cubicTo(-.54, .46, -.96, -.77, -.25, -.98)
    ..quadraticBezierTo(-.05, -1, 0, -.7)
    ..quadraticBezierTo(.16, -1, .37, -.92)
    ..cubicTo(.92, -.57, .5, .59, 0, 1);
  // 花びらの色は一度だけ作り、濃さだけを変える。
  static final _petalPaint = Paint()
    ..shader = ui.Gradient.linear(
      const Offset(-.55, -.92),
      const Offset(.3, 1),
      const [_cream, Color(0xFFFFCCDF), Color(0xFFEA739E)],
      const [0, .55, 1],
    );
  static final _wing = Path()
    ..moveTo(0, 0)
    ..cubicTo(.15, -.71, .92, -1.13, 1, -.83)
    ..quadraticBezierTo(.98, -.32, .45, -.03)
    ..cubicTo(.96, .21, .40, .86, .16, .46)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, t = time;
    final k = (size.shortestSide / 390).clamp(.76, 1.45);
    final enter = reveal(t, .6, 2.6);
    final dust = Paint();
    for (var i = 0; i < 44; i++) {
      final phase = i * 2.397;
      final p = (i * .719 + t * (.028 + i % 4 * .007)) % 1;
      final x = (i * .618 % 1) * w + 16 * math.sin(phase + t * .81);
      final center = Offset(x, h * (1 - p));
      final pulse = math.pow(.5 + .5 * math.sin(phase + t * (1 + i % 5 * .28)), 2).toDouble();
      final alpha = enter * math.sin(math.pi * p) * (.18 + .82 * pulse);
      dust.color = _cream.withValues(alpha: alpha);
      canvas.drawCircle(center, k * (.75 + pulse * 1.34), dust);
      if (i % 3 == 0) {
        _light(canvas, center, k * (6 + 10 * pulse), const Color(0xFFFFE39B), .65 * alpha);
        _diamond(canvas, center, k * (2 + 7 * pulse), dust.color);
      }
    }

    // 蝶の軌跡は左右で異なり、進む向きに合わせて体を傾ける。
    _butterfly(
      canvas,
      Offset(w * (.18 + .095 * math.sin(t * .86)), h * (.437 + .052 * math.sin(t * 1.28))),
      t,
      k * 10,
      .66 * math.cos(t * .86),
      enter,
    );
    _butterfly(
      canvas,
      Offset(w * (.795 + .105 * math.sin(t * .73 + .4)), h * (.322 + .051 * math.cos(t * 1.21))),
      t + 3.1,
      k * 7.8,
      .66 * math.cos(t * .73 + .4),
      enter,
    );
    for (var i = 0; i < 28; i++) {
      final f = i * .6827 % 1;
      final phase = i * 3.781;
      final fall = (i * .317 + t * (.055 + .066 * f)) % 1;
      final x0 = i * .731 + .23 * fall + .085 * math.sin(phase + fall * 8.5);
      final p = Offset(w * ((x0 % 1) * 1.24 - .12), h * (1.16 * fall - .08));
      final roll = phase + t * (1.55 + 1.4 * f);
      final length = k * (3 + 6 * f + (i % 7 == 0 ? 5 : 0));
      final opacity = enter * (i % 7 == 0 ? .62 : .90);
      _petalPaint.color = Colors.black.withValues(alpha: opacity);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(roll * .58 + .45 * math.sin(roll));
      canvas.scale(length * (.13 + .87 * math.cos(roll).abs()), length);
      canvas.drawPath(_petal, _petalPaint);
      canvas.restore();
    }
  }

  void _butterfly(Canvas canvas, Offset center, double t, double r, double angle, double opacity) {
    canvas.save();
    canvas.translate(center.dx, center.dy + 3 * math.sin(t * 5));
    canvas.rotate(angle);
    _light(canvas, Offset.zero, r * 2, const Color(0xFFFFE8BD), opacity * .67);
    final flap = .18 + .82 * (.5 + .5 * math.sin(t * 16 + .9 * math.cos(t * 4)));
    final wing = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        const Offset(.9, -.6),
        [
          const Color(0xFFE9709F).withValues(alpha: opacity),
          _cream.withValues(alpha: opacity),
          Colors.white.withValues(alpha: opacity),
        ],
        const [0, .61, 1],
      );
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .055
      ..color = _gold.withValues(alpha: opacity * .75);
    for (final side in [-1, 1]) {
      canvas.save();
      canvas.scale(side * r * flap, r);
      canvas.drawPath(_wing, wing);
      canvas.drawPath(_wing, edge);
      canvas.restore();
    }
    canvas.restore();
  }
}

class GardenFrame extends _TimedPainting {
  GardenFrame(super.clock);

  @override
  void paint(Canvas canvas, Size size) {
    final p = reveal(time, 1.9, 3.1);
    if (p == 0) return;
    final rect = (Offset.zero & size).deflate(10);
    if (rect.shortestSide < 110) return;
    final edge = Paint()
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke
      ..color = _cream.withValues(alpha: .83 * p);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(21)), edge);
    edge
      ..strokeWidth = .78
      ..color = _gold.withValues(alpha: .75 * p);
    canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(3), const Radius.circular(19)), edge);
    // 額の中央に下がる小さな宝石。狭い横画面では中央の飾りを省く。
    if (rect.height > 460 && rect.width > 240) {
      canvas.save();
      canvas.translate(rect.center.dx, rect.top + 3);
      for (final side in [-1, 1]) {
        canvas.save();
        canvas.scale(side * p, p);
        canvas.drawPath(
          Path()
            ..moveTo(0, 12)
            ..cubicTo(14, -2, 29, 17, 53, 0),
          edge,
        );
        canvas.drawCircle(const Offset(29, 7), 1.7, edge);
        canvas.restore();
      }
      canvas.rotate(.11 * math.sin(time * 1.75));
      canvas.drawLine(Offset.zero, const Offset(0, 18), edge);
      _diamond(canvas, const Offset(0, 20), 9, edge.color);
      _diamond(canvas, const Offset(0, 20), 6, _cream.withValues(alpha: p));
      _diamond(canvas, const Offset(0, 20), 4, const Color(0xFFE36891).withValues(alpha: p));
      canvas.restore();
    }
    for (final dx in [1, -1]) {
      for (final dy in [1, -1]) {
        canvas.save();
        canvas.translate(dx == 1 ? rect.left : rect.right, dy == 1 ? rect.top : rect.bottom);
        canvas.scale(dx * p, dy * p);
        for (var side = 0; side < 2; side++) {
          final flourish = Path()
            ..moveTo(9, 29)
            ..cubicTo(9, 7, 30, 7, 33, 13)
            ..cubicTo(35, 19, 25, 18, 28, 13)
            ..cubicTo(31, 8, 40, 7, 55, 7);
          canvas.drawPath(flourish, edge);
          _diamond(canvas, const Offset(60, 7), 3.3, edge.color);
          canvas.rotate(math.pi / 2);
          canvas.scale(1, -1);
        }
        _diamond(canvas, const Offset(11, 11), 7, _cream.withValues(alpha: p));
        _diamond(canvas, const Offset(11, 11), 4.7, edge.color);
        canvas.restore();
      }
    }
  }
}

/// タイトル専用の開始案内。操作は文字の外側でも受け付ける。
class StartRibbon extends _TimedPainting {
  StartRibbon(super.clock);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    if (size.width < 65) return;
    final t = time;
    final pulse = .5 + .5 * math.sin(t * 2.24);
    final bounds = Rect.fromCenter(center: c, width: size.width - 16, height: 42);
    final shape = RRect.fromRectAndRadius(bounds, const Radius.circular(28));
    final base = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFFEF4), Color(0xF5FFF6EE), Color(0xF4FFD5E3)],
      ).createShader(bounds);
    // 影はぼかしを使わず、薄い色を少しずつ広げて重ねる。
    final shadow = Paint()..color = const Color(0x1A873353);
    for (final spread in const [2.0, 5.0, 8.0, 11.0]) {
      canvas.drawRRect(shape.inflate(spread).shift(const Offset(0, 1.5)), shadow);
    }
    canvas.drawRRect(shape, base);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..color = _cream
      ..strokeWidth = 1.15;
    canvas.drawRRect(shape.inflate(2.8), edge);
    edge
      ..color = _gold
      ..strokeWidth = .85;
    canvas.drawRRect(shape.deflate(2.6), edge);
    for (final side in [-1, 1]) {
      final anchor = c + Offset(side * (bounds.width / 2 - 3), 0);
      _light(canvas, anchor, 13 + 9 * pulse, const Color(0xFFFFE4B6));
      _diamond(canvas, anchor, 13 + 2 * pulse, _cream);
      _diamond(canvas, anchor, 8 + 2 * pulse, _gold);
      _diamond(canvas, anchor, 4, _cream);
      _diamond(canvas, anchor - Offset(side * 17, 0), 4.5, const Color(0xFFE16F91));
    }
  }
}

/// 開始時、押した場所から既存の白フェードにつながる。
class StartLight extends _TimedPainting {
  StartLight(super.clock, this.point);
  final Offset point;

  @override
  bool shouldRepaint(StartLight oldDelegate) =>
      super.shouldRepaint(oldDelegate) || point != oldDelegate.point;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeOut.transform(time);
    final r = size.shortestSide * t;
    _light(canvas, point, r, _cream);
    canvas.drawCircle(
      point,
      r * .4,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = _cream.withValues(alpha: 1 - t)
        ..strokeWidth = 2,
    );
    for (var i = 0; i < 12; i++) {
      _diamond(
        canvas,
        point + Offset.fromDirection(i * _turn / 12, r * (i.isEven ? .22 : .34)),
        10 * (1 - t),
        _cream,
      );
    }
  }
}
