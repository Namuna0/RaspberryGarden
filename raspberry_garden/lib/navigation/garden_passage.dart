import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/garden_magic.dart';
import '../widgets/home/home_parts.dart';

/// 1つの画面の中で、町（冒険）と戦闘を入れ替えるときの演出の進み。
/// 花びらを連れた光が広がって画面を包み（0 から 1）、入れ替えてから、まん中から開いていく（1 から 2）。
class GardenPassage {
  GardenPassage(TickerProvider vsync)
    : clock = AnimationController(vsync: vsync, upperBound: 2);

  final AnimationController clock;

  static const _cover = Duration(milliseconds: 700);
  static const _open = Duration(milliseconds: 750);

  /// 包んだまま、次の画面が読み終わるのを待つ上限。
  static const _wait = Duration(seconds: 2);

  bool _running = false;
  bool get running => _running;

  /// 光で包み、[turn] で画面を入れ替え、[ready] が済んでから開く。
  /// [still]（演出を減らす設定・隠れている画面）なら、すぐに入れ替える。
  Future<void> run(
    VoidCallback turn, {
    Future<void>? ready,
    bool still = false,
  }) async {
    if (_running) return;
    if (still) {
      turn();
      return;
    }
    _running = true;
    clock.value = 0;
    await clock.animateTo(1, duration: _cover);
    turn();
    if (ready != null) await ready.timeout(_wait, onTimeout: () {});
    if (!_running) return;
    await clock.animateTo(2, duration: _open);
    _running = false;
    clock.value = 0;
  }

  void dispose() {
    _running = false;
    clock.dispose();
  }
}

/// 今の画面の枠（GardenPage）に、入れ替えの演出を渡す。見出しの下・中身の上に描く。
class GardenPassageScope extends InheritedWidget {
  const GardenPassageScope({
    super.key,
    required this.passage,
    required super.child,
  });

  final GardenPassage passage;

  static GardenPassage? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GardenPassageScope>()?.passage;

  @override
  bool updateShouldNotify(GardenPassageScope oldWidget) =>
      passage != oldWidget.passage;
}

/// 入れ替えの演出の絵。進んでいないあいだは、何も置かない。
class GardenPassageArt extends StatelessWidget {
  const GardenPassageArt(this.passage, {super.key});

  final GardenPassage passage;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: passage.clock,
    child: RepaintBoundary(
      child: Image.asset(
        HomeIconRing.emblem,
        color: AppColors.raspberryLight,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      ),
    ),
    builder: (context, emblem) {
      final t = passage.clock.value;
      if (t <= 0 || t >= 2) return const SizedBox.shrink();
      final shown = t <= 1
          ? softStep(t * 1.4 - .2)
          : softStep(2.6 - t * 1.3 - .3);
      return IgnorePointer(
        ignoring: t > 1.4,
        child: AbsorbPointer(
          child: Stack(
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _PassagePainter(t)),
              Center(
                child: OverflowBox(
                  minWidth: 400,
                  maxWidth: 400,
                  minHeight: 400,
                  maxHeight: 400,
                  child: Opacity(
                    opacity: .62 * shown.clamp(0.0, 1.0),
                    child: Transform.rotate(
                      angle: t * .55,
                      child: Transform.scale(
                        scale:
                            .72 + .28 * softStep(t) + .3 * math.max(0, t - 1),
                        child: emblem,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// 広がる光と、その縁を渦を巻いて流れる花びら。
class _PassagePainter extends CustomPainter {
  const _PassagePainter(this.t);

  /// 0 から 1 で包み、1 から 2 で開く。
  final double t;

  static const _feather = .34;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final reach = size.bottomRight(Offset.zero).distance / 2;
    final covering = t <= 1;
    final p = Curves.easeInOutSine.transform(covering ? t : t - 1);
    // 光のふち（まん中から外へ、画面のすみの外まで進む）
    final edge = p * (1 + _feather);
    final inner = math.max(0.0, edge - _feather);
    final cream = AppColors.cream,
        petal = AppColors.petal,
        blush = AppColors.blush;
    final scale = 1 + _feather;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: covering
              ? [cream, petal, blush, blush.withValues(alpha: 0)]
              : [
                  blush.withValues(alpha: 0),
                  blush,
                  petal,
                  Color.lerp(petal, cream, .5)!,
                ],
          stops: covering
              ? [0, inner / scale * .6, inner / scale, edge / scale]
              : [
                  inner / scale,
                  edge / scale,
                  math.min(1, edge / scale + .2),
                  1,
                ],
        ).createShader(Rect.fromCircle(center: center, radius: reach * scale)),
    );
    // 包むときはふちの少し内側、開くときはふちの外側を、花びらが渦を巻いて流れる
    final fade = covering ? softStep(p * 4) : 1 - softStep(p * 1.5 - .5);
    for (var i = 0; i < 44; i++) {
      final f = i * .618 % 1;
      final angle = i * 2.399 + t * (1.5 + .7 * f);
      final r = covering
          ? reach * edge * (.25 + .72 * f)
          : reach * (.25 + .72 * f + p * .75);
      final roll = i * 1.9 + t * 5;
      paintGardenPetal(
        canvas,
        center + Offset(math.cos(angle), math.sin(angle)) * r,
        7 + 8 * (i * .37 % 1),
        angle + roll * .3,
        roll,
        AppColors.raspberryLight,
        fade * (.6 + .4 * f),
      );
    }
    for (var i = 0; i < 16; i++) {
      final angle = i * 2.1 + t * .6;
      final blink = math.sin(t * 7 + i * 1.3);
      if (blink <= 0) continue;
      paintGardenSparkle(
        canvas,
        center +
            Offset(math.cos(angle), math.sin(angle)) *
                (reach * (covering ? edge : 1) * (.2 + .6 * (i * .618 % 1))),
        9 * blink,
        const Color(0xFFE0A85E).withValues(alpha: .8 * blink * fade),
      );
    }
  }

  @override
  bool shouldRepaint(_PassagePainter old) => old.t != t;
}
