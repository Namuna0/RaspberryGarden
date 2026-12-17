import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../models/pending_gain.dart';
import '../../theme/app_theme.dart';
import 'battle_controls.dart';

/// 戦闘が終わったときの窓（戦場の代わりに出す）。見出しと獲得した品、データベースに記録した内容、閉じるボタン。
/// 続きの探索があるときの次へ進む操作は、下の案内のボタンで出す。
class BattleResultCard extends StatelessWidget {
  const BattleResultCard({
    super.key,
    required this.result,
    this.pending = const [],
    this.onFile,
    this.onClose,
    this.onWipeRoll,
  });

  /// 戦闘の結果（見出しと獲得品）。まだ届いていないときは null。
  final BattleResult? result;

  /// 自分の記録待ちの入手（まだ所有品に記録していないもの）。
  final List<PendingGain> pending;

  /// 「入手を記録する」を押したとき（記録先のリストを選ぶ窓を開く）。null のときは押せない。
  final VoidCallback? onFile;

  /// 「閉じる」を押したとき。null のときは閉じるを出さない
  /// （下の案内に「探索を終了」などの閉じる操作があるときは、そちらを使う）。
  final VoidCallback? onClose;

  /// 味方が全滅したときの「全滅ロール」を押したとき。null のときは押せない（処理中など）。
  final VoidCallback? onWipeRoll;

  @override
  Widget build(BuildContext context) {
    final headline = result?.headline ?? '';
    final loot = result?.loot ?? const <BattleLoot>[];
    final records = result?.records ?? const <String>[];
    final close = onClose;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: descriptionCard(radius: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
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
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              height: 1.35,
            ),
          ),
          // 味方が全滅したら、全滅ロール（結果はパーティー全員に記録する）
          if (result?.wiped ?? false) ...[
            const SizedBox(height: 12),
            BattlePillButton(
              label: '全滅ロールを行う',
              style: 'primary',
              onTap: onWipeRoll,
            ),
          ],
          const SizedBox(height: 16),
          Text(
            '獲得した品',
            style: TextStyle(
              color: AppColors.inkSoft,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          if (loot.isEmpty)
            Text(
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
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          // 記録待ちの入手（冒険から始めた戦闘）は、記録先のリストを選んでもらってから記録する
          if (pending.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              '記録待ちの入手（まだ記録していません）',
              style: TextStyle(
                color: AppColors.inkSoft,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              [for (final g in pending) g.label].join('、'),
              style: TextStyle(color: AppColors.ink, fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 8),
            BattlePillButton(
              label: '入手を記録する（記録先を選ぶ）',
              style: 'primary',
              onTap: onFile,
            ),
          ],
          // 入手を記録したとき（冒険から始めた戦闘）は、実行した ?stg・?coin とその結果を出す
          if (records.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              '記録した内容',
              style: TextStyle(
                color: AppColors.inkSoft,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.cream.withValues(
                  alpha: AppColors.descriptionOpacity,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                records.join('\n\n'),
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
            ),
          ],
          if (close != null) ...[
            const SizedBox(height: 18),
            BattlePillButton(label: '閉じる', style: 'primary', onTap: close),
          ],
        ],
      ),
    );
  }
}
