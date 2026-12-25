import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// ページからページへ切り替えるときの演出。どのページとも同じ背景の絵を、前のページの上に少しずつ重ね、
/// 絵だけになったところでページを替える。新しいページの読み込みが終わったら、透かして消していく。
class PageFade extends StatelessWidget {
  const PageFade({super.key, required this.veil, required this.waiting});

  /// 重ねる絵の濃さ。0 で何も重ねず、1 で背景の絵だけになる。
  final Animation<double> veil;

  /// 新しいページの読み込みを待っているか（待っているあいだは、くるくるを出す）。
  final bool waiting;

  /// 重ねるのにかける時間（消すのも同じ）。
  static const duration = Duration(milliseconds: 500);

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: veil,
    builder: (context, _) => veil.isDismissed
        ? const SizedBox.shrink()
        // 透かしていくあいだは、下のページを押せる
        : IgnorePointer(
            ignoring: veil.status == AnimationStatus.reverse,
            child: AbsorbPointer(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    AppColors.wallpaper,
                    fit: BoxFit.cover,
                    opacity: veil.drive(CurveTween(curve: Curves.easeInOut)),
                    excludeFromSemantics: true,
                  ),
                  // すぐに読み終わるときは、ほとんど見えない
                  Center(
                    child: AnimatedOpacity(
                      opacity: waiting ? 1 : 0,
                      duration: Duration(milliseconds: waiting ? 800 : 200),
                      curve: waiting ? Curves.easeInCubic : Curves.linear,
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
