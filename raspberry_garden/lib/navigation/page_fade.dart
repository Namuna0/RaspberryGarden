import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 画面を切り替えたときの演出。どの画面とも同じ背景の絵を新しい画面の上に重ね、透かして消していく。
/// 重ねているあいだも、下の画面はそのまま押せる。
class PageFade extends StatefulWidget {
  const PageFade({super.key, required this.page});

  /// 今の画面。変わるたびに演出を流す。
  final Object page;

  static const duration = Duration(milliseconds: 400);

  @override
  State<PageFade> createState() => _PageFadeState();
}

class _PageFadeState extends State<PageFade>
    with SingleTickerProviderStateMixin {
  /// 0 で背景の絵だけ、1 で消えている。
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: PageFade.duration,
    value: 1,
  );

  late final Animation<double> _opacity = ReverseAnimation(
    CurvedAnimation(parent: _fade, curve: Curves.easeOut),
  );

  @override
  void didUpdateWidget(covariant PageFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 端末で「動きを減らす」にしている人には流さない
    if (widget.page != oldWidget.page &&
        !MediaQuery.disableAnimationsOf(context)) {
      _fade.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _fade,
      // 消えたあとは何も描かない
      builder: (context, _) => _fade.isCompleted
          ? const SizedBox.shrink()
          : Image.asset(
              AppColors.wallpaper,
              fit: BoxFit.cover,
              opacity: _opacity,
              excludeFromSemantics: true,
            ),
    ),
  );
}
