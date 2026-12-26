import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../theme/app_theme.dart';
import 'home_effects.dart';
import 'home_parts.dart';

/// ホームの演出の時計（秒）。魔法陣の傾き・庭の揺れ・花びらは、すべてこの値で決まる。
/// 描き直しの要るあいだ（[running]）だけ進み、止めても続きから進むので、絵が飛ばない。
class HomeClock extends ValueNotifier<double> {
  HomeClock(TickerProvider vsync) : super(0) {
    _ticker = vsync.createTicker((elapsed) {
      value = _start + elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    });
  }

  late final Ticker _ticker;
  double _start = 0;

  bool get running => _ticker.isActive;
  set running(bool run) {
    if (run == _ticker.isActive) return;
    if (run) {
      _start = value;
      _ticker.start();
    } else {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// ホームの背景を、ほかのページの上にも同じ見た目で描くための手がかり（AppShell が持ち、ホームが知らせる）。
class HomeBackdropLink {
  HomeBackdropLink(TickerProvider vsync) : clock = HomeClock(vsync);

  /// ホームの演出の時計。ホームと、切り替えのときに重ねる絵が、同じものを使う。
  /// どちらかが出ているあいだだけ、AppShell が進める。
  final HomeClock clock;

  /// ホームの登場の演出の進み。ホームが無いあいだは、終わったものとして扱う。
  Animation<double> intro = kAlwaysCompleteAnimation;

  /// ホームの画面いっぱいの枠と、その中の魔法陣（場所と大きさを読む）。
  final rootKey = GlobalKey(debugLabel: 'home root');
  final emblemKey = GlobalKey(debugLabel: 'home emblem');

  /// ホームの画面の中での、魔法陣の場所。ホームがまだ無ければ null。
  Rect? get emblemRect {
    final root = rootKey.currentContext?.findRenderObject();
    final emblem = emblemKey.currentContext?.findRenderObject();
    if (root is! RenderBox || emblem is! RenderBox) return null;
    if (!root.hasSize || !emblem.hasSize) return null;
    return emblem.localToGlobal(Offset.zero, ancestor: root) & emblem.size;
  }

  /// ほかのページに魔法陣を重ねるときの場所。ホームの魔法陣と同じ場所・同じ大きさにする。
  /// ホームがまだ無いときは、画面（[screen]）のまん中に、ホームと同じ決まりの大きさで置く。
  static Rect emblemRectOn(Size screen, HomeBackdropLink? link) =>
      link?.emblemRect ??
      Rect.fromCircle(
        center: screen.center(Offset.zero),
        radius:
            math.min(screen.shortestSide, 520.0) * HomeIconRing.emblemScale / 2,
      );

  void dispose() => clock.dispose();
}

/// ホームの背景：ごくゆっくり揺れる庭の絵に、紙の色の幕を重ね、光の粒と花びらを舞わせる。
/// ホームの画面と、ホームとの行き来で重ねる絵（[HomeBackdropReplica]）が、同じものを描く。
class HomeBackdrop extends StatelessWidget {
  const HomeBackdrop({
    super.key,
    required this.clock,
    this.intro = kAlwaysCompleteAnimation,
  });

  static const garden = 'assets/images/title_garden.webp';

  /// 演出の時計（秒）。
  final ValueListenable<double> clock;

  /// 登場の演出の進み（0 から 1）。庭が、少し大きいところから寄ってくる。
  final Animation<double> intro;

  static const _gardenIn = Interval(0, .5, curve: Curves.easeOutCubic);

  @override
  Widget build(BuildContext context) {
    final garden = Image.asset(
      HomeBackdrop.garden,
      fit: BoxFit.cover,
      alignment: const Alignment(.54, -.06),
      excludeFromSemantics: true,
    );
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        if (w <= 0 || h <= 0) return const SizedBox.shrink();
        return Stack(
          fit: StackFit.expand,
          children: [
            // 庭：ごくゆっくり揺れる
            ListenableBuilder(
              listenable: Listenable.merge([clock, intro]),
              child: RepaintBoundary(
                child: AppSkins.palette.monochrome
                    ? ColorFiltered(
                        colorFilter: HomeIconRing.sepia,
                        child: garden,
                      )
                    : garden,
              ),
              builder: (_, art) {
                final t = clock.value;
                return Transform.translate(
                  offset: Offset(
                    w * .01 * math.sin(t * .31),
                    h * .005 * math.cos(t * .27),
                  ),
                  child: Transform.scale(
                    scale:
                        1.05 +
                        .01 * math.sin(t * .23) +
                        .1 * (1 - _gardenIn.transform(intro.value)),
                    child: art,
                  ),
                );
              },
            ),
            // 紙の色の幕：庭を淡くして、魔法陣と入口を引き立てる（まん中は明るく、上下は濃く）
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: .85,
                    colors: [
                      AppColors.cream.withValues(alpha: .8),
                      AppColors.cream.withValues(alpha: .28),
                    ],
                  ),
                ),
              ),
            ),
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppColors.petal.withValues(alpha: .82),
                      AppColors.petal.withValues(alpha: 0),
                      AppColors.petal.withValues(alpha: 0),
                      AppColors.petal.withValues(alpha: .78),
                    ],
                    stops: const [0, .26, .74, 1],
                  ),
                ),
              ),
            ),
            IgnorePointer(
              child: CustomPaint(
                painter: HomeSparkles(clock, color: AppColors.gilt),
              ),
            ),
            IgnorePointer(
              child: CustomPaint(
                painter: HomePetals(
                  clock,
                  light: AppColors.blush,
                  deep: AppColors.raspberryLight,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// ホームの背景と魔法陣を、ホームと同じ見た目で描く（ホームとの行き来で、ほかのページの中身の上に重ねる）。
/// ホームの時計と、ホームの魔法陣の場所をそのまま使うので、ホームと替わるときに絵がずれない。
class HomeBackdropReplica extends StatelessWidget {
  const HomeBackdropReplica(this.link, {super.key});

  final HomeBackdropLink link;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Stack(
      fit: StackFit.expand,
      children: [
        HomeBackdrop(clock: link.clock, intro: link.intro),
        Positioned.fromRect(
          rect: HomeBackdropLink.emblemRectOn(box.biggest, link),
          child: IgnorePointer(
            child: HomeEmblem(clock: link.clock, intro: link.intro),
          ),
        ),
      ],
    ),
  );
}
