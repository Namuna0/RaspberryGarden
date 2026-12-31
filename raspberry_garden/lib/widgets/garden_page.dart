import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../navigation/garden_passage.dart';
import '../navigation/page_fade.dart';
import '../theme/app_theme.dart';
import 'home/home_backdrop.dart';

/// 画面の共通の枠。背景の絵・見出し・本文・下の入力欄を縦に並べる。
/// 切り替えても白く光らせない（まぶしいため）。キーボードが出ても背景は動かさず、この並びだけを持ち上げる。
class GardenPage extends StatefulWidget {
  const GardenPage({
    super.key,
    required this.header,
    required this.body,
    this.headerGap = 8,
    this.footer = const [],
    this.backgroundTint,
  });

  /// 上の見出し（PageHeader など）。
  final Widget header;

  /// 見出しと本文のあいだの余白。
  final double headerGap;

  /// 残りの高さいっぱいに広がる本文。
  final Widget body;

  /// 本文の下に並べる部品（入力欄など）。
  final List<Widget> footer;

  /// 通常は本文のカードだけで透け具合を決める。背景に文字を直接載せる場合のみ指定。
  final Color? backgroundTint;

  @override
  State<GardenPage> createState() => _GardenPageState();
}

class _GardenPageState extends State<GardenPage> {
  @override
  Widget build(BuildContext context) {
    final background = Image.asset(
      AppColors.wallpaper,
      fit: BoxFit.cover,
      color: widget.backgroundTint,
      colorBlendMode: BlendMode.srcOver,
      excludeFromSemantics: true,
    );

    // ページを切り替えるときに重ねる絵（今出ているページにだけ渡される）
    final scope = PageVeilScope.maybeOf(context);
    final veil = scope?.veil;
    // 同じ画面の中で町と戦闘を入れ替えるときの演出
    final passage = GardenPassageScope.maybeOf(context);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: widget.body),
        ...widget.footer,
      ],
    );
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          background,
          Builder(
            builder: (context) {
              final media = MediaQuery.of(context);
              // ページの余白に、端末の切り欠きの分と、キーボードの分を足す
              final padding =
                  _margin +
                  media.padding +
                  EdgeInsets.only(bottom: media.viewInsets.bottom);
              return MediaQuery(
                // ここで避けたので、中の部品には、余白もキーボードも無いものとして渡す
                data: media
                    .removeViewInsets(removeBottom: true)
                    .removePadding(
                      removeLeft: true,
                      removeTop: true,
                      removeRight: true,
                      removeBottom: true,
                    ),
                // 描く順は、中身 → 重ねる絵 → 見出し（切り替えのあいだも、見出しは隠れない）
                child: CustomMultiChildLayout(
                  delegate: _PageLayout(
                    padding: padding,
                    gap: widget.headerGap,
                  ),
                  children: [
                    LayoutId(
                      id: _Slot.body,
                      child: passage == null
                          ? body
                          : FadeTransition(
                              opacity: passage.content,
                              child: body,
                            ),
                    ),
                    if (veil != null)
                      LayoutId(
                        id: _Slot.veil,
                        // 濃さが変わるたびに、中身や見出しまで描き直さない
                        child: RepaintBoundary(
                          child: PageFade(
                            veil: veil,
                            homeArt: HomeBackdropReplica(scope!.home),
                          ),
                        ),
                      ),
                    if (passage != null)
                      LayoutId(
                        id: _Slot.passage,
                        child: RepaintBoundary(child: GardenPassageArt(passage)),
                      ),
                    LayoutId(id: _Slot.header, child: widget.header),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

enum _Slot { body, veil, passage, header }

/// ページの余白。
const _margin = EdgeInsets.fromLTRB(12, 8, 12, 10);

/// 見出しを上に置き、残りの高さを中身に渡す。重ねる絵は、余白も含めた画面いっぱいに置く。
class _PageLayout extends MultiChildLayoutDelegate {
  _PageLayout({required this.padding, required this.gap});

  final EdgeInsets padding;

  /// 見出しと中身のあいだ。
  final double gap;

  @override
  void performLayout(Size size) {
    final width = math.max(0.0, size.width - padding.horizontal);
    final height = math.max(0.0, size.height - padding.vertical);
    // 見出しの高さは中身しだい（横幅だけ決める）
    final header = layoutChild(
      _Slot.header,
      BoxConstraints.tightFor(width: width),
    );
    positionChild(_Slot.header, padding.topLeft);
    final top = header.height + gap;
    layoutChild(
      _Slot.body,
      BoxConstraints.tightFor(
        width: width,
        height: math.max(0.0, height - top),
      ),
    );
    positionChild(_Slot.body, padding.topLeft + Offset(0, top));
    for (final slot in [_Slot.veil, _Slot.passage]) {
      if (!hasChild(slot)) continue;
      layoutChild(slot, BoxConstraints.tight(size));
      positionChild(slot, Offset.zero);
    }
  }

  @override
  bool shouldRelayout(_PageLayout oldDelegate) =>
      padding != oldDelegate.padding || gap != oldDelegate.gap;
}
