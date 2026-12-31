import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'garden_ornament.dart';

/// 演出の背景（光・花びら・枝）の濃さ。まぶしくせず、後ろの画面が分かるように、薄く重ねるだけにする。
const double gardenArtOpacity = .25;

/// 花の演出に使う色。淡い光の上に、花びらと金の細い線を重ねる。
class GardenMagicTone {
  const GardenMagicTone({
    required this.text,
    required this.petal,
    required this.mist,
    required this.line,
  });

  /// 見出しの文字の色。
  final Color text;

  /// 花びらの、濃いほうの色。
  final Color petal;

  /// 光のふちの色（中央は白に近いクリーム色）。
  final Color mist;

  /// 蔓の飾りときらめきの色。
  final Color line;

  static const _gold = Color(0xFFD9A05B);

  /// 苺色（味方・フェーズ）。
  static GardenMagicTone get rose => GardenMagicTone(
    text: Color.lerp(AppColors.raspberry, AppColors.ink, .28)!,
    petal: AppColors.raspberryLight,
    mist: AppColors.blush,
    line: _gold,
  );

  /// 菫色（敵）。
  static GardenMagicTone get violet => const GardenMagicTone(
    text: Color(0xFF76468F),
    petal: Color(0xFFC79BDD),
    mist: Color(0xFFEADBF5),
    line: Color(0xFFB08BC4),
  );

  /// 金色（勝利）。
  static GardenMagicTone get gold => GardenMagicTone(
    text: Color.lerp(AppColors.raspberry, const Color(0xFFB4682E), .3)!,
    petal: AppColors.raspberryLight,
    mist: const Color(0xFFFFE6C9),
    line: const Color(0xFFE0A046),
  );

  /// 青みのある灰色（敗北）。
  static const dusk = GardenMagicTone(
    text: Color(0xFF6B6C93),
    petal: Color(0xFFB9BADB),
    mist: Color(0xFFDDDFF0),
    line: Color(0xFFA3A5C4),
  );
}

/// 値を 0 から 1 に収め、始めと終わりをゆるやかにする。
double softStep(double t) => Curves.easeInOutSine.transform(t.clamp(0.0, 1.0));

/// 花びら1枚の形（高さは約2）。
final Path _petalShape = Path()
  ..moveTo(0, 1)
  ..cubicTo(-.54, .46, -.96, -.77, -.25, -.98)
  ..quadraticBezierTo(-.05, -1, 0, -.7)
  ..quadraticBezierTo(.16, -1, .37, -.92)
  ..cubicTo(.92, -.57, .5, .59, 0, 1);

final _petalShaders = <Color, ui.Shader>{};
final _petalPaint = Paint();

/// 花びらを1枚描く。[flip] は表裏の返り（ラジアン）、[turn] は向き。
void paintGardenPetal(
  Canvas canvas,
  Offset at,
  double length,
  double turn,
  double flip,
  Color color,
  double opacity,
) {
  if (opacity <= 0) return;
  _petalPaint
    ..shader = _petalShaders.putIfAbsent(
      color,
      () => ui.Gradient.linear(
        const Offset(-.55, -.92),
        const Offset(.3, 1),
        [const Color(0xFFFFFBF6), Color.lerp(Colors.white, color, .55)!, color],
        const [0, .5, 1],
      ),
    )
    ..color = Colors.black.withValues(alpha: opacity.clamp(0.0, 1.0));
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(turn)
    ..scale(length * (.2 + .8 * math.cos(flip).abs()), length)
    ..drawPath(_petalShape, _petalPaint)
    ..restore();
}

