import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_theme.dart';

/// 画面を触った瞬間、そこに水面の波紋を広げる（なぞっても跡は残さない）。
/// 下の画面の操作はじゃましない（触ったことを見るだけで、横取りしない）。
/// 動きを減らす設定の端末では出さない。
class RippleTrail extends StatefulWidget {
  const RippleTrail({super.key, required this.child});

  final Widget child;

  /// 触ったところの波紋が消えるまでの時間と、広がる大きさ。
  static const tapLife = Duration(milliseconds: 700);
  static const tapRadius = 64.0;

  /// 同時に出しておく数の上限（古いものから消す）。
  static const maxRipples = 12;

  @override
  State<RippleTrail> createState() => RippleTrailState();
}

class _Ripple {
  _Ripple({required this.center, required this.born});

  final Offset center;
  final Duration born;
}

class RippleTrailState extends State<RippleTrail>
    with SingleTickerProviderStateMixin {
  final _ripples = <_Ripple>[];
  final _repaint = ValueNotifier<int>(0);
  late final Ticker _ticker = createTicker(_tick);
  Duration _now = Duration.zero;

  /// いま出ている波紋の数（テスト用）。
  @visibleForTesting
  int get count => _ripples.length;

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    _now = elapsed;
    _ripples.removeWhere((r) => _now - r.born >= RippleTrail.tapLife);
    _repaint.value++;
    // 全部消えたら止める（何も無いあいだは描き直さない）
    if (_ripples.isEmpty) _ticker.stop();
  }

  bool get _enabled => !MediaQuery.disableAnimationsOf(context);

  void _down(PointerDownEvent event) {
    if (!_enabled) return;
    if (!_ticker.isActive) {
      _now = Duration.zero;
      _ticker.start();
    }
    _ripples.add(_Ripple(center: event.localPosition, born: _now));
    if (_ripples.length > RippleTrail.maxRipples) {
      _ripples.removeRange(0, _ripples.length - RippleTrail.maxRipples);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _down,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _RipplePainter(
                    this,
                    _repaint,
                    tint: AppColors.raspberry,
                    gilt: AppColors.gilt,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 太さがゆるやかに変わる艶のある輪を1つ、ラズベリーから金へ移ろう色で、くるりと回りながら広げる。
/// 輪には、ラズベリーの花と葉と金の粒を少し添える。
class _RipplePainter extends CustomPainter {
  _RipplePainter(
    this.state,
    Listenable repaint, {
    required this.tint,
    required this.gilt,
  }) : super(repaint: repaint);

  final RippleTrailState state;
  final Color tint;
  final Color gilt;

  @override
  void paint(Canvas canvas, Size size) {
    final life = RippleTrail.tapLife.inMicroseconds;
    for (final r in state._ripples) {
      final t = ((state._now - r.born).inMicroseconds / life).clamp(0.0, 1.0);
      _ring(canvas, r.center, t);
    }
  }

  void _ring(Canvas canvas, Offset center, double t) {
    // はじめは速く、だんだんゆっくり広がる。広がるほど薄く、細くなる
    final eased = 1 - math.pow(1 - t, 3).toDouble();
    final radius = 4 + (RippleTrail.tapRadius - 4) * eased;
    // 全体を少し透かす
    final fade = 0.55 * math.pow(1 - t, 1.4).toDouble();
    final thin = 0.9 - 0.4 * t;
    final thick = 5.4 - 2.8 * t;
    final bounds = Rect.fromCircle(center: Offset.zero, radius: radius);

    // 内側の円を少しずらして、片側だけ太い輪にする
    final ring = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(bounds)
      ..addOval(
        Rect.fromCircle(
          center: Offset((thin - thick) / 2, 0),
          radius: radius - (thin + thick) / 2,
        ),
      );

    // 重なったところが濃くならないよう、輪と飾りをまとめて描いてから、一度に透かす
    canvas.saveLayer(
      Rect.fromCircle(center: center, radius: radius + 14),
      Paint()..color = Colors.white.withValues(alpha: fade),
    );
    canvas.translate(center.dx, center.dy);
    // 消えるまでに1回転と少し。広がりより緩やかに減速させて、回っているのが見えるようにする
    final turn = 1 - math.pow(1 - t, 1.6).toDouble();
    canvas.rotate(-math.pi / 4 + turn * math.pi * 2.5);
    // 輪の内側に、水面の光のような淡い色をにじませる
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [tint.withValues(alpha: 0), tint.withValues(alpha: 0.12)],
          stops: const [0.55, 1],
        ).createShader(bounds),
    );
    // 濃い背景でも見えるように、輪のまわりを白くほのかに光らせる
    canvas.drawPath(
      ring,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.9)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );
    // 地の色。太いところに濃い影を置いて、丸みのある艶に見せる
    final hsl = HSLColor.fromColor(tint);
    final deep = hsl
        .withSaturation((hsl.saturation + 0.1).clamp(0.0, 1.0))
        .withLightness((hsl.lightness - 0.12).clamp(0.0, 1.0))
        .toColor();
    canvas.drawPath(
      ring,
      Paint()
        ..shader = SweepGradient(
          colors: [
            for (final c in [
              deep,
              tint,
              gilt,
              Color.lerp(Colors.white, gilt, 0.4)!,
              Color.lerp(Colors.white, tint, 0.6)!,
              tint,
              deep,
            ])
              c.withValues(alpha: 0.95),
          ],
        ).createShader(bounds),
    );
    // 艶。輪の太いところに沿って、細く鋭い白の照り返しを2つ走らせる（端は消え入る）
    final gloss = Rect.fromCircle(
      center: Offset((thin - thick) / 4, 0),
      radius: radius - (thin + thick) / 4 - thick * 0.08,
    );
    void shine(double from, double sweep, double width, double alpha) {
      canvas.drawArc(
        gloss,
        from,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width
          ..shader = SweepGradient(
            endAngle: sweep,
            colors: [
              Colors.white.withValues(alpha: 0),
              Colors.white.withValues(alpha: alpha),
              Colors.white.withValues(alpha: 0),
            ],
            transform: GradientRotation(from),
          ).createShader(bounds),
      );
    }

    shine(-0.95, 1.3, thick * 0.36, 1);
    shine(0.6, 0.5, thick * 0.26, 0.85);
    _ornaments(canvas, radius, eased, deep);
    canvas.restore();
  }

  /// 輪の上の飾り：太いところに花を大小3つと葉、向かい側に小さな花と金の粒。
  /// 輪が広がるのに合わせて、つぼみが開くように大きくなる。
  void _ornaments(Canvas canvas, double radius, double open, Color deep) {
    final scale = 0.35 + 0.65 * open;
    void at(double angle, double turn, VoidCallback draw) {
      canvas.save();
      canvas.rotate(angle);
      canvas.translate(radius - 1.5, 0);
      canvas.rotate(turn);
      canvas.scale(scale);
      draw();
      canvas.restore();
    }

    // 葉は花の下に敷く（輪に沿わせて、少し外と内へ開く）
    at(-0.24, -math.pi / 2 + 0.45, () => _leaf(canvas, 12));
    at(-0.24, -math.pi / 2 - 0.5, () => _leaf(canvas, 9));
    at(0.24, math.pi / 2 - 0.45, () => _leaf(canvas, 12));
    at(math.pi - 0.12, -math.pi / 2 + 0.4, () => _leaf(canvas, 8));

    at(-0.2, 0.3, () => _flower(canvas, 5.2, deep));
    at(0.2, 0.9, () => _flower(canvas, 4.6, deep));
    at(0, 0, () => _flower(canvas, 7.6, deep));
    at(math.pi, 0.4, () => _flower(canvas, 5, deep));

    final grain = Paint()..color = gilt;
    for (final (angle, size) in const [
      (0.5, 1.5),
      (0.62, 1.0),
      (-0.52, 1.5),
      (-0.64, 1.0),
      (math.pi + 0.22, 1.3),
      (math.pi + 0.34, 0.9),
    ]) {
      at(angle, 0, () => canvas.drawCircle(Offset.zero, size, grain));
    }
  }

  /// 5枚の花びらの花。[size] は中心から花びらの先まで。
  void _flower(Canvas canvas, double size, Color deep) {
    final petals = Path();
    for (var i = 0; i < 5; i++) {
      final a = i * math.pi * 2 / 5;
      petals.addPath(
        _petal(size),
        Offset.zero,
        matrix4: Matrix4.rotationZ(a).storage,
      );
    }
    canvas.drawPath(
      petals,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.lerp(Colors.white, tint, 0.55)!,
            Color.lerp(Colors.white, tint, 0.12)!,
          ],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: size)),
    );
    // 白い背景でも花の形が分かるように、細く縁取る
    canvas.drawPath(
      petals,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6
        ..color = Color.lerp(tint, deep, 0.3)!,
    );
    canvas.drawCircle(Offset.zero, size * 0.2, Paint()..color = gilt);
  }

  /// 先の丸い花びら（右向き）。
  static Path _petal(double size) => Path()
    ..moveTo(0, 0)
    ..cubicTo(size * 0.3, -size * 0.6, size, -size * 0.55, size, 0)
    ..cubicTo(size, size * 0.55, size * 0.3, size * 0.6, 0, 0)
    ..close();

  /// 先のとがった葉（右向き）。
  void _leaf(Canvas canvas, double length) {
    final leaf = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(length * 0.45, -length * 0.36, length, 0)
      ..quadraticBezierTo(length * 0.45, length * 0.36, 0, 0)
      ..close();
    canvas.drawPath(leaf, Paint()..color = _leafColor);
    canvas.drawLine(
      Offset(length * 0.15, 0),
      Offset(length * 0.8, 0),
      Paint()
        ..strokeWidth = 0.5
        ..color = Colors.white.withValues(alpha: 0.7),
    );
  }

  static const _leafColor = Color(0xFF8DB38B);

  @override
  bool shouldRepaint(_RipplePainter oldDelegate) =>
      oldDelegate.tint != tint || oldDelegate.gilt != gilt;
}
