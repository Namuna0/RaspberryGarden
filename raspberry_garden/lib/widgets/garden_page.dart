import 'package:flutter/material.dart';

import '../transitions/white_fade.dart';

/// 画面の共通の枠。背景の絵・見出し・本文・下の入力欄を縦に並べる。
/// 表示のときは白くフェードインし、キーボードが出ても背景は動かさず、この並びだけを持ち上げる。
class GardenPage extends StatefulWidget {
  const GardenPage({
    super.key,
    required this.header,
    required this.body,
    this.headerGap = 8,
    this.footer = const [],
    this.onBackgroundTap,
    this.backgroundTint = const Color(0x77FFFAFD),
  });

  /// 上の見出し（PageHeader など）。
  final Widget header;

  /// 見出しと本文のあいだの余白。
  final double headerGap;

  /// 残りの高さいっぱいに広がる本文。
  final Widget body;

  /// 本文の下に並べる部品（入力欄など）。
  final List<Widget> footer;

  /// 背景の絵に重ねる色。本文のカードだけで透け具合を決める画面では null。
  final Color? backgroundTint;

  /// 背景の絵をタップしたときの動き（無ければ何もしない）。
  final VoidCallback? onBackgroundTap;

  @override
  State<GardenPage> createState() => _GardenPageState();
}

class _GardenPageState extends State<GardenPage> with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: 1.0,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fade.reverse();
    });
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 中央の線画は名前や時刻と重なるので、絵の上にだけ白を薄く重ねる。
    final background = Image.asset(
      'assets/images/main.webp',
      fit: BoxFit.cover,
      color: widget.backgroundTint,
      colorBlendMode: BlendMode.srcOver,
      excludeFromSemantics: true,
    );
    final onTap = widget.onBackgroundTap;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          onTap == null
              ? background
              : GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: background,
                ),
          Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    widget.header,
                    SizedBox(height: widget.headerGap),
                    Expanded(child: widget.body),
                    ...widget.footer,
                  ],
                ),
              ),
            ),
          ),
          WhiteFadeOverlay(animation: _fade, curve: Curves.easeOut),
        ],
      ),
    );
  }
}
