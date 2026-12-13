import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 木苺と五弁花。絵文字や端末のフォントに依存しない共通の飾り。
class GardenSprig extends StatelessWidget {
  const GardenSprig({super.key, this.width = 60});

  final double width;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size(width, width * .68), painter: const _SprigPainter()),
  );
}

class _SprigPainter extends CustomPainter {
  const _SprigPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    final pen = Paint()..strokeCap = StrokeCap.round;

    void leaf(double x, double y, double angle, double length) {
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      canvas.scale(length / 30);
      final leaf = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(8, -16, 30, 0)
        ..quadraticBezierTo(11, 14, 0, 0);
      canvas.drawPath(leaf, Paint()..color = const Color(0xFF74936F));
      canvas.drawPath(
        Path()
          ..quadraticBezierTo(8, -16, 30, 0)
          ..quadraticBezierTo(12, -2, 0, 0),
        Paint()..color = const Color(0xFFB5C38A),
      );
      canvas.drawLine(
        Offset.zero,
        const Offset(24, -.5),
        pen
          ..color = const Color(0xFFEDF0B9)
          ..strokeWidth = 1,
      );
      canvas.restore();
    }

    void fruit(double x, double y, double angle, double scale) {
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      canvas.scale(scale);
      const skin = RadialGradient(
        center: Alignment(-.4, -.55),
        radius: .84,
        colors: [Color(0xFFFF97A4), Color(0xFFE34268), Color(0xFFA1264B)],
      );
      for (final (i, count) in [3, 4, 3, 2].indexed) {
        for (var j = 0; j < count; j++) {
          final c = Offset((j - (count - 1) / 2) * 7.8, i * 7.3);
          final rect = Rect.fromCircle(center: c, radius: 5.25);
          canvas.drawCircle(c, 5.25, Paint()..shader = skin.createShader(rect));
          canvas.drawCircle(
            c - const Offset(1.7, 1.9),
            .94,
            Paint()..color = const Color(0xBAFFF5EF),
          );
        }
      }
      leaf(0, -5, 2.82, 15);
      leaf(0, -5, .30, 15);
      leaf(0, -5, 1.55, 10);
      canvas.restore();
    }

    canvas.drawPath(
      Path()
        ..moveTo(22, 30)
        ..quadraticBezierTo(48, 6, 80, 28),
      pen
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..color = AppColors.gilt,
    );
    leaf(33, 28, 3.35, 31);
    leaf(39, 23, 4.03, 25);
    leaf(47, 24, 5.01, 23);
    leaf(65, 25, 5.8, 31);
    leaf(67, 30, .21, 31);
    leaf(69, 39, .88, 23);
    fruit(31, 31, .28, 1.1);
    fruit(56, 34, -.22, 1.1);
    _flower(canvas, const Offset(48, 23), 13);
    _flower(canvas, const Offset(79, 41), 9);
    _flower(canvas, const Offset(12, 39), 7);
  }

  @override
  bool shouldRepaint(_SprigPainter oldDelegate) => false;
}

void _flower(Canvas canvas, Offset center, double radius) {
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.scale(radius / 10);
  final rim = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = .8
    ..color = const Color(0xFFE79899);
  final fill = Paint()..color = const Color(0xFFFFF7F2);
  final petal = Rect.fromCenter(center: const Offset(0, -5.4), width: 7.6, height: 9.2);
  for (var i = 0; i < 5; i++) {
    canvas.drawOval(petal, fill);
    canvas.drawOval(petal, rim);
    canvas.rotate(math.pi * 2 / 5);
  }
  canvas.drawCircle(Offset.zero, 3, Paint()..color = const Color(0xFFE9A758));
  canvas.drawCircle(const Offset(-.6, -.6), 1.35, Paint()..color = const Color(0xFFFFE5A2));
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
