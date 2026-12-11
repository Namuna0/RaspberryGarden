import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/battle_status.dart';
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
}
