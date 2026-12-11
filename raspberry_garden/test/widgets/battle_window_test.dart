import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/widgets/battle/battle_declaration_sheet.dart';
import 'package:raspberry_garden/widgets/battle/battle_result_card.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('宣言の窓は、スキルの詳細を出し、宣言と取消を押すとそのコマンドを返す', (tester) async {
    final sent = <String>[];
    const prompt = BattlePrompt(
      text: 'ミルフィ：《マナアロー》\n対象：チルピッピA\n発動ロール：1d100 目標50 => 成功率50%',
      kind: 'declaration',
      buttons: [
        BattlePromptButton(label: '宣言', command: '?y', style: 'success'),
        BattlePromptButton(label: '取消', command: '?n', style: 'danger'),
      ],
    );
    await tester.pumpWidget(
      _host(BattleDeclarationSheet(prompt: prompt, onAnswer: sent.add)),
    );

    expect(find.textContaining('《マナアロー》'), findsOneWidget);
    expect(find.textContaining('成功率50%'), findsOneWidget);

    await tester.tap(find.text('宣言'));
    await tester.tap(find.text('取消'));

    expect(sent, ['?y', '?n']);
  });

  testWidgets('結果の窓は、見出しと獲得した品を出し、閉じるで知らせる', (tester) async {
    var closed = 0;
    const result = BattleResult(
      headline: 'エネミーを全て撃破しました。',
      loot: [BattleLoot(name: 'マナの石', count: 3)],
    );
    await tester.pumpWidget(
      _host(BattleResultCard(result: result, onClose: () => closed++)),
    );

    expect(find.text('エネミーを全て撃破しました。'), findsOneWidget);
    expect(find.text('《マナの石》×3'), findsOneWidget);

    await tester.tap(find.text('閉じる'));
    expect(closed, 1);
  });

  testWidgets('獲得した品が無いときは、その旨を出す', (tester) async {
    await tester.pumpWidget(
      _host(BattleResultCard(result: null, onClose: () {})),
    );

    expect(find.text('戦闘が終わりました。'), findsOneWidget);
    expect(find.text('獲得した品はありません。'), findsOneWidget);
  });

  test('案内の種類と番号入力の要否、戦闘の結果を読み取る', () {
    final status = BattleStatus.fromJson({
      'inCombat': true,
      'started': true,
      'resultPhase': true,
      'prompt': {
        'text': '>> 実行しますか？',
        'choices': [],
        'buttons': [
          {'label': '宣言', 'command': '?y', 'style': 'success'},
        ],
        'kind': 'declaration',
        'typed': true,
      },
      'result': {
        'headline': 'エネミーを全て撃破しました。',
        'loot': [
          {'name': 'マナの石', 'count': 2},
        ],
      },
    });

    expect(status.prompt!.isDeclaration, isTrue);
    expect(status.prompt!.typed, isTrue);
    expect(status.result!.headline, 'エネミーを全て撃破しました。');
    expect(status.result!.loot.single.name, 'マナの石');
    expect(status.result!.loot.single.count, 2);
  });

  test('結果や案内の種類が無い応答は、既定の値になる', () {
    final status = BattleStatus.fromJson({
      'inCombat': true,
      'started': true,
      'prompt': {'text': '選んでください', 'choices': [], 'buttons': []},
    });

    expect(status.result, isNull);
    expect(status.prompt!.kind, 'choice');
    expect(status.prompt!.isDeclaration, isFalse);
    expect(status.prompt!.typed, isFalse);
  });
}
