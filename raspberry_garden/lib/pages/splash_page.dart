import 'package:flutter/material.dart';

import '../navigation/app_shell.dart';
import '../session/app_session.dart';
import '../transitions/white_fade.dart';

/// 起動時のタイトル画面。タップすると白くフェードして本編へ進む。
class SplashPage extends StatefulWidget {
  const SplashPage({super.key, required this.session});

  final AppSession session;

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  bool _tapped = false;

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  Future<void> _goNext() async {
    if (_tapped) return;
    _tapped = true;

    await whiteFadeReplace(
      context: context,
      controller: _fade,
      nextPage: AppShell(session: widget.session),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _goNext,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset('assets/images/title.webp', fit: BoxFit.cover),
            WhiteFadeOverlay(animation: _fade, curve: Curves.easeIn),
          ],
        ),
      ),
    );
  }
}
