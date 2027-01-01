import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../models/pending_gain.dart';
import '../../theme/app_theme.dart';
import 'battle_controls.dart';

/// 戦闘が終わったときに、戦場の上に出すリザルト。見出しと獲得した品、データベースに記録した内容。
/// 次へ進む・終了の操作は、画面の下の欄のボタンで出す（窓は開かない）。
class BattleResultCard extends StatelessWidget {
  const BattleResultCard({
    super.key,
    required this.result,
    this.pending = const [],
    this.notes = const [],
    this.onFile,
    this.onClose,
  });

  /// 戦闘の結果（見出しと獲得品）。まだ届いていないときは null。
  final BattleResult? result;

  /// 獲得した品ではない知らせ（ボス討伐など）。
  final List<String> notes;

  /// 自分の記録待ちの入手（まだ所有品に記録していないもの）。
  final List<PendingGain> pending;

  /// 「入手を記録する」を押したとき（記録先のリストを選ぶ窓を開く）。null のときは押せない。
  final VoidCallback? onFile;

  /// 「閉じる」を押したとき。null のときは閉じるを出さない
  /// （下の案内に「閉じる」の操作があるときは、そちらを使う）。
  final VoidCallback? onClose;

  /// 記録待ちの入手が、この戦闘で獲得した品とちょうど同じか。
  bool get _sameAsLoot {
    final loot = {
      for (final l in result?.loot ?? const <BattleLoot>[]) l.name: l.count,
    };
    return loot.length == pending.length &&
        pending.every((g) => loot[g.item] == g.count);
  }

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
            'リザルトフェーズ',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'KaiseiDecol',
              fontFamilyFallback: const [AppTheme.fontFamily],
              color: AppColors.raspberry,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            [
              headline.isEmpty ? '戦闘が終わりました。' : headline,
              ...notes,
            ].join('\n'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 15,
              fontWeight: FontWeight.bold,
              height: 1.35,
            ),
          ),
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
          // 記録待ちの入手（冒険から始めた戦闘）は、記録先のリストを選んでもらってから記録する。
          // 獲得した品と同じなら、並べて繰り返さない（前の戦闘の分も残っていれば、全部を出す）
          if (pending.isNotEmpty) ...[
            if (!_sameAsLoot) ...[
              const SizedBox(height: 14),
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
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ],
            const SizedBox(height: 12),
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
