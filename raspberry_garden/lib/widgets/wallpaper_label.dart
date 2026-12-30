import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 背景の絵の上に直接置く、小さな文字やボタンの地の色。
/// 絵が濃い見た目（黒）でも読めるように、カードの外の文字には必ずこれを敷く。
Color get wallpaperPlate => AppSkins.palette.card.withValues(alpha: 0.8);

/// 背景の絵の上に置く短い文字（一覧の区切り・チャンネル名など）。文字の幅だけ、淡い札を敷く。
class WallpaperLabel extends StatelessWidget {
  const WallpaperLabel(this.text, {super.key, this.icon, this.style});

  final String text;
  final IconData? icon;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    heightFactor: 1,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: wallpaperPlate,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon case final icon?) ...[
            Icon(icon, size: 13, color: AppColors.raspberry),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style ?? TextStyle(color: AppColors.inkSoft, fontSize: 11),
            ),
          ),
        ],
      ),
    ),
  );
}
