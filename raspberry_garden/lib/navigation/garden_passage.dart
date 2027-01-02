import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/garden_magic.dart';
import '../widgets/garden_ornament.dart';
import 'page_fade.dart';

/// 入れ替えの種類。
/// calm エリアの移動（魔法陣だけの静かな入れ替え）・battle 戦闘へ（左右からレースの帳が閉じて、開く）・
/// home 冒険へ戻る（下から帳が昇って、上へ抜ける）。
enum PassageKind { calm, battle, home }

/// 冒険の画面の中で、エリアを移ったとき・町と戦闘を入れ替えるときの演出の進み。
/// 0 から 1 で前の画面を包み、入れ替えてから、1 から 2 で次の画面を現す。
class GardenPassage {
  GardenPassage(TickerProvider vsync)
    : clock = AnimationController(vsync: vsync, upperBound: 2);

  final AnimationController clock;

  /// 画面の中身の濃さ。静かな入れ替えでは、中身を消して入れ替える。帳で包むときは、消さずに帳で隠す。
  late final Animation<double> content = clock.drive(
    Animatable.fromCallback(
      (t) => calm ? Curves.easeInOut.transform((t - 1).abs()) : 1,
    ),
  );

  /// 魔法陣の濃さ。帳で包むときは、帳が閉じてから浮かび、開き始めに消える。
  late final Animation<double> emblem = clock.drive(
    Animatable.fromCallback(
      (t) => calm
          ? 1 - Curves.easeInOut.transform((t - 1).abs())
          : Curves.easeInOut.transform(
              t <= 1
                  ? ((t - .6) / .4).clamp(0.0, 1.0)
                  : (1 - (t - 1) / .32).clamp(0.0, 1.0),
            ),
    ),
  );

  /// 包んだまま、次の画面が読み終わるのを待つ上限。
  static const _wait = Duration(seconds: 2);

  /// 帳が閉じるまで・閉じたまま見せるあいだ・開くまで。
  static const _close = Duration(milliseconds: 850);
  static const _hold = Duration(milliseconds: 260);
  static const _open = Duration(milliseconds: 1000);

  /// 次の画面が読み終わってから、帳が開いてよく見えるまで（次の画面の演出は、これを待ってから始める）。
  static const lead = Duration(milliseconds: 1150);

  bool _running = false;
  bool get running => _running;

  PassageKind get kind => _kind;
  PassageKind _kind = PassageKind.calm;
  bool get calm => _kind == PassageKind.calm;

  /// 前の画面を包み、[turn] で画面を入れ替え、[ready] が済んでから現す。
  /// [still]（演出を減らす設定・隠れている画面）なら、すぐに入れ替える。
  Future<void> run(
    VoidCallback turn, {
    Future<void>? ready,
    bool still = false,
    PassageKind kind = PassageKind.calm,
  }) async {
    if (_running) return;
    if (still) {
      turn();
      return;
    }
    _running = true;
    _kind = kind;
    clock.value = 0;
    await clock.animateTo(1, duration: calm ? PageVeil.duration : _close);
    turn();
    if (ready != null) await ready.timeout(_wait, onTimeout: () {});
    if (!calm) await Future<void>.delayed(_hold);
    if (!_running) return;
    await clock.animateTo(2, duration: calm ? PageVeil.duration : _open);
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

/// 入れ替えの演出の絵：レースの帳（戦闘との行き来）と、ページの切り替えと同じ魔法陣、舞う花びら。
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
              if (!passage.calm)
                RepaintBoundary(
                  child: CustomPaint(
                    painter: GardenVeilPainter(t, passage.kind),
                  ),
                ),
              emblem!,
              if (!passage.calm)
                CustomPaint(painter: GardenPetalPainter(t, passage.kind)),
            ],
          ),
        ),
      );
    },
  );
}

