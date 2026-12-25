import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// ページからページへ切り替えるときの演出。どのページとも同じ背景の絵を、前のページの上に少しずつ重ね、
/// 絵だけになったところ（[turn] が半分）でページを替え、透かして消していく。
class PageFade extends StatelessWidget {
  const PageFade({super.key, required this.turn});

  /// 0 と 1 で何も重ねず、0.5 で背景の絵だけになる。
  final Animation<double> turn;

  /// 重ね始めてから、消えるまで。
  static const duration = Duration(seconds: 2);

  static final _shape = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 0.0,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeInOut)),
      weight: 1,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 0.0,
      ).chain(CurveTween(curve: Curves.easeInOut)),
      weight: 1,
    ),
  ]);

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: turn,
    builder: (context, _) => turn.value <= 0 || turn.value >= 1
        ? const SizedBox.shrink()
        // 前のページのうちは押せない（消えていくページを操作しないように）。替わったら押せる
        : IgnorePointer(
            ignoring: turn.value >= .5,
            child: AbsorbPointer(
              child: Image.asset(
                AppColors.wallpaper,
                fit: BoxFit.cover,
                opacity: turn.drive(_shape),
                excludeFromSemantics: true,
              ),
            ),
          ),
  );
}
