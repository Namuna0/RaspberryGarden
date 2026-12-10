import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 画面上部の見出し（丸いカードにタイトル、右にメニューボタン）。
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.icon, this.onMenu});

  final String title;
  final IconData? icon;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.only(left: 16, right: 4),
      decoration: glassCard(radius: 24),
      child: Row(
        children: [
          Icon(icon ?? Icons.local_florist_rounded, size: 20, color: AppColors.raspberry),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ),
          if (onMenu != null)
            IconButton(
              tooltip: 'メニュー',
              onPressed: onMenu,
              icon: const Icon(Icons.menu_rounded, color: AppColors.raspberry),
            ),
        ],
      ),
    );
  }
}
