import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 見出しの小さな挿絵（背景の左上の木苺を苺色に染めて切り抜いたもの）。
/// 染めと縁のぼかしは画像に焼き込んであり、表示のたびに合成しない。
class GardenSprig extends StatelessWidget {
  const GardenSprig({super.key, this.width = 60});
  final double width;

  static const asset = 'assets/images/sprig.webp';

  /// 色を抜いて、古い紙のセピア色にする（黒のスキンで、苺色の挿絵を古地図に馴染ませる）。
  static const _grayscale = ColorFilter.matrix(<double>[
    0.393, 0.769, 0.189, 0, 0,
    0.349, 0.686, 0.168, 0, 0,
    0.272, 0.534, 0.131, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      asset,
      width: width,
      height: width * .70,
      fit: BoxFit.fill,
      excludeFromSemantics: true,
    );
    return AppSkins.palette.monochrome ? ColorFiltered(colorFilter: _grayscale, child: image) : image;
  }
}

/// 五弁の小さな花を1つ描く。
void paintGardenFlower(Canvas canvas, Offset center, double radius) =>
    _flower(canvas, center, radius);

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
