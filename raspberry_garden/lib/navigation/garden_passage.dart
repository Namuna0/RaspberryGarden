import 'dart:async';

import 'package:flutter/material.dart';

import '../widgets/petal_gust.dart';
import 'page_fade.dart';

/// 冒険の画面の中で、エリアを移ったとき・町と戦闘を入れ替えるときの演出の進み。
/// ページの切り替えと同じように、中身が消えて背景の絵と魔法陣だけになり（0 から 1）、
/// 入れ替えてから、次の中身が現れる（1 から 2）。
class GardenPassage {
  GardenPassage(TickerProvider vsync)
    : clock = AnimationController(vsync: vsync, upperBound: 2),
      _wind = AnimationController(vsync: vsync, duration: _windLength) {
    PetalGustPainter.load();
  }

  final AnimationController clock;

  /// 花びらを流す時計。次の画面を待つあいだも、花が止まって見えないように、[clock] とは別に進める。
  final AnimationController _wind;
  static const _windLength = Duration(seconds: 8);

  /// 始まってからの秒数。
  double get seconds =>
      _wind.value * _windLength.inMilliseconds / Duration.millisecondsPerSecond;

  /// 画面を入れ替えた時の秒数（まだなら null）。
  double? get turnedAt => _turnedAt;
  double? _turnedAt;

  /// 花を舞わせるときは、花がよく見えるように、静かな入れ替えより少し長くする。
  static const _petalHalf = Duration(milliseconds: 750);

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

  /// 花を添えない、静かな入れ替えか（エリアの移動）。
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
    _turnedAt = null;
    clock.value = 0;
    final half = calm ? PageVeil.duration : _petalHalf;
    if (!calm) unawaited(_wind.forward(from: 0));
    await clock.animateTo(1, duration: half);
    turn();
    if (ready != null) await ready.timeout(_wait, onTimeout: () {});
    if (!_running) return;
    _turnedAt = seconds;
    await clock.animateTo(2, duration: half);
    _running = false;
    clock.value = 0;
    _wind.stop();
  }

  void dispose() {
    _running = false;
    _wind.dispose();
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

/// 入れ替えの演出の絵：ページの切り替えと同じ魔法陣と、戦闘との行き来で添える花。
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
              if (!passage.calm)
                RepaintBoundary(
                  child: CustomPaint(
                    painter: PetalGustPainter(
                      progress: () => passage.clock.value,
                      seconds: () => passage.seconds,
                      turnedAt: () => passage.turnedAt,
                      repaint: Listenable.merge([passage.clock, passage._wind]),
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
