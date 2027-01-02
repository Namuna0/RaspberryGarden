import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/garden_magic.dart';
import 'page_fade.dart';

/// 冒険の画面の中で、エリアを移ったとき・町と戦闘を入れ替えるときの演出の進み。
/// ページの切り替えと同じように、中身が消えて背景の絵と魔法陣だけになり（0 から 1）、
/// 入れ替えてから、次の中身が現れる（1 から 2）。
class GardenPassage {
  GardenPassage(TickerProvider vsync)
    : clock = AnimationController(vsync: vsync, upperBound: 2);

  final AnimationController clock;

  /// 画面の中身の濃さ。演出の絵で覆い隠さず、中身のほうを消して入れ替える。
  late final Animation<double> content = clock.drive(
    Animatable.fromCallback((t) => Curves.easeInOut.transform((t - 1).abs())),
  );

  /// 魔法陣の濃さ（中身と入れ替わりに現れる）。
  late final Animation<double> emblem = clock.drive(
    Animatable.fromCallback(
      (t) => 1 - Curves.easeInOut.transform((t - 1).abs()),
    ),
  );

  /// 包んだまま、次の画面が読み終わるのを待つ上限。
  static const _wait = Duration(seconds: 2);

  bool _running = false;
  bool get running => _running;

  /// 花びらを添えない、静かな入れ替えか（エリアの移動）。
  bool get calm => _calm;
  bool _calm = false;

  /// 中身を消し、[turn] で画面を入れ替え、[ready] が済んでから現す。
  /// [still]（演出を減らす設定・隠れている画面）なら、すぐに入れ替える。
  Future<void> run(
    VoidCallback turn, {
    Future<void>? ready,
    bool still = false,
    bool calm = false,
  }) async {
    if (_running) return;
    if (still) {
      turn();
      return;
    }
    _running = true;
    _calm = calm;
    clock.value = 0;
    await clock.animateTo(1, duration: PageVeil.duration);
    turn();
    if (ready != null) await ready.timeout(_wait, onTimeout: () {});
    if (!_running) return;
    await clock.animateTo(2, duration: PageVeil.duration);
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

/// 入れ替えの演出の絵：ページの切り替えと同じ魔法陣と、戦闘との行き来で添える花びら。
/// 進んでいないあいだは、何も置かない。
class GardenPassageArt extends StatelessWidget {
  const GardenPassageArt(this.passage, {super.key});

  final GardenPassage passage;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: passage.clock,
    child: RepaintBoundary(child: PageEmblem(passage.emblem)),
    builder: (context, emblem) {
      final t = passage.clock.value;
      if (t <= 0 || t >= 2) return const SizedBox.shrink();
      return IgnorePointer(
        ignoring: t > 1.4,
        child: AbsorbPointer(
          child: Stack(
            fit: StackFit.expand,
            children: [
              emblem!,
              if (!passage.calm) CustomPaint(painter: _PassagePainter(t)),
            ],
          ),
        ),
      );
    },
  );
}

/// 魔法陣のまわりから、外へ渦を巻いて流れる花びら（数を少なく、淡く）。
class _PassagePainter extends CustomPainter {
  const _PassagePainter(this.t);

  /// 0 から 1 で包み、1 から 2 で開く。
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final reach = size.shortestSide * .62;
    final fade = math.sin(math.pi * t / 2);
    for (var i = 0; i < 14; i++) {
      final f = i * .618 % 1;
      final angle = i * 2.399 + t * (1 + .5 * f);
      final r = reach * (.4 + .45 * f + .3 * t);
      final roll = i * 1.9 + t * 4;
      paintGardenPetal(
        canvas,
        center + Offset(math.cos(angle), math.sin(angle)) * r,
        6 + 6 * (i * .37 % 1),
        angle + roll * .3,
        roll,
        AppColors.raspberryLight,
        fade * gardenArtOpacity * 1.6,
      );
    }
  }

  @override
  bool shouldRepaint(_PassagePainter old) => old.t != t;
}
