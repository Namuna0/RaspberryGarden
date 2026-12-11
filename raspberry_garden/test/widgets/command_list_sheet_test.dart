import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/command_catalog.dart';
import 'package:raspberry_garden/widgets/command_list_sheet.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Align(alignment: Alignment.bottomCenter, child: child),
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

    await tester.tap(find.text('参加'));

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

    await tester.tap(find.text('探索を始める'));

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

    await tester.tap(find.text('装備ページ'));
    await tester.pump();
    await tester.tap(find.text('2'));

    expect(sent, ['?set eqppage 2']);
  });
}
