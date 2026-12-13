import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 背景の左上にある木苺を、そのまま見出しの小さな挿絵に使う。
class GardenSprig extends StatelessWidget {
  const GardenSprig({super.key, this.width = 60});
  final double width;

  // main.webp の左上、葉と実が二つ並ぶ範囲。画像全体に対する比率で指定する。
  static const _crop = Rect.fromLTWH(.08, .01, .505, .165);
  // 背景の紙の白を抜き、元絵の濃淡を残したまま苺色に染める。
  // 線の濃さは緑成分と元の透明度から求め、透明部分は透明に保つ。
  static const _berry = Color(0xFFEC437F);
  // dart format off
  static final _raspberry = ColorFilter.matrix([
    0, 0, 0, 0, _berry.r * 255,
    0, 0, 0, 0, _berry.g * 255,
    0, 0, 0, 0, _berry.b * 255,
    0, -5.6, 0, 5.32, 0,
  ]);
  // dart format on

  @override
  Widget build(BuildContext context) {
    final height = width * .70;
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: height,
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => ui.Gradient.radial(
            Offset.zero,
            1,
            const [Colors.white, Colors.white, Colors.transparent],
            const [0, .56, 1],
            TileMode.clamp,
            (Matrix4.identity()
                  ..translateByDouble(bounds.width * .48, bounds.height * .52, 0, 1)
                  ..scaleByDouble(bounds.width * .48, bounds.height * .51, 1, 1))
                .storage,
          ),
          child: ColorFiltered(
            colorFilter: _raspberry,
            child: Stack(
              alignment: Alignment.topLeft,
              children: [
                Positioned(
                  left: -width * _crop.left / _crop.width,
                  top: -height * _crop.top / _crop.height,
                  width: width / _crop.width,
                  height: height / _crop.height,
                  child: Image.asset('assets/images/main.webp', fit: BoxFit.fill),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void _flower(Canvas canvas, Offset center, double radius) {
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.scale(radius / 10);
  final rim = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = .8
    ..color = AppColors.raspberryLight;
  final fill = Paint()..color = AppColors.cream;
  final petal = Rect.fromCenter(center: const Offset(0, -5.4), width: 7.6, height: 9.2);
  for (var i = 0; i < 5; i++) {
    canvas.drawOval(petal, fill);
    canvas.drawOval(petal, rim);
    canvas.rotate(math.pi * 2 / 5);
  }
  canvas.drawCircle(Offset.zero, 3, Paint()..color = AppColors.gilt);
  canvas.drawCircle(const Offset(-.6, -.6), 1.35, Paint()..color = AppColors.blush);
  canvas.restore();
}

class GardenBlossom extends StatelessWidget {
  const GardenBlossom({super.key, this.size = 14});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _BlossomPainter());
}

class _BlossomPainter extends CustomPainter {
  const _BlossomPainter();

  @override
  void paint(Canvas canvas, Size size) =>
      _flower(canvas, size.center(Offset.zero), size.shortestSide * .46);

  @override
  bool shouldRepaint(_BlossomPainter oldDelegate) => false;
}

/// 本の章やメニューのまとまりを区切る花の罫線。
class GardenDivider extends StatelessWidget {
  const GardenDivider({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: double.infinity,
    height: 18,
    child: CustomPaint(painter: _FlowerRule()),
  );
}

class _FlowerRule extends CustomPainter {
  const _FlowerRule();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..color = AppColors.thread
      ..strokeWidth = .85;
    for (final sign in [-1.0, 1.0]) {
      canvas.drawLine(
        center + Offset(sign * 19, 0),
        center + Offset(sign * size.width / 2, 0),
        paint,
      );
      canvas.drawCircle(center + Offset(sign * 13, 0), 1.4, paint);
    }
    _flower(canvas, center, 7);
  }

  @override
  bool shouldRepaint(_FlowerRule oldDelegate) => false;
}
