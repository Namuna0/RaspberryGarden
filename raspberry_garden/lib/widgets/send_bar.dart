import 'package:flutter/material.dart';

import 'pill_input_bar.dart';

/// 発言やコマンドを送る欄（チャット・冒険と農地のログ・戦闘ログで共通）。
/// 送ってもキーボードを閉じず、返事を待たずに次の文章を打てる。
/// 打った文章は、送ると同時に欄から消し、送れなかったら欄に戻す。
class SendBar extends StatefulWidget {
  const SendBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hintText,
    required this.buttonIcon,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final IconData buttonIcon;

  /// 送る。送れたら true（送れなかった理由は、呼んだ側で出す）。
  final Future<bool> Function(String text) onSend;

  @override
  State<SendBar> createState() => _SendBarState();
}

class _SendBarState extends State<SendBar> {
  Future<void> _send() async {
    final field = widget.controller;
    final text = field.text.trim();
    // キーボードの「送信」を押すと、入力はいったん外れる。すぐ戻せば、キーボードは閉じない
    if (widget.focusNode.hasFocus || text.isNotEmpty) {
      widget.focusNode.requestFocus();
    }
    if (text.isEmpty) return;
    field.clear();
    final sent = await widget.onSend(text);
    // 待っている間に次の文章を打っていたら、そちらを残す
    if (sent || !mounted || field.text.isNotEmpty) return;
    field.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 送るボタンも欄の一部とみなす（ブラウザと PC では、欄の外を押すと入力が外れるため）
    return TextFieldTapRegion(
      child: PillInputBar(
        controller: widget.controller,
        focusNode: widget.focusNode,
        hintText: widget.hintText,
        buttonIcon: widget.buttonIcon,
        onSubmit: _send,
      ),
    );
  }
}
