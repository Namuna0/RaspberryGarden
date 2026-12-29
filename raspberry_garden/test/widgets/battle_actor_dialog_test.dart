import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/widgets/battle/battle_actor_dialog.dart';

const _actor = BattleActor(
  id: 'A',
  name: 'ゾルファ',
  team: '味方',
  isNpc: false,
  mine: true,
  state: '',
  act: 2,
  resources: [],
  buffs: ['魔刃×2', '毒'],
);

void main() {
  test('状態の表示から、スタック数を外した名前を取り出す', () {
    expect(stateNameOf('魔刃×2'), '魔刃');
    expect(stateNameOf('毒'), '毒');
  });

  testWidgets('ACT がいつもと違うターンは、理由を並べて出す', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: BattleActorDialog(
            actor: BattleActor(
              id: 'A',
              name: 'ゾルファ',
              team: '味方',
              isNpc: false,
              mine: true,
              state: '',
              act: 16,
              actNote: '《猪突猛進》+6',
              resources: [],
              buffs: [],
            ),
          ),
        ),
      ),
    );
    expect(find.text('16（《猪突猛進》+6）', findRichText: true), findsOneWidget);
  });

  testWidgets('状態の名前を押すと、その状態の効果を出す', (tester) async {
    final asked = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BattleActorDialog(
            actor: _actor,
            describeState: (name) async {
              asked.add(name);
              return name == '魔刃' ? '《魔刃》\n自身の〈攻撃〉の威力+10' : null;
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('《魔刃×2》'));
    await tester.pumpAndSettle();
    expect(asked, ['魔刃']);
    expect(find.text('《魔刃》\n自身の〈攻撃〉の威力+10'), findsOneWidget);

    await tester.tap(find.text('閉じる').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('《毒》'));
    await tester.pumpAndSettle();
    expect(find.text('この状態の効果は見つかりませんでした。'), findsOneWidget);
  });

  testWidgets('効果を読めないときは、状態の名前は押せない', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: BattleActorDialog(actor: _actor)),
      ),
    );
    await tester.tap(find.text('《魔刃×2》'));
    await tester.pumpAndSettle();
    expect(find.byType(StateEffectDialog), findsNothing);
  });
}
