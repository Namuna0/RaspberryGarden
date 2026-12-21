import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/character.dart';
import 'package:raspberry_garden/navigation/app_section.dart';
import 'package:raspberry_garden/navigation/status_tabs.dart';
import 'package:raspberry_garden/pages/character_text_page.dart';

void main() {
  testWidgets('キャラクター記録の切り替えは二段に並び、狭い画面でもはみ出さない', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    AppSection? chosen;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(12),
            child: StatusTabs(
              selected: AppSection.status,
              onSelect: (s) => chosen = s,
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    double top(String label) => tester.getTopLeft(find.text(label)).dy;
    // 上の段：ステータス・所有品・装備、下の段：農地記録・ハウジング記録・アチーブメント
    // 縮めて収めた名前は少しずれるので、同じ段かどうかは幅を持たせて見る
    expect(top('所有品'), closeTo(top('ステータス'), 6));
    expect(top('装備'), closeTo(top('ステータス'), 6));
    expect(top('農地記録'), greaterThan(top('ステータス') + 30));
    expect(top('ハウジング記録'), closeTo(top('農地記録'), 6));
    expect(top('アチーブメント'), closeTo(top('農地記録'), 6));
    for (final s in AppSection.statusGroup) {
      final rect = tester.getRect(find.text(s.tabLabel));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(320));
    }
    await tester.tap(find.text('アチーブメント'));
    expect(chosen, AppSection.achievement);
  });

  testWidgets('所持品の枠：サイズごとの数と上限を出し、分からない物の数も出す', (tester) async {
    final carry = CarryUsage.fromJson({
      'slots': [
        {'size': '小', 'used': 3, 'limit': 10},
        {'size': '中', 'used': 6, 'limit': 5},
        {'size': '大', 'used': 0, 'limit': 3},
        {'size': '特大', 'used': 1, 'limit': 1},
      ],
      'unknown': 2,
    });
    expect(carry.slots[1].over, isTrue);
    expect(carry.slots[3].over, isFalse);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CarryUsageRow(carry: carry)),
      ),
    );
    expect(find.text('所持品の枠'), findsOneWidget);
    expect(find.text('小 3/10'), findsOneWidget);
    expect(find.text('中 6/5'), findsOneWidget);
    expect(find.text('大 0/3'), findsOneWidget);
    expect(find.text('特大 1/1'), findsOneWidget);
    expect(find.text('サイズ不明 2'), findsOneWidget);
  });
}
