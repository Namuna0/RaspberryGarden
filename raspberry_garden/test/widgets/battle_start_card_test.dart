import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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

  testWidgets('遭遇なしで終わったあとは、前回の結果と Bot の案内を戦闘前の画面に出す', (tester) async {
    await tester.pumpWidget(
      _host(
        const BattleStartCard(
          onStart: _ignore,
          lastRun: 'アルゼーペン近郊　進行：5/5（完了）',
          notice: '進行：5/5（完了）　エネミーとの遭遇なし。',
        ),
      ),
    );

    expect(find.textContaining('前回の探索：アルゼーペン近郊'), findsOneWidget);
    expect(find.text('Botからの案内'), findsOneWidget);
    expect(find.textContaining('エネミーとの遭遇なし'), findsOneWidget);
    expect(find.text('探索を始める'), findsOneWidget);
  });
}

void _ignore(String _) {}
