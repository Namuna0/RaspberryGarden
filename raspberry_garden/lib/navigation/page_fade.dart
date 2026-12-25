import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_skin.dart';
import '../theme/app_theme.dart';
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
  }

  bool get covered => _value >= 1;

  /// 重ねていく途中か、重ね終えているか（false なら、消していく途中か、消えている）。
  bool get covering => _covering;
  bool _covering = false;

  /// 今の濃さから重ねていく。
  void cover() => _run(true);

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
    super.dispose();
  }
}

/// 今出ているページに、重ねる絵を渡す（AppShell が置く）。ページの枠が、中身の上・見出しの下に描く。
class PageVeilScope extends InheritedWidget {
  const PageVeilScope({super.key, required this.veil, required super.child});

  /// 今出ているページでなければ null（隠れているページでは、何も作らない）。
  final PageVeil? veil;

  static PageVeil? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PageVeilScope>()?.veil;

  @override
  bool updateShouldNotify(PageVeilScope oldWidget) => veil != oldWidget.veil;
}

/// ページからページへ切り替えるときの演出。どのページとも同じ背景の絵を、前のページの中身の上に少しずつ重ね、
/// 絵だけになったところでページを替える。新しいページの読み込みが終わったら、透かして消していく。
/// 絵のまん中にはホームと同じ魔法陣を置く（読み込みを待つあいだの画面になる）。見出しのバーは隠さない。
class PageFade extends StatelessWidget {
  const PageFade({super.key, required this.veil});

  final PageVeil veil;

  /// 魔法陣の濃さ（ホームの薄い魔法陣より、はっきり見せる）。
  static const double emblemOpacity = .6;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: veil,
    builder: (context, _) => veil.value <= 0
        ? const SizedBox.shrink()
        // 透かしていくあいだは、下のページを押せる
        : IgnorePointer(
            ignoring: !veil.covering,
            child: AbsorbPointer(child: _VeilArt(veil.opacity)),
          ),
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

  /// 魔法陣の濃さ。絵にいつも同じものを渡すので、変わるたびに描き直される。
  late Animation<double> _emblem = _emblemOf(widget.opacity);

  static Animation<double> _emblemOf(Animation<double> opacity) =>
      opacity.drive(Tween<double>(begin: 0, end: PageFade.emblemOpacity));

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
        // 魔法陣：ホームと同じ大きさで、画面のまん中に（画面からはみ出してよい）
        LayoutBuilder(
          builder: (context, box) {
            final side =
                math.min(math.min(box.maxWidth, box.maxHeight), 520.0) *
                HomeIconRing.emblemScale;
            return Center(
              child: OverflowBox(
                minWidth: side,
                maxWidth: side,
                minHeight: side,
                maxHeight: side,
                child: RotationTransition(
                  turns: _turn,
                  child: AppSkins.palette.monochrome
                      ? ColorFiltered(
                          colorFilter: HomeIconRing.sepia,
                          child: emblem,
                        )
                      : emblem,
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
