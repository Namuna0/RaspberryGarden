import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/widgets/battle/battle_field.dart';

BattleActor _actor(String id, String name, String team) {
  return BattleActor(
    id: id,
    name: name,
    team: team,
    isNpc: team == '敵',
    mine: false,
    state: '',
    act: 0,
    resources: const [BattleResource(name: 'HP', value: 10, max: 10)],
    buffs: const [],
  );
}

void main() {
  testWidgets('戦場の枠の背景に、戦場の絵を出す', (tester) async {
    final status = BattleStatus(
      inCombat: true,
      started: true,
      actors: [_actor('e1', 'ゴブリン', '敵'), _actor('p1', 'ミルフィ', '味方')],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 400,
            child: BattleField(status: status, floats: const []),
          ),
        ),
      ),
    );

    final frame = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(BattleField),
            matching: find.byType(Container),
          )
          .first,
    );
    final image = (frame.decoration! as BoxDecoration).image!;
    expect((image.image as AssetImage).assetName, battleFieldImage);
    expect(image.fit, BoxFit.cover);
    // 絵のファイルが、アプリに入っている（読み込める）こと
    final data = await tester.runAsync(() => rootBundle.load(battleFieldImage));
    expect(data!.lengthInBytes, greaterThan(1000));
    expect(find.text('ゴブリン'), findsOneWidget);
    expect(find.text('ミルフィ'), findsOneWidget);
  });
}