/// 四方に細くのびる、きらめき。
void paintGardenSparkle(Canvas canvas, Offset at, double r, Color color) {
  if (r <= 0) return;
  final path = Path();
  for (var i = 0; i < 4; i++) {
    final a = i * math.pi / 2, b = a + math.pi / 4;
    final tip = at + Offset(math.cos(a), math.sin(a)) * (i.isOdd ? r : r * .72);
    final waist = at + Offset(math.cos(b), math.sin(b)) * r * .13;
    if (i == 0) {
      path.moveTo(tip.dx, tip.dy);
    } else {
      path.lineTo(tip.dx, tip.dy);
    }
    path.lineTo(waist.dx, waist.dy);
  }
  canvas.drawPath(path..close(), Paint()..color = color);
}

/// 風に流れる花びら（[seconds] から位置を決める。覚えておくものは無い）。
void paintGardenBreeze(
  Canvas canvas,
  Size size,
  double seconds, {
  required Color color,
  int count = 18,
  double opacity = 1,
  double speed = 1,
}) {
  final w = size.width, h = size.height;
  for (var i = 0; i < count; i++) {
    final f = i * .6827 % 1;
    final phase = i * 3.781;
    final fall = (i * .317 + seconds * speed * (.16 + .12 * f)) % 1;
    final x = (i * .731 + .3 * fall + .05 * math.sin(phase + fall * 7)) % 1;
    final at = Offset(w * (x * 1.2 - .1), h * (fall * 1.2 - .1));
    final roll = phase + seconds * (1.4 + f);
    paintGardenPetal(
      canvas,
      at,
      4 + 6 * f,
      roll * .5,
      roll,
      color,
      opacity * (.5 + .45 * f),
    );
  }
}

/// まん中から左右へ、するするとのびる蔓の飾り。先に小さな花が咲く。
class GardenFlourish extends CustomPainter {
  GardenFlourish({
    required this.progress,
    required this.color,
    this.flipped = false,
  }) : super(repaint: progress);

  /// のびた割合（0 から 1）。
  final Animation<double> progress;
  final Color color;

  /// 上下を返すか（文字の下に置くほう）。
  final bool flipped;

  static const size = Size(260, 26);

  static final List<ui.PathMetric> _vine = [
    ...(Path()
          ..moveTo(13, 0)
          ..cubicTo(34, -13, 52, 9, 78, 0)
          ..cubicTo(96, -6, 112, 2, 128, 0))
        .computeMetrics(),
    ...(Path()
          ..moveTo(38, -4)
          ..cubicTo(46, -15, 60, -13, 58, -6)
          ..cubicTo(56, -2, 50, -4, 52, -8))
        .computeMetrics(),
    ...(Path()
          ..moveTo(74, 1)
          ..cubicTo(82, 11, 95, 9, 92, 3)
          ..cubicTo(90, 0, 85, 2, 87, 5))
        .computeMetrics(),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.value.clamp(0.0, 1.0);
    if (p <= 0) return;
    canvas.translate(size.width / 2, size.height / 2);
    if (flipped) canvas.scale(1, -1);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round
      ..color = color;
    final dot = Paint()..color = color;
    for (final side in const [1.0, -1.0]) {
      canvas.save();
      canvas.scale(side, 1);
      for (final (i, m) in _vine.indexed) {
        final t = i == 0 ? p : ((p - .3 * i) / .4).clamp(0.0, 1.0);
        if (t > 0) canvas.drawPath(m.extractPath(0, m.length * t), pen);
      }
      final bloom = ((p - .7) / .3).clamp(0.0, 1.0);
      canvas.drawCircle(const Offset(58, -10), 1.7 * bloom, dot);
      canvas.drawCircle(const Offset(92, 7), 1.5 * bloom, dot);
      if (bloom > 0) paintGardenFlower(canvas, const Offset(112, 0), 5 * bloom);
      canvas.restore();
    }
    paintGardenFlower(
      canvas,
      Offset.zero,
      8.5 * Curves.easeOutBack.transform((p / .5).clamp(0.0, 1.0)),
    );
  }

  @override
  bool shouldRepaint(GardenFlourish old) =>
      old.color != color || old.flipped != flipped || old.progress != progress;
}
