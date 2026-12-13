import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'garden_ornament.dart';

/// 各ページで同じ位置に題名とメニューを置く。長い部屋名は飾りより優先する。
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.icon, this.onMenu});

  final String title;
  final IconData? icon;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) {
    final compact =
        MediaQuery.sizeOf(context).width < 355 || MediaQuery.textScalerOf(context).scale(17) > 20;
    return Container(
      decoration: glassCard(radius: 25, opacity: .96),
      padding: const EdgeInsets.all(3),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.only(left: 6),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.petal),
          borderRadius: BorderRadius.circular(21),
        ),
        child: Row(
          children: [
            DecoratedBox(
              decoration: const BoxDecoration(color: AppColors.petal, shape: BoxShape.circle),
              child: Padding(
                padding: const EdgeInsets.all(9),
                child: Icon(
                  icon ?? Icons.local_florist_rounded,
                  size: 18,
                  color: AppColors.raspberry,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.raspberry,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .6,
                  ),
                ),
              ),
            ),
            if (!compact && title.length <= 10)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: GardenSprig(width: 59),
              ),
            if (onMenu != null) ...[
              const SizedBox(height: 20, child: VerticalDivider(width: 1, color: AppColors.thread)),
              IconButton(
                tooltip: 'メニュー',
                onPressed: onMenu,
                icon: const Icon(Icons.menu_rounded, color: AppColors.raspberry),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
