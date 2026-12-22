import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_theme.dart';

/// 画面を触ったところ・なぞったところに、水面の波紋を広げる。
/// 下の画面の操作はじゃましない（触ったことを見るだけで、横取りしない）。
/// 動きを減らす設定の端末では出さない。
class RippleTrail extends StatefulWidget {
  const RippleTrail({super.key, required this.child});

  final Widget child;

  /// 触ったところの波紋が消えるまでの時間と、広がる大きさ。
  static const tapLife = Duration(milliseconds: 1100);
  static const tapRadius = 44.0;

  /// なぞった跡の波紋（小さく、早く消える）。
  static const trailLife = Duration(milliseconds: 800);
  static const trailRadius = 20.0;

  /// なぞるとき、この距離ごとに1つ出す。
  static const spacing = 30.0;

  /// 同時に出しておく数の上限（古いものから消す）。
  static const maxRipples = 40;

  @override
  State<RippleTrail> createState() => RippleTrailState();
}

class _Ripple {
  _Ripple({
    required this.center,
    required this.born,
    required this.life,
    required this.radius,
    required this.rings,
  });

  final Offset center;
  final Duration born;
  final Duration life;
  final double radius;

  /// 輪の数（触ったところは、少し遅れてもう1つ広がる）。
  final int rings;
}

class RippleTrailState extends State<RippleTrail>
    with SingleTickerProviderStateMixin {
  final _ripples = <_Ripple>[];
  final _repaint = ValueNotifier<int>(0);
  late final Ticker _ticker = createTicker(_tick);
  Duration _now = Duration.zero;

  /// 指ごとの、最後に波紋を出した場所。
  final _last = <int, Offset>{};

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
    _ripples.removeWhere((r) => _now - r.born >= r.life);
    _repaint.value++;
    // 全部消えたら止める（何も無いあいだは描き直さない）
    if (_ripples.isEmpty) _ticker.stop();
  }

  bool get _enabled => !MediaQuery.disableAnimationsOf(context);

  void _spawn(Offset at, {required bool tap}) {
    if (!_ticker.isActive) {
      _now = Duration.zero;
      _ticker.start();
    }
    _ripples.add(
      _Ripple(
        center: at,
        born: _now,
        life: tap ? RippleTrail.tapLife : RippleTrail.trailLife,
        radius: tap ? RippleTrail.tapRadius : RippleTrail.trailRadius,
        rings: tap ? 2 : 1,
      ),
    );
    if (_ripples.length > RippleTrail.maxRipples) {
      _ripples.removeRange(0, _ripples.length - RippleTrail.maxRipples);
    }
  }

  void _down(PointerDownEvent event) {
    if (!_enabled) return;
    _last[event.pointer] = event.localPosition;
    _spawn(event.localPosition, tap: true);
  }

  void _move(PointerMoveEvent event) {
    if (!_enabled) return;
    final at = event.localPosition;
    final last = _last[event.pointer] ?? at;
    final distance = (at - last).distance;
    if (distance < RippleTrail.spacing) return;
    // 速くなぞっても、跡が途切れないように間を埋める
    final steps = (distance / RippleTrail.spacing).floor().clamp(1, 8);
    for (var i = 1; i <= steps; i++) {
      _spawn(Offset.lerp(last, at, i / steps)!, tap: false);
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
                child: CustomPaint(
                  painter: _RipplePainter(
                    this,
                    _repaint,
                    tint: AppColors.raspberry,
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

class _RipplePainter extends CustomPainter {
  _RipplePainter(this.state, Listenable repaint, {required this.tint})
    : super(repaint: repaint);

  final RippleTrailState state;

  /// 淡い背景でも輪が見えるように、白い輪の外側にうっすら重ねる色。
  final Color tint;

  /// 2つめの輪が広がり始めるまでの遅れ（波紋の一生に対する割合）。
  static const _secondDelay = 0.28;

  @override
  void paint(Canvas canvas, Size size) {
    for (final r in state._ripples) {
      final t = ((state._now - r.born).inMicroseconds / r.life.inMicroseconds)
          .clamp(0.0, 1.0);
      for (var ring = 0; ring < r.rings; ring++) {
        final local = ring == 0 ? t : (t - _secondDelay) / (1 - _secondDelay);
        if (local <= 0) continue;
        _ring(canvas, r.center, r.radius * (ring == 0 ? 1 : 0.72), local);
      }
    }
  }

  void _ring(Canvas canvas, Offset center, double maxRadius, double t) {
    // はじめは速く、だんだんゆっくり広がる。広がるほど薄く、細くなる
    final eased = 1 - math.pow(1 - t, 3).toDouble();
    final radius = 3 + (maxRadius - 3) * eased;
    final fade = (1 - t) * (1 - t);
    final width = 2.2 - 1.4 * t;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width + 2.5
        ..color = tint.withValues(alpha: 0.28 * fade)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = Colors.white.withValues(alpha: 0.8 * fade),
    );
  }

  @override
  bool shouldRepaint(_RipplePainter oldDelegate) => oldDelegate.tint != tint;
}
