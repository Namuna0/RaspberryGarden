import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/widgets/battle/battle_phase_bar.dart';
import 'package:raspberry_garden/widgets/battle/battle_start_card.dart';

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('エリア名を入れて探索を始めると、前後の空白を除いて送る', (tester) async {
    final started = <String>[];
    await tester.pumpWidget(_host(BattleStartCard(onStart: started.add)));

    await tester.enterText(find.byType(TextField), '  アルゼーペン近郊 ');
    await tester.tap(find.text('探索を始める'));
    await tester.pump();

    expect(started, ['アルゼーペン近郊']);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('エリア名が空のときは探索を始めない', (tester) async {
    final started = <String>[];
    await tester.pumpWidget(_host(BattleStartCard(onStart: started.add)));

    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.text('探索を始める'));
    await tester.pump();

    expect(started, isEmpty);
  });


  testWidgets('戦闘が終わって次の遭遇の前は、冒険の画面へ案内する', (tester) async {
    var opened = 0;
    await tester.pumpWidget(
      _host(
        BattleBetweenCard(
          status: BattleStatus.fromJson({
            'inCombat': true,
            'started': false,
            'progress': '進行：2/5',
          }),
          onOpenAdventure: () => opened++,
        ),
      ),
    );
    expect(find.textContaining('冒険の画面で、探索の続き'), findsOneWidget);
    await tester.tap(find.text('冒険の画面へ'));
    expect(opened, 1);
  });

  testWidgets('参加者を集めている間の案内は、その人が押せるボタンのことだけを書く', (tester) async {
    Future<void> show({required bool host, required bool canJoin}) =>
        tester.pumpWidget(
          _host(
            BattlePhaseBar(
              status: BattleStatus.fromJson({
                'inCombat': true,
                'started': false,
                'area': 'アルゼーペン近郊',
                'isHost': host,
                'prompt': {
                  'text': 'エンカウント',
                  'buttons': [
                    if (canJoin) {'label': '参加', 'command': '?add party'},
                    if (host) {'label': '戦闘開始', 'command': '?battle start'},
                  ],
                },
              }),
            ),
          ),
        );

    await show(host: true, canJoin: false);
    expect(find.text('そろったら「戦闘開始」を押してください。'), findsOneWidget);
    await show(host: false, canJoin: true);
    expect(
      find.text('「参加」でパーティーに加わります。'),
      findsOneWidget,
    );
    await show(host: false, canJoin: false);
    expect(find.text('進行役が「戦闘開始」を押すと始まります。'), findsOneWidget);
  });
}
