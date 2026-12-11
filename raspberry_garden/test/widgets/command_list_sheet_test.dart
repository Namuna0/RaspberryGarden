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

    await _tapText(tester, '装備ページ');
    await _tapText(tester, '2');

    expect(sent, ['?set eqppage 2']);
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
    ]) {
      expect(commands, contains(command), reason: command);
    }
  });
}
