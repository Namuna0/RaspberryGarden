import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// キーボードが出ても中身を縮めない土台。背景は画面の下まで描いたままにして、欄のある並びは中身の側（GardenPage・ホーム）で持ち上げる。
/// 土台ごと縮めると、キーボードの後ろに何も描かれない所ができ、キーボードだけが先に消えたときに、アプリではそこが黒く見える。
class KeyboardScaffold extends StatelessWidget {
  const KeyboardScaffold({super.key, required this.body});

  final Widget body;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Scaffold(
      resizeToAvoidBottomInset: false,
      extendBody: true,
      // 下に出るお知らせの帯だけは、キーボードの上に出す
      bottomNavigationBar: SizedBox(height: media.viewInsets.bottom),
      // 帯を持ち上げる分は、中身の余白には数えない
      body: MediaQuery(data: media, child: body),
    );
  }
}

/// Android のアプリでは、キーボードを出したまま離れる（ホーム画面へ戻る・画面を消すなど）と、戻ったときにキーボードは消えているのに、
/// その高さだけが残ることがある（もう一度キーボードを出して閉じるまで、画面の下が空いたままになる）。
/// 離れるときに入力を終わらせ、戻ってから次に文字を入れ始めるまでは、キーボードは出ていないものとして扱う。
class LeftoverKeyboard extends StatefulWidget {
  const LeftoverKeyboard({super.key, required this.child});

  final Widget child;

  @override
  State<LeftoverKeyboard> createState() => _LeftoverKeyboardState();
}

class _LeftoverKeyboardState extends State<LeftoverKeyboard> {
  late final AppLifecycleListener _lifecycle;

  /// 離れてから、まだ文字を入れ始めていないか（キーボードの高さを無いものとして扱う）。
  bool _ignore = false;

  /// 文字を入れる欄に入力が当たっているか（選んでコピーするだけの欄は、キーボードが出ないので数えない）。
  static bool get _typing {
    final field = FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<EditableText>();
    return field != null && !field.readOnly;
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: _onLeave);
    FocusManager.instance.addListener(_onFocus);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocus);
    _lifecycle.dispose();
    super.dispose();
  }

  void _onLeave() {
    // ブラウザとほかの端末では、高さは残らない（PC で最小化しただけで入力が外れないようにもする）
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    if (_typing) FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _ignore = true);
  }

  void _onFocus() {
    if (_ignore && _typing) setState(() => _ignore = false);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: _ignore
          ? media.copyWith(
              viewInsets: media.viewInsets.copyWith(bottom: 0),
              padding: media.padding.copyWith(bottom: media.viewPadding.bottom),
            )
          : media,
      child: widget.child,
    );
  }
}
