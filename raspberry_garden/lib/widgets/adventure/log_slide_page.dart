import 'package:flutter/material.dart';

import '../garden_page.dart';

/// 下半分にログが滑り出る画面の枠（冒険・農地の画面）。
/// ログは左から滑り出て（メニューと同じ動き）、本文は上半分に縮む。
/// ログの欄に文字を入れている間（画面のキーボードが出ている間）は、ログを本文の所まで広げる。
/// 左端を右へなぞると開き、ログを左へなぞると閉じる。
class LogSlidePage extends StatefulWidget {
  const LogSlidePage({
    super.key,
    required this.name,
    required this.logMode,
    required this.onLogMode,
    required this.header,
    required this.body,
    required this.log,
    this.footer = const [],
  });

  /// 画面の名前（本文とログの部品の key に使う）。
  final String name;

  /// ログを出しているか。
  final bool logMode;
  final ValueChanged<bool> onLogMode;
  final Widget header;
  final Widget body;

  /// ログの部品。null の間は、ログを出せない。
  final Widget? log;
  final List<Widget> footer;

  @override
  State<LogSlidePage> createState() => _LogSlidePageState();
}

class _LogSlidePageState extends State<LogSlidePage>
    with SingleTickerProviderStateMixin {
  /// 左端の、なぞるとログが出る幅。
  static const double _edgeWidth = 24;

  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
    value: widget.logMode ? 1 : 0,
  );

  /// ログの中の欄に、入力が当たっているか。
  final _logFocus = FocusNode(canRequestFocus: false, skipTraversal: true);

  /// 左端をなぞって、もう開いたか（1回のなぞりで1回だけ）。
  bool _edgeSwiped = false;

  @override
  void initState() {
    super.initState();
    _logFocus.addListener(_onLogFocus);
  }

  void _onLogFocus() => setState(() {});

  @override
  void didUpdateWidget(covariant LogSlidePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.logMode != oldWidget.logMode) {
      widget.logMode ? _slide.forward() : _slide.reverse();
    }
  }

  @override
  void dispose() {
    _logFocus.dispose();
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final log = widget.log;
    // キーボードの高さは、ここ（枠の外）で読む。本文の中には、枠が避けたあとの高さしか届かない。
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final typing =
        widget.logMode && log != null && _logFocus.hasFocus && keyboard > 0;
    // 残りの高さが少ない画面（小さな電話・横向き）では、下のボタンもしまって、すぐにいっぱいまで広げる
    final tight = typing && MediaQuery.sizeOf(context).height - keyboard < 420;
    return Stack(
      children: [
        GardenPage(
          header: widget.header,
          // 本文とログは、どちらも置いたままにして、読んでいた位置や入力が残るようにする
          body: LayoutBuilder(
            builder: (context, box) => TweenAnimationBuilder<double>(
              // ログの高さの割合。ふだんは下半分で、文字を入れている間はいっぱい
              tween: Tween(end: typing ? 1 : 0.5),
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              builder: (context, share, _) => AnimatedBuilder(
                animation: _slide,
                builder: (context, _) {
                  final slide = Curves.easeOutCubic.transform(_slide.value);
                  final logHeight = box.maxHeight * (tight ? 1 : share);
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        key: ValueKey('${widget.name}-body'),
                        top: 0,
                        left: 0,
                        right: 0,
                        bottom: log != null ? logHeight * slide : 0,
                        child: widget.body,
                      ),
                      if (log != null)
                        Positioned(
                          key: ValueKey('${widget.name}-log'),
                          bottom: 0,
                          left: -box.maxWidth * (1 - slide),
                          width: box.maxWidth,
                          height: logHeight,
                          child: Offstage(
                            offstage: _slide.value == 0,
                            child: GestureDetector(
                              // ログを左へなぞると、メニューと同じように滑って閉じる
                              onHorizontalDragUpdate: (d) {
                                if (d.delta.dx < -2) widget.onLogMode(false);
                              },
                              child: Padding(
                                padding: const EdgeInsets.only(top: 8),
                                // 隠れている間は、読み込みの印などを動かさない
                                child: TickerMode(
                                  enabled: _slide.value > 0,
                                  child: Focus(
                                    focusNode: _logFocus,
                                    includeSemantics: false,
                                    child: log,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
          footer: tight ? const [] : widget.footer,
        ),
        // メニュー（右端）と反対の左端を右へなぞると、ログの画面が左から滑り出る
        Positioned(
          top: 0,
          bottom: 0,
          left: 0,
          width: _edgeWidth,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart: (_) => _edgeSwiped = false,
            onHorizontalDragUpdate: (d) {
              if (_edgeSwiped || d.delta.dx <= 2) return;
              _edgeSwiped = true;
              widget.onLogMode(true);
            },
          ),
        ),
      ],
    );
  }
}
