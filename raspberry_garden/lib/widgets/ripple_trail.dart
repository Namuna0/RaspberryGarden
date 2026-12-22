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
  static const tapLife = Duration(milliseconds: 1100);
  static const tapRadius = 44.0;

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

  /// 白い背景でも輪が目立つように、白い輪の下に重ねる色。
  final Color tint;

  /// 2つめの輪が広がり始めるまでの遅れ（波紋の一生に対する割合）。
  static const _secondDelay = 0.28;

  @override
  void paint(Canvas canvas, Size size) {
    final life = RippleTrail.tapLife.inMicroseconds;
    for (final r in state._ripples) {
      final t = ((state._now - r.born).inMicroseconds / life).clamp(0.0, 1.0);
      _ring(canvas, r.center, RippleTrail.tapRadius, t);
      // 少し遅れて、内側にもう1つ広がる
      final second = (t - _secondDelay) / (1 - _secondDelay);
      if (second > 0) {
        _ring(canvas, r.center, RippleTrail.tapRadius * 0.72, second);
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
        ..strokeWidth = width + 2
        ..color = tint.withValues(alpha: 0.6 * fade)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = Colors.white.withValues(alpha: 0.85 * fade),
    );
  }

  @override
  bool shouldRepaint(_RipplePainter oldDelegate) => oldDelegate.tint != tint;
}
