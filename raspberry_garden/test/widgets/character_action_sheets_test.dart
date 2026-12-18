import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/models/character.dart';
import 'package:raspberry_garden/pages/character_text_page.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/battle/battle_controls.dart';
import 'package:raspberry_garden/widgets/character/character_action_sheets.dart';
import 'package:raspberry_garden/widgets/character/character_text_view.dart';

const _status =
    '●基本\n【名前】ゾルファ\n●習得クラス\n剣士, 弓兵, 僧侶\n●設定クラス\n剣士\n●習得スキル\n火球, 治癒\n';
const _equipment =
    '✥ページ2\n●装備\n【右手】鉄剣, 【左手】\n【頭】, 【胴体】革鎧, 【脚/足】\n【アクセサリー1】, 【アクセサリー2】\n'
    '●能力値B\n【生命】3【精神】2\n●装備スキル\n火球\n●メモ\n';
const _inventory =
    '【所持金】12ジルダ\n《ジルダ銅貨》×12\n✥ページ2\n●装備\n鉄剣×1 10/10, 盾×1 8/8\n●素材\n薬草×3, 鉄鉱石×1\n●道具\n';

http.Response _json(Object data) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

AppSession _session() => AppSession(
  api: ApiClient(
    baseUrl: 'https://example.test',
    apiKey: 'KEY',
    httpClient: MockClient((req) async {
      final text = switch (req.url.path) {
        statusPath => _status,
        inventoryPath => _inventory,
        _ => '',
      };
      return _json({'name': 'ゾルファ', 'text': text, 'page': 2, 'currentPage': 2});
    }),
  ),
  userId: 'U1',
);

CharacterActions _actions(
  List<String> sent, {
  required Map<String, String> texts,
  bool onCurrentPage = true,
  bool busy = false,
}) => CharacterActions(
  busy: busy,
  page: 2,
  onCurrentPage: onCurrentPage,
  texts: {
    for (final e in texts.entries)
      e.key: CharacterText(name: 'ゾルファ', text: e.value),
  },
  send: (command) async => sent.add(command),
);

