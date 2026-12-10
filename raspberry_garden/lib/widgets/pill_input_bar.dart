import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 丸い入力欄と、苺色の丸いボタン（チャットの送信・データの検索・バトルの指示で共通）。
class PillInputBar extends StatelessWidget {
  const PillInputBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hintText,
    required this.buttonIcon,
    required this.onSubmit,
    this.textInputAction = TextInputAction.send,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final IconData buttonIcon;
  final VoidCallback onSubmit;
  final TextInputAction textInputAction;

  @override
  Widget build(BuildContext context) {
    // 入力欄とボタンは Material の上に載る必要がある。背景は透けたままにする。
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
        decoration: glassCard(radius: 28, opacity: 0.95),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                focusNode: focusNode,
                controller: controller,
                textInputAction: textInputAction,
                style: const TextStyle(color: AppColors.ink, fontSize: 15),
                decoration: InputDecoration(
                  hintText: hintText,
                  hintStyle: const TextStyle(color: AppColors.inkSoft),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onSubmitted: (_) => onSubmit(),
              ),
            ),
            const SizedBox(width: 4),
            Material(
              color: Colors.transparent,
              child: Ink(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.gradient),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onSubmit,
                  child: Icon(buttonIcon, color: Colors.white, size: 22),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