/// レースの帳。ひだのある薄絹のふちに、白いレースと金の糸、小さな花を付ける。
/// 戦闘へは、左右の2枚がまん中で閉じて、また左右へ開く。戻りは、1枚が下から昇って、上へ抜ける。
class GardenVeilPainter extends CustomPainter {
  const GardenVeilPainter(this.t, this.kind);

  /// 0 から 1 で包み、1 から 2 で開く。
  final double t;
  final PassageKind kind;

  static const _gold = Color(0xFFD9A05B);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final closing = t <= 1;
    final p = closing ? t : 2 - t;
    canvas.clipRect(Offset.zero & size);
    if (kind == PassageKind.battle) {
      for (final side in [1.0, -1.0]) {
        canvas.save();
        if (side < 0) {
          canvas
            ..translate(w, 0)
            ..scale(-1, 1);
        }
        _cloth(
          canvas,
          length: h,
          depth: w,
          full: .56,
          p: p,
          lag: closing ? 1 : -1,
        );
        canvas.restore();
      }
      return;
    }
    // 横向きに描いたものを回す：閉じるときは下から上へ、開くときは上のふちへ引いていく
    canvas.save();
    if (closing) {
      canvas
        ..translate(0, h)
        ..rotate(-math.pi / 2);
    } else {
      canvas
        ..translate(w, 0)
        ..rotate(math.pi / 2);
    }
    _cloth(
      canvas,
      length: w,
      depth: h,
      full: 1.12,
      p: p,
      lag: closing ? 1 : -1,
    );
    canvas.restore();
  }

  /// 左のふちから右へのびる帳を1枚描く。[length] はふちの長さ、[depth] はのびる向きの長さ、
  /// [full] は閉じ切ったときの幅（[depth] に対する割合）、[lag] は先に進む側（1 なら上、-1 なら下）。
  void _cloth(
    Canvas canvas, {
    required double length,
    required double depth,
    required double full,
    required double p,
    required double lag,
  }) {
    const ahead = 40.0;
    final reach = depth * full;
    // ふちの位置：斜めに進み、進むあいだだけ風をはらんで波打つ
    double edge(double y) {
      final f = (y / length).clamp(0.0, 1.0);
      final late = .26 * (lag > 0 ? f : 1 - f);
      final own = Curves.easeInOutCubic.transform(
        ((p - late) / (1 - .26)).clamp(0.0, 1.0),
      );
      final wind =
          math.sin(f * math.pi * 2.6 + t * 4) * 15 * math.sin(math.pi * own);
      return -ahead + (reach + ahead) * own + wind;
    }

    const step = 24.0;
    final count = (length / step).ceil();
    final points = [
      for (var i = -1; i <= count + 1; i++) Offset(edge(i * step), i * step),
    ];
    final hem = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i];
      final mid = (a + b) / 2;
      hem.quadraticBezierTo(a.dx, a.dy, mid.dx, mid.dy);
    }
    hem.lineTo(points.last.dx, points.last.dy);
    final cloth = Path.from(hem)
      ..lineTo(-80, points.last.dy)
      ..lineTo(-80, points.first.dy)
      ..close();

    // ふちの外に落ちる、やわらかい影
    final shade = Paint()..style = PaintingStyle.stroke;
    for (final (width, alpha) in const [
      (46.0, .05),
      (30.0, .07),
      (18.0, .09),
    ]) {
      canvas.drawPath(
        hem,
        shade
          ..strokeWidth = width
          ..color = AppColors.raspberry.withValues(alpha: alpha),
      );
    }

    final home = kind == PassageKind.home;
    final light = Color.lerp(AppColors.cream, AppColors.petal, home ? .3 : .6)!;
    final fold = Color.lerp(
      AppColors.blush,
      home ? AppColors.cream : AppColors.raspberryLight,
      home ? .25 : .22,
    )!;
    // ひだ：布と一緒に動く、縦の濃淡のくり返し
    final anchor = edge(length / 2);
    canvas
      ..drawPath(
        cloth,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(anchor, 0),
            Offset(anchor - 92, 16),
            [light, fold, Color.lerp(light, fold, .35)!, light, fold],
            const [0, .28, .5, .72, 1],
            TileMode.mirror,
          ),
      )
      // 外側ほど少し濃くして、奥行きを出す
      ..drawPath(
        cloth,
        Paint()
          ..shader =
              ui.Gradient.linear(Offset(anchor, 0), Offset(anchor - reach, 0), [
                AppColors.raspberryLight.withValues(alpha: 0),
                AppColors.raspberryLight.withValues(alpha: home ? .16 : .3),
              ]),
      );

    // レース：丸いスカラップを、ふちに沿って同じ間隔で並べ、透かしの穴と金の糸を添える
    final metric = hem.computeMetrics().first;
    final beads = [
      for (var d = 0.0; d <= metric.length; d += step)
        metric.getTangentForOffset(d)!,
    ];
    final white = Paint()..color = const Color(0xFFFFFDFB);
    final thread = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = _gold.withValues(alpha: .85);
    final hole = Paint()..color = fold;
    for (final ui.Tangent(position: at) in beads) {
      canvas
        ..drawCircle(at, 14, white)
        ..drawCircle(at, 11.2, thread);
    }
    canvas
      ..drawPath(
        hem.shift(const Offset(-7, 0)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 15
          ..color = white.color,
      )
      ..drawPath(hem.shift(const Offset(-15, 0)), thread)
      ..drawPath(hem.shift(const Offset(-19, 0)), thread);
    for (final (i, bead) in beads.indexed) {
      // ふちの向きに合わせて、外側と内側に穴をあける
      final at = bead.position;
      final along = bead.vector;
      final out = Offset(along.dy, -along.dx);
      canvas.drawCircle(at + out * 6, 2.2, hole);
      for (final dy in const [-6.0, 6.0]) {
        canvas.drawCircle(at + out * 2 + along * dy, 1.7, hole);
      }
      if (i % 4 == 1) {
        paintGardenFlower(canvas, at - out * 9, 9);
      } else {
        canvas.drawCircle(at - out * 8, 1.8, hole);
      }
    }
  }

  @override
  bool shouldRepaint(GardenVeilPainter old) => old.t != t || old.kind != kind;
}

