import 'package:flutter/material.dart';

import '../../api/adventure_api.dart';
import '../../theme/app_theme.dart';
import '../battle/battle_controls.dart';
import 'area_parts.dart';

/// 《戦闘不能》《発狂》で行動できないときの知らせ。全滅ロールを行えるなら、そのボタンを出す（[onWipe] が null なら押せない）。
/// 町エリアではロールを振らないので、「蘇生を受ける」にする。
class FallenCard extends StatelessWidget {
  const FallenCard({
    super.key,
    required this.fallen,
    required this.town,
    required this.onWipe,
  });

  final FallenState fallen;
  final bool town;
  final VoidCallback? onWipe;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          icon: Icons.heart_broken_rounded,
          title: '《${fallen.state}》',
          color: AppColors.danger,
        ),
        const SizedBox(height: 8),
        Text(
          fallen.text,
          style: TextStyle(fontSize: 13, height: 1.6, color: AppColors.ink),
        ),
        if (fallen.wipe) ...[
          const SizedBox(height: 12),
          BattlePillButton(
            label: town ? '蘇生を受ける' : '全滅ロールを行う',
            style: 'primary',
            onTap: onWipe,
          ),
        ],
      ],
    ),
  );
}
