import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 町と戦闘の行き来の花：魔法陣を囲む花の輪が、内側から外側へ、一輪ずつぐるりと咲いていく。
/// 輪は互い違いにゆっくり回り、次の画面が現れるときは、広がりながら内側から順に消える。
/// 後ろの画面が分かるように、淡く重ねる。
class GardenWreathPainter extends CustomPainter {
  GardenWreathPainter({
    required this.progress,
    required this.seconds,
    required super.repaint,
  });

  /// 0 から 1 で咲き、1 から 2 で消える。
  final double Function() progress;

  /// 始まってからの秒数（次の画面を待つあいだも、輪を止めない）。
  final double Function() seconds;

  /// 花の濃さ。
  static const opacity = .3;

  /// 一輪が咲く・消えるのにかかる進み（残りを、順に咲く時間差に使う）。
  static const _span = .38;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress(), s = seconds();
    final center = size.center(Offset.zero);
    final reach = size.bottomRight(Offset.zero).distance / 2;
    final flower = _sprite;
    final paint = Paint()..filterQuality = FilterQuality.medium;
    final unit = (size.shortestSide / 390).clamp(.8, 1.5);

    void stamp(Offset at, double radius, double turn, double a) {
      paint.color = Colors.black.withValues(alpha: opacity * a.clamp(0.0, 1.0));
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(turn)
        ..drawImageRect(
          flower,
          const Rect.fromLTWH(0, 0, _side, _side),
          Rect.fromCircle(center: Offset.zero, radius: radius),
          paint,
        )
        ..restore();
    }

    var ring = 0;
    // 外の輪ほど花を大きくし、輪の間もそれに合わせて広げる
    for (var r = 92.0 * unit; r < reach + 30; r += (62 + 13 * ring) * unit) {
      final radius = (19 + 5.5 * ring) * unit;
      // すきまを空けて並べる（左右対称になるよう偶数にする）
      final count = (math.pi * r / (radius * 2.9)).round() * 2;
      final way = ring.isEven ? 1 : -1;
      final late = (r / reach).clamp(0.0, 1.0);
      for (var i = 0; i < count; i++) {
        // 上から左右へ分かれて咲き、下で出会う
        final side = 1 - (2 * i / count - 1).abs();
        final wait = (late * .6 + side * .4) * (1 - _span);
        final bloom = ((t - wait) / _span).clamp(0.0, 1.0);
        final leave = ((t - 1 - late * (1 - _span)) / _span).clamp(0.0, 1.0);
        if (bloom <= 0 || leave >= 1) continue;
        final open = Curves.easeOutBack.transform(bloom);
        final gone = Curves.easeInOut.transform(leave);
        final angle = i * math.pi * 2 / count - math.pi / 2 + way * s * .11;
        final at =
            center +
            Offset(math.cos(angle), math.sin(angle)) *
                (r * (1 + .14 * gone) - 14 * (1 - open));
        final a = (bloom * 2).clamp(0.0, 1.0) * (1 - gone);
        // 大きな花と小さな花を交互にする。ほどけるように回りながら開く
        final big = i.isEven ? 1.0 : .5;
        stamp(at, radius * big * open, angle - way * (1 - open) * 1.6, a);
      }
      ring++;
    }
  }

  @override
  bool shouldRepaint(GardenWreathPainter old) => false;
}

/// 花の絵の大きさ。1つずつ描くと重い（花びらの重なりも透けて見える）ので、先に絵にしておく。
const double _side = 160;

ui.Image? _cached;
Color? _cachedFor;

/// 花の絵（着せ替えで色が変わったら作り直す）。
ui.Image get _sprite {
  final key = AppColors.raspberry;
  if (_cached case final ready? when _cachedFor == key) return ready;
  _cached?.dispose();
  _cachedFor = key;
  final recorder = ui.PictureRecorder();
  // 中心を 0、ふちを 1 として描く
  _paintFlower(
    Canvas(recorder)
      ..translate(_side / 2, _side / 2)
      ..scale(_side / 2 * .97),
  );
  final picture = recorder.endRecording();
  final image = picture.toImageSync(_side.toInt(), _side.toInt());
  picture.dispose();
  return _cached = image;
}

Paint _line(Color color, double width) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..color = color;

/// 先の割れた5枚の花びらと、長い雄しべの花。淡く重ねても形が分かるよう、濃い色の面に白い線を入れる。
void _paintFlower(Canvas canvas) {
  final petal = Path()
    ..moveTo(0, -.1)
    ..cubicTo(-.2, -.24, -.56, -.5, -.42, -.84)
    ..cubicTo(-.34, -1, -.14, -1.02, 0, -.84)
    ..cubicTo(.14, -1.02, .34, -1, .42, -.84)
    ..cubicTo(.56, -.5, .2, -.24, 0, -.1)
    ..close();
  final deep = Color.lerp(AppColors.raspberry, AppColors.ink, .12)!;
  final fill = Paint()
    ..shader = ui.Gradient.radial(
      Offset.zero,
      1,
      [AppColors.blush, AppColors.raspberry, deep],
      const [.12, .6, 1],
    );
  for (var i = 0; i < 5; i++) {
    canvas
      ..save()
      ..rotate(i * math.pi * 2 / 5)
      ..drawPath(petal, fill)
      ..drawPath(petal, _line(AppColors.cream, .05))
      ..restore();
  }
  for (var i = 0; i < 10; i++) {
    final way = Offset.fromDirection(i * math.pi / 5 + math.pi / 10);
    final end = way * (i.isEven ? .36 : .28);
    canvas
      ..drawLine(way * .08, end, _line(AppColors.cream, .03))
      ..drawCircle(end, .045, Paint()..color = AppColors.gilt);
  }
  canvas.drawCircle(Offset.zero, .1, Paint()..color = AppColors.gilt);
}
