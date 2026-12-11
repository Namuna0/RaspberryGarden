import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../utils/clipboard.dart';
import 'data_text_view.dart';

/// データの文章を囲む窓。データ検索の結果と、戦闘のスキルの詳細で同じ見た目にする。
/// 長いときはスクロールし、長押しやボタンでコピーできる。maxHeight を入れると、その高さまでに抑える。
class DataCard extends StatelessWidget {
  const DataCard({super.key, required this.text, this.maxHeight});

  final String text;

  /// 高さの上限（無いときは中身の高さで出す）。
  final double? maxHeight;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      decoration: glassCard(opacity: 0.92),
      child: Stack(
        children: [
          // 文章が短いときはその高さに、長いときは上限の高さでスクロールする。
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
            child: GestureDetector(
              onLongPress: () => copyToClipboard(context, text),
              child: DataTextView(text: text),
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: IconButton(
              tooltip: 'コピー',
              icon: const Icon(Icons.content_copy_rounded, size: 18, color: AppColors.inkSoft),
              onPressed: () => copyToClipboard(context, text),
            ),
          ),
        ],
      ),
    );
    final limit = maxHeight;
    return limit == null
        ? card
        : ConstrainedBox(constraints: BoxConstraints(maxHeight: limit), child: card);
  }
}
