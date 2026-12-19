import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/battle_status.dart';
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

  testWidgets('遭遇なしで終わったあとは、前回の結果を戦闘前の画面に出す（Bot の案内は出さず、ログで読む）', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const BattleStartCard(onStart: _ignore, lastRun: 'アルゼーペン近郊　進行：5/5（完了）'),
      ),
    );

    expect(find.textContaining('前回の探索：アルゼーペン近郊'), findsOneWidget);
    expect(find.text('Botからの案内'), findsNothing);
    expect(find.text('探索を始める'), findsOneWidget);
  });

  testWidgets('終わった探索の結果は「探索の結果を閉じる」で閉じられる', (tester) async {
    var closed = 0;
    await tester.pumpWidget(
      _host(
        BattleStartCard(
          onStart: _ignore,
          lastRun: 'アルゼーペン近郊　進行：5/5（完了）',
          onClose: () => closed++,
        ),
      ),
    );
    await tester.tap(find.text('探索の結果を閉じる'));
    expect(closed, 1);
  });

  testWidgets('戦闘が終わって次の遭遇の前は、冒険の画面へ案内する', (tester) async {
    var opened = 0;
    await tester.pumpWidget(
      _host(
        BattleWaitingCard(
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

    // 参加者を集めている間（エリアが決まっている）は出さない
    await tester.pumpWidget(
      _host(
        BattleWaitingCard(
          status: BattleStatus.fromJson({
            'inCombat': true,
            'started': false,
            'area': 'アルゼーペン近郊',
          }),
          onOpenAdventure: () => opened++,
        ),
      ),
    );
    expect(find.text('冒険の画面へ'), findsNothing);
  });
}

void _ignore(String _) {}
