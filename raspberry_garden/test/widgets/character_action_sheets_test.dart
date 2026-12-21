import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/models/character.dart';
import 'package:raspberry_garden/pages/character_text_page.dart';
import 'package:raspberry_garden/services/beta_test_switch.dart';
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
  int? skillLimit,
}) => CharacterActions(
  busy: busy,
  page: 2,
  onCurrentPage: onCurrentPage,
  texts: {
    for (final e in texts.entries)
      e.key: CharacterText(name: 'ゾルファ', text: e.value, skillLimit: skillLimit),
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

/// 装備の付け替えを受けるサーバー。所有品の文章（ページごと）とアイテムデータの装備部位を返し、
/// 付け替え（/api/character/equip）の本文を [equips] に入れる。
AppSession _equipSession({
  required List<Map<String, dynamic>> equips,
  Map<String, List<String>> slots = const {},
  String Function(String? page)? inventory,
  List<String?>? pages,
  List<List<String>>? asked,
  List<Map<String, dynamic>>? classes,
  bool ok = true,
}) => AppSession(
  api: ApiClient(
    baseUrl: 'https://example.test',
    apiKey: 'KEY',
    httpClient: MockClient((req) async {
      if (req.url.path == '/api/database/equipslots') {
        asked?.add(req.url.queryParametersAll['name'] ?? const []);
        return _json({'slots': slots});
      }
      if (req.url.path == '/api/character/applied-class') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        classes?.add(body);
        return _json({
          'ok': true,
          'message': '',
          'record':
              '${body['add'] == true ? '?add' : '?remove'} sta 設定クラス ${body['name']}\n?set res bon 記録',
        });
      }
      if (req.url.path == '/api/character/equip') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        equips.add(body);
        return _json(
          ok
              ? {'ok': true, 'message': '', 'record': '?set eqp 記録\n装備を更新しました'}
              : {
                  'ok': false,
                  'message': '《${body['item']}》は【${body['slot']}】に付けられません。',
                  'record': '',
                },
        );
      }
      final page = req.url.queryParameters['page'];
      pages?.add(page);
      return _json({
        'name': 'ゾルファ',
        'text': inventory?.call(page) ?? _inventory,
        'page': int.parse(page ?? '1'),
        'currentPage': 1,
      });
    }),
  ),
  userId: 'U1',
);

