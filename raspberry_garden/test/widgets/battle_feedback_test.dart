import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/widgets/battle/battle_cue.dart';
import 'package:raspberry_garden/widgets/battle/battle_dice.dart';
import 'package:raspberry_garden/widgets/battle/battle_events.dart';
import 'package:raspberry_garden/widgets/battle/battle_floats.dart';
import 'package:raspberry_garden/widgets/battle/battle_result_card.dart';
import 'package:raspberry_garden/widgets/battle/battle_unit.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

const _milfy = BattleActor(
  id: 'p1',
  name: 'ミルフィ',
  team: '味方',
  isNpc: false,
  mine: true,
  state: '行動前',
  act: 4,
  resources: [
    // Bot の返す順は HP・SP・SAN・MP。画面では HP・SAN ／ SP・MP に並べる。
    BattleResource(name: 'HP', value: 22, max: 30),
    BattleResource(name: 'SP', value: 8, max: 10),
    BattleResource(name: 'SAN', value: 12, max: 20),
    BattleResource(name: 'MP', value: 12, max: 20),
  ],
  buffs: [],
);

void main() {
  testWidgets('スキルの演出：サイコロが止まってから肖像が動き、光が出る（ダメージがあれば揺れを優先）', (tester) async {
    const motions = [
      BattleCueMotion.lunge,
      BattleCueMotion.cast,
      BattleCueMotion.shoot,
      BattleCueMotion.dodge,
      BattleCueMotion.guard,
      BattleCueMotion.slump,
    ];
    for (final motion in motions) {
      await tester.pumpWidget(
        _host(
          BattleUnit(
            actor: _milfy,
            callouts: [
              BattleCallout(
                id: 7 + motion.index,
                text: 'カウンター成功',
                tone: BattleTone.success,
                actorId: 'p1',
                roll: 60,
                rollTarget: 30,
                cue: BattleCue(motion: motion, shape: BattleCueShape.ring),
              ),
            ],
          ),
        ),
      );
      expect(find.byType(BattlePortraitMotion), findsOneWidget);
      expect(find.byType(BattleCueOverlay), findsOneWidget);
      // サイコロが止まるまでは動かず、その後に動いて、元の位置へ戻る
      final rest = tester.getRect(find.text('ミ'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.getRect(find.text('ミ')), rest, reason: '$motion');
      await tester.pump(const Duration(milliseconds: 350));
      expect(tester.getRect(find.text('ミ')), isNot(rest), reason: '$motion');
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('ミ')), rest, reason: '$motion');
    }

    // 防御しても通ったダメージがあるときは、揺れを出す（盾の光は出す）
    await tester.pumpWidget(
      _host(
        const BattleUnit(
          actor: _milfy,
          callouts: [
            BattleCallout(
              id: 20,
              text: 'カウンター成功',
              tone: BattleTone.success,
              actorId: 'p1',
              cue: BattleCue(
                motion: BattleCueMotion.guard,
                shape: BattleCueShape.shield,
              ),
            ),
            BattleCallout(
              id: 21,
              text: '',
              tone: BattleTone.neutral,
              actorId: 'p1',
              impact: BattleImpact.physical,
              amount: 5,
            ),
          ],
        ),
      ),
    );
    expect(tester.widget<BattlePortraitMotion>(find.byType(BattlePortraitMotion)).shakeId, isNotNull);
    expect(find.byType(BattleCueOverlay), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('受けた結果の演出：回復・状態・戦闘不能は、吹き出しを出さずに光と動きだけを出す', (tester) async {
    BattleEvent ev(String kind, {bool? ok, String text = ''}) =>
        BattleEvent.fromJson({'seq': 1, 'kind': kind, 'actorId': 'p1', 'ok': ok, 'text': text});
    final cues = [
      BattleCue.forEvent(ev('heal'))!,
      BattleCue.forEvent(ev('state', ok: true, text: '加護'))!,
      BattleCue.forEvent(ev('state', ok: false, text: '毒'))!,
      BattleCue.forEvent(ev('down'))!,
    ];
    for (final (i, cue) in cues.indexed) {
      await tester.pumpWidget(
        _host(
          BattleUnit(
            actor: _milfy,
            callouts: [
              BattleCallout(
                id: 30 + i,
                text: '',
                tone: BattleTone.neutral,
                actorId: 'p1',
                cue: cue,
              ),
            ],
          ),
        ),
      );
      expect(cue.outcome, isTrue);
      expect(find.byType(BattleCueOverlay), findsOneWidget);
      expect(find.byType(BattlePortraitMotion), findsOneWidget);
      // 状態の名前は小さく浮かぶ
      if (cue.label.isNotEmpty) expect(find.text(cue.label), findsWidgets);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('揺れや演出の動きが始まっても終わっても、アイコンの画像は作り直さない（チラつかない）', (tester) async {
    const withIcon = BattleActor(
      id: 'p1',
      name: 'ミルフィ',
      team: '味方',
      isNpc: false,
      mine: true,
      state: '行動前',
      act: 4,
      resources: [BattleResource(name: 'HP', value: 22, max: 30)],
      buffs: [],
      iconUrl: 'https://example.com/face.png',
    );
    Future<void> show(List<BattleCallout> callouts) =>
        tester.pumpWidget(_host(BattleUnit(actor: withIcon, callouts: callouts)));
    await show(const []);
    final image = tester.state(find.byType(Image).first);
    // 攻撃を受けて揺れる
    await show(const [
      BattleCallout(id: 1, text: '', tone: BattleTone.neutral, actorId: 'p1', impact: BattleImpact.physical, amount: 5),
    ]);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.state(find.byType(Image).first), same(image));
    // 揺れが終わり、演出の動きに変わる
    await show(const [
      BattleCallout(
        id: 2,
        text: '《ガード》',
        tone: BattleTone.success,
        actorId: 'p1',
        cue: BattleCue(motion: BattleCueMotion.guard, shape: BattleCueShape.shield),
      ),
    ]);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.state(find.byType(Image).first), same(image));
    // 演出が終わって元に戻る
    await show(const []);
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(Image).first), same(image));
  });

  testWidgets('資源の並びは HP・SAN ／ SP・MP（Bot の返す順が違っても）', (tester) async {
    await tester.pumpWidget(_host(const BattleUnit(actor: _milfy)));

    final hp = tester.getTopLeft(find.text('HP 22/30'));
    final san = tester.getTopLeft(find.text('SAN 12/20'));
    final sp = tester.getTopLeft(find.text('SP 8/10'));
    final mp = tester.getTopLeft(find.text('MP 12/20'));

    // 1行目は HP と SAN、2行目は SP と MP。
    // 文字は縮めて収めるので、同じ行の上下の位置は 1px 程度ずれることがある。
    expect(san.dy, closeTo(hp.dy, 2));
    expect(san.dx, greaterThan(hp.dx));
    expect(sp.dy, greaterThan(hp.dy));
    expect(sp.dx, closeTo(hp.dx, 2));
    expect(mp.dy, closeTo(sp.dy, 2));
    expect(mp.dx, closeTo(san.dx, 2));
  });

  testWidgets('結果の窓は、案内に閉じるが無いときだけ閉じるを出す', (tester) async {
    const result = BattleResult(headline: '戦闘が終わりました。', loot: []);
    await tester.pumpWidget(_host(const BattleResultCard(result: result)));

    expect(find.text('獲得した品はありません。'), findsOneWidget);
    expect(find.text('閉じる'), findsNothing);
  });

  testWidgets('ダメージの数字は、キャラクターの上に出て、演出の最後まで流れる', (tester) async {
    await tester.pumpWidget(
      _host(
        const BattleUnit(
          actor: _milfy,
          floats: [
            BattleFloat(id: 1, actorId: 'p1', text: '-150', heal: false),
          ],
        ),
      ),
    );

    expect(find.text('-150'), findsWidgets);
    await tester.pumpAndSettle();
  });

  testWidgets('ダメージの数字は、スキル名やサイコロより手前（一番上）に出す', (tester) async {
    await tester.pumpWidget(
      _host(
        const BattleUnit(
          actor: _milfy,
          lastRoll: BattleCallout(
            id: 1,
            text: '発動',
            tone: BattleTone.success,
            actorId: 'p1',
            roll: 49,
            rollTarget: 30,
          ),
          callouts: [
            BattleCallout(
              id: 2,
              text: 'プチアイシクル',
              tone: BattleTone.neutral,
              actorId: 'p1',
            ),
            BattleCallout(
              id: 3,
              text: '',
              tone: BattleTone.failure,
              actorId: 'p1',
              impact: BattleImpact.magic,
              amount: 150,
            ),
          ],
          floats: [
            BattleFloat(id: 4, actorId: 'p1', text: '-150', heal: false),
          ],
        ),
      ),
    );

    // 重なりの中の並び（後ろほど手前に描かれる）
    // 肖像の上の重なり（ダメージの数字を持つもの）での、何番目に描かれるか
    final overlay = tester
        .widgetList<Stack>(
          find.ancestor(
            of: find.byType(BattleRollingDamage),
            matching: find.byType(Stack),
          ),
        )
        .firstWhere((s) => s.children.any((c) => c.key == const ValueKey('damageAt3')));
    int layer(Finder of) {
      final positioned = tester
          .widgetList<Positioned>(
            find.ancestor(of: of, matching: find.byType(Positioned)),
          )
          .toList();
      return overlay.children.indexWhere(positioned.contains);
    }

    final dice = layer(find.byType(BattleRollDice));
    final pill = layer(find.text('プチアイシクル'));
    final damage = layer(find.byType(BattleRollingDamage));
    final float = layer(find.text('-150').first);
    expect(dice, greaterThanOrEqualTo(0));
    expect(pill, greaterThanOrEqualTo(0));
    expect(damage, greaterThan(dice));
    expect(damage, greaterThan(pill));
    expect(float, greaterThan(dice));
    expect(float, greaterThan(pill));
    await tester.pumpAndSettle();
  });

  testWidgets('サイコロが転がっている間も、目標値を出しておく', (tester) async {
    await tester.pumpWidget(
      _host(const BattleRollDice(value: 49, target: 30, ok: true, seed: 5)),
    );

    // 転がっている途中（数字はまだ決まっていない）
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('目標値30'), findsOneWidget);

    // 止まると、達成値が決まる
    await tester.pumpAndSettle();
    expect(find.text('49 目標値30'), findsOneWidget);
  });
}
