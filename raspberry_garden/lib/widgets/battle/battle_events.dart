import '../../models/battle_status.dart';

/// 出来事の見え方（成功は緑、失敗は赤、遭遇とドロップは金、それ以外は白）。
enum BattleTone { neutral, success, failure, alert }

/// 画面に一時的に出す出来事。actorId があれば、そのキャラクターの上に出す。無ければ戦場の上の知らせ。
class BattleCallout {
  const BattleCallout({
    required this.id,
    required this.text,
    required this.tone,
    this.actorId = '',
  });

  final int id;
  final String text;
  final BattleTone tone;
  final String actorId;
}

/// 戦況の出来事のうち、まだ見ていないものだけを取り出す。
/// 最初に読んだときは、今までの出来事は出さない（途中から開いても、昔の出来事を再生しない）。
/// Bot が再起動して番号が戻ったときは、そこから数え直す。
class BattleEventTracker {
  int? _seenSeq;
  int _id = 0;

  List<BattleCallout> update(BattleStatus status) {
    final latest = status.lastEventSeq;
    if (latest == null) return const [];

    final seen = _seenSeq;
    if (seen == null || latest < seen) {
      _seenSeq = latest;
      return const [];
    }

    final out = <BattleCallout>[];
    for (final e in status.events) {
      if (e.seq <= seen) continue;
      // フェーズの移行と行動順の知らせは、上の帯に出す（戦場の知らせには重ねない）。
      if (e.isPhaseNotice) continue;
      // スキルと接近は、その人の上に出す。遭遇・進行・ドロップは戦場の上の知らせ。
      final onActor =
          (e.kind == 'skill' || e.kind == 'approach') && e.actorId.isNotEmpty;
      out.add(
        BattleCallout(
          id: ++_id,
          text: e.text,
          tone: toneOf(e),
          actorId: onActor ? e.actorId : '',
        ),
      );
    }
    _seenSeq = latest;
    return out;
  }

  /// 出来事の見え方。
  static BattleTone toneOf(BattleEvent e) => switch (e.kind) {
    'skill' when e.ok == true => BattleTone.success,
    'skill' when e.ok == false => BattleTone.failure,
    'encounter' || 'drop' => BattleTone.alert,
    _ => BattleTone.neutral,
  };
}
