import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../models/pending_gain.dart';
import '../../theme/app_theme.dart';
import 'battle_controls.dart';

/// 戦闘が終わったときに、戦場の上に出すリザルト。見出しと獲得した品、データベースに記録した内容。
/// 次へ進む・終了・全滅ロールなどの操作も、この中に出す（画面の下の欄は、スキルやアイテムの宣言だけに使う）。
class BattleResultCard extends StatelessWidget {
  const BattleResultCard({
    super.key,
    required this.result,
    this.pending = const [],
    this.notes = const [],
    this.filed = const [],
    this.fileLater = false,
    this.onFile,
    this.actions = const [],
  });

  /// 今この画面で、入手を記録した内容。
  final List<String> filed;

  /// 「あとで記録する」を選んだか（記録するボタンの代わりに、次の操作を出す）。
  final bool fileLater;

  /// 戦闘の結果（見出しと獲得品）。まだ届いていないときは null。
  final BattleResult? result;

  /// 獲得した品ではない知らせ（ボス討伐など）。
  final List<String> notes;

  /// 自分の記録待ちの入手（まだ所有品に記録していないもの）。
  final List<PendingGain> pending;

  /// 「入手を記録する」を押したとき（記録先のリストを選ぶ窓を開く）。null のときは押せない。
  final VoidCallback? onFile;

  /// 次の操作のボタン。記録待ちの入手があるあいだは、先に記録先を選んでもらうので出さない（一度に出すのは1つだけ）。
  final List<Widget> actions;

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
    final records = [...?result?.records, ...filed];
    final asks = pending.isNotEmpty && !fileLater;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: descriptionCard(radius: 24),
      child: BattlePinnedColumn(
        buttons: [
          if (asks)
            BattlePillButton(
              label: '入手を記録する（記録先を選ぶ）',
              style: 'primary',
              onTap: onFile,
            )
          else
            ...actions,
        ],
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
          if (pending.isNotEmpty && (fileLater || !_sameAsLoot))
            BattlePendingGains(pending: pending),
          // 入手を記録したとき（冒険から始めた戦闘）は、実行した ?stg・?coin とその結果を出す
          if (records.isNotEmpty) BattleRecordBox(records: records),
        ],
      ),
    );
  }
}

/// 囲みの中の並び。長いときは [children] だけがスクロールし、[buttons] はいつも下に見えている。
class BattlePinnedColumn extends StatelessWidget {
  const BattlePinnedColumn({
    super.key,
    required this.children,
    required this.buttons,
  });

  final List<Widget> children;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Flexible(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
      for (final (i, button) in buttons.indexed) ...[
        SizedBox(height: i == 0 ? 16 : 6),
        button,
      ],
    ],
  );
}

/// 小さな見出し。
Widget _label(String text) => Text(
  text,
  style: TextStyle(
    color: AppColors.inkSoft,
    fontSize: 12,
    fontWeight: FontWeight.bold,
  ),
);

/// まだ記録していない入手の一覧。
class BattlePendingGains extends StatelessWidget {
  const BattlePendingGains({super.key, required this.pending});

  final List<PendingGain> pending;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label('記録待ちの入手（まだ記録していません）'),
        const SizedBox(height: 6),
        Text(
          [for (final g in pending) g.label].join('、'),
          style: TextStyle(color: AppColors.ink, fontSize: 13, height: 1.5),
        ),
      ],
    ),
  );
}

/// データベースに記録した内容の囲み（戦闘・進行ロール・全滅ロールの結果の中に出す）。
class BattleRecordBox extends StatelessWidget {
  const BattleRecordBox({super.key, required this.records});

  final List<String> records;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label('記録した内容'),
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
            style: TextStyle(color: AppColors.ink, fontSize: 12.5, height: 1.5),
          ),
        ),
      ],
    ),
  );
}
