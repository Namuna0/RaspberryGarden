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
/// 輪には花・葉・つる・金の粒の花飾りをぐるりと巻き、外へ花びらを散らす。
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
      Rect.fromCircle(center: center, radius: radius * 1.5),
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
    _garland(canvas, radius, t);
    canvas.restore();
  }

  // 花飾りの色。花は大きさ1で描いて拡大するので、塗りは1回だけ作って使い回す
  late final _petalFills = [
    for (final color in [tint, Color.lerp(tint, gilt, 0.6)!])
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.lerp(Colors.white, color, 0.7)!,
            Color.lerp(Colors.white, color, 0.3)!,
            Color.lerp(Colors.white, color, 0.1)!,
          ],
          stops: const [0.1, 0.55, 1],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1)),
  ];

  /// 白い背景でも花の形が分かるように、細く縁取る。
  late final _petalEdge = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.09
    ..color = tint;
  late final _gold = Paint()..color = gilt;
  static final _leafFill = Paint()
    ..shader = const LinearGradient(
      colors: [Color(0xFF6FA06A), Color(0xFFB4D29C)],
    ).createShader(const Rect.fromLTWH(0, -0.5, 1, 1));
  static final _vine = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.9
    ..color = const Color(0xFF8DB38B);

  /// 先に小さな切れ込みのある花びら（根もとが原点、長さ1、右向き）。
  static final _petal = Path()
    ..moveTo(0, 0)
    ..cubicTo(0.2, -0.42, 0.75, -0.58, 0.98, -0.2)
    ..lineTo(0.88, 0)
    ..lineTo(0.98, 0.2)
    ..cubicTo(0.75, 0.58, 0.2, 0.42, 0, 0)
    ..close();

  static final _flower = () {
    final path = Path();
    for (var i = 0; i < 5; i++) {
      path.addPath(
        _petal,
        Offset.zero,
        matrix4: Matrix4.rotationZ(i * math.pi * 2 / 5).storage,
      );
    }
    return path;
  }();

  /// 先のとがった葉（根もとが原点、長さ1、右向き）。
  static final _leaf = Path()
    ..moveTo(0, 0)
    ..quadraticBezierTo(0.45, -0.5, 1, 0)
    ..quadraticBezierTo(0.45, 0.5, 0, 0)
    ..close();

  /// 輪の中心線の半径（輪がいちばん広がったとき）。
  static const _track = RippleTrail.tapRadius - 1.5;

  /// 輪にからむ細いつる。
  static final _vinePath = () {
    final path = Path();
    for (var i = 0; i <= 96; i++) {
      final a = i * math.pi * 2 / 96;
      final p = Offset.fromDirection(a, _track + 3.2 * math.sin(a * 9));
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path;
  }();

  /// 輪に巻く花（角度・大きさ）。輪の太いほう（角度0）に大きな花を集め、反対側にも小さな花束を置く。
  /// あとのものほど手前に描く。
  static const _flowers = [
    (0.70, 6.0),
    (-0.72, 6.0),
    (0.38, 8.0),
    (-0.38, 8.5),
    (0.0, 11.0),
    (1.5, 5.5),
    (-1.55, 6.0),
    (2.25, 5.0),
    (-2.3, 5.0),
    (2.86, 6.5),
    (3.42, 6.5),
    (3.14, 8.5),
  ];

  /// 葉（角度・長さ・輪の外向きか）。
  static const _leaves = [
    (0.18, 14.0, true),
    (-0.18, 14.0, false),
    (0.54, 11.0, false),
    (-0.55, 11.0, true),
    (0.84, 9.0, true),
    (-0.86, 9.0, false),
    (1.36, 9.0, false),
    (1.64, 9.0, true),
    (-1.4, 9.0, true),
    (-1.7, 9.0, false),
    (2.14, 8.0, true),
    (-2.18, 8.0, false),
    (2.68, 9.0, false),
    (3.0, 11.0, true),
    (3.6, 9.0, true),
  ];

  /// 金の粒（角度・輪からの離れ・大きさ）。
  static const _beads = [
    (1.02, 4.5, 1.6),
    (1.16, -4.0, 1.2),
    (-1.04, 4.5, 1.6),
    (-1.18, -4.0, 1.2),
    (1.86, -4.5, 1.4),
    (1.98, 4.0, 1.1),
    (-1.9, 4.5, 1.4),
    (-2.02, -4.0, 1.1),
    (2.5, 4.5, 1.3),
    (-2.58, 4.5, 1.3),
    (0.2, -10.0, 1.2),
    (-0.2, 11.0, 1.2),
  ];

  /// 外へ散る花びら（角度・大きさ・飛ぶ距離）。
  static const _loose = [
    (0.55, 5.5, 15.0),
    (1.8, 4.5, 12.0),
    (2.7, 5.0, 16.0),
    (4.0, 4.5, 13.0),
    (5.3, 5.5, 16.0),
  ];

  /// 輪に巻いた花飾り。輪の大きさに合わせて伸び縮みさせる。
  void _garland(Canvas canvas, double radius, double t) {
    void at(
      double angle,
      double distance,
      double turn,
      double size,
      void Function() draw,
    ) {
      canvas.save();
      canvas.rotate(angle);
      canvas.translate(distance, 0);
      canvas.rotate(turn);
      canvas.scale(size);
      draw();
      canvas.restore();
    }

    canvas.save();
    canvas.scale(radius / RippleTrail.tapRadius);
    canvas.drawPath(_vinePath, _vine);
    for (final (angle, length, out) in _leaves) {
      at(angle, _track, out ? 0.7 : math.pi - 0.7, length, () {
        canvas.drawPath(_leaf, _leafFill);
      });
    }
    for (final (angle, off, size) in _beads) {
      at(angle, _track + off, 0, size, () {
        canvas.drawCircle(Offset.zero, 1, _gold);
      });
    }
    // 花はつぼみから開き、輪とは逆へゆっくり回る
    final bloom = 0.6 + 0.4 * math.min(1, t / 0.3);
    for (final (i, (angle, size)) in _flowers.indexed) {
      at(angle, _track, angle * 3 - t * 1.2, size * bloom, () {
        canvas.drawPath(_flower, _petalFills[i % 2]);
        canvas.drawPath(_flower, _petalEdge);
        canvas.drawCircle(Offset.zero, 0.22, _gold);
      });
    }
    for (final (angle, size, reach) in _loose) {
      at(angle, _track + 6 + reach * t, angle + t * 4, size, () {
        canvas.drawPath(_petal, _petalFills[0]);
        canvas.drawPath(_petal, _petalEdge);
      });
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RipplePainter oldDelegate) =>
      oldDelegate.tint != tint || oldDelegate.gilt != gilt;
}
