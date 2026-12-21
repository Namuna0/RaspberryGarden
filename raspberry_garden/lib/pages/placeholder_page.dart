import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/garden_page.dart';
import '../widgets/page_header.dart';

/// 中身をこれから決める画面（仮）。見出しと「準備中」の案内だけを出す。
class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({
    super.key,
    required this.title,
    required this.icon,
    this.onOpenMenu,
  });

  final String title;
  final IconData icon;
  final VoidCallback? onOpenMenu;

  @override
  Widget build(BuildContext context) => GardenPage(
    header: PageHeader(title: title, icon: icon, onMenu: onOpenMenu),
    body: Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 26),
          decoration: descriptionCard(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 40, color: AppColors.raspberry),
              const SizedBox(height: 12),
              Text(
                '準備中',
                style: TextStyle(
                  color: AppColors.raspberry,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '$titleの画面は、これから用意します。',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.inkSoft, height: 1.6),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
