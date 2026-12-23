import 'package:flutter/material.dart';

import '../navigation/app_shell.dart';
import '../session/app_session.dart';
import '../transitions/white_fade.dart';
import '../widgets/beta_gate.dart';
import '../widgets/title/title_scene.dart';
import '../widgets/title/title_effects.dart';

/// 起動時のタイトル画面。タップすると白くフェードして本編へ進む。
class SplashPage extends StatefulWidget {
  const SplashPage({super.key, required this.session});

  final AppSession session;

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  bool _tapped = false;
  Offset? _touch;

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  Future<void> _goNext([Offset? origin]) async {
    if (_tapped) return;
    _tapped = true;
    if (origin != null && !MediaQuery.disableAnimationsOf(context)) {
      setState(() => _touch = origin);
    }

    await whiteFadeReplace(
      context: context,
      controller: _fade,
      // β版のあいだだけ、合言葉を聞く（外し方は BetaGate の説明にある）
      nextPage: BetaGate(child: AppShell(session: widget.session, intro: true)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Semantics(
        button: true,
        label: 'ラズベリアを始める',
        onTap: _goNext,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) => _goNext(details.localPosition),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const TitleScene(),
              if (_touch case final point?)
                CustomPaint(painter: StartLight(_fade, point)),
              WhiteFadeOverlay(animation: _fade, curve: Curves.easeInCubic),
            ],
          ),
        ),
      ),
    );
  }
}
