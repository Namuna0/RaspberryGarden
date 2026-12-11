import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import 'battle_controls.dart';

/// 戦闘が終わったときの窓（戦場の代わりに出す）。見出しと獲得した品、閉じるボタン。
/// 続きの探索があるときの次へ進む操作は、下の案内のボタンで出す。
class BattleResultCard extends StatelessWidget {
  const BattleResultCard({super.key, required this.result, this.onClose});

  /// 戦闘の結果（見出しと獲得品）。まだ届いていないときは null。
  final BattleResult? result;

  /// 「閉じる」を押したとき。null のときは閉じるを出さない
  /// （下の案内に「探索を終了」などの閉じる操作があるときは、そちらを使う）。
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final headline = result?.headline ?? '';
    final loot = result?.loot ?? const <BattleLoot>[];
    final close = onClose;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: glassCard(radius: 24, opacity: 0.94),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '戦闘の結果',
            style: TextStyle(
              color: AppColors.raspberry,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            headline.isEmpty ? '戦闘が終わりました。' : headline,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            '獲得した品',
            style: TextStyle(
              color: AppColors.inkSoft,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          if (loot.isEmpty)
            const Text(
              '獲得した品はありません。',
              style: TextStyle(color: AppColors.inkSoft, fontSize: 13),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final item in loot)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.blush),
                    ),
                    child: Text(
                      '《${item.name}》×${item.count}',
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          if (close != null) ...[
            const SizedBox(height: 18),
            BattlePillButton(label: '閉じる', style: 'primary', onTap: close),
          ],
        ],
      ),
    );
  }
}
