import 'package:flutter/material.dart';

/// 白いフェード。animation が 0 のとき透明、1 のとき真っ白になる。
class WhiteFadeOverlay extends StatelessWidget {
  const WhiteFadeOverlay({
    super.key,
    required this.animation,
    this.curve = Curves.easeInOut,
  });

  final Animation<double> animation;
  final Curve curve;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: animation,
        builder: (_, _) => ColoredBox(
          color: Colors.white.withValues(alpha: curve.transform(animation.value)),
        ),
      ),
    );
  }
}

/// 白くフェードアウトしてから、次の画面に置き換える。
Future<void> whiteFadeReplace({
  required BuildContext context,
  required AnimationController controller,
  required Widget nextPage,
}) async {
  await controller.forward();
  if (!context.mounted) return;

  Navigator.of(context).pushReplacement(
    PageRouteBuilder(
      transitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => nextPage,
    ),
  );
}
