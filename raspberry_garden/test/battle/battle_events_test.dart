import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/widgets/battle/battle_cue.dart';
import 'package:raspberry_garden/widgets/battle/battle_cut_in.dart';
import 'package:raspberry_garden/widgets/battle/battle_events.dart';

BattleStatus _status({
  int? seq,
  List<Map<String, dynamic>> events = const [],
}) => BattleStatus.fromJson({
  'inCombat': true,
  'started': true,
  'lastEventSeq': seq,
  'events': events,
});

Map<String, dynamic> _event(
  int seq,
  String kind, {
  String actorId = '',
  bool? ok,
  String text = '',
}) => {
  'seq': seq,
  'kind': kind,
  'actorId': actorId,
  'actor': actorId,
  'skill': '',
  'ok': ok,
  'text': text,
};

void main() {
  test('同時に届いた複数の行動は、スキルごとに行動の番号を分け、ロールとダメージを持つ', () {
    final tracker = BattleEventTracker()..update(_status(seq: 1));
    final out = tracker.update(
      _status(
        seq: 5,
        events: [
          {..._event(2, 'skill', actorId: 'e', ok: true, text: '《噛みつき》'), 'roll': 57, 'target': 30},
          {..._event(3, 'hit', actorId: 'a', text: '物理'), 'amount': 30},
          {..._event(4, 'skill', actorId: 'e', ok: false, text: '《体当たり》'), 'roll': 12, 'target': 30},
          {..._event(5, 'hit', actorId: 'a', text: '物理'), 'amount': 5},
        ],
      ),
    );
    expect(out.map((c) => c.step), [0, 0, 1, 1]);
    expect((out[0].roll, out[0].rollTarget), (57, 30));
    expect(out[1].amount, 30);
    expect(out[3].amount, 5);
  });

  test('発動ロールの後に届いた同じ人のスキルの解決は、同じ行動として扱う', () {
    final tracker = BattleEventTracker()..update(_status(seq: 1));
    final out = tracker.update(
      _status(
        seq: 6,
        events: [
          {..._event(2, 'roll', actorId: 'e', ok: true, text: '《噛みつき》'), 'roll': 49, 'target': 30},
          {..._event(3, 'skill', actorId: 'e', ok: true, text: '《噛みつき》成功')},
          {..._event(4, 'hit', actorId: 'a', text: '物理'), 'amount': 20},
          {..._event(5, 'roll', actorId: 'e', ok: false, text: '《体当たり》'), 'roll': 10, 'target': 30},
          {..._event(6, 'skill', actorId: 'e', ok: false, text: '《体当たり》失敗')},
        ],
      ),
    );
    expect(out.map((c) => c.step), [0, 0, 0, 1, 1]);
    expect(out.first.actorId, 'e');
    expect((out.first.roll, out.first.rollTarget), (49, 30));
    expect(out.first.tone, BattleTone.success);
  });

  group('出来事の振り分け', () {
    test('最初に読んだときは、今までの出来事を出さない（途中から開いても再生しない）', () {
      final tracker = BattleEventTracker();
      final out = tracker.update(
        _status(
          seq: 5,
          events: [_event(3, 'skill', actorId: 'a', ok: true, text: '《ヒール》成功')],
        ),
      );
      expect(out, isEmpty);
    });

    test('新しい出来事だけを、キャラクターの上の印と戦場の上の知らせに分けて出す', () {
      final tracker = BattleEventTracker();
      tracker.update(_status(seq: 5));

      final out = tracker.update(
        _status(
          seq: 8,
          events: [
            _event(5, 'progress', text: '進行：1/5'),
            _event(6, 'progress', text: '進行：2/5'),
            _event(7, 'skill', actorId: 'a', ok: true, text: '《ヒール》成功'),
            _event(8, 'approach', actorId: 'c', text: '接近'),
          ],
        ),
      );

      expect(out.map((c) => c.text), ['進行：2/5', '《ヒール》成功', '接近']);
      expect(out[0].actorId, '');
      expect(out[0].tone, BattleTone.neutral);
      expect(out[1].actorId, 'a');
      expect(out[1].tone, BattleTone.success);
      expect(out[2].actorId, 'c');
    });

    test('攻撃を受けた出来事は、受けた人の衝撃にする（物理は赤、魔法は青。文字は出さない）', () {
      final tracker = BattleEventTracker()..update(_status(seq: 0));
      final out = tracker.update(
        _status(
          seq: 3,
          events: [
            _event(1, 'hit', actorId: 'e1', text: '物理'),
            _event(2, 'hit', actorId: 'p1', text: '魔法'),
            _event(3, 'skill', actorId: 'p1', ok: true, text: '《ヒール》成功'),
          ],
        ),
      );
      expect(out.map((c) => (c.actorId, c.impact, c.text)), [
        ('e1', BattleImpact.physical, ''),
        ('p1', BattleImpact.magic, ''),
        ('p1', null, '《ヒール》成功'),
      ]);
    });

    test('同じ出来事は二度出さない', () {
      final tracker = BattleEventTracker();
      tracker.update(_status(seq: 5));
      final events = [_event(6, 'progress', text: '進行：2/5')];

      expect(tracker.update(_status(seq: 6, events: events)), hasLength(1));
      expect(tracker.update(_status(seq: 6, events: events)), isEmpty);
    });

    test('判定の失敗は失敗の見え方、遭遇とドロップは金の知らせになる', () {
      final tracker = BattleEventTracker();
      tracker.update(_status(seq: 1));

      final out = tracker.update(
        _status(
          seq: 4,
          events: [
            _event(2, 'skill', actorId: 'b', ok: false, text: '《ヒール》失敗'),
            _event(3, 'encounter', text: '◆アルゼーペン近郊エンカウント◆ ボアが現れました'),
            _event(4, 'drop', text: 'ドロップ：《薬草》×1'),
          ],
        ),
      );

      expect(out[0].tone, BattleTone.failure);
      expect(out[1].tone, BattleTone.alert);
      expect(out[1].actorId, '');
      expect(out[2].tone, BattleTone.alert);
    });

    test('Bot が再起動して番号が戻ったら、そこから数え直す', () {
      final tracker = BattleEventTracker();
      tracker.update(_status(seq: 8));

      expect(tracker.update(_status(seq: 2)), isEmpty);
      final out = tracker.update(
        _status(seq: 3, events: [_event(3, 'progress', text: '進行：1/5')]),
      );
      expect(out.map((c) => c.text), ['進行：1/5']);
    });

    test('番号の無い応答（読み直し中など）では何もしない', () {
      final tracker = BattleEventTracker();
      tracker.update(_status(seq: 1));
      expect(tracker.update(_status()), isEmpty);
    });
  });

  group('戦況の読み取り', () {
    test('アイコンは Discord の画像のURL。無ければ null', () {
      final status = BattleStatus.fromJson({
        'inCombat': true,
        'started': true,
        'actors': [
          {
            'id': 'a',
            'name': 'アイ',
            'team': '味方',
            'iconUrl': 'https://cdn.example/a.png',
          },
          {'id': 'b', 'name': 'ウミ', 'team': '味方', 'iconUrl': ''},
          {'id': 'c', 'name': 'ボア', 'team': '敵'},
        ],
      });
      expect(status.actors[0].iconUrl, 'https://cdn.example/a.png');
      expect(status.actors[1].iconUrl, isNull);
      expect(status.actors[2].iconUrl, isNull);
    });

    test('今の番の人・進行・出来事を読む', () {
      final status = BattleStatus.fromJson({
        'inCombat': true,
        'started': true,
        'turnHolder': 'a',
        'progress': '進行：2/5',
        'lastEventSeq': 9,
        'events': [
          {
            'seq': 9,
            'kind': 'skill',
            'actorId': 'a',
            'actor': 'アイ',
            'skill': 'ヒール',
            'ok': null,
            'text': '《ヒール》発動',
          },
        ],
      });
      expect(status.turnHolder, 'a');
      expect(status.progress, '進行：2/5');
      expect(status.lastEventSeq, 9);
      expect(status.events.single.ok, isNull);
      expect(status.events.single.skill, 'ヒール');
    });
  });

  group('フェーズ・ターンの知らせ', () {
    test('フェーズの移行と行動順は戦場の上の帯で出すので、戦場の一時表示には出さない', () {
      final tracker = BattleEventTracker();
      tracker.update(_status(seq: 1));

      final out = tracker.update(
        _status(
          seq: 4,
          events: [
            _event(2, 'phase', text: 'スタンバイフェーズに移行しました'),
            _event(3, 'turn', actorId: 'a', text: 'アイの行動順が回ってきました'),
            _event(4, 'skill', actorId: 'a', ok: true, text: '《ヒール》成功'),
          ],
        ),
      );

      expect(out.map((c) => c.text), ['《ヒール》成功']);
    });
  });

  group('playbackDelays', () {
    const gap = Duration(milliseconds: 1600);
    const after = Duration(milliseconds: 900);
    BattleCallout c(int id, int step, {double? roll, bool hit = false}) =>
        BattleCallout(
          id: id,
          text: '',
          tone: BattleTone.neutral,
          actorId: 'A',
          step: step,
          roll: roll,
          impact: hit ? BattleImpact.physical : null,
          amount: hit ? 10 : null,
        );

    test('ダメージは、同じ行動のサイコロが止まってから出し、後の行動もその分遅らせる', () {
      final delays = playbackDelays(
        [
          c(1, 0, roll: 49),
          c(2, 0, hit: true),
          c(3, 1, roll: 80),
          c(4, 1, hit: true),
        ],
        stepGap: gap,
        afterRoll: after,
      );
      expect(delays, [
        Duration.zero,
        after,
        gap + after,
        gap + after + after,
      ]);
    });

    test('発動ロールが無い行動のダメージは、待たずに出す', () {
      final delays = playbackDelays(
        [c(1, 0), c(2, 0, hit: true), c(3, 1), c(4, 1, hit: true)],
        stepGap: gap,
        afterRoll: after,
      );
      expect(delays, [Duration.zero, Duration.zero, gap, gap]);
    });
  });

  test('カウンターがあるときは、起点の行動 → カウンターのスキル名とサイコロ → ダメージの順に出す', () {
    final tracker = BattleEventTracker()..update(_status(seq: 1));
    // 起点の発動ロールは、カウンターを選ぶ前に届く
    final first = tracker.update(
      _status(
        seq: 2,
        events: [
          {..._event(2, 'roll', actorId: 'e', ok: true, text: '《噛みつき》'), 'roll': 49, 'target': 30},
        ],
      ),
    );
    expect(first.single.roll, 49);

    // 解決では、起点のスキル・カウンターのスキル・受けたダメージの順に届く
    final out = tracker.update(
      _status(
        seq: 6,
        events: [
          _event(3, 'skill', actorId: 'e', ok: true, text: '《噛みつき》成功'),
          {..._event(4, 'skill', actorId: 'a', ok: true, text: 'カウンター《返し斬り》成功'), 'roll': 61, 'target': 40},
          {..._event(5, 'hit', actorId: 'a', text: '物理'), 'amount': 30},
          {..._event(6, 'hit', actorId: 'e', text: '物理'), 'amount': 20},
        ],
      ),
    );
    const gap = Duration(milliseconds: 1600);
    const after = Duration(milliseconds: 900);
    final delays = playbackDelays(out, stepGap: gap, afterRoll: after);
    // 起点のスキル名 → カウンターのスキル名とサイコロ → サイコロが止まってから両方のダメージ
    expect(delays, [Duration.zero, gap, gap + after, gap + after]);
  });

  test('結果（ダメージ・回復と HP の変化）は、最後の行動のサイコロが止まってから見せる', () {
    const gap = Duration(milliseconds: 1600);
    const after = Duration(milliseconds: 900);
    BattleCallout c(int id, int step, {double? roll, bool hit = false}) =>
        BattleCallout(
          id: id,
          text: '',
          tone: BattleTone.neutral,
          actorId: 'A',
          step: step,
          roll: roll,
          impact: hit ? BattleImpact.physical : null,
        );
    expect(resultDelay([], stepGap: gap, afterRoll: after), Duration.zero);
    // 発動ロールのある回復（ダメージの出来事は無い）
    expect(resultDelay([c(1, 0, roll: 61)], stepGap: gap, afterRoll: after), after);
    // 起点（ロールは前に出した）→ カウンター（ロール）→ ダメージ
    expect(
      resultDelay([c(1, 0), c(2, 1, roll: 61), c(3, 1, hit: true)], stepGap: gap, afterRoll: after),
      gap + after,
    );
    // ロールの無い行動は待たない
    expect(resultDelay([c(1, 0), c(2, 0, hit: true)], stepGap: gap, afterRoll: after), Duration.zero);
  });

  test('失敗しなかった〈回避〉〈防御〉のスキルは、キャラクターの演出を持つ', () {
    final tracker = BattleEventTracker()..update(_status(seq: 1));
    final out = tracker.update(
      _status(
        seq: 5,
        events: [
          {..._event(2, 'skill', actorId: 'a', ok: true, text: 'カウンター《サイドステップ》成功'), 'reaction': '回避'},
          {..._event(3, 'skill', actorId: 'b', ok: true, text: 'カウンター《ガード》成功'), 'reaction': '防御'},
          _event(4, 'skill', actorId: 'c', ok: false, text: 'カウンター《ガード》失敗'),
          {..._event(5, 'hit', actorId: 'c', text: '物理'), 'amount': 10},
        ],
      ),
    );
    // カテゴリーを送らない古い Bot でも、〈回避〉〈防御〉の演出は出る。失敗は肩を落とす。
    expect(out.map((c) => c.cue?.motion), [
      BattleCueMotion.dodge,
      BattleCueMotion.guard,
      BattleCueMotion.slump,
      BattleCueMotion.none,
    ]);
  });

  test('スキルの演出は、カテゴリーから表で決まる（スキルの名前は見ない）', () {
    BattleCue cue(String kind, List<String> tags, {bool? ok = true, String text = ''}) => BattleCue.forEvent(
      BattleEvent.fromJson({'seq': 1, 'kind': kind, 'actorId': 'a', 'ok': ok, 'text': text, 'tags': tags}),
    )!;

    expect(cue('skill', ['攻撃', '物理', '剣術']).motion, BattleCueMotion.lunge);
    expect(cue('skill', ['攻撃', '物理', '弓術']).motion, BattleCueMotion.shoot);
    expect(cue('skill', ['攻撃', '魔法', '火精']).motion, BattleCueMotion.cast);
    expect(cue('skill', ['攻撃', '魔法', '火精']).shape, BattleCueShape.circle);
    expect(cue('skill', ['回避']).motion, BattleCueMotion.dodge);
    expect(cue('skill', ['防御', '盾']).shape, BattleCueShape.shield);
    // 知らないカテゴリーだけのスキルも、広がる輪は出る
    expect(cue('skill', ['なぞの新カテゴリー']).shape, BattleCueShape.ring);
    // 失敗は、カテゴリーに関わらず同じ
    expect(cue('skill', ['攻撃', '魔法'], ok: false).motion, BattleCueMotion.slump);
    // 色は属性から。同じ魔法でも火と水で違い、受けた側の光も同じ色になる
    expect(cue('skill', ['魔法', '火精']).color, isNot(cue('skill', ['魔法', '水精']).color));
    expect(cue('hit', ['魔法', '火精'], text: '魔法').color, cue('skill', ['魔法', '火精']).color);
  });

  test('回復・状態・戦闘不能は、受けた人の演出になり、ロールがあればサイコロの後に出る', () {
    final tracker = BattleEventTracker()..update(_status(seq: 1));
    final out = tracker.update(
      _status(
        seq: 6,
        events: [
          {..._event(2, 'roll', actorId: 'a', ok: true, text: '成功'), 'roll': 20, 'target': 60},
          {..._event(3, 'skill', actorId: 'a', ok: true, text: '《ヒール》成功'), 'tags': ['魔法', '回復']},
          {..._event(4, 'heal', actorId: 'b'), 'amount': 8},
          _event(5, 'state', actorId: 'b', ok: true, text: '加護'),
          _event(6, 'down', actorId: 'c'),
        ],
      ),
    );
    final got = out.where((c) => c.isOutcome).toList();
    expect(got.map((c) => c.actorId), ['b', 'b', 'c']);
    expect(got.map((c) => c.text), ['', '', '']);
    expect(got[1].cue!.label, '加護');
    expect(got[2].cue!.motion, BattleCueMotion.collapse);
    const gap = Duration(milliseconds: 1600);
    const after = Duration(milliseconds: 900);
    final delays = playbackDelays(out, stepGap: gap, afterRoll: after);
    final used = out.indexWhere((c) => !c.isOutcome);
    expect(delays[out.indexOf(got.first)] - delays[used], after);
  });

  group('開始アニメ', () {
    Map<String, dynamic> phase(int seq, String name, String team, int turn, {bool first = false}) => {
      ..._event(seq, 'phase', text: name),
      'tags': [name, team, '$turn', first ? 'first' : ''],
    };
    const gap = Duration(milliseconds: 1600), roll = Duration(milliseconds: 900);

    test('何も宣言できなくても、戦闘開始から最初のターンまでを順に、重ねずに出す', () {
      final tracker = BattleEventTracker()..update(_status(seq: 1));
      final status = BattleStatus.fromJson({
        'inCombat': true,
        'started': true,
        'lastEventSeq': 12,
        'actors': [
          {'id': 'E', 'name': 'チルピッピ', 'team': '敵', 'isNpc': true, 'resources': []},
        ],
        'rolls': [
          {'step': 1, 'die': 24, 'text': '《チルピッピ》と遭遇', 'done': true},
          {'step': 2, 'die': 15, 'text': '《チルピッピ》と遭遇', 'now': true},
        ],
        'events': [
          _event(2, 'progress', text: '花檻：進行2/2 1d100(15)'),
          _event(3, 'progress', text: '毒の霧：HP-5'),
          _event(4, 'progress', text: '花檻：チルピッピが現れました。'),
          phase(5, 'Encounter', '味方', 1, first: true),
          phase(6, 'BeforeInitiative', '味方', 1, first: true),
          {..._event(7, 'initiative', ok: false), 'roll': 12, 'target': 30.5},
          phase(8, 'Standby', '敵', 1, first: true),
          phase(9, 'Start', '敵', 1, first: true),
          phase(10, 'Action', '敵', 1, first: true),
          {..._event(11, 'roll', actorId: 'E', ok: true, text: '《つつく》'), 'roll': 40, 'target': 20},
          {..._event(12, 'hit', actorId: 'A', text: '物理'), 'amount': 8},
        ],
      });
      final out = tracker.update(status);
      final cuts = [for (final c in out) ?c.cutIn];
      expect(cuts.map((c) => c.title), [
        '戦闘開始',
        'エンカウントフェーズ',
        'スタンバイフェーズ',
        '行動順ロール',
        'メインフェーズ',
      ]);
      expect(cuts.first.subtitle, '進行 2/2');
      expect(cuts.first.enemies, ['チルピッピ']);
      expect(cuts.first.lines, ['毒の霧：HP-5']);
      expect(cuts[3].subtitle, '敵チームが先行');
      expect((cuts[3].allyRoll, cuts[3].enemyRoll), (12, 30.5));
      expect(cuts[4].subtitle, '敵のターン');

      // 前のアニメが終わってから次を始め、行動は全てのアニメのあと
      final delays = playbackDelays(out, stepGap: gap, afterRoll: roll);
      var at = Duration.zero;
      for (final (i, c) in cuts.indexed) {
        expect(delays[i], at);
        at += c.duration;
      }
      expect(delays[5], at);
      expect(delays[6], at + roll);
      expect(resultDelay(out, stepGap: gap, afterRoll: roll), at + roll);
    });

    test('行動のあとのターンの開始とリザルトも出し、HP の変化は行動のところで見せる', () {
      final tracker = BattleEventTracker()..update(_status(seq: 1));
      final out = tracker.update(_status(seq: 7, events: [
        {..._event(2, 'roll', actorId: 'A', ok: true, text: '《頭突き》'), 'roll': 90, 'target': 40},
        {..._event(3, 'hit', actorId: 'E', text: '物理'), 'amount': 30},
        phase(4, 'End', '味方', 1),
        phase(5, 'Start', '敵', 1),
        phase(6, 'Result', '勝利', 0),
        _event(7, 'drop', text: 'ドロップ：《小さな羽根》×1'),
      ]));
      // リザルトの中身とドロップは、戦場に出すリザルトで見せる（アニメや知らせで二重に出さない）。
      // この戦況は、もう次に進んでいる（リザルトの段階ではない）ので、ドロップは知らせで残す
      expect(out.map((c) => c.cutIn?.title), [null, null, '敵のターン', '戦闘終了', null]);
      expect(out[3].cutIn!.subtitle, '勝利');
      expect(out.map((c) => c.step), [0, 0, 1, 2, 3]);
      expect(resultDelay(out, stepGap: gap, afterRoll: roll), roll);

      final result = BattleStatus.fromJson({
        'inCombat': true,
        'started': true,
        'resultPhase': true,
        'lastEventSeq': 9,
        'events': [
          _event(2, 'drop', text: '前の戦闘の知らせ'),
          phase(7, 'Result', '勝利', 0),
          _event(8, 'drop', text: 'ドロップ：《小さな羽根》×1'),
          _event(9, 'drop', text: '花檻：ボス討伐'),
        ],
      });
      final shown = (BattleEventTracker()..update(_status(seq: 6))).update(result);
      expect(shown.map((c) => c.cutIn?.title), ['戦闘終了']);
      expect(result.resultNotes, ['花檻：ボス討伐']);
    });

    test('行動順ロールは、全員のダイス目をアイコンの上で転がしてから、チームの平均を出す', () {
      Map<String, Object?> actor(String id, String team) =>
          {'id': id, 'name': id, 'team': team, 'act': 0, 'resources': <Object>[]};
      final out = (BattleEventTracker()..update(_status(seq: 1))).update(BattleStatus.fromJson({
        'inCombat': true,
        'started': true,
        'lastEventSeq': 3,
        'actors': [actor('A', '味方'), actor('チル:ピッピ', '敵')],
        'events': [
          {
            ..._event(2, 'initiative', ok: true),
            'roll': 3636,
            'target': 25.5,
            'tags': ['72:3636:A', '51:25.5:チル:ピッピ', '9:9:いない人'],
          },
          phase(3, 'Start', '味方', 1, first: true),
        ],
      }));
      expect(out.map((c) => c.cutIn?.title), ['行動順ロール', null, null, 'メインフェーズ']);
      expect(out[1].dice, (actorId: 'A', die: 72, value: 3636.0));
      expect(out[2].dice, (actorId: 'チル:ピッピ', die: 51, value: 25.5));
      final delays = playbackDelays(out, stepGap: gap, afterRoll: roll);
      expect(delays.sublist(0, 3), [Duration.zero, BattleCutIn.diceDelay, BattleCutIn.diceDelay]);
      expect(delays[3], out.first.cutIn!.duration);
      expect(out.first.cutIn!.averageDelay, greaterThan(BattleCutIn.diceDelay + const Duration(seconds: 1)));
      // 行動ではないので、HP の変化を待たせない
      expect(resultDelay(out, stepGap: gap, afterRoll: roll), Duration.zero);
    });

    test('発動ロールと一緒に届いた攻撃の動き・接近は、サイコロが止まってから出す（消費はすぐ）', () {
      final out = (BattleEventTracker()..update(_status(seq: 1))).update(_status(seq: 6, events: [
        {..._event(2, 'roll', actorId: 'E', ok: true, text: '《つつく》'), 'roll': 40, 'target': 20},
        {..._event(3, 'cost', actorId: 'E'), 'tags': ['SP:5']},
        {..._event(4, 'skill', actorId: 'E', ok: true, text: '《つつく》成功'), 'tags': ['攻撃', '物理']},
        {..._event(5, 'hit', actorId: 'A', text: '物理'), 'amount': 8},
        _event(6, 'approach', actorId: 'E', text: '接近'),
      ]));
      expect(out.map((c) => c.step).toSet(), {0});
      expect(out.last.approach, isTrue);
      expect(
        playbackDelays(out, stepGap: gap, afterRoll: roll),
        [Duration.zero, Duration.zero, roll, roll, roll],
      );
    });

    test('ターンの開始時に増えた ACT は、その知らせと一緒に届ける', () {
      final out = (BattleEventTracker()..update(_status(seq: 1))).update(_status(seq: 3, events: [
        phase(2, 'Start', '味方', 1),
        {..._event(3, 'act', actorId: 'A', text: 'ミーナ：《猪突猛進》+6でACT 10→16'), 'tags': ['ACT:6']},
      ]));
      expect(out.map((c) => (c.actorId, c.actGain)), [('', 0), ('A', 6), ('', 0)]);
      expect(out.last.text, contains('猪突猛進'));
      expect(playbackDelays(out, stepGap: gap, afterRoll: roll).last, out.first.cutIn!.duration);
    });

    test('参加者を集めるところで見せた相手と進行ロールは、戦闘開始のアニメで繰り返さない', () {
      BattleCutIn opening({required bool gathered}) =>
          (BattleEventTracker()..update(_status(seq: 1))).update(
            BattleStatus.fromJson({
              'inCombat': true,
              'started': true,
              'lastEventSeq': 2,
              'rolls': [
                {'step': 1, 'die': 5, 'text': '遭遇', 'now': true},
                {'step': 2, 'die': 6, 'text': '遭遇'},
              ],
              'events': [phase(2, 'Encounter', '', 0)],
            }),
            gathered: gathered,
          ).first.cutIn!;
      expect(opening(gathered: false).rolls.length, 2);
      final short = opening(gathered: true);
      expect((short.title, short.subtitle, short.rolls.length), ('戦闘開始', '', 0));
    });

    test('行動の番は、エネミーでも名前を見せてから行動を出し、消費は行動と一緒に出す', () {
      Map<String, Object?> actor(String id, String name, String team) =>
          {'id': id, 'name': name, 'team': team, 'act': 0, 'resources': <Object>[]};
      final tracker = BattleEventTracker()..update(_status(seq: 0));
      final out = tracker.update(BattleStatus.fromJson({
        'inCombat': true,
        'started': true,
        'phase': 'Action',
        'turn': 2,
        'lastEventSeq': 9,
        'actors': [actor('A', 'ゾルファ', '味方'), actor('E', 'チルピッピA', '敵')],
        'events': [
          phase(1, 'Action', '敵', 1),
          _event(2, 'turn', actorId: 'E', text: 'チルピッピAの行動順が回ってきました'),
          {..._event(3, 'roll', actorId: 'E', ok: true, text: '《つつく》'), 'roll': 40, 'target': 20},
          {..._event(4, 'cost', actorId: 'E'), 'tags': ['SP:5', 'ACT:1']},
          {..._event(5, 'skill', actorId: 'A', ok: true, text: 'カウンター《回避》成功'), 'roll': 50, 'target': 20},
          {..._event(6, 'cost', actorId: 'A'), 'tags': ['MP:3']},
          // 発動ロールの無い行動は、消費が先に届く
          {..._event(7, 'cost', actorId: 'E'), 'tags': ['SP:2']},
          _event(8, 'skill', actorId: 'E', text: '《構える》'),
          phase(9, 'Action', '味方', 2),
        ],
      }));
      expect(out.first.cutIn!.kind, BattleCutInKind.actor);
      expect((out.first.cutIn!.title, out.first.cutIn!.team), ('チルピッピA', '敵'));
      // 戦況がもう次のターンに進んでいても、行動したときのターンを出す
      expect(out.first.cutIn!.turn, 1);
      expect(out.map((c) => c.step), [0, 1, 1, 2, 2, 3, 3]);
      expect([for (final c in out) if (c.costs.isNotEmpty) (c.actorId, '${c.costs}')], [
        ('E', '{SP: 5.0, ACT: 1.0}'),
        ('A', '{MP: 3.0}'),
        ('E', '{SP: 2.0}'),
      ]);
    });

    test('tags を送らない古い Bot のフェーズの知らせでは、アニメを出さない', () {
      final tracker = BattleEventTracker()..update(_status(seq: 1));
      expect(tracker.update(_status(seq: 2, events: [_event(2, 'phase', text: 'メインフェーズ')])), isEmpty);
    });
  });
}
