import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/widgets/battle/battle_floats.dart';

BattleStatus _status({required bool inCombat, bool started = true, required double enemyHp, required double allyHp}) {
  return BattleStatus(
    inCombat: inCombat,
    started: started,
    actors: [
      BattleActor(
        id: 'e1',
        name: 'ゴブリン',
        team: '敵',
        isNpc: true,
        mine: false,
        state: '',
        act: 0,
        resources: [BattleResource(name: 'HP', value: enemyHp, max: 180)],
        buffs: const [],
      ),
      BattleActor(
        id: 'p1',
        name: 'ミルフィ',
        team: '味方',
        isNpc: false,
        mine: true,
        state: '',
        act: 0,
        resources: [BattleResource(name: 'HP', value: allyHp, max: 30)],
        buffs: const [],
      ),
    ],
  );
}

void main() {
  test('最初の読み込みでは数字は出ない', () {
    final tracker = BattleFloatTracker();

    expect(tracker.update(_status(inCombat: true, enemyHp: 180, allyHp: 30)), isEmpty);
  });

  test('HP が減った人はダメージ、増えた人は回復の数字になる', () {
    final tracker = BattleFloatTracker()
      ..update(_status(inCombat: true, enemyHp: 180, allyHp: 30));

    final floats = tracker.update(_status(inCombat: true, enemyHp: 132, allyHp: 30));

    expect(floats, hasLength(1));
    expect(floats.single.actorId, 'e1');
    expect(floats.single.text, '-48');
    expect(floats.single.heal, isFalse);
  });

  test('回復は + と緑（heal）になる。小数は1桁', () {
    final tracker = BattleFloatTracker()
      ..update(_status(inCombat: true, enemyHp: 180, allyHp: 22.5));

    final floats = tracker.update(_status(inCombat: true, enemyHp: 180, allyHp: 27));

    expect(floats.single.actorId, 'p1');
    expect(floats.single.text, '+4.5');
    expect(floats.single.heal, isTrue);
  });

  test('変化が無ければ数字は出ない', () {
    final tracker = BattleFloatTracker()
      ..update(_status(inCombat: true, enemyHp: 132, allyHp: 30));

    expect(tracker.update(_status(inCombat: true, enemyHp: 132, allyHp: 30)), isEmpty);
  });

  test('戦闘が終わると記録を消し、次の戦闘の最初は数字が出ない', () {
    final tracker = BattleFloatTracker()
      ..update(_status(inCombat: true, enemyHp: 180, allyHp: 30));
    expect(tracker.update(_status(inCombat: false, enemyHp: 0, allyHp: 0)), isEmpty);

    expect(tracker.update(_status(inCombat: true, enemyHp: 100, allyHp: 30)), isEmpty);
  });

  test('数字の番号は増えていく（同じ番号を二度使わない）', () {
    final tracker = BattleFloatTracker()
      ..update(_status(inCombat: true, enemyHp: 180, allyHp: 30));
    final first = tracker.update(_status(inCombat: true, enemyHp: 170, allyHp: 30)).single;
    final second = tracker.update(_status(inCombat: true, enemyHp: 160, allyHp: 30)).single;

    expect(second.id, greaterThan(first.id));
  });
}
