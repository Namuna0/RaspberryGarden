import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/widgets/battle/battle_prompt_sheet.dart';

BattlePrompt _prompt(int count, {String note = ''}) => BattlePrompt(
  text: '戦士：購入・市場・トマト×$count',
  kind: 'declaration',
  countLabel: '購入する数',
  countUnit: '個',
  countNote: note,
  count: count,
  maxCount: 99,
  buttons: const [
    BattlePromptButton(label: '宣言', command: '?y', style: 'success'),
    BattlePromptButton(label: '取消', command: '?n', style: 'danger'),
  ],
);

void main() {
  testWidgets('数え直しているあいだに変えた数は、返事が来てから送り、文章が追いつくまで宣言は押せない', (tester) async {
    final sent = <String>[];
    Future<void> show(BattlePrompt prompt, {bool busy = false}) =>
        tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: BattlePromptSheet(
                  // 数を変えても、窓は開き直さない
                  key: ValueKey(prompt.key),
                  prompt: prompt,
                  title: prompt.heading,
                  busy: busy,
                  onAnswer: sent.add,
                  onSendText: (_) {},
                ),
              ),
            ),
          ),
        );
    final one = _prompt(1);
    await show(one);
    expect(find.text('購入する数（1〜99）'), findsOneWidget);
    await tester.tap(find.text('−1'));
    await tester.tap(find.text('+1'));
    await tester.tap(find.text('+1'));
    await tester.tap(find.text('宣言'));
    expect(sent, isEmpty);
    await tester.pump(const Duration(milliseconds: 400));
    expect(sent, ['?count 3']);

    // 返事を待つあいだも数は変えられる（送るのは、返事が来てから）
    await show(one, busy: true);
    await tester.tap(find.text('+10'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(sent, ['?count 3']);
    await show(_prompt(3));
    await tester.tap(find.text('宣言'));
    await tester.pump(const Duration(milliseconds: 10));
    expect(sent, ['?count 3', '?count 13']);
    expect(find.widgetWithText(TextField, '13'), findsOneWidget);

    // 文章が選んだ数のものになったら、宣言できる
    await show(_prompt(13));
    await tester.tap(find.text('宣言'));
    expect(sent.last, '?y');

    // 空のまま入力をやめたら、元の数に戻す
    await tester.enterText(find.byType(TextField), '');
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('宣言'));
    expect(sent.where((c) => c == '?y'), hasLength(1));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(seconds: 1));
    expect(find.widgetWithText(TextField, '13'), findsOneWidget);
    await tester.tap(find.text('取消'));
    expect(sent.last, '?n');
  });
}
