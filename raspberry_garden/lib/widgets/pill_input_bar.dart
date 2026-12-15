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
    this.keyboardType,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final IconData buttonIcon;
  final VoidCallback onSubmit;
  final TextInputAction textInputAction;

  /// キーボードの種類（数値だけを入れる欄など）。無ければふつうの文字。
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: ListenableBuilder(
        listenable: focusNode,
        builder: (context, child) => AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.fromLTRB(16, 2, 2, 2),
          decoration: glassButton(radius: 28, opacity: .95).copyWith(
            border: Border.all(
              color: focusNode.hasFocus ? AppColors.raspberryLight : Colors.white,
            ),
          ),
          child: child,
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                focusNode: focusNode,
                controller: controller,
                textInputAction: textInputAction,
                keyboardType: keyboardType,
                style: TextStyle(color: AppColors.ink, fontSize: 15),
                decoration: InputDecoration(
                  hintText: hintText,
                  hintStyle: TextStyle(color: AppColors.inkSoft, fontSize: 14),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onSubmitted: (_) => onSubmit(),
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: textInputAction == TextInputAction.search ? '検索' : '送信',
              padding: const EdgeInsets.all(3),
              onPressed: onSubmit,
              icon: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppColors.gradient,
                ),
                child: SizedBox.square(
                  dimension: 42,
                  child: Icon(buttonIcon, color: AppColors.onAccent, size: 20),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
