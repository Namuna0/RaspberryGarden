import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/api/battle_api.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/widgets/battle/battle_controls.dart';
import 'package:raspberry_garden/widgets/battle/battle_result_card.dart';

Widget _host(BattleResult result, VoidCallback? onWipeRoll) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      child: BattleResultCard(result: result, onWipeRoll: onWipeRoll),
    ),
  ),
);

void main() {
  testWidgets('味方が全滅したら、全滅ロールのボタンを出す', (tester) async {
    var pressed = 0;
    final result = BattleResult.fromJson({
      'headline': '味方が全滅しました。全滅時の処理を行ってください。',
      'wiped': true,
    });
    expect(result.wiped, isTrue);
    await tester.pumpWidget(_host(result, () => pressed++));
    await tester.tap(find.widgetWithText(BattlePillButton, '全滅ロールを行う'));
    expect(pressed, 1);
  });

  testWidgets('勝ったときは、全滅ロールのボタンを出さない', (tester) async {
    final result = BattleResult.fromJson({'headline': 'エネミーを全て撃破しました。'});
    await tester.pumpWidget(_host(result, () {}));
    expect(find.text('全滅ロールを行う'), findsNothing);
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
