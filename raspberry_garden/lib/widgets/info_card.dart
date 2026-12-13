import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 白いカードに短い案内を載せる（戦闘の案内など）。
class InfoCard extends StatelessWidget {
  const InfoCard({
    super.key,
    required this.text,
    this.opacity = AppColors.descriptionOpacity,
  });

  final String text;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
      decoration: descriptionCard(opacity: opacity),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.inkSoft, fontSize: 13, height: 1.7),
      ),
    );
  }
}
