import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/command_catalog.dart';
import 'package:raspberry_garden/widgets/command_list_sheet.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Align(alignment: Alignment.bottomCenter, child: child),
  ),
);

/// 一覧は長いので、押す項目が見えるまでスクロールしてから押す。
Future<void> _tapText(WidgetTester tester, String text) async {
  final target = find.text(text);
  await tester.scrollUntilVisible(target, 120, scrollable: find.byType(Scrollable).first);
  // 画面の端にかかったままでは押せないので、項目の全体が見える所まで寄せてから押す。
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pump();
}

/// 分類はたたんであるので、見出しを押して開く。
Future<void> _openCategory(WidgetTester tester, String title) async {
  await _tapText(tester, title);
  await tester.pumpAndSettle(); // 開いた見出しを上まで送り終えるのを待つ
}

Widget _sheet({
  List<String>? sent,
  List<String>? filled,
  List<String>? inserted,
}) => _host(
  CommandListSheet(
    categories: chatCommandCatalog,
    onSend: (v) => sent?.add(v),
    onFill: (v) => filled?.add(v),
    onInsert: (v) => inserted?.add(v),
  ),
);

void main() {
  testWidgets('そのまま送るコマンドは、押すとそのまま送る', (tester) async {
    final sent = <String>[];
    final filled = <String>[];
    await tester.pumpWidget(
      _host(
        CommandListSheet(
          categories: chatCommandCatalog,
          onSend: sent.add,
          onFill: filled.add,
        ),
      ),
    );

    await _openCategory(tester, '探索・戦闘');
    await _tapText(tester, '参加');

    expect(sent, ['?add party']);
    expect(filled, isEmpty);
  });

  testWidgets('名前などが要るコマンドは、入力欄に頭を入れて続きを打てるようにする', (tester) async {
    final sent = <String>[];
    final filled = <String>[];
    await tester.pumpWidget(
      _host(
        CommandListSheet(
          categories: chatCommandCatalog,
          onSend: sent.add,
          onFill: filled.add,
        ),
      ),
    );

    await _openCategory(tester, '探索・戦闘');
    await _tapText(tester, '探索を始める');

    expect(filled, ['?enc ']);
    expect(sent, isEmpty);
  });

  testWidgets('値を選ぶコマンドは、押すと番号が並び、番号を選んで送る', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(
      _host(
        CommandListSheet(
          categories: chatCommandCatalog,
          onSend: sent.add,
          onFill: (_) {},
        ),
      ),
    );

    await _openCategory(tester, '装備');
    await _tapText(tester, '装備ページを切り替え');
    await _tapText(tester, '2');

    expect(sent, ['?set eqppage 2']);
  });

  testWidgets('分類はたたんであり、見出しを押すと開く・もう一度押すとたたむ', (tester) async {
    await tester.pumpWidget(_sheet());
    expect(find.text('便利機能'), findsOneWidget);
    expect(find.text('コメントを表示'), findsNothing);

    await _openCategory(tester, '便利機能');
    expect(find.text('コメントを表示'), findsOneWidget);
    expect(find.text('?comment [テキスト]'), findsOneWidget); // 書き方も出す

    await _openCategory(tester, '便利機能');
    expect(find.text('コメントを表示'), findsNothing);

    // 開けるのは1つだけ（別の分類を開くと、前のはたたむ）
    await _openCategory(tester, '便利機能');
    await _openCategory(tester, 'データベース');
    await tester.pumpAndSettle();
    expect(find.text('コメントを表示'), findsNothing);
    expect(find.text('テキストを表示'), findsOneWidget);
  });

  testWidgets('上の欄で探すと、当てはまるものだけを開いて並べる', (tester) async {
    final filled = <String>[];
    await tester.pumpWidget(_sheet(filled: filled));
    await tester.enterText(find.byType(TextField), 'npc hp');
    await tester.pump();
    expect(find.text('NPCのHPを更新'), findsOneWidget);
    expect(find.text('便利機能'), findsNothing);
    await tester.tap(find.text('NPCのHPを更新'));
    await tester.pump();
    expect(filled, ['?npc hp ']);

    await tester.enterText(find.byType(TextField), 'みつからない');
    await tester.pump();
    expect(find.text('当てはまるコマンドがありません'), findsOneWidget);
  });

  testWidgets('ダイスの書き方は、入力欄に書き足す', (tester) async {
    final inserted = <String>[];
    await tester.pumpWidget(_sheet(inserted: inserted));
    await tester.enterText(find.byType(TextField), '[vitB]');
    await tester.pump();
    await tester.tap(find.text('生命ボーナス'));
    await tester.pump();
    expect(inserted, ['[生命B]']);
  });

  testWidgets('?chain は、1行に1つずつ書いて改行でつないで送る', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_sheet(sent: sent));
    await _openCategory(tester, '便利機能');
    await _tapText(tester, 'コマンドをつなげる');
    await tester.pumpAndSettle();
    expect(find.text('送る'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '?hp -10\n\n ?sp -5 ');
    await tester.pump();
    await tester.tap(find.text('送る'));
    await tester.pumpAndSettle();
    expect(sent, ['?chain\n?hp -10\n?sp -5']);
  });

  test('一覧は、ボットが受け付ける主なコマンドをすべて含む', () {
    final commands = {
      for (final category in chatCommandCatalog)
        for (final entry in category.entries) entry.command,
    };

    for (final command in [
      '?add sta 習得称号',
      '?stgp',
      '?stg',
      '?set eqp',
      '?set eqppage',
      '?set stgpage',
      '?set vit',
      '?set luk',
      '?set fire',
      '?set dark',
      '?set vitrate',
      '?set darkrate',
      '?show stgp',
      '?reset buff',
      '?set memo',
      '?chain',
      '?comment',
      '?show master res',
      '?master hp',
      '?master mp',
      '?r',
      '?rr',
      '?p',
      '?pp',
      '?durr',
      '?sevr',
      '?madr',
      '?dthr',
      '?show npc res',
      '?set npc res',
      '?npc hp',
      '?show npc res bon',
      '?show npc ele bon',
      '?set npc res bon',
      '?set npc ele bon',
      '?npc r',
      '武器R:',
      '武器2R:',
      '武器3R:',
      '[生命B]',
      '[闇属性B]',
      '幸運R',
      '闇属性R',
    ]) {
      expect(commands, contains(command), reason: command);
    }
  });
}