/// 文章を表示し、押した要素を [editor] の窓に渡す画面。
Widget _host(String text, CharacterEditor editor, CharacterActions actions) =>
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => SingleChildScrollView(
            child: CharacterTextView(
              text: text,
              canTap: editor.canTap,
              onTap: (tap) => editor.open(context, actions, tap),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('押せる要素は札になり、押すと見出しとラベルと値が渡る（空の欄は「なし」）', (tester) async {
    final taps = <CharacterTap>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CharacterTextView(
            text: _equipment,
            canTap: EquipmentEditor(_session()).canTap,
            onTap: taps.add,
          ),
        ),
      ),
    );

    await tester.tap(find.textContaining('鉄剣'));
    await tester.tap(find.textContaining('左手'));
    await tester.tap(find.text('火球'));
    await tester.tap(find.text('装備スキル'));
    expect(taps.map((t) => '${t.heading}|${t.label}|${t.value}'), [
      '装備|右手|鉄剣',
      '装備|左手|',
      '装備スキル|null|火球',
      '装備スキル|null|',
    ]);
    expect(find.textContaining('なし'), findsWidgets);
    // 能力値B は押せない（札にならない）。
    await tester.tap(find.textContaining('生命'));
    expect(taps, hasLength(4));
    expect(find.byIcon(Icons.edit_rounded), findsNWidgets(9));
  });

  testWidgets('所有品のアイテムを押すと、その数だけを変える', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(
      _host(
        _inventory,
        const InventoryEditor(),
        _actions(sent, texts: {inventoryPath: _inventory}),
      ),
    );
    // 所持金の行は押せない。
    expect(find.byIcon(Icons.edit_rounded), findsNWidgets(7));

    await tester.tap(find.text('薬草×3'));
    await tester.pumpAndSettle();
    expect(find.text('素材：薬草（ページ 2）'), findsOneWidget);
    await tester.tap(find.text('＋'));
    await tester.tap(find.text('＋'));
    await tester.pump();
    await tester.tap(find.text('5 個にする'));
    await tester.pumpAndSettle();
    expect(sent, ['?stgp 2 素材 薬草 2']);

    await tester.tap(find.text('鉄剣×1 10/10'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '0');
    await tester.pump();
    await tester.tap(find.text('0 個にする'));
    await tester.pumpAndSettle();
    expect(sent.last, '?stgp 2 装備 鉄剣 -1');
  });

  testWidgets('所有品の一覧の見出しを押すと、その一覧に新しいアイテムを入れる', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(
      _host(
        _inventory,
        const InventoryEditor(),
        _actions(sent, texts: {inventoryPath: _inventory}),
      ),
    );

    await tester.tap(find.text('道具'));
    await tester.pumpAndSettle();
    expect(find.text('道具に入れる（ページ 2）'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), '毒消し 草');
    await tester.enterText(find.byType(TextField).at(1), '2');
    await tester.pump();
    await tester.tap(find.text('入れる'));
    await tester.pump();
    expect(sent, isEmpty, reason: '空白を含む名前は送れない');

    await tester.enterText(find.byType(TextField).at(0), '毒消し');
    await tester.pump();
    await tester.tap(find.text('入れる'));
    await tester.pumpAndSettle();
    expect(sent, ['?stgp 2 道具 毒消し 2']);
  });

  testWidgets('設定クラスの見出しを押すと、習得クラスから付け外しする', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(
      _host(
        _status,
        const StatusEditor(),
        _actions(sent, texts: {statusPath: _status}),
      ),
    );
    // 押せるのは一覧の見出しと名前（習得クラス・設定クラス・習得スキル）。名前の欄は押せない。
    expect(find.byIcon(Icons.edit_rounded), findsNWidgets(9));

    await tester.tap(find.text('設定クラス'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(BattlePillButton, '弓兵'));
    await tester.pumpAndSettle();
    expect(sent, ['?add sta 設定クラス 弓兵']);

    await tester.tap(find.text('設定クラス'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(BattlePillButton, '剣士'));
    await tester.pumpAndSettle();
    expect(sent.last, '?remove sta 設定クラス 剣士');
  });

  testWidgets('設定クラスのクラスを押すと、そのクラスを外すか、ほかのクラスに替える', (tester) async {
    final batches = <List<String>>[];
    final actions = CharacterActions(
      busy: false,
      page: 1,
      texts: const {statusPath: CharacterText(name: 'ゾルファ', text: _status)},
      send: (command) async => batches.add([command]),
      sendAll: (commands) async => batches.add(commands),
    );
    await tester.pumpWidget(_host(_status, const StatusEditor(), actions));

    // 「剣士」は習得クラスの行にもあるので、設定クラスの札（後の方）を押す。
    await tester.tap(
      find.ancestor(of: find.text('剣士').last, matching: find.byType(InkWell)),
    );
    await tester.pumpAndSettle();
    expect(find.text('設定クラス：剣士'), findsOneWidget);
    // 替えられるのは、まだ付いていないクラスだけ。
    expect(find.widgetWithText(BattlePillButton, '剣士'), findsNothing);
    await tester.tap(find.widgetWithText(BattlePillButton, '僧侶'));
    await tester.pumpAndSettle();
    expect(batches, [
      ['?remove sta 設定クラス 剣士', '?add sta 設定クラス 僧侶'],
    ]);

    await tester.tap(
      find.ancestor(of: find.text('剣士').last, matching: find.byType(InkWell)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('外す'));
    await tester.pumpAndSettle();
    expect(batches.last, ['?remove sta 設定クラス 剣士']);
  });

  testWidgets('装備の欄を押すと、その欄だけを所有品の装備に付け替える・外す', (tester) async {
    final sent = <String>[];
    final editor = EquipmentEditor(_session());
    await tester.pumpWidget(
      _host(
        _equipment,
        editor,
        _actions(sent, texts: {equipmentPath: _equipment}),
      ),
    );

    await tester.tap(find.textContaining('左手'));
    await tester.pumpAndSettle();
    expect(find.text('左手：なし'), findsOneWidget);
    await tester.tap(find.widgetWithText(BattlePillButton, '盾'));
    await tester.pumpAndSettle();
    expect(sent, ['?set eqp 鉄剣 盾 - 革鎧 - - -']);

    await tester.tap(find.textContaining('胴体'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('外す'));
    await tester.pumpAndSettle();
    expect(sent.last, '?set eqp 鉄剣 - - - - - -');
  });

  testWidgets('装備スキルの見出しを押すと、習得スキルから付け外しする', (tester) async {
    final sent = <String>[];
    final editor = EquipmentEditor(_session());
    await tester.pumpWidget(
      _host(
        _equipment,
        editor,
        _actions(sent, texts: {equipmentPath: _equipment}),
      ),
    );

    await tester.tap(find.text('装備スキル'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(BattlePillButton, '治癒'));
    await tester.pumpAndSettle();
    expect(sent, ['?add eqp 装備スキル 治癒']);
  });

  testWidgets('所持品は、アイテムを押すとその数を変え、見出しで新しいアイテムを入れる（?inv）', (tester) async {
    const text = '✥ページ2\n●装備\n【右手】鉄剣\n●所持品\n薬草×3, 松明×1\n●武器威力\n';
    final sent = <String>[];
    await tester.pumpWidget(
      _host(
        text,
        EquipmentEditor(_session()),
        _actions(sent, texts: {equipmentPath: text}),
      ),
    );

    await tester.tap(find.text('薬草×3'));
    await tester.pumpAndSettle();
    expect(find.text('所持品：薬草'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '1');
    await tester.pump();
    await tester.tap(find.text('1 個にする'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('所持品'));
    await tester.pumpAndSettle();
    expect(find.text('所持品に入れる'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'ロープ');
    await tester.pump();
    await tester.tap(find.widgetWithText(BattlePillButton, '入れる'));
    await tester.pumpAndSettle();
    expect(sent, ['?inv 薬草 -2', '?inv ロープ 1']);
  });

  testWidgets('今のページではない装備を押しても、窓は開かず、切り替えの案内を出す', (tester) async {
    final sent = <String>[];
    final editor = EquipmentEditor(_session());
    await tester.pumpWidget(
      _host(
        _equipment,
        editor,
        _actions(
          sent,
          texts: {equipmentPath: _equipment},
          onCurrentPage: false,
        ),
      ),
    );

    await tester.tap(find.textContaining('鉄剣'));
    await tester.pump();
    expect(find.textContaining('先に「このページに切り替え」'), findsOneWidget);
    expect(find.text('外す'), findsNothing);
    expect(sent, isEmpty);
  });
  testWidgets('今の所有品のページに装備が無くても、ページをめくる・ほかの欄の装備・名前で付けられる', (tester) async {
    final sent = <String>[];
    final pages = <String?>[];
    final session = AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async {
          if (req.url.path == '/api/database/equipslots') {
            return _json({'slots': {}});
          }
          final page = req.url.queryParameters['page'];
          pages.add(page);
          // 今の所有品のページ（1）には装備が無く、2 にある。
          final text = page == '2'
              ? '✥ページ2\n●装備\n大剣×1 20/20\n●素材\n'
              : '✥ページ1\n●装備\n\n●素材\n薬草×3\n';
          return _json({
            'name': 'ゾルファ',
            'text': text,
            'page': int.parse(page ?? '1'),
            'currentPage': 1,
          });
        }),
      ),
      userId: 'U1',
    );
    await tester.pumpWidget(
      _host(
        _equipment,
        EquipmentEditor(session),
        _actions(sent, texts: {equipmentPath: _equipment}),
      ),
    );

    await tester.tap(find.textContaining('左手'));
    await tester.pumpAndSettle();
    expect(pages, [null]);
    expect(find.textContaining('このページの所有品に装備はありません'), findsOneWidget);
    // ほかの欄に付けている装備は、所有品に無くても選べる。
    expect(find.widgetWithText(BattlePillButton, '鉄剣'), findsOneWidget);
    expect(find.widgetWithText(BattlePillButton, '革鎧'), findsOneWidget);

    await tester.tap(find.byTooltip('所有品の次のページ'));
    await tester.pumpAndSettle();
    expect(pages.last, '2');
    expect(find.text('ページ 2'), findsOneWidget);
    await tester.tap(find.widgetWithText(BattlePillButton, '大剣'));
    await tester.pumpAndSettle();
    expect(sent, ['?set eqp 鉄剣 大剣 - 革鎧 - - -']);

    await tester.tap(find.textContaining('頭'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '鉄兜');
    await tester.pump();
    await tester.tap(find.widgetWithText(BattlePillButton, '付ける'));
    await tester.pumpAndSettle();
    expect(sent.last, '?set eqp 鉄剣 - 鉄兜 革鎧 - - -');
  });
  testWidgets('装備の欄には、アイテムデータの装備部位が合う所有品だけを出す', (tester) async {
    final asked = <List<String>>[];
    final session = AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async {
          if (req.url.path == '/api/database/equipslots') {
            asked.add(req.url.queryParametersAll['name'] ?? const []);
            return _json({
              'slots': {
                '鉄剣': ['片手'],
                '盾': ['片手'],
                '革鎧': ['胴体'],
              },
            });
          }
          return _json({
            'name': 'ゾルファ',
            'text': '✥ページ2\n●装備\n鉄剣×1 10/10, 革鎧×1 8/8, 謎の品×1 5/5\n●素材\n',
            'page': 2,
            'currentPage': 2,
          });
        }),
      ),
      userId: 'U1',
    );
    await tester.pumpWidget(
      _host(
        _equipment,
        EquipmentEditor(session),
        _actions(<String>[], texts: {equipmentPath: _equipment}),
      ),
    );

    await tester.tap(find.textContaining('頭'));
    await tester.pumpAndSettle();
    expect(asked, [
      ['鉄剣', '革鎧', '謎の品'],
    ]);
    // 頭に付けられない鉄剣・革鎧は出さず、データに無い謎の品は出す。
    expect(find.textContaining('合わないので出していません：鉄剣、革鎧'), findsOneWidget);
    expect(find.widgetWithText(BattlePillButton, '謎の品'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(Wrap).first,
        matching: find.widgetWithText(BattlePillButton, '革鎧'),
      ),
      findsNothing,
    );
  });

  testWidgets('ほかの欄と同じ装備も付けられる（アクセサリー1と2に同じ指輪など）', (tester) async {
    final sent = <String>[];
    const text =
        '●装備\n【右手】鉄剣, 【左手】\n【頭】, 【胴体】, 【脚/足】\n【アクセサリー1】指輪, 【アクセサリー2】\n';
    final session = AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient(
          (req) async => _json({
            'name': 'ゾルファ',
            'text': '●装備\n指輪×1 5/5, 鉄剣×1 10/10\n',
            'page': 1,
            'currentPage': 1,
          }),
        ),
      ),
      userId: 'U1',
    );
    await tester.pumpWidget(
      _host(
        text,
        EquipmentEditor(session),
        _actions(sent, texts: {equipmentPath: text}),
      ),
    );

    await tester.tap(find.textContaining('アクセサリー2'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(BattlePillButton, '指輪'));
    await tester.pumpAndSettle();
    expect(sent, ['?set eqp 鉄剣 - - - - 指輪 指輪']);

    // 左手にも、右手と同じ鉄剣を付けられる。
    await tester.tap(find.textContaining('左手'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(BattlePillButton, '鉄剣'));
    await tester.pumpAndSettle();
    expect(sent.last, '?set eqp 鉄剣 鉄剣 - - - 指輪 -');
  });
}
