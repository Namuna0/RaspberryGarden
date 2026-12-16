import 'package:flutter/material.dart';

import '../../api/adventure_api.dart';
import '../../api/api_client.dart';
import '../../models/battle_status.dart';
import '../../models/pending_gain.dart';
import 'local_prompt.dart';

/// 記録待ちの入手を記録した結果。
class GainFilingResult {
  const GainFilingResult({this.records = const [], this.left = const []});

  /// 記録した内容（実行した ?stg・?coin とその表示）と、記録できなかったものの理由。
  final List<String> records;

  /// まだ記録していないもの（窓を閉じた・記録できなかった）。
  final List<PendingGain> left;

  /// 窓に出す文章の行。何も無ければ空。
  List<String> get lines => [
    if (records.isNotEmpty) ...['✥記録した内容', ...records],
    if (left.isNotEmpty) ...[
      if (records.isNotEmpty) '',
      '✥記録待ち（まだ記録していません）',
      for (final g in left) g.label,
      '「入手を記録する」から、記録先を選んで記録できます。',
    ],
  ];
}

/// この端末で前に選んだ記録先（アイテム → リスト）。次に同じアイテムを得たとき、「前回と同じ」で選べる。
final Map<String, String> _chosenLists = {};

/// 入手したアイテムの記録先（所有品のリスト）を、操作の窓でプレイヤーに選んでもらう（バトル・冒険の画面）。
/// 選んだら、サーバーがチャットの ?stg リスト名 アイテム名 個数 と同じ処理で記録する。
mixin GainFiling<T extends StatefulWidget> on PromptSheetHost<T> {
  /// 記録先を選んでもらっているあいだ。
  bool filingGains = false;

  /// 選んだ記録先に記録する（サーバーへ送る）。
  Future<GainRecordOutcome> recordGain(String item, String list);

  /// [gains] を1つずつ、記録先を選んでもらって記録する。窓を閉じたら、残りは記録待ちのままにする。
  /// [reuse] なら、前に記録先を選んだアイテムは、聞かずに同じリストへ記録する（「続けて採取する」）。
  Future<GainFilingResult> fileGains(
    List<PendingGain> gains, {
    bool reuse = false,
  }) async {
    if (filingGains || gains.isEmpty) return GainFilingResult(left: gains);
    filingGains = true;
    final records = <String>[];
    // 記録できなかったものは、この回ではもう聞かない
    final skipped = <String>{};
    var queue = gains;
    try {
      while (mounted) {
        final gain = queue
            .where((g) => !skipped.contains(g.item) && g.lists.isNotEmpty)
            .firstOrNull;
        if (gain == null) break;
        final before = _chosenLists[gain.item];
        final last = before != null && gain.lists.contains(before)
            ? before
            : null;
        var list = reuse ? last : null;
        if (list == null) {
          final waiting = queue.length - 1;
          final local = LocalPrompt(
            text: [
              '入手：${gain.label}',
              if (waiting > 0) 'ほかに$waiting種類の入手があります。',
              '>> 記録先のリストを選択してください。',
            ].join('\n'),
            kind: 'gain',
            choices: [
              for (final l in gain.lists)
                AdventureNeedChoice(value: l, label: l),
            ],
            buttons: [
              if (last != null)
                BattlePromptButton(
                  label: '前回と同じ（$last）',
                  command: '?s ${gain.lists.indexOf(last) + 1}',
                  style: 'success',
                ),
              const BattlePromptButton(
                label: 'あとで記録する',
                command: '?n',
                style: 'secondary',
              ),
            ],
          );
          final reply = await askLocal(local);
          if (reply == null || !mounted) break;
          list = local.read(reply)?.values.firstOrNull;
          // 「あとで記録する」
          if (list == null) break;
          // 記録しているあいだは、押せるものを出さない
          askLocal(
            LocalPrompt(text: '${gain.label}を「$list」に記録しています…', kind: 'gain'),
          );
        }
        try {
          final outcome = await recordGain(gain.item, list);
          if (outcome.ok) {
            _chosenLists[gain.item] = list;
            records.add(outcome.record);
          } else {
            skipped.add(gain.item);
            records.add(
              '${gain.label}：${outcome.message.isEmpty ? '記録できませんでした。' : outcome.message}',
            );
          }
          queue = outcome.gains;
        } on ApiException catch (e) {
          records.add('${gain.label}：記録できませんでした（${e.message}）。記録待ちのままです。');
          break;
        }
      }
    } finally {
      filingGains = false;
    }
    return GainFilingResult(records: records, left: queue);
  }
}
