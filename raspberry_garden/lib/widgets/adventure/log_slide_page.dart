import 'package:flutter/material.dart';

import '../garden_page.dart';

/// 下半分にログが滑り出る画面の枠（冒険・農地の画面）。
/// ログは左から滑り出て（メニューと同じ動き）、本文は上半分に縮む。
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

  /// 左端をなぞって、もう開いたか（1回のなぞりで1回だけ）。
  bool _edgeSwiped = false;

  @override
  void didUpdateWidget(covariant LogSlidePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.logMode != oldWidget.logMode) {
      widget.logMode ? _slide.forward() : _slide.reverse();
    }
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final log = widget.log;
    final logMode = widget.logMode && log != null;
    return Stack(
      children: [
        GardenPage(
          header: widget.header,
          // ログは置いたままにして、閉じても入力や読んでいた位置が残るようにする。
          // 文字を打っている間（キーボードが出ている間）は、ログだけにして入力欄を広く使う。
          body: LayoutBuilder(
            builder: (context, box) {
              final typing =
                  logMode && MediaQuery.viewInsetsOf(context).bottom > 0;
              final logHeight = typing ? box.maxHeight : box.maxHeight / 2;
              return AnimatedBuilder(
                animation: _slide,
                builder: (context, _) {
                  final slide = Curves.easeOutCubic.transform(_slide.value);
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if (!typing)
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
                                  child: log,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          ),
          footer: widget.footer,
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
