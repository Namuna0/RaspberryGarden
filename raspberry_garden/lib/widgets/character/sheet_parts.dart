import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../garden_popup.dart';

/// 操作の窓の外枠（白いガラスの窓、見出し、中身）。キーボードが出ても隠れないよう、下に余白を取る。
class SheetShell extends StatelessWidget {
  const SheetShell({
    super.key,
    required this.title,
    required this.child,
    this.onInfo,
  });

  final String title;
  final Widget child;

  /// 見出しの横に「詳細」のボタンを出し、押したときに呼ぶ。null のときは出さない。
  final VoidCallback? onInfo;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: GardenPopup(
        margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (onInfo != null)
                      IconButton(
                        tooltip: '詳細',
                        visualDensity: VisualDensity.compact,
                        onPressed: onInfo,
                        icon: Icon(
                          Icons.info_outline_rounded,
                          color: AppColors.raspberry,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

TextStyle get sheetHint =>
    TextStyle(color: AppColors.inkSoft, fontSize: 12.5, height: 1.5);

InputDecoration sheetField(String hint) => InputDecoration(
  hintText: hint,
  isDense: true,
  filled: true,
  fillColor: AppColors.cream,
  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: AppColors.blush, width: 1.5),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: AppColors.blush, width: 1.5),
  ),
);

/// 操作の結果を窓で知らせる（データベースを変える操作は、できたときも、できなかったときも必ず見せる）。
/// [message] はできなかった理由、[record] は実行したコマンドとその表示。
Future<void> showRunResult(
  BuildContext context, {
  required String title,
  required bool ok,
  String message = '',
  String record = '',
}) => showDialog<void>(
  context: context,
  builder: (dialogContext) => AlertDialog(
    title: Text(ok ? '$title：できました' : '$title：できませんでした'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (message.isNotEmpty)
            Text(
              message,
              style: TextStyle(
                color: ok ? AppColors.ink : AppColors.danger,
                fontWeight: FontWeight.bold,
              ),
            ),
          if (message.isNotEmpty && record.isNotEmpty)
            const SizedBox(height: 10),
          if (record.isNotEmpty)
            Text(
              record,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          if (message.isEmpty && record.isEmpty)
            Text(ok ? '記録しました。' : '理由が分かりませんでした。'),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(dialogContext).pop(),
        child: const Text('閉じる'),
      ),
    ],
  ),
);

/// 元に戻せない操作の確認。押したら true。
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
  Color? color,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: Text(body)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('やめる'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: color ?? AppColors.raspberry,
          ),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok == true;
}
