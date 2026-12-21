import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_theme.dart';

/// 画面をなぞったところに、キラキラの跡を残す。
/// 下の画面の操作はじゃましない（触ったことを見るだけで、横取りしない）。
/// 動きを減らす設定の端末では出さない。
class SparkleTrail extends StatefulWidget {
  const SparkleTrail({super.key, required this.child});

  final Widget child;

  /// キラキラ1つが消えるまでの時間。
  static const life = Duration(milliseconds: 700);

  /// なぞるとき、この距離ごとに1つ出す。
  static const spacing = 16.0;

  /// 同時に出しておく数の上限（古いものから消す）。
  static const maxSparkles = 90;

  @override
  State<SparkleTrail> createState() => SparkleTrailState();
}

class _Sparkle {
  _Sparkle({
    required this.origin,
    required this.velocity,
    required this.born,
    required this.size,
    required this.angle,
    required this.spin,
    required this.color,
  });

  final Offset origin;
  final Offset velocity;
  final Duration born;
  final double size;
  final double angle;
  final double spin;
  final Color color;
}

class SparkleTrailState extends State<SparkleTrail>
    with SingleTickerProviderStateMixin {
  final _sparkles = <_Sparkle>[];
  final _repaint = ValueNotifier<int>(0);
  final _random = math.Random();
  late final Ticker _ticker = createTicker(_tick);
  Duration _now = Duration.zero;

  /// 指ごとの、最後にキラキラを出した場所。
  final _last = <int, Offset>{};

  /// いま出ているキラキラの数（テスト用）。
  @visibleForTesting
  int get count => _sparkles.length;

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    _now = elapsed;
    _sparkles.removeWhere((s) => _now - s.born >= SparkleTrail.life);
    _repaint.value++;
    // 全部消えたら止める（何も無いあいだは描き直さない）
    if (_sparkles.isEmpty) _ticker.stop();
  }

  bool get _enabled => !MediaQuery.disableAnimationsOf(context);

  void _spawn(Offset at, {double spread = 6}) {
    if (!_ticker.isActive) {
      _now = Duration.zero;
      _ticker.start();
    }
    // 大きさと濃さは控えめのまま、淡い背景でも見えるように色ははっきりさせる（金とラズベリーを中心に、白を少し）
    final colors = [
      Colors.white,
      AppColors.gilt,
      Color.lerp(Colors.white, AppColors.gilt, 0.75)!,
      AppColors.raspberry,
      Color.lerp(Colors.white, AppColors.raspberry, 0.7)!,
    ];
    final direction = _random.nextDouble() * math.pi * 2;
    final speed = 5 + _random.nextDouble() * 12;
    _sparkles.add(
      _Sparkle(
        origin:
            at +
            Offset(
              (_random.nextDouble() - 0.5) * spread * 2,
              (_random.nextDouble() - 0.5) * spread * 2,
            ),
        // ふわっと広がって、少しだけ下へ落ちる
        velocity: Offset(
          math.cos(direction) * speed,
          math.sin(direction) * speed + 8,
        ),
        born: _now,
        size: 3 + _random.nextDouble() * 4,
        angle: _random.nextDouble() * math.pi,
        spin: (_random.nextDouble() - 0.5) * 3,
        color: colors[_random.nextInt(colors.length)],
      ),
    );
    if (_sparkles.length > SparkleTrail.maxSparkles) {
      _sparkles.removeRange(0, _sparkles.length - SparkleTrail.maxSparkles);
    }
  }

  void _down(PointerDownEvent event) {
    if (!_enabled) return;
    _last[event.pointer] = event.localPosition;
    // 触ったところに、小さくはじける
    for (var i = 0; i < 2; i++) {
      _spawn(event.localPosition, spread: 8);
    }
  }

  void _move(PointerMoveEvent event) {
    if (!_enabled) return;
    final at = event.localPosition;
    final last = _last[event.pointer] ?? at;
    final distance = (at - last).distance;
    if (distance < SparkleTrail.spacing) return;
    // 速くなぞっても、跡が途切れないように間を埋める
    final steps = (distance / SparkleTrail.spacing).floor().clamp(1, 12);
    for (var i = 1; i <= steps; i++) {
      _spawn(Offset.lerp(last, at, i / steps)!);
    }
    _last[event.pointer] = at;
  }

  void _end(PointerEvent event) => _last.remove(event.pointer);

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _end,
      onPointerCancel: _end,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(painter: _SparklePainter(this, _repaint)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SparklePainter extends CustomPainter {
  _SparklePainter(this.state, Listenable repaint) : super(repaint: repaint);

  final SparkleTrailState state;

  /// いちばん濃いときの濃さ。
  static const _peak = 0.6;

  @override
  void paint(Canvas canvas, Size size) {
    final life = SparkleTrail.life.inMicroseconds;
    for (final s in state._sparkles) {
      final t = ((state._now - s.born).inMicroseconds / life).clamp(0.0, 1.0);
      final seconds = t * life / Duration.microsecondsPerSecond;
      final center = s.origin + s.velocity * seconds;
      // すっと現れて、ゆっくり消える。大きさは、ふくらんでからしぼむ
      // 全体を薄くする（濃さの上限は [_peak]）
      final opacity = _peak * (t < 0.15 ? t / 0.15 : 1 - (t - 0.15) / 0.85);
      final scale = 0.6 + 0.6 * math.sin(t * math.pi);
      final radius = s.size * scale;

      canvas.drawCircle(
        center,
        radius * 1.1,
        Paint()
          ..color = s.color.withValues(alpha: 0.35 * opacity)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 0.7),
      );
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(s.angle + s.spin * seconds);
      canvas.drawPath(
        _star(radius),
        Paint()..color = s.color.withValues(alpha: opacity),
      );
      // 芯は白く光らせる
      canvas.drawPath(
        _star(radius * 0.55),
        Paint()..color = Colors.white.withValues(alpha: opacity),
      );
      canvas.restore();
    }
  }

  /// 細い4つの角の星。
  Path _star(double r) {
    final inner = r * 0.26;
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final length = i.isEven ? r : inner;
      final a = i * math.pi / 4;
      final p = Offset(math.cos(a) * length, math.sin(a) * length);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    return path..close();
  }

  @override
  bool shouldRepaint(_SparklePainter oldDelegate) => false;
}
