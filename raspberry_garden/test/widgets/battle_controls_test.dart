import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/widgets/battle/battle_controls.dart';

Widget _host(Widget child) => MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(child: child),
      ),
    );

const _skills = [
  BattleChoice(value: '1', label: 'マナアロー'),
  BattleChoice(value: '2', label: 'ヒール'),
  BattleChoice(value: '3', label: 'ファイア'),
];

void main() {
  testWidgets('選択肢は番号ではなく名前で出し、押すと ?s 番号 を送る', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_host(BattleChoicePanel(
      choices: _skills,
      maxSelections: 1,
      onSend: sent.add,
    )));

    expect(find.text('ヒール'), findsOneWidget);
    expect(find.text('2'), findsNothing);
    await tester.tap(find.text('ヒール'));

    expect(sent, ['?s 2']);
  });

  testWidgets('複数選べる案内は、選んでから「決める」でまとめて送る（上限を超えたら選ばない）', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_host(BattleChoicePanel(
      choices: _skills,
      maxSelections: 2,
      onSend: sent.add,
    )));

    await tester.tap(find.text('マナアロー'));
    await tester.tap(find.text('ファイア'));
    await tester.tap(find.text('ヒール'));
    await tester.pump();
    expect(find.text('2／2 選択中'), findsOneWidget);
    expect(sent, isEmpty);

    await tester.tap(find.text('決める'));
    expect(sent, ['?s 1 3']);
  });

  testWidgets('案内のボタンは名前のまま出し、押すと記録したコマンドを送る', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_host(BattleButtonRow(
      buttons: const [
        BattlePromptButton(label: '実行', command: '?y', style: 'success'),
        BattlePromptButton(label: '取消', command: '?n', style: 'danger'),
      ],
      onSend: sent.add,
    )));

    await tester.tap(find.text('実行'));
    await tester.tap(find.text('取消'));

    expect(sent, ['?y', '?n']);
  });

  testWidgets('行動のボタンは説明つきで出し、案内と同じコマンドは重ねて出さない', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_host(BattleActionBar(
      onSend: sent.add,
      skip: const {'?n'},
    )));

    expect(find.text('宣言'), findsOneWidget);
    expect(find.text('スキルを選ぶ'), findsOneWidget);
    expect(find.text('取消'), findsNothing);
    expect(find.text('状況'), findsNothing);

    await tester.tap(find.text('宣言'));
    expect(sent, ['?dec']);
  });
}
