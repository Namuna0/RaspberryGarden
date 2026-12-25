import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_theme.dart';
import '../widgets/home/home_backdrop.dart';
import '../widgets/home/home_parts.dart';

/// 絵を描く側へ濃さを伝える。いつも同じものを渡すので、値を変えるたびに絵が描き直される
/// （毎回作り直したものを渡すと、値が変わっても描き直されない）。
class _VeilOpacity extends Animation<double>
    with
        AnimationEagerListenerMixin,
        AnimationLocalListenersMixin,
        AnimationLocalStatusListenersMixin {
  @override
  double get value => _value;
  double _value = 0;
  set value(double value) {
    if (value == _value) return;
    _value = value;
    notifyListeners();
  }

  @override
  AnimationStatus get status => AnimationStatus.forward;
}

/// ページの上に重ねる背景の絵の、濃さと動き。
/// 端末が重くてコマが飛んでも、1コマで進める量に上限を付け、急に透けたり重なったりしないようにする。
class PageVeil extends ChangeNotifier {
  PageVeil(TickerProvider vsync, {required this.onCovered}) {
    _ticker = vsync.createTicker(_tick);
  }

  /// 背景の絵だけになったとき（ここでページを替える）。
  final VoidCallback onCovered;

  /// 重ねるのにかける時間（消すのも同じ）。
  static const duration = Duration(milliseconds: 500);

  /// 1コマで進める時間の上限（どんなに重くても、6コマ以上かけて変わる）。
  static const _maxStep = Duration(milliseconds: 80);

  late final Ticker _ticker;
  Duration _last = Duration.zero;

  /// 進み具合。0 で何も重ねず、1 で背景の絵だけになる。
  double get value => _value;
  double _value = 0;

  /// 絵の濃さ（進み具合を、始めと終わりでゆるやかにしたもの）。絵にそのまま渡す。
  Animation<double> get opacity => _opacity;
  final _opacity = _VeilOpacity();

  void _set(double value) {
    _value = value;
    _opacity.value = Curves.easeInOut.transform(value);
    _homeFront.value = _home ? 1 - _opacity.value : 1;
  }

  bool get covered => _value >= 1;

  /// 重ねていく途中か、重ね終えているか（false なら、消していく途中か、消えている）。
  bool get covering => _covering;
  bool _covering = false;

  /// 重ねる絵は、ホームの背景か（ホームとの行き来）。違えば、ページの背景の絵。
  /// 重ね始めるときに決め、消えるまで変えない（途中で絵が入れ替わらないように）。
  bool get home => _home;
  bool _home = false;

  /// ホームの札と入口の濃さ。ホームの背景を重ねるあいだ、ホームでは背景と魔法陣を残して、これだけを消していく。
  Animation<double> get homeFront => _homeFront;
  final _homeFront = _VeilOpacity().._value = 1;

  /// 今の濃さから重ねていく。[home] なら、ホームの背景を重ねる。
  void cover({bool home = false}) {
    if (_value <= 0) _home = home;
    _run(true);
  }

  /// 今の濃さから透かしていく。
  void uncover() => _run(false);

  /// 演出をやめて、すぐに消す。
  void clear() {
    _ticker.stop();
    _covering = false;
    _set(0);
    notifyListeners();
  }

  void _run(bool covering) {
    _covering = covering;
    if (!_ticker.isActive && _value != (covering ? 1 : 0)) {
      _last = Duration.zero;
      _ticker.start();
    }
    notifyListeners();
  }

  void _tick(Duration elapsed) {
    final step = math.min(
      (elapsed - _last).inMicroseconds,
      _maxStep.inMicroseconds,
    );
    _last = elapsed;
    final move = step / duration.inMicroseconds;
    _set((_value + (_covering ? move : -move)).clamp(0.0, 1.0));
    final done = _value == (_covering ? 1 : 0);
    if (done) _ticker.stop();
    notifyListeners();
    if (done && _covering) onCovered();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _opacity.dispose();
    _homeFront.dispose();
    super.dispose();
  }
}

/// 今出ているページに、重ねる絵を渡す（AppShell が置く）。ページの枠が、中身の上・見出しの下に描く。
class PageVeilScope extends InheritedWidget {
  const PageVeilScope({
    super.key,
    required this.veil,
    required this.home,
    required super.child,
  });

  /// 今出ているページでなければ null（隠れているページでは、何も作らない）。
  final PageVeil? veil;

