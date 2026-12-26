import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 分類の見出し。押すと中身を開く・閉じる。
class SectionBar extends StatelessWidget {
  const SectionBar({
    super.key,
    required this.name,
    required this.count,
    required this.open,
    required this.onTap,
    this.mark,
  });

  final String name;

  /// 右に出す数（「3/12」など）。
  final String count;
  final bool open;
  final VoidCallback onTap;

  /// 名前の下に出す一言。
  final String? mark;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    expanded: open,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
        decoration: descriptionCard(radius: 18),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '❖ $name',
                    style: TextStyle(
                      color: AppColors.raspberry,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (mark case final mark?)
                    Text(
                      mark,
                      style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
                    ),
                ],
              ),
            ),
            Text(
              count,
              style: TextStyle(color: AppColors.inkSoft, fontSize: 13),
            ),
            Icon(
              open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
              color: AppColors.inkSoft,
            ),
          ],
        ),
      ),
    ),
  );
}
