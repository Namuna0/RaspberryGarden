import 'package:flutter/material.dart';
import 'pill_input_bar.dart';

class ChatInputBar extends StatelessWidget {
  const ChatInputBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return PillInputBar(
      controller: controller,
      focusNode: focusNode,
      hintText: 'メッセージを入力',
      buttonIcon: Icons.send_rounded,
      onSubmit: onSend,
    );
  }
}