/// 結果の窓を閉じる。
Future<void> _closeResult(WidgetTester tester) async {
  await tester.tap(find.text('閉じる'));
  await tester.pumpAndSettle();
}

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

  testWidgets('所有品のアイテムを、別のリストへ移せる（βテストスイッチが OFF でも）', (tester) async {
    BetaTestSwitch.enabled.value = false;
    addTearDown(() => BetaTestSwitch.enabled.value = true);
    final sent = <String>[];
    await tester.pumpWidget(
      _host(
        _inventory,
        const InventoryEditor(),
        _actions(sent, texts: {inventoryPath: _inventory}),
      ),
    );
    await tester.tap(find.text('薬草×3'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('別のリストへ移す'));
    await tester.pumpAndSettle();
    expect(find.text('薬草を別のリストへ移す（ページ 2）'), findsOneWidget);
    // 移す先を選ぶまでは送れない。今のリスト（素材）は選択肢に出さない
    expect(find.text('移す先のリストを選んでください'), findsOneWidget);
    expect(find.widgetWithText(BattlePillButton, '素材'), findsNothing);
    await tester.tap(find.widgetWithText(BattlePillButton, '道具'));
    await tester.pump();
    // 持っている数より多くは移せない
    await tester.enterText(find.byType(TextField), '4');
    await tester.pump();
    expect(find.text('1〜3 の数を入れてください'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '2');
    await tester.pump();
    await tester.tap(find.text('「道具」へ 2 個移す'));
    await tester.pumpAndSettle();
    // 先に移す先へ入れてから、もとのリストから減らす
    expect(sent, ['?stgp 2 道具 薬草 2', '?stgp 2 素材 薬草 -2']);
  });

  testWidgets('βテストスイッチが OFF なら、所有品は足せず、減らす・削除だけできる', (tester) async {
    BetaTestSwitch.enabled.value = false;
    addTearDown(() => BetaTestSwitch.enabled.value = true);
    final sent = <String>[];
    await tester.pumpWidget(
      _host(
        _inventory,
        const InventoryEditor(),
        _actions(sent, texts: {inventoryPath: _inventory}),
      ),
    );
    // 一覧の見出し（新しく入れる）は押せない
    await tester.tap(find.text('道具'));
    await tester.pumpAndSettle();
    expect(find.text('道具に入れる（ページ 2）'), findsNothing);

    await tester.tap(find.text('薬草×3'));
    await tester.pumpAndSettle();
    expect(find.textContaining('増やすことはできません'), findsOneWidget);
    // 今の個数より多くはできない
    expect(
      tester
          .widget<BattlePillButton>(find.widgetWithText(BattlePillButton, '＋'))
          .onTap,
      isNull,
    );
    await tester.enterText(find.byType(TextField), '5');
    await tester.pump();
    expect(find.text('5 個にする'), findsNothing);
    await tester.enterText(find.byType(TextField), '1');
    await tester.pump();
    await tester.tap(find.text('1 個にする'));
    await tester.pumpAndSettle();
    expect(sent, ['?stgp 2 素材 薬草 -2']);

    await tester.tap(find.text('鉄剣×1 10/10'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('削除する'));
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

  testWidgets('設定クラスの見出しを押すと、習得クラスから選んでサーバーに付け外しを頼み、結果を窓で出す', (tester) async {
    final sent = <String>[];
    final classes = <Map<String, dynamic>>[];
    await tester.pumpWidget(
      _host(
        _status,
        StatusEditor(_equipSession(equips: [], classes: classes)),
        _actions(sent, texts: {statusPath: _status}),
      ),
    );
    // 押せるのは一覧の見出しと名前（習得クラス・設定クラス・習得スキル）。名前の欄は押せない。
    expect(find.byIcon(Icons.edit_rounded), findsNWidgets(9));

    await tester.tap(find.text('設定クラス'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(BattlePillButton, '弓兵'));
    await tester.pumpAndSettle();
    expect(classes, [
      {'appUserId': 'U1', 'name': '弓兵', 'add': true},
    ]);
    // チャットのコマンドは直接送らない（能力値の反映もサーバーが行う）
    expect(sent, isEmpty);
    expect(find.text('設定クラスに「弓兵」を付ける：できました'), findsOneWidget);
    expect(find.textContaining('?set res bon 記録'), findsOneWidget);
    await _closeResult(tester);

    await tester.tap(find.text('設定クラス'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(BattlePillButton, '剣士'));
    await tester.pumpAndSettle();
    expect(classes.last, {'appUserId': 'U1', 'name': '剣士', 'add': false});
    await _closeResult(tester);
  });

  testWidgets('設定クラスのクラスを押すと、そのクラスを外すか、ほかのクラスに替える', (tester) async {
    final batches = <List<String>>[];
    final classes = <Map<String, dynamic>>[];
    final actions = CharacterActions(
      busy: false,
      page: 1,
      texts: const {statusPath: CharacterText(name: 'ゾルファ', text: _status)},
      send: (command) async => batches.add([command]),
      sendAll: (commands) async => batches.add(commands),
    );
    await tester.pumpWidget(
      _host(
        _status,
        StatusEditor(_equipSession(equips: [], classes: classes)),
        actions,
      ),
    );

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
    // 外してから付ける。結果は1つずつ窓で出す
    expect(classes, [
      {'appUserId': 'U1', 'name': '剣士', 'add': false},
    ]);
    await _closeResult(tester);
    expect(classes.last, {'appUserId': 'U1', 'name': '僧侶', 'add': true});
    await _closeResult(tester);
    expect(batches, isEmpty);

    await tester.tap(
      find.ancestor(of: find.text('剣士').last, matching: find.byType(InkWell)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('外す'));
    await tester.pumpAndSettle();
    expect(classes.last, {'appUserId': 'U1', 'name': '剣士', 'add': false});
    expect(classes.length, 3);
    await _closeResult(tester);
  });

  testWidgets('装備の欄を押すと、装備部位が合う所有品から選び、サーバーに付け替え・外しを頼んで結果を窓で出す', (
    tester,
  ) async {
    final sent = <String>[];
    final equips = <Map<String, dynamic>>[];
    final editor = EquipmentEditor(
      _equipSession(
        equips: equips,
        slots: const {
          '鉄剣': ['片手'],
          '盾': ['片手'],
          '革鎧': ['胴体'],
        },
      ),
    );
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
    // 「複部位装備」は自分では選ばない（複数の部位を使う装備を付けると、サーバーが入れる）
    expect(find.widgetWithText(BattlePillButton, '複部位装備'), findsNothing);
    await tester.tap(find.widgetWithText(BattlePillButton, '盾'));
    await tester.pumpAndSettle();
    expect(equips, [
      {'appUserId': 'U1', 'slot': '左手', 'item': '盾'},
    ]);
    expect(find.text('【左手】に《盾》を付ける：できました'), findsOneWidget);
    expect(find.textContaining('装備を更新しました'), findsOneWidget);
    await _closeResult(tester);

    await tester.tap(find.textContaining('胴体'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('外す'));
    await tester.pumpAndSettle();
    expect(equips.last, {'appUserId': 'U1', 'slot': '胴体', 'item': ''});
    expect(find.text('【胴体】を外す：できました'), findsOneWidget);
    await _closeResult(tester);
    // チャットのコマンド（?set eqp）は直接送らない
    expect(sent, isEmpty);
  });

  testWidgets('付けられなかったときは、理由を窓で出す', (tester) async {
    final equips = <Map<String, dynamic>>[];
    await tester.pumpWidget(
      _host(
        _equipment,
        EquipmentEditor(
          _equipSession(
            equips: equips,
            ok: false,
            slots: const {
              '盾': ['片手'],
            },
          ),
        ),
        _actions(<String>[], texts: {equipmentPath: _equipment}),
      ),
    );
    await tester.tap(find.textContaining('左手'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(BattlePillButton, '盾'));
    await tester.pumpAndSettle();
    expect(find.text('【左手】に《盾》を付ける：できませんでした'), findsOneWidget);
    expect(find.text('《盾》は【左手】に付けられません。'), findsOneWidget);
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

  testWidgets('装備スキルが上限まで付いていれば、新しく付けずに知らせる（外すのはできる）', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(
      _host(
        _equipment,
        EquipmentEditor(_session()),
        _actions(sent, texts: {equipmentPath: _equipment}, skillLimit: 1),
      ),
    );

    await tester.tap(find.text('装備スキル'));
    await tester.pumpAndSettle();
    expect(find.text('装備スキル 1/1（上限です）'), findsOneWidget);
    await tester.tap(find.widgetWithText(BattlePillButton, '治癒'));
    await tester.pumpAndSettle();
    expect(find.text('装備スキルは1個までです'), findsOneWidget);
    expect(sent, isEmpty);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    // 付いているものは外せる
    await tester.tap(find.widgetWithText(BattlePillButton, '火球'));
    await tester.pumpAndSettle();
    expect(sent, ['?remove eqp 装備スキル 火球']);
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
    final equips = <Map<String, dynamic>>[];
    final pages = <String?>[];
    final session = _equipSession(
      equips: equips,
      pages: pages,
      slots: const {
        '鉄剣': ['片手'],
        '革鎧': ['胴体'],
        '大剣': ['両手'],
      },
      // 今の所有品のページ（1）には装備が無く、2 にある。
      inventory: (page) => page == '2'
          ? '✥ページ2\n●装備\n大剣×1 20/20\n●素材\n'
          : '✥ページ1\n●装備\n\n●素材\n薬草×3\n',
    );
    await tester.pumpWidget(
      _host(
        _equipment,
        EquipmentEditor(session),
        _actions(<String>[], texts: {equipmentPath: _equipment}),
      ),
    );

    await tester.tap(find.textContaining('左手'));
    await tester.pumpAndSettle();
    expect(pages, [null]);
    expect(find.textContaining('このページの所有品に装備はありません'), findsOneWidget);
    // ほかの欄に付けている装備は、所有品に無くても選べる（装備部位が合うものだけ）。
    expect(find.widgetWithText(BattlePillButton, '鉄剣'), findsOneWidget);
    expect(find.widgetWithText(BattlePillButton, '革鎧'), findsNothing);

    await tester.tap(find.byTooltip('所有品の次のページ'));
    await tester.pumpAndSettle();
    expect(pages.last, '2');
    expect(find.text('ページ 2'), findsOneWidget);
    await tester.tap(find.widgetWithText(BattlePillButton, '大剣'));
    await tester.pumpAndSettle();
    expect(equips, [
      {'appUserId': 'U1', 'slot': '左手', 'item': '大剣'},
    ]);
    await _closeResult(tester);

    // 一覧に無い装備は名前で頼む（付けられるかはサーバーが装備部位で確かめる）
    await tester.tap(find.textContaining('頭'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '鉄兜');
    await tester.pump();
    await tester.tap(find.widgetWithText(BattlePillButton, '付ける'));
    await tester.pumpAndSettle();
    expect(equips.last, {'appUserId': 'U1', 'slot': '頭', 'item': '鉄兜'});
  });

  testWidgets('装備の欄には、アイテムデータの装備部位が合う所有品だけを出す（データに無いものも出さない）', (tester) async {
    final asked = <List<String>>[];
    final session = _equipSession(
      equips: [],
      asked: asked,
      slots: const {
        '鉄剣': ['片手'],
        '盾': ['片手'],
        '革鎧': ['胴体'],
        '全身鎧': ['胴体', '脚/足'],
      },
      inventory: (_) =>
          '✥ページ2\n●装備\n鉄剣×1 10/10, 革鎧×1 8/8, 全身鎧×1 9/9, 謎の品×1 5/5\n●素材\n',
    );
    await tester.pumpWidget(
      _host(
        _equipment,
        EquipmentEditor(session),
        _actions(<String>[], texts: {equipmentPath: _equipment}),
      ),
    );

    await tester.tap(find.textContaining('脚/足'));
    await tester.pumpAndSettle();
    expect(asked, [
      ['鉄剣', '革鎧', '全身鎧', '謎の品'],
    ]);
    // 脚/足に付けられるのは、装備部位に脚/足のある全身鎧だけ（付けると胴体に入る）
    expect(find.widgetWithText(BattlePillButton, '全身鎧'), findsOneWidget);
    expect(find.textContaining('合わないので出していません：鉄剣、革鎧、謎の品'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(Wrap).first,
        matching: find.widgetWithText(BattlePillButton, '革鎧'),
      ),
      findsNothing,
    );
  });

  testWidgets('ほかの欄と同じ装備も付けられる（アクセサリー1と2に同じ指輪など）', (tester) async {
    final equips = <Map<String, dynamic>>[];
    const text =
        '●装備\n【右手】鉄剣, 【左手】\n【頭】, 【胴体】, 【脚/足】\n【アクセサリー1】指輪, 【アクセサリー2】\n';
    final session = _equipSession(
      equips: equips,
      slots: const {
        '指輪': ['アクセサリー'],
        '鉄剣': ['片手'],
      },
      inventory: (_) => '●装備\n指輪×1 5/5, 鉄剣×1 10/10\n',
    );
    await tester.pumpWidget(
      _host(
        text,
        EquipmentEditor(session),
        _actions(<String>[], texts: {equipmentPath: text}),
      ),
    );

    await tester.tap(find.textContaining('アクセサリー2'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(BattlePillButton, '指輪'));
    await tester.pumpAndSettle();
    expect(equips, [
      {'appUserId': 'U1', 'slot': 'アクセサリー2', 'item': '指輪'},
    ]);
    await _closeResult(tester);

    // 左手にも、右手と同じ鉄剣を付けられる。
    await tester.tap(find.textContaining('左手'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(BattlePillButton, '鉄剣'));
    await tester.pumpAndSettle();
    expect(equips.last, {'appUserId': 'U1', 'slot': '左手', 'item': '鉄剣'});
  });
}
