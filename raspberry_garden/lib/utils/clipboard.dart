import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 文章をクリップボードに入れ、「コピーしました」と短く知らせる。
Future<void> copyToClipboard(BuildContext context, String text) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('コピーしました'),
      duration: Duration(seconds: 1),
    ),
  );
}