/// 帳と一緒に舞う花びらときらめき。戦闘へはまん中へ集まってから外へ散り、戻りは下から上へ流れる。
class GardenPetalPainter extends CustomPainter {
  const GardenPetalPainter(this.t, this.kind);

  final double t;
  final PassageKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final fade = math.sin(math.pi * t / 2);
    for (var i = 0; i < 30; i++) {
      final f = i * .618 % 1, g = i * .371 % 1;
      final Offset at;
      if (kind == PassageKind.home) {
        final y = 1.5 - t * (.6 + .25 * g) - f * .75;
        at = Offset(
          size.width * ((i * .731 % 1) + .06 * math.sin(t * 3 + i)),
          size.height * y,
        );
      } else {
        final angle = i * 2.399 + t * 1.5;
        final far = .34 + .5 * (t - 1) * (t - 1) + .32 * f;
        at =
            center +
            Offset(
              math.cos(angle) * size.width * far * 1.05,
              math.sin(angle) * size.height * far * .8,
            );
      }
      if (i % 5 == 0) {
        paintGardenSparkle(
          canvas,
          at,
          (7 + 7 * g) * (.6 + .4 * math.sin(t * 8 + i)) * fade,
          const Color(0xFFE8B45E).withValues(alpha: .85 * fade),
        );
        continue;
      }
      final roll = i * 1.9 + t * 4;
      paintGardenPetal(
        canvas,
        at,
        8 + 9 * g,
        i + roll * .35,
        roll,
        AppColors.raspberryLight,
        fade * .95,
      );
    }
  }

  @override
  bool shouldRepaint(GardenPetalPainter old) => old.t != t || old.kind != kind;
}