  /// ホームの背景を同じ見た目で描くための手がかり。
  final HomeBackdropLink home;

  static PageVeilScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PageVeilScope>();

  @override
  bool updateShouldNotify(PageVeilScope oldWidget) =>
      veil != oldWidget.veil || home != oldWidget.home;
}

/// ページからページへ切り替えるときの演出。どのページとも同じ背景の絵を、前のページの中身の上に少しずつ重ね、
/// 絵だけになったところでページを替える。新しいページの読み込みが終わったら、透かして消していく。
/// 絵にはホームと同じ場所・同じ薄さの魔法陣を置く（読み込みを待つあいだの画面になる）。見出しのバーは隠さない。
/// ホームとの行き来（[PageVeil.home]）では、代わりにホームの背景（[homeArt]）を重ねる。
class PageFade extends StatelessWidget {
  const PageFade({super.key, required this.veil, this.homeArt});

  final PageVeil veil;

  /// ホームの背景を重ねるときに描くもの。null なら何も描かず、押せなくするだけ
  /// （ホームでは、もとの背景がそのまま見えているので、描かなくてよい）。
  final Widget? homeArt;

  /// 背景の絵にも円が描かれているとき、魔法陣の後ろに敷く白い光。魔法陣の大きさの円で、ふちはぼかす。
  static const glow = BoxDecoration(
    gradient: RadialGradient(
      colors: [Color(0xB3FFFFFF), Color(0xB3FFFFFF), Color(0x00FFFFFF)],
      stops: [0, .72, 1],
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: veil,
    builder: (context, _) {
      if (veil.value <= 0) return const SizedBox.shrink();
      final home = homeArt;
      // 透かしていくあいだは、下のページを押せる
      return IgnorePointer(
        ignoring: !veil.covering,
        child: AbsorbPointer(
          child: !veil.home
              ? _VeilArt(veil.opacity)
              : home == null
              ? const SizedBox.expand()
              // 背景・幕・魔法陣をひとまとめにして、同じ濃さで重ねる
              : FadeTransition(
                  opacity: veil.opacity,
                  child: RepaintBoundary(child: home),
                ),
        ),
      );
    },
  );
}

/// 重ねる絵の中身。背景の絵も魔法陣も、同じ濃さ（[opacity]）に合わせて一緒に現れ、一緒に消える。
class _VeilArt extends StatefulWidget {
  const _VeilArt(this.opacity);

  final Animation<double> opacity;

  @override
  State<_VeilArt> createState() => _VeilArtState();
}

class _VeilArtState extends State<_VeilArt>
    with SingleTickerProviderStateMixin {
  /// 魔法陣は、ホームと同じ速さで、ごくゆっくり回る（毎秒 0.02 ラジアン）。
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 314159),
  )..repeat();

  /// 魔法陣の濃さ（ホームと同じ薄さまで）。絵にいつも同じものを渡すので、変わるたびに描き直される。
  late Animation<double> _emblem = _emblemOf(widget.opacity);

  static Animation<double> _emblemOf(Animation<double> opacity) =>
      opacity.drive(Tween<double>(begin: 0, end: HomeIconRing.emblemOpacity));

  @override
  void didUpdateWidget(covariant _VeilArt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.opacity != oldWidget.opacity) {
      _emblem = _emblemOf(widget.opacity);
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final home = PageVeilScope.maybeOf(context)?.home;
    final emblem = Image.asset(
      HomeIconRing.emblem,
      fit: BoxFit.fill,
      opacity: _emblem,
      excludeFromSemantics: true,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          AppColors.wallpaper,
          fit: BoxFit.cover,
          opacity: widget.opacity,
          excludeFromSemantics: true,
        ),
        // 魔法陣：ホームの魔法陣と同じ場所に、同じ大きさで（画面からはみ出してよい）
        LayoutBuilder(
          builder: (context, box) => Stack(
            children: [
              Positioned.fromRect(
                rect: HomeBackdropLink.emblemRectOn(box.biggest, home),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // 後ろを少し白くして、背景の絵に描かれた円と見分けられるようにする
                    if (AppSkins.palette.wallpaperCircle)
                      FadeTransition(
                        opacity: widget.opacity,
                        child: const DecoratedBox(decoration: PageFade.glow),
                      ),
                    RotationTransition(
                      turns: _turn,
                      child: AppSkins.palette.monochrome
                          ? ColorFiltered(
                              colorFilter: HomeIconRing.sepia,
                              child: emblem,
                            )
                          : emblem,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
