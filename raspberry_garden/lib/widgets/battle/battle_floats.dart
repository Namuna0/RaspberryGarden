import '../../models/battle_status.dart';
import '../../utils/format.dart';

/// 戦場に出る数字（HP の増減）。
class BattleFloat {
  const BattleFloat({
    required this.id,
    required this.actorId,
    required this.text,
    required this.heal,
  });

  final int id;
  final String actorId;
  final String text;

  /// 回復（緑）か、ダメージ（赤）か。
  final bool heal;
}

/// 前回の HP と比べて、増減の数字を作る。戦闘が無いときは記録を消す。
class BattleFloatTracker {
  final Map<String, double> _lastHp = {};
  int _seq = 0;

  /// 覚えている HP を忘れる。次の読み直しでは数字を出さない（隠れていた間の変化をまとめて出さないため）。
  void reset() => _lastHp.clear();

  List<BattleFloat> update(BattleStatus status) {
    if (!status.inCombat || !status.started) {
      _lastHp.clear();
      return [];
    }

    final out = <BattleFloat>[];
    final next = <String, double>{};
    for (final actor in status.actors) {
      final hp = actor.hp;
      if (hp == null) continue;
      next[actor.id] = hp;

      final prev = _lastHp[actor.id];
      if (prev != null && prev != hp) {
        final diff = hp - prev;
        out.add(BattleFloat(
          id: ++_seq,
          actorId: actor.id,
          text: diff < 0 ? '-${formatNumber(-diff)}' : '+${formatNumber(diff)}',
          heal: diff > 0,
        ));
      }
    }

    _lastHp
      ..clear()
      ..addAll(next);
    return out;
  }
}
