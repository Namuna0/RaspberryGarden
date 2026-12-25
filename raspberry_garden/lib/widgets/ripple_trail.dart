import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_theme.dart';

/// 画面を触った瞬間、そこに花の粒で円を描く（なぞっても跡は残さない）。
/// 下の画面の操作はじゃましない（触ったことを見るだけで、横取りしない）。
/// 動きを減らす設定の端末では出さない。
class RippleTrail extends StatefulWidget {
  const RippleTrail({super.key, required this.child});

  final Widget child;

  /// 触ってから円を描き、最後の粒が消えるまでの時間と、広がる大きさ。
  static const tapLife = Duration(milliseconds: 950);
  static const tapRadius = 38.0;

  /// 同時に出しておく数の上限（古いものから消す）。
  static const maxRipples = 12;

  @override
  State<RippleTrail> createState() => RippleTrailState();
}

class _Ripple {
  _Ripple({required this.center, required this.born, required this.start});

  final Offset center;
  final Duration born;

  /// 円を描き始める角度（ラジアン）。
  final double start;
}

class RippleTrailState extends State<RippleTrail>
    with SingleTickerProviderStateMixin {
  final _ripples = <_Ripple>[];
  final _repaint = ValueNotifier<int>(0);
  late final Ticker _ticker = createTicker(_tick);
  Duration _now = Duration.zero;

  /// これまでに触った回数。
  int _taps = 0;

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
    _ripples.add(
      _Ripple(
        center: event.localPosition,
        born: _now,
        // 続けて触っても同じ絵の繰り返しに見えないよう、描き始める場所を変えていく
        start: -math.pi / 2 + _taps++ * 2.4,
      ),
    );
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

/// 触ったところのまわりに、花・花びら・葉・金の粒が、円を描くように次々に生まれる。
/// 粒は大きさを変えずに少し外へ流れ、生まれた順に薄くなって消えるので、描いた跡が残って見える。
/// 全体を1枚の絵のようには回さない（動くのは、1つひとつの粒だけ）。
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

  /// 粒が円を1周して生まれ終わるまでの時間（全体に対する割合）。残りは、最後に生まれた粒が消えるまでの時間。
  static const _lap = .5;

  /// 全体を少し透かす濃さ。
  static const _strength = .68;

  /// 粒の大きさや距離を決めたときの広がり。描くときに [RippleTrail.tapRadius] に合わせて縮める。
  static const _design = 64.0;

  /// 粒が生まれる円の半径。ここから外へ流れる。
  static const _track = 46.0;

  /// 円の [progress]（0 から 1）の場所の粒が生まれる時刻。はじめは速く、終わりはゆっくり1周する。
  static double _birth(double progress) =>
      _lap * (1 - math.pow(1 - progress, 1 / 1.5).toDouble());

  /// 生まれてからの進み（0 から 1）。1 で消える。
  static double _age(double t, double born) =>
      ((t - born) / (1 - _lap)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final life = RippleTrail.tapLife.inMicroseconds;
    for (final r in state._ripples) {
      final t = ((state._now - r.born).inMicroseconds / life).clamp(0.0, 1.0);
      // 重なったところが濃くならないよう、まとめて描いてから、一度に透かす
      canvas.saveLayer(
        Rect.fromCircle(center: r.center, radius: RippleTrail.tapRadius * 1.5),
        Paint()..color = Colors.white.withValues(alpha: _strength),
      );
      canvas.translate(r.center.dx, r.center.dy);
      canvas.scale(RippleTrail.tapRadius / _design);
      for (final p in _particles) {
        _particle(canvas, r.start, p, t);
      }
      canvas.restore();
    }
  }

  void _particle(Canvas canvas, double start, _Particle p, double t) {
    final born = _birth(p.at);
    if (t < born) return;
    final age = _age(t, born);
    if (age >= 1) return;
    // 生まれてすぐ開き、あとは大きさを変えずに透けて消える
    final open = Curves.easeOutBack.transform((age / .22).clamp(0.0, 1.0));
    final size = p.size * open;
    if (size <= 0) return;
    final alpha =
        1 - Curves.easeInOut.transform(((age - .3) / .7).clamp(0.0, 1.0));
    // 円を描く向きに少し流されながら、外へ離れていく
    final drift = Curves.easeOutCubic.transform(age);
    final angle = start + p.at * math.pi * 2 + p.sway * drift;
    final place = Offset.fromDirection(angle, _track + p.off + p.reach * drift);
    canvas.save();
    canvas.translate(place.dx, place.dy);
    canvas.rotate(angle + p.turn + p.spin * age);
    canvas.scale(size);
    switch (p.kind) {
      case _Kind.flower:
        final fill = _petalFills[p.shade]..color = _clear(alpha);
        canvas.drawPath(_flower, fill);
        canvas.drawPath(
          _flower,
          _petalEdge..color = tint.withValues(alpha: alpha),
        );
        canvas.drawCircle(
          Offset.zero,
          .22,
          _gold..color = gilt.withValues(alpha: alpha),
        );
      case _Kind.petal:
        canvas.drawPath(_petal, _petalFills[p.shade]..color = _clear(alpha));
        canvas.drawPath(
          _petal,
          _petalEdge..color = tint.withValues(alpha: alpha),
        );
      case _Kind.leaf:
        canvas.drawPath(_leaf, _leafFill..color = _clear(alpha));
      case _Kind.bead:
        canvas.drawCircle(
          Offset.zero,
          1,
          _gold..color = gilt.withValues(alpha: alpha),
        );
    }
    canvas.restore();
  }

  /// 塗り（グラデーション）を [alpha] の濃さで描くための色。
  static Color _clear(double alpha) => Colors.black.withValues(alpha: alpha);

  // 粒は大きさ1で描いて拡大するので、塗りは1回だけ作って使い回す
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
  final _petalEdge = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.09;
  final _gold = Paint();
  final _leafFill = Paint()
    ..shader = const LinearGradient(
      colors: [Color(0xFF6FA06A), Color(0xFFB4D29C)],
    ).createShader(const Rect.fromLTWH(0, -0.5, 1, 1));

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

  /// 1周のあいだに生まれる粒。並び・大きさ・散り方は少しずつ違うが、いつも同じ（毎回作り直さない）。
  static final _particles = () {
    final random = math.Random(7);
    double vary(double from, double to) =>
        from + (to - from) * random.nextDouble();
    const kinds = [
      _Kind.flower,
      _Kind.bead,
      _Kind.petal,
      _Kind.bead,
      _Kind.leaf,
      _Kind.bead,
      _Kind.petal,
      _Kind.bead,
    ];
    const count = 72;
    return [
      for (var i = 0; i < count; i++)
        () {
          final kind = kinds[i % kinds.length];
          return _Particle(
            kind: kind,
            at: (i + vary(.1, .9)) / count,
            size: switch (kind) {
              _Kind.flower => vary(5, 9.5),
              _Kind.petal => vary(4, 6.5),
              _Kind.leaf => vary(6, 9),
              _Kind.bead => vary(.7, 1.9),
            },
            off: kind == _Kind.flower ? vary(-3, 3) : vary(-6, 5),
            reach: switch (kind) {
              _Kind.flower => vary(3, 10),
              // 金の粒は、内側へも散らす
              _Kind.bead => vary(-12, 24),
              _ => vary(5, 20),
            },
            sway: vary(.05, .28),
            turn: vary(-math.pi, math.pi),
            spin: kind == _Kind.petal ? vary(-2.4, 2.4) : vary(-.5, .5),
            shade: random.nextInt(2),
          );
        }(),
    ];
  }();

  @override
  bool shouldRepaint(_RipplePainter oldDelegate) =>
      oldDelegate.tint != tint || oldDelegate.gilt != gilt;
}

enum _Kind { flower, petal, leaf, bead }

/// 円を描くように生まれる粒。
class _Particle {
  const _Particle({
    required this.kind,
    required this.at,
    required this.size,
    required this.off,
    required this.reach,
    required this.sway,
    required this.turn,
    required this.spin,
    required this.shade,
  });

  final _Kind kind;

  /// 円のどこで生まれるか（描き始めが 0、1周で 1）。
  final double at;
  final double size;

  /// 円からの離れと、消えるまでに流れる距離（どちらも外向きが正）。
  final double off;
  final double reach;

  /// 消えるまでに、円を描く向きへ流される角度。
  final double sway;

  /// 粒の向きと、消えるまでに粒が自分で回る角度。
  final double turn;
  final double spin;

  /// 花の色（[_RipplePainter._petalFills] の番号）。
  final int shade;
}
