import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/farm_work.dart';
import 'package:raspberry_garden/widgets/farm/farm_work_card.dart';

/// 養牧。[rerolls] は、失敗したときの振り直しに使える所有品。
FarmWork _work(List<Map<String, Object>> rerolls) => FarmWork.fromJson({
  'action': '養牧',
  'item': '乳牛（仔牛）',
  'held': 3,
  'max': 3,
  'detail': '【発動ロール】1d100*[器用B] 目標値60',
  'rerolls': rerolls,
});

/// 作業の窓を開く。返すのは、窓を閉じたあとの選んだ内容。
Future<({int count, String feed, String reroll})? Function()> _open(
  WidgetTester tester,
  FarmWork work,
) async {
  ({int count, String feed, String reroll})? chosen;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async =>
              chosen = await showFarmWorkDialog(context, work),
          child: const Text('開く'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('開く'));
  await tester.pumpAndSettle();
  return () => chosen;
}

void main() {
  testWidgets('振り直しのアイテムを選ぶと、今の数と予定の数を見せる', (tester) async {
    final chosen = await _open(
      tester,
      _work([
        {'name': '白黒斑のミルク壺', 'count': 2},
      ]),
    );
    // 初めは使わない（勝手に消費しない）
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '使わない'))
          .selected,
      isTrue,
    );
    expect(find.textContaining('予定の数'), findsNothing);

    await tester.tap(find.text('白黒斑のミルク壺'));
    await tester.pumpAndSettle();
    expect(find.textContaining('白黒斑のミルク壺　2 → 1〜2'), findsOneWidget);
    // 作業の数より多くは使わず、持っている数より多くも使わない
    await tester.tap(find.text('最大'));
    await tester.pumpAndSettle();
    expect(find.textContaining('白黒斑のミルク壺　2 → 0〜2'), findsOneWidget);
    await tester.tap(find.text('養牧を行う'));
    await tester.pumpAndSettle();
    expect(chosen(), (count: 3, feed: '', reroll: '白黒斑のミルク壺'));
  });

  testWidgets('振り直しのアイテムが無ければ、聞かない', (tester) async {
    await _open(tester, _work([]));
    expect(find.text('養牧を行う'), findsOneWidget);
    expect(find.textContaining('振り直しますか'), findsNothing);
    expect(find.text('使わない'), findsNothing);
  });
}
