import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/rulebook.dart';
import 'package:raspberry_garden/pages/rules_page.dart';

List<RuleBook> _books() => [
  RuleBook.parse('基本', '''* ''❖1.1 ダイスについて❖''
ランダムな値を決めることをダイスロールと呼びます。
* ''❖1.2 行為判定❖''
成功率はステータスが高い程、成功しやすくなります。
'''),
  RuleBook.parse('戦闘', '''* ''❖1.1 戦闘について❖''
敵を撃退しましょう。
** ''❖1.3 降参について❖''
全滅ロールを行ってください。
 《チルピッピ》
'''),
];

Future<void> _pump(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(home: RulesPage(load: () async => _books())),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('タブで本を切り替えて読む', (tester) async {
    await _pump(tester);
    expect(find.text('1.1 ダイスについて'), findsOneWidget);
    await tester.tap(find.text('戦闘'));
    await tester.pumpAndSettle();
    expect(find.text('1.1 ダイスについて'), findsNothing);
    expect(find.text('1.3 降参について'), findsOneWidget);
    expect(find.text('《チルピッピ》'), findsOneWidget);
  });

  testWidgets('検索はすべての本から探し、開くとその本に戻る', (tester) async {
    await _pump(tester);
    await tester.enterText(find.byType(TextField), '全滅');
    await tester.pumpAndSettle();
    expect(find.text('1件'), findsOneWidget);
    expect(find.text('戦闘'), findsOneWidget);
    await tester.tap(find.text('この節を開く'));
    await tester.pumpAndSettle();
    expect(find.text('1件'), findsNothing);
    expect(find.text('1.3 降参について'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ないもの');
    await tester.pumpAndSettle();
    expect(find.text('見つかりませんでした。'), findsOneWidget);
  });

  testWidgets('目次から見出しを選ぶ', (tester) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('目次'));
    await tester.pumpAndSettle();
    expect(find.text('目次：基本'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(RuleContentsSheet),
        matching: find.text('1.2 行為判定'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('目次：基本'), findsNothing);
    expect(find.text('1.2 行為判定'), findsOneWidget);
  });

  testWidgets('読み込めないときはやり直せる', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: RulesPage(
          load: () async {
            calls++;
            if (calls == 1) throw StateError('x');
            return _books();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('ルールを読み込めませんでした。'), findsOneWidget);
    await tester.tap(find.text('もう一度読み込む'));
    await tester.pumpAndSettle();
    expect(find.text('1.1 ダイスについて'), findsOneWidget);
  });
}
