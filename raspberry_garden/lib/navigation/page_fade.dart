import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_theme.dart';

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

  /// 読み込みを待つ印（くるくる）を出すか。
  bool get waiting => _waiting;
  bool _waiting = false;
  set waiting(bool value) {
    if (value == _waiting) return;
    _waiting = value;
    notifyListeners();
  }

  /// 今の濃さから重ねていく。
  void cover() => _run(true);

  /// 今の濃さから透かしていく。
  void uncover() => _run(false);

  /// 演出をやめて、すぐに消す。
  void clear() {
    _ticker.stop();
    _covering = false;
    _waiting = false;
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

/// ページからページへ切り替えるときの演出。どのページとも同じ背景の絵を、前のページの上に少しずつ重ね、
/// 絵だけになったところでページを替える。新しいページの読み込みが終わったら、透かして消していく。
class PageFade extends StatelessWidget {
  const PageFade({super.key, required this.veil});

  final PageVeil veil;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: veil,
    builder: (context, _) => veil.value <= 0
        ? const SizedBox.shrink()
        // 透かしていくあいだは、下のページを押せる
        : IgnorePointer(
            ignoring: !veil.covering,
            child: AbsorbPointer(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    AppColors.wallpaper,
                    fit: BoxFit.cover,
                    opacity: veil.opacity,
                    excludeFromSemantics: true,
                  ),
                  // すぐに読み終わるときは、ほとんど見えない
                  Center(
                    child: AnimatedOpacity(
                      opacity: veil.waiting ? 1 : 0,
                      duration: Duration(
                        milliseconds: veil.waiting ? 800 : 200,
                      ),
                      curve: veil.waiting ? Curves.easeInCubic : Curves.linear,
                      child: CircularProgressIndicator(
                        color: AppColors.raspberry,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
  );
}
