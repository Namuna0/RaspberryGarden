import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/widgets/battle/battle_controls.dart';
import 'package:raspberry_garden/widgets/battle/battle_events.dart';
import 'package:raspberry_garden/widgets/battle/battle_unit.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

BattleActor _ally(String id, String name) => BattleActor.fromJson({
  'id': id,
  'name': name,
  'team': '味方',
  'state': '行動前',
  'resources': [],
  'buffs': [],
});

void main() {
  testWidgets('戦闘を閉じるは小さく出し、押すと知らせる', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(_host(BattleEmergencyClose(onTap: () => tapped++)));

    expect(find.text('戦闘を閉じる'), findsOneWidget);
    await tester.tap(find.text('戦闘を閉じる'));
    await tester.pump();
    expect(tapped, 1);
  });

  testWidgets('ログは押したときに知らせる（普段は開かない補助の機能）', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(_host(BattleLogButton(onTap: () => tapped++)));

    expect(find.text('ログ'), findsOneWidget);
    await tester.tap(find.text('ログ'));
    await tester.pump();
    expect(tapped, 1);
  });

  testWidgets('スキルの成否は、そのキャラクターの上に出す', (tester) async {
    await tester.pumpWidget(
      _host(
        BattleUnit(
          actor: _ally('a', 'アイ'),
          callouts: const [
            BattleCallout(
              id: 1,
              text: '《ヒール》成功',
              tone: BattleTone.success,
              actorId: 'a',
            ),
          ],
        ),
      ),
    );

    expect(find.text('《ヒール》成功'), findsOneWidget);
  });

  testWidgets('今の番の人は名前に▶が付く', (tester) async {
    await tester.pumpWidget(
      _host(BattleUnit(actor: _ally('a', 'アイ'), acting: true)),
    );

    expect(find.text('▶ アイ'), findsOneWidget);
  });

  testWidgets('アイコンが無い味方は、頭文字の丸を出す', (tester) async {
    await tester.pumpWidget(_host(BattleUnit(actor: _ally('a', 'アイ'))));

    expect(find.text('ア'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });
}
