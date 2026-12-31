import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/api/battle_api.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/widgets/battle/battle_controls.dart';
import 'package:raspberry_garden/widgets/battle/battle_result_card.dart';

Widget _host(BattleResult result) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(child: BattleResultCard(result: result)),
  ),
);

void main() {
  testWidgets('結果の見出しと、獲得した品・記録した内容を出し、操作のボタンは出さない', (tester) async {
    final result = BattleResult.fromJson({
      'headline': 'エネミーを全て撃破しました。',
      'loot': [
        {'name': '小さな羽根', 'count': 1},
      ],
      'records': ['?stg 素材 小さな羽根 1\n小さな羽根×0 → 1'],
    });
    await tester.pumpWidget(_host(result));
    expect(find.text('エネミーを全て撃破しました。'), findsOneWidget);
    expect(find.text('《小さな羽根》×1'), findsOneWidget);
    expect(find.textContaining('小さな羽根×0 → 1'), findsOneWidget);
    expect(find.byType(BattlePillButton), findsNothing);
  });

  test('全滅ロールの結果の文', () {
    final ok = WipeRollOutcome.fromJson({
      'ok': true,
      'headline': '1d6(3) => 3\r\n全滅ロール：《救出》',
      'records': ['?exp -3\nルナ：経験値 10→7'],
      'failure': null,
      'message': '',
    });
    expect(ok.ok, isTrue);
    expect(ok.text, contains('《救出》'));
    expect(ok.text, contains('✥記録した内容'));
    expect(ok.text, isNot(contains('記録できませんでした')));

    final failed = WipeRollOutcome.fromJson({
      'ok': false,
      'headline': '',
      'records': [],
      'failure': 'ルナ：「?coin -32」を記録できませんでした。',
    });
    expect(failed.ok, isFalse);
    expect(failed.text, contains('✥記録できませんでした'));
  });
}
