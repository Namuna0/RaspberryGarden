import 'package:flutter/material.dart';

import '../navigation/app_shell.dart';
import '../services/title_music.dart';
import '../session/app_session.dart';
import '../transitions/white_fade.dart';
import '../widgets/beta_gate.dart';
import '../widgets/title/title_scene.dart';
import '../widgets/title/title_effects.dart';

/// 起動時のタイトル画面。曲を流し、タップすると白くフェードして本編へ進む。
/// ブラウザが、画面を触るまで音を止めているときは、はじめのタップで曲を流し、次のタップで進む。
class SplashPage extends StatefulWidget {
  const SplashPage({super.key, required this.session, this.music});

  final AppSession session;

  /// タイトルの曲を用意する（null なら流さない）。
  final TitleMusic Function()? music;

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  late final TitleMusic? _music = widget.music?.call();
  bool _tapped = false;
  Offset? _touch;

  @override
  void initState() {
    super.initState();
    _music?.start();
  }

  @override
  void dispose() {
    _music?.close();
    _fade.dispose();
    super.dispose();
  }

  Future<void> _goNext([Offset? origin]) async {
    if (_tapped) return;
    // 音を止められていたら、このタップは曲を流すのに使う
    if (_music?.startByTouch() ?? false) return;
    _tapped = true;
    _music?.fadeOut();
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
    final waiting = _music?.needsTouch;
    if (waiting == null) return _title(musicWaiting: false);
    return ValueListenableBuilder(
      valueListenable: waiting,
      builder: (_, value, _) => _title(musicWaiting: value),
    );
  }

  Widget _title({required bool musicWaiting}) {
    return Scaffold(
      body: Semantics(
        button: true,
        label: musicWaiting ? '音楽を流す' : 'ラズベリアを始める',
        onTap: _goNext,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) => _goNext(details.localPosition),
          child: Stack(
            fit: StackFit.expand,
            children: [
              musicWaiting
                  ? const TitleScene(prompt: '♪ TAP FOR MUSIC ♪')
                  : const TitleScene(),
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
