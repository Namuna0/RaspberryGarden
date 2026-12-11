import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/models/character.dart';
import 'package:raspberry_garden/pages/character_text_page.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/character/character_action_sheets.dart';

/// 下の操作（footer）だけを並べた画面。ボタンを押すと、それぞれの窓が開く。
Widget _footerHost(
  List<Widget> Function(BuildContext, CharacterActions) footer,
  CharacterActions actions,
) =>
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Align(
            alignment: Alignment.bottomCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: footer(context, actions),
            ),
          ),
        ),
      ),
    );

CharacterActions _actions({
  required List<String> sent,
  int page = 2,
  bool busy = false,
}) =>
    CharacterActions(
      busy: busy,
      page: page,
      texts: const {},
      send: (command) async => sent.add(command),
    );

void main() {
  testWidgets('アイテムを更新は、リストと名前と増減個数を入れて、今のページに送る', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_footerHost(inventoryFooter, _actions(sent: sent, page: 2)));

    await tester.tap(find.text('アイテムを更新'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('素材'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).at(0), '薬草');
    await tester.enterText(find.byType(TextField).at(1), '-3');
    await tester.pump();
    await tester.tap(find.text('更新する'));
    await tester.pumpAndSettle();

    expect(sent, ['?stgp 2 素材 薬草 -3']);
  });

  testWidgets('アイテムを更新は、名前が空、または個数が0のあいだは送れない', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_footerHost(inventoryFooter, _actions(sent: sent)));

    await tester.tap(find.text('アイテムを更新'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('素材'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).at(1), '0');
    await tester.pump();
    await tester.tap(find.text('更新する'));
    await tester.pumpAndSettle();

    expect(sent, isEmpty);
    expect(find.text('更新する'), findsOneWidget);
  });

  testWidgets('読み書きの最中は、アイテムを更新の窓を開けない', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_footerHost(inventoryFooter, _actions(sent: sent, busy: true)));

    await tester.tap(find.text('アイテムを更新'));
    await tester.pumpAndSettle();

    expect(find.text('更新する'), findsNothing);
    expect(sent, isEmpty);
  });

  testWidgets('称号を追加は、空白のない名前を習得称号に送る', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_footerHost(statusFooter, _actions(sent: sent)));

    await tester.tap(find.text('称号を追加'));
    await tester.pumpAndSettle();

    // 空白を含む名前は送れない（コマンドは空白で区切るため）。
    await tester.enterText(find.byType(TextField), '勇者 の剣');
    await tester.pump();
    await tester.tap(find.text('追加する'));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);

    await tester.enterText(find.byType(TextField), '勇者');
    await tester.pump();
    await tester.tap(find.text('追加する'));
    await tester.pumpAndSettle();

    expect(sent, ['?add sta 習得称号 勇者']);
  });

  testWidgets('装備の文章をまだ読んでいないあいだは、着脱の窓を開けない', (tester) async {
    final sent = <String>[];
    // 装備の文章（texts）が無いので、着脱は押せない。通信はしない。
    final session = AppSession(
      api: ApiClient(baseUrl: 'http://127.0.0.1:1', apiKey: 'test'),
      userId: 'test-user',
    );
    await tester.pumpWidget(
      _footerHost(
        (context, actions) => equipmentFooter(context, session, actions),
        _actions(sent: sent),
      ),
    );

    await tester.tap(find.text('着脱'));
    await tester.pumpAndSettle();

    expect(find.text('装備を着脱（ページ 2）'), findsNothing);
    expect(sent, isEmpty);
  });

  testWidgets('今のページではないページを見ているあいだは、着脱の窓を開けない', (tester) async {
    final sent = <String>[];
    final session = AppSession(
      api: ApiClient(baseUrl: 'http://127.0.0.1:1', apiKey: 'test'),
      userId: 'test-user',
    );
    final actions = CharacterActions(
      busy: false,
      page: 2,
      onCurrentPage: false,
      texts: const {equipmentPath: CharacterText(name: 'ゾルファ', text: '【右手】鉄剣')},
      send: (command) async => sent.add(command),
    );
    await tester.pumpWidget(
      _footerHost((context, a) => equipmentFooter(context, session, a), actions),
    );

    await tester.tap(find.text('着脱'));
    await tester.pumpAndSettle();

    expect(find.text('装備を着脱（ページ 2）'), findsNothing);
    expect(sent, isEmpty);
  });
}
