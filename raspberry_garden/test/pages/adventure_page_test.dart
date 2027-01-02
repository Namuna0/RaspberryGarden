import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/navigation/page_fade.dart';
import 'package:raspberry_garden/pages/adventure_page.dart';
import 'package:raspberry_garden/pages/battle_page.dart';
import 'package:raspberry_garden/widgets/adventure/facility_parts.dart';
import 'package:raspberry_garden/widgets/adventure/fallen_card.dart';
import 'package:raspberry_garden/widgets/battle/battle_controls.dart';
import 'package:raspberry_garden/widgets/battle/battle_field.dart';
import 'package:raspberry_garden/widgets/adventure/adventure_log_panel.dart';
import 'package:raspberry_garden/widgets/adventure/area_parts.dart';
import 'package:raspberry_garden/widgets/battle/battle_prompt_sheet.dart';
import 'package:raspberry_garden/widgets/data/data_card.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/character/character_login_form.dart';
import 'package:raspberry_garden/widgets/chat/chat_message_list.dart';

http.Response _json(Object? data, {int status = 200}) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, Object?> _adventure({
  Map<String, Object?>? prompt,
  bool battle = false,
  bool commonShop = false,
  Map<String, Object?>? result,
  List<Map<String, Object?>> gains = const [],
}) => {
  'name': 'ゾルファ',
  'area': {
    'name': 'アルゼーペン',
    'region': 'マーゼランド王国',
    'categories': ['町'],
    'town': true,
    'flavor': '潮風の香る、にぎやかな港の町。',
    'facilities': [
      {
        'name': '酒場宿',
        'actions': ['宿泊'],
      },
      {
        'name': '市場',
        'actions': ['購入'],
      },
      {
        'name': '鍛冶屋',
        'actions': ['修理・武器や防具を、旅の前にていねいに手入れしてもらえる鍛冶屋の親方の自慢の技'],
      },
    ],
    if (commonShop)
      'commonShop': [
        {
          'name': '共通商店：武器屋',
          'actions': ['購入'],
        },
      ],
  },
  'battle': battle,
  'channel': 'アルゼーペン',
  'areaChannel': true,
  'prompt': prompt,
  'result': result,
  'gains': gains,
};

const _menu = {
  'text': '<@1>\n>> 使用するスキルを選択してください。',
  'kind': 'choice',
  'forMe': true,
  'choices': [
    {'value': '1', 'label': '宿泊・酒場宿（50ジルダ）'},
    {'value': '2', 'label': '購入・市場・ポーション×1（20ジルダ）'},
    {'value': '3', 'label': '《ヒール》'},
    {'value': '4', 'label': '購入・市場・毒消し×1（15ジルダ）'},
  ],
  'buttons': [
    {'label': '取消', 'command': '?n', 'style': 'danger'},
  ],
};

const _declaration = {
  'text': '宿泊・酒場宿（50ジルダ）を宣言します。',
  'kind': 'declaration',
  'forMe': true,
  'buttons': [
    {'label': '宣言', 'command': '?y', 'style': 'primary'},
    {'label': '取消', 'command': '?n', 'style': 'danger'},
  ],
};

/// 宣言できること（/api/adventure/choices。チャンネルには出さずに読む）。
/// ここでは、Bot の案内に答えながら宣言するもの（stepwise）にして、案内の窓の動きを確かめる。
List<Map<String, Object?>> _choices({List<String> more = const []}) => [
  {'label': '宿泊・酒場宿（50ジルダ）', 'area': true, 'stepwise': true},
  {'label': '購入・市場・ポーション×1（20ジルダ）', 'area': true, 'stepwise': true},
  {'label': '《ヒール》', 'area': false, 'stepwise': true},
  {'label': '購入・市場・毒消し×1（15ジルダ）', 'area': true, 'stepwise': true},
  for (final label in more) {'label': label, 'area': true, 'stepwise': true},
];

/// 今の Bot の、宣言できることの1つ（宣言に要る入力の情報つき。1回で宣言する）。
/// 記録待ちの入手（記録先は所有品の7つのリストから選ぶ）。
const Map<String, Object?> _shell = {
  'item': '貝殻',
  'count': 1,
  'lists': ['装備', '貴重品', 'レシピ', '道具', '素材', '農業', 'ハウジング'],
};

/// 宣言の確認の窓で、スキルの詳細と同じ囲みに出した文章。
Finder _card(String text) =>
    find.byWidgetPredicate((w) => w is DataCard && w.text == text);

Map<String, Object?> _oneShot(
  String label, {
  bool area = true,
  bool stepwise = false,
  Map<String, Object?>? targets,
  List<Map<String, Object?>> options = const [],
  int rollChoices = 0,
  String preview = '',
  String detail = '',
  bool recipe = false,
  String service = '',
  String quest = '',
  int maxQuantity = 1,
  Map<String, Object?>? rate,
  String held = '',
}) => {
  'label': label,
  'area': area,
  'stepwise': stepwise,
  'number': false,
  'targets': targets,
  'dishes': <Object?>[],
  'options': options,
  'rollChoices': rollChoices,
  'preview': preview,
  'detail': detail,
  'recipe': recipe,
  'service': service,
  'quest': quest,
  'maxQuantity': maxQuantity,
  'rate': rate,
  'held': held,
};

class _Server {
  Map<String, Object?> adventure = _adventure();
  List<Map<String, Object?>> choices = _choices();
  List<Map<String, Object?>>? foodSets;

  /// 町で売れる所有品（/api/adventure/sale）。
  Map<String, Object?> sale = {'label': '販売・所有品', 'goods': <Object>[]};

  /// 今日の採取の残り回数（null なら数えていない）。
  int? gatherLeft;
  Map<String, String> unavailable = {};

  /// 今は納品できないクエストの全文（一覧の名前 → 全文）。
  Map<String, String> unavailableDetails = {};

  /// 今は宣言できない交換に適用されたレート（一覧の名前 → レート）。
  Map<String, Map<String, Object?>> unavailableRates = {};
  String choicesMessage = '';

  /// 《戦闘不能》などで行動できないときの知らせ。
  Map<String, Object?>? fallen;

  /// 冒険の画面の全滅ロール（/api/adventure/wipe）で送られたもの。
  final List<Map<String, dynamic>> wipes = [];

  /// 戦況（/api/battle/status）。冒険の画面の中で出す戦闘が読む。
  Map<String, Object?> battle = {'inCombat': false, 'actors': <Object>[]};

  /// 宣言できることを読んだ回数。
  int choiceReads = 0;
  int choicesStatus = 200;
  int adventureStatus = 200;
  List<Map<String, Object?>> messages = [];
  final List<String> sent = [];

  /// 参加する戦闘にいる人の名前（?add party と一緒に送られたもの）。
  final List<Object?> joins = [];

  /// 戦況を読んだときの問い合わせ。
  final List<Map<String, String>> battleQueries = [];

  /// ログから送った発言。
  final List<String> posted = [];

  /// 送られた操作に、Bot の代わりに返す。
  void Function(String command)? onCommand;

  /// 1回の宣言（/api/adventure/declare）で送られたもの。
  final List<Map<String, dynamic>> declares = [];

  /// 1回の宣言に、Bot の代わりに返す。無ければ処理済み（処理結果1行）。
  Map<String, Object?> Function(Map<String, dynamic> body)? onDeclare;

  /// 記録待ちの入手の記録（/api/character/gain）で送られたもの。
  final List<Map<String, dynamic>> gainPosts = [];

  /// 手動で記録済みとして外したもの（/api/character/gain/dismiss）。
  final List<Map<String, dynamic>> dismissPosts = [];

  AppSession session() => AppSession(
    api: ApiClient(
      baseUrl: 'https://example.test',
      apiKey: 'KEY',
      httpClient: MockClient((req) async {
        switch (req.url.path) {
          case '/api/adventure':
            return adventureStatus == 200
                ? _json(adventure)
                : _json({
                    'error': 'キャラクターにログインしてください。',
                  }, status: adventureStatus);
          case '/api/adventure/choices':
            choiceReads++;
            if (choicesStatus != 200) {
              return _json({'title': 'error'}, status: choicesStatus);
            }
            return _json({
              'choices': choices,
              'foodSets': ?foodSets,
              'message': choicesMessage,
              'gatherLeft': gatherLeft,
              'gatherLimit': 5,
              'fallen': fallen,
              'unavailable': [
                for (final e in unavailable.entries)
                  {
                    'label': e.key,
                    'reason': e.value,
                    'detail': unavailableDetails[e.key] ?? '',
                    'rate': unavailableRates[e.key],
                  },
              ],
            });
          case '/api/adventure/wipe':
            wipes.add(jsonDecode(req.body) as Map<String, dynamic>);
            fallen = null;
            return _json({
              'ok': true,
              'headline': '1d6(3) => 3\r\n全滅ロール：《救出》',
              'records': ['?set area アルゼーペン\nゾルファ：現在位置「アルゼーペン」を登録しました。'],
              'failure': null,
              'message': '',
            });
          case '/api/adventure/sale':
            return _json(sale);
          case '/api/adventure/command':
            final post = jsonDecode(req.body) as Map<String, dynamic>;
            final command = post['message'] as String;
            sent.add(command);
            joins.add(post['with']);
            onCommand?.call(command);
            return _json({'ok': true});
          case '/api/adventure/declare':
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            declares.add(body);
            return _json(
              onDeclare?.call(body) ??
                  {
                    'status': 'done',
                    'log': ['${body['label']}：処理しました'],
                  },
            );
          case '/api/character/gain':
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            gainPosts.add(body);
            // 記録したら、記録待ちから外す
            adventure = {...adventure, 'gains': <Map<String, Object?>>[]};
            return _json({
              'ok': true,
              'message': '',
              'record':
                  '?stg ${body['list']} ${body['item']} 1\n【キャラクター】ゾルファ\n✥ページ1\n${body['item']}×${gainPosts.length - 1} → ${gainPosts.length}',
              'gains': <Map<String, Object?>>[],
            });
          case '/api/character/gain/dismiss':
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            dismissPosts.add(body);
            adventure = {...adventure, 'gains': <Map<String, Object?>>[]};
            return _json({
              'ok': true,
              'message':
                  '${body['item']}×2を記録待ちから外しました（手動で記録済み）。データベースは変更していません。',
              'record': '',
              'gains': <Map<String, Object?>>[],
            });
          case '/api/adventure/send':
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            posted.add(body['message'] as String);
            messages = [
              ...messages,
              {
                'user': '【Raspberry Garden】ゾルファ',
                'content': body['message'],
                'time': '2026-12-12T00:01:00Z',
                'fromApp': true,
              },
            ];
            return _json({'ok': true});
          case '/api/adventure/log':
            return _json({'channel': 'アルゼーペン', 'messages': messages});
          case '/api/battle/status':
            battleQueries.add(req.url.queryParameters);
            return _json(battle);
          default:
            return _json(null, status: 404);
        }
      }),
    ),
    userId: 'U1',
  );
}

Future<void> _settle(WidgetTester tester, [int steps = 50]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// 「宣言できること」の入口（スキルを宣言など）を押して、一覧の窓を開く。
Future<void> _openList(WidgetTester tester, String title) async {
  final entry = find.text(title);
  await tester.scrollUntilVisible(entry, 200);
  await tester.pump();
  await tester.tap(entry);
  await _settle(tester, 10);
}

void main() {
  testWidgets('町のエリアの名前・地方・町の印・説明・施設を出す', (tester) async {
    final server = _Server();
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    expect(find.text('アルゼーペン'), findsOneWidget);
    expect(find.text('マーゼランド王国'), findsOneWidget);
    expect(find.text('町'), findsOneWidget);
    expect(find.text('✿ ゾルファ が滞在中'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('町の施設'), 200);
    expect(find.text('潮風の香る、にぎやかな港の町。'), findsOneWidget);
    expect(find.text('酒場宿'), findsOneWidget);
    expect(find.text('市場'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('エリアを移ったら一番上に戻し、同じエリアの読み直しではスクロールを動かさない', (tester) async {
    final server = _Server()..adventure = _adventure(commonShop: true);
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    ScrollPosition position() => tester
        .state<ScrollableState>(
          find
              .ancestor(
                of: find.byType(AreaCard, skipOffstage: false).first,
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;
    await tester.drag(find.byType(RefreshIndicator), const Offset(0, -400));
    await _settle(tester, 20);
    final scrolled = position().pixels;
    expect(scrolled, greaterThan(100));

    // 同じエリアのまま中身が変わっても、読んでいる位置は動かさない
    server.adventure = _adventure(commonShop: true, gains: [_shell]);
    await _settle(tester, 60);
    expect(position().pixels, scrolled);

    server.adventure = {
      ...server.adventure,
      'area': {
        ...server.adventure['area'] as Map<String, Object?>,
        'name': 'ルケルケ島',
      },
    };
    await _settle(tester, 60);
    expect(position().pixels, 0);
    expect(find.text('ルケルケ島'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('エリア効果・治安レベルなど、エリアのルールを出す', (tester) async {
    final server = _Server();
    server.adventure = {
      ...server.adventure,
      'area': {
        ...server.adventure['area'] as Map<String, Object?>,
        'rules': [
          {'name': 'エリア効果', 'text': '《エルフ語》を習得していない場合、進入不可'},
          {'name': '治安レベル', 'text': '平静（1）'},
        ],
      },
    };
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    await tester.scrollUntilVisible(find.text('平静（1）'), 200);
    expect(find.text('【エリア効果】'), findsOneWidget);
    expect(find.text('《エルフ語》を習得していない場合、進入不可'), findsOneWidget);
    expect(find.text('【治安レベル】'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('宣言できることはチャンネルに出さずに読み、エリアの説明・施設・宣言できること・パーティーの順に並べる', (
    tester,
  ) async {
    final server = _Server();
    server.onCommand = (command) {
      if (command == '?dec 《ヒール》') {
        server.adventure = _adventure(
          prompt: {..._declaration, 'text': '《ヒール》を宣言します。'},
        );
      }
      if (command == '?y') server.adventure = _adventure();
    };
    // 並びを確かめるため、全部が入る高さにする
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    // 読むだけで、操作（?dec の一覧）は送らない
    expect(server.choiceReads, greaterThanOrEqualTo(1));
    expect(server.sent, isEmpty);
    expect(find.text('できることを見る'), findsNothing);
    expect(find.text('さいきんのできごと'), findsNothing);

    double top(String text) => tester.getTopLeft(find.text(text).first).dy;

    final hero = tester.getBottomLeft(find.byType(AreaHero)).dy;
    expect(top('このエリアについて'), greaterThan(hero));
    expect(top('酒場宿'), greaterThan(top('このエリアについて')));
    expect(top('宣言できること'), greaterThan(top('酒場宿')));
    expect(top('パーティー'), greaterThan(top('宣言できること')));

    // 施設のボタンで扱う宿泊・お買い物は、宣言できることには出さない
    expect(find.text('酒場宿に泊まる'), findsNothing);
    expect(find.text('ポーション×1'), findsNothing);
    // スキルは数が多いので、入口だけを出し、押すと戦闘と同じ窓の一覧から選ぶ。使えるものが無い種類は押せない
    expect(find.text('《ヒール》'), findsNothing);
    expect(find.text('使えるスキル：1'), findsOneWidget);
    expect(find.text('今使えるアイテムはありません'), findsOneWidget);
    await tester.tap(find.text('アイテムを宣言'));
    await _settle(tester, 10);
    expect(find.byType(BottomSheet), findsNothing);
    await _openList(tester, 'スキルを宣言');
    expect(find.text('使用するスキルを選択してください。'), findsOneWidget);
    expect(server.sent, isEmpty);

    await tester.tap(find.text('《ヒール》'));
    await _settle(tester);
    expect(server.sent, ['?dec 《ヒール》']);
    // 宣言の確認は窓で開く
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(_card('《ヒール》を宣言します。'), findsOneWidget);

    await tester.tap(find.text('宣言'));
    await _settle(tester);
    expect(server.sent, ['?dec 《ヒール》', '?y']);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('さいきんのできごと'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Bot が処理し終えて返事をしたら、待たずに次の案内を出す', (tester) async {
    final server = _Server();
    server.onCommand = (command) {
      if (command == '?dec 《ヒール》') {
        server.adventure = _adventure(
          prompt: {..._declaration, 'text': '《ヒール》を宣言します。'},
        );
      }
      if (command == '?y') server.adventure = _adventure();
    };
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await _openList(tester, 'スキルを宣言');
    await tester.tap(find.text('《ヒール》'));
    // 以前は送ってから 0.25 秒待って読み直していた。今は返事のすぐ後に読み直す
    await _settle(tester, 4);
    expect(_card('《ヒール》を宣言します。'), findsOneWidget);

    await tester.tap(find.text('宣言'));
    await _settle(tester, 6);
    expect(server.sent, ['?dec 《ヒール》', '?y']);
    expect(find.byType(BottomSheet), findsNothing);
    // 結果が見えたら、続けて次の宣言を送れる（以前は 1.75 秒のあいだ送れなかった）
    await tester.tap(find.text('スキルを宣言'));
    await _settle(tester, 8);
    await tester.tap(find.text('《ヒール》'));
    await _settle(tester, 4);
    expect(server.sent, ['?dec 《ヒール》', '?y', '?dec 《ヒール》']);
    await _settle(tester, 60);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('宣言の続きは、窓を閉じても画面の下に「続きを開く」を出し続ける', (tester) async {
    final server = _Server()..adventure = _adventure(prompt: _declaration);
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    expect(find.byType(BottomSheet), findsOneWidget);

    // 窓を閉じる（外を押す）
    await tester.tapAt(const Offset(20, 20));
    await _settle(tester, 10);
    expect(find.byType(BottomSheet), findsNothing);
    final open = find.textContaining('続きを開く');
    expect(open, findsOneWidget);
    // 画面の下（ログの印の上）にあり、スクロールしなくても見える
    final pageHeight = tester.getSize(find.byType(AdventurePage)).height;
    expect(tester.getTopLeft(open).dy, greaterThan(pageHeight * 0.75));
    expect(
      tester.getTopLeft(open).dy,
      lessThan(tester.getTopLeft(find.text('ログ')).dy),
    );

    await tester.tap(open);
    await _settle(tester, 10);
    expect(find.byType(BottomSheet), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('採取は、終わったら「続けて採取する」で同じ採取を宣言の確認なしで続けられる', (tester) async {
    final server = _Server()..choices = _choices(more: ['採取・浜辺の貝殻']);
    var gathered = 0;
    server.onCommand = (command) {
      if (command == '?dec 採取・浜辺の貝殻') {
        server.adventure = _adventure(
          prompt: {..._declaration, 'text': '採取・浜辺の貝殻を宣言します。'},
        );
      }
      if (command == '?y') {
        server.adventure = _adventure();
        // 2回目で今日の回数を使い切る
        if (++gathered == 2) server.choices = _choices();
      }
    };
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    expect(find.textContaining('続けて採取する'), findsNothing);

    final gather = find.text('浜辺の貝殻');
    await tester.scrollUntilVisible(gather, 200);
    await tester.pump();
    await tester.tap(gather);
    await _settle(tester);
    // 1回目は、いつもどおり宣言の確認の窓で宣言する
    expect(_card('採取・浜辺の貝殻を宣言します。'), findsOneWidget);
    await tester.tap(find.text('宣言'));
    await _settle(tester);
    expect(server.sent, ['?dec 採取・浜辺の貝殻', '?y']);

    final again = find.text('続けて採取する（浜辺の貝殻）');
    expect(again, findsOneWidget);
    await tester.tap(again);
    await _settle(tester, 80);
    // 2回目からは、宣言の確認を窓なしで済ませる
    expect(server.sent, ['?dec 採取・浜辺の貝殻', '?y', '?dec 採取・浜辺の貝殻', '?y']);
    expect(find.byType(BottomSheet), findsNothing);
    // もう採取できなくなったら、ボタンは消える
    expect(find.textContaining('続けて採取する'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('支払いのある宿泊・採取は、今の所持金と予定の所持金をサーバーに数えてもらい、続けての採取でも確認を出す', (
    tester,
  ) async {
    const inn = '宿泊・酒場宿（6ジルダ）';
    const gather = '採取・聖堂・共用井戸';
    const held = '【今持っている数】\n【所持金】432ジルダ';
    String counts(Object? times) =>
        '【今持っている数 → 予定の数${times == null ? '' : '（$times回分）'}】\n【所持金】432ジルダ → …';
    final server = _Server()
      ..gatherLeft = 5
      ..choices = [
        _oneShot(inn, service: 'recovery', preview: '古い文章', held: held),
        _oneShot(gather, service: 'gathering', preview: '古い文章', held: held),
      ]
      ..onDeclare = (body) => body['preview'] == true
          ? {
              'status': 'confirm',
              'message': '戦士：${body['label']}\n${counts(body['times'])}',
            }
          : {
              'status': 'done',
              'log': ['処理しました'],
            };
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await tester.scrollUntilVisible(find.text('宿泊'), 200);
    await tester.pump();
    await tester.tap(find.text('宿泊'));
    await _settle(tester, 10);
    expect(_card('戦士：$inn\n${counts(null)}'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await _settle(tester, 10);
    expect(server.declares.single['preview'], isTrue);

    final well = find.textContaining('共用井戸');
    await tester.scrollUntilVisible(well, 200);
    await tester.pump();
    await tester.tap(well.first);
    await _settle(tester, 10);
    // 回数を先に聞かず、まず宣言の内容を1回分の予定で出す。回数はその窓の中で選び、予定の数を選んだ回数分に直す
    expect(server.declares.last.containsKey('times'), isFalse);
    expect(_card('戦士：$gather\n${counts(null)}'), findsOneWidget);
    expect(find.text('続けて採取する回数（今日の残り5/5回）'), findsOneWidget);
    await tester.tap(find.text('3回'));
    await _settle(tester, 10);
    expect(server.declares.last['times'], 3);
    expect(_card('戦士：$gather\n${counts(3)}'), findsOneWidget);
    // 1回に戻すと、予定の数も戻る
    await tester.tap(find.text('1回'));
    await _settle(tester, 10);
    expect(server.declares.last['times'], 1);
    await tester.tap(find.text('3回'));
    await _settle(tester, 10);
    server.declares.clear();
    await tester.tap(find.text('宣言'));
    await _settle(tester, 40);
    expect(server.declares, hasLength(3));
    expect(server.declares.any((d) => d.containsKey('times')), isFalse);

    // 「続けて採取する」でも、支払う前に確認を出す
    server.declares.clear();
    await tester.tap(find.text('続けて採取する'));
    await _settle(tester, 20);
    expect(server.declares.single['preview'], isTrue);
    expect(_card('戦士：$gather\n${counts(null)}'), findsOneWidget);
    expect(find.textContaining('続けて採取する回数'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('今の Bot には、確認を手元の窓で済ませて1回で宣言し、取消は送らない', (tester) async {
    final server = _Server()
      ..choices = [_oneShot('宿泊・酒場宿（50ジルダ）', preview: 'ゾルファ：宿泊・酒場宿\n対象：ゾルファ')];
    server.onDeclare = (body) {
      server.choices = [_oneShot('宿泊・酒場宿（50ジルダ）')];
      return {
        'status': 'done',
        'log': ['ゾルファ：《宿泊・酒場宿》'],
        'records': ['ゾルファ：【HP】10 → 20、50ジルダを支払い'],
        'resultId': '7',
      };
    };
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await tester.scrollUntilVisible(find.text('宿泊'), 200);
    await tester.pump();
    await tester.tap(find.text('宿泊'));
    await _settle(tester, 10);
    // 宣言の確認は手元で、Bot の案内と同じ窓（宣言・取消）。処理予定（Bot が一覧と一緒に送ったもの）を出す
    expect(find.byType(BattlePromptSheet), findsOneWidget);
    expect(_card('ゾルファ：宿泊・酒場宿\n対象：ゾルファ'), findsOneWidget);
    // 取消はサーバーに何も送らない
    await tester.tap(find.text('取消'));
    await _settle(tester, 10);
    expect(server.declares, isEmpty);
    expect(server.sent, isEmpty);

    await tester.tap(find.text('宿泊'));
    await _settle(tester, 10);
    await tester.tap(find.text('宣言'));
    await _settle(tester, 10);
    // 1回で宣言し、?dec・?y は送らない
    expect(server.declares.single['label'], '宿泊・酒場宿（50ジルダ）');
    expect(server.declares.single['appUserId'], 'U1');
    expect(server.sent, isEmpty);
    // 結果の窓に、処理結果とデータベースに記録した内容を出す
    expect(find.text('処理結果'), findsOneWidget);
    expect(
      find.text('ゾルファ：《宿泊・酒場宿》\n\n✥記録した内容\nゾルファ：【HP】10 → 20、50ジルダを支払い'),
      findsOneWidget,
    );
    // 採取ではないので、「続けて採取する」は出さない
    expect(find.text('続けて採取する'), findsNothing);
    await tester.tap(find.text('閉じる'));
    await _settle(tester, 10);
    expect(find.byType(BottomSheet), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('記録のコマンドが断られたら、理由と取り消した記録を窓で見せる', (tester) async {
    final server = _Server()..choices = [_oneShot('宿泊・酒場宿（50ジルダ）')];
    server.onDeclare = (body) => {
      'status': 'error',
      'message': '「?coin -50」を実行できませんでした。\nお金が足りません。',
      'records': ['?coin -50\nお金が足りません。'],
    };
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    await tester.scrollUntilVisible(find.text('宿泊'), 200);
    await tester.pump();
    await tester.tap(find.text('宿泊'));
    await _settle(tester, 10);
    await tester.tap(find.text('宣言'));
    await _settle(tester, 10);
    expect(find.textContaining('✥宣言できませんでした'), findsOneWidget);
    expect(find.textContaining('?coin -50\nお金が足りません。'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await _settle(tester, 10);
    expect(find.byType(BottomSheet), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('対象は手元で選び、サーバーが足りない入力を返したら答えて送り直す', (tester) async {
    final server = _Server()
      ..choices = [
        _oneShot(
          '《ヒール》',
          area: false,
          targets: {
            'kind': 'targets',
            'title': '対象を選択してください。',
            'choices': [
              {'value': 'ゾルファ', 'label': 'ゾルファ'},
              {'value': 'ミナ', 'label': 'ミナ'},
            ],
            'max': 1,
          },
        ),
      ];
    server.onDeclare = (body) => body['option'] == null
        ? {
            'status': 'need',
            'need': {
              'kind': 'option',
              'title': '使用方法を選択してください。',
              'choices': [
                {'value': '0', 'label': 'ミナ, 杖'},
                {'value': '1', 'label': 'ミナ, 素手'},
              ],
            },
          }
        : {
            'status': 'done',
            'log': ['ミナ：HP 5→15'],
          };
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await _openList(tester, 'スキルを宣言');
    await tester.tap(find.text('《ヒール》'));
    await _settle(tester, 10);
    // 対象は Bot の案内と同じ窓・同じ文面で選ぶ
    expect(find.text('《ヒール》\n対象を選択してください。'), findsOneWidget);
    // 取消すと、戦闘と同じくスキルの一覧に戻る（窓は開いたまま）。何も送らない
    await tester.tap(find.text('取消'));
    await _settle(tester, 10);
    expect(find.textContaining('使用するスキルを選択してください'), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(server.declares, isEmpty);
    await tester.tap(find.text('《ヒール》'));
    await _settle(tester, 10);
    await tester.tap(find.text('ミナ'));
    await _settle(tester, 10);
    expect(find.textContaining('対象：ミナ'), findsOneWidget);
    await tester.tap(find.text('宣言'));
    await _settle(tester, 10);
    expect(server.declares.single['targets'], ['ミナ']);
    // 対象で変わる使用方法は、サーバーに聞かれてから選ぶ
    expect(find.text('《ヒール》\n使用方法を選択してください。'), findsOneWidget);
    await tester.tap(find.text('ミナ, 素手'));
    await _settle(tester, 10);
    expect(server.declares.length, 2);
    expect(server.declares.last['targets'], ['ミナ']);
    expect(server.declares.last['option'], 1);
    // 記録した内容が無くても、結果の窓は出す
    expect(
      find.text('ミナ：HP 5→15\n\n✥記録した内容\nアイテム・ジルダ・HPなどの増減はありません。'),
      findsOneWidget,
    );
    await tester.tap(find.text('閉じる'));
    await _settle(tester, 10);
    expect(find.byType(BottomSheet), findsNothing);
    expect(server.sent, isEmpty);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('食事のセット効果は、内容の一覧から選び、食べ物を選んで確認してから1回宣言する', (tester) async {
    const label = '食事セット効果・質素な食事';
    final server = _Server()
      ..choices = [
        {..._oneShot(label), 'recipe': true, 'kind': 'mealSet'},
        _oneShot('《ヒール》', area: false),
      ]
      ..foodSets = [
        {
          'label': label,
          'name': '質素な食事',
          'requirement': '〈メインディッシュ〉+〈飲み物〉、合計グレード☆5以上',
          'effect': '経験値+4, 決意+4',
          'reason': null,
        },
        {
          'label': '食事セット効果・富豪の食事',
          'name': '富豪の食事',
          'requirement': '合計グレード☆15',
          'effect': '経験値+7, 決意+7',
          'reason': '合計グレードが足りません。',
        },
        {
          'label': '食事・酒場宿・海風酒場の定番ディナー',
          'facility': '酒場宿',
          'name': '海風酒場の定番ディナー',
          'requirement': '〈NPCメインディッシュ〉+〈NPC飲み物〉、6ジルダから',
          'effect': '経験値+2, 決意+2',
          'reason': '',
        },
      ];
    Map<String, Object?> dish(String category, List<String> names) => {
      'status': 'need',
      'need': {
        'kind': 'dish',
        'category': category,
        'title': '〈$category〉を選択してください。',
        'choices': [
          for (final n in names) {'value': '$category・$n', 'label': n},
        ],
      },
    };
    server.onDeclare = (body) => switch ((body['dishes'] as List?)?.length) {
      null || 0 => dish('メインディッシュ', ['焼き鳥☆2', '鹿のソテー☆4']),
      1 => dish('飲み物', ['みかんジュース☆3']),
      _ when body['preview'] == true => {
        'status': 'confirm',
        'once': true,
        'message': '【使う食べ物】《鹿のソテー》×1, 《みかんジュース》×1',
      },
      _ => {
        'status': 'done',
        'log': ['ゾルファ：食事セット効果《質素な食事》'],
      },
    };
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    // 一覧には入口だけを出し、セット効果の1つずつは並べない。施設の食事のものは、ここには出さない
    expect(find.text(label), findsNothing);
    await tester.tap(find.text('セット効果').last);
    await _settle(tester, 10);
    expect(find.text('《海風酒場の定番ディナー》'), findsNothing);
    expect(find.text('《質素な食事》'), findsOneWidget);
    expect(find.textContaining('経験値+7, 決意+7'), findsOneWidget);
    expect(find.text('合計グレードが足りません。'), findsOneWidget);
    // 今は選べないものは、押しても何も起きない
    await tester.tap(find.text('《富豪の食事》'));
    await _settle(tester, 10);
    expect(server.declares, isEmpty);
    expect(find.text('《質素な食事》'), findsOneWidget);

    await tester.tap(find.text('《質素な食事》'));
    await _settle(tester, 10);
    await tester.tap(find.text('鹿のソテー☆4'));
    await _settle(tester, 10);
    await tester.tap(find.text('みかんジュース☆3'));
    await _settle(tester, 10);
    // 1日に1回なので、続ける回数は聞かない
    expect(find.textContaining('回数を選択してください'), findsNothing);
    expect(find.textContaining('《鹿のソテー》×1'), findsOneWidget);
    expect(server.declares.every((d) => d['preview'] == true), isTrue);
    await tester.tap(find.text('宣言'));
    await _settle(tester, 10);
    final declared = server.declares.where((d) => d['preview'] != true);
    expect(declared.single['label'], label);
    expect(declared.single['dishes'], ['メインディッシュ・鹿のソテー☆4', '飲み物・みかんジュース☆3']);
    expect(find.textContaining('食事セット効果《質素な食事》'), findsWidgets);
    expect(server.sent, isEmpty);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('食事のできる施設には「セット効果」を出し、その施設の食事のセット効果を先に並べる', (tester) async {
    const label = '食事・酒場宿・海風酒場の定番ディナー';
    Map<String, Object?> set(String label, String name, String facility) => {
      'label': label,
      'facility': facility,
      'name': name,
      'requirement': '〈飲み物〉',
      'effect': '経験値+2, 決意+2',
      'reason': '',
    };
    final server = _Server()
      ..choices = [_oneShot(label, preview: 'ゾルファ：$label')]
      ..foodSets = [
        set('食事セット効果・質素な食事', '質素な食事', ''),
        set(label, '海風酒場の定番ディナー', '酒場宿'),
        set('食事・別の店・昼の膳', '昼の膳', '別の店'),
      ];
    (server.adventure['area']! as Map)['facilities'] = [
      {
        'name': '酒場宿',
        'actions': ['宿泊', '食事'],
        'details': [
          {'name': '食事', 'kind': 'meal', 'text': ''},
        ],
      },
      {
        'name': '市場',
        'actions': ['購入'],
      },
    ];
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    // 食事のできる施設（1つ）と、宣言できることの枠（1つ）
    expect(find.text('セット効果'), findsNWidgets(2));
    await tester.tap(find.text('セット効果').first);
    await _settle(tester, 10);
    final own = find.text('《海風酒場の定番ディナー》');
    expect(own, findsOneWidget);
    expect(
      tester.getTopLeft(own).dy,
      lessThan(tester.getTopLeft(find.text('《質素な食事》')).dy),
    );
    expect(find.text('《昼の膳》'), findsNothing);
    await tester.tap(own);
    await _settle(tester, 10);
    expect(_card('ゾルファ：$label'), findsOneWidget);
    await tester.tap(find.text('宣言'));
    await _settle(tester, 10);
    expect(server.declares.single['label'], label);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('選べる食事のセット効果が1つも無ければ、「セット効果」は押せない', (tester) async {
    Map<String, Object?> set(String name, String facility, String reason) => {
      'label': '食事・$name',
      'facility': facility,
      'name': name,
      'requirement': '〈飲み物〉',
      'effect': '経験値+2',
      'reason': reason,
    };
    final server = _Server()
      ..foodSets = [
        set('質素な食事', '', '所持品に〈飲み物〉がありません。'),
        set('豪華な食事', '', '所持品に〈メインディッシュ〉がありません。'),
        set('定番ディナー', '酒場宿', 'ジルダが足りません。'),
        set('昼の膳', '別の店', ''),
      ];
    Map<String, Object?> eatery(String name) => {
      'name': name,
      'actions': ['食事'],
      'details': [
        {'name': '食事', 'kind': 'meal', 'text': ''},
      ],
    };
    (server.adventure['area']! as Map)['facilities'] = [
      eatery('酒場宿'),
      eatery('別の店'),
    ];
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    // 酒場宿・別の店・宣言できることの枠。選べるもののある「別の店」だけが開く
    expect(find.text('セット効果'), findsNWidgets(3));
    expect(find.text('今選べるセット効果はありません'), findsOneWidget);
    for (final blocked in [
      find.text('セット効果').first,
      find.byKey(const ValueKey('food-sets')),
    ]) {
      await tester.tap(blocked);
      await _settle(tester, 10);
      expect(find.textContaining('決まった種類の食べ物を'), findsNothing);
    }
    await tester.tap(find.text('セット効果').at(1));
    await _settle(tester, 10);
    expect(find.text('《昼の膳》'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('食事のセット効果が届かなければ、入口を出さない', (tester) async {
    final server = _Server();
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    await tester.scrollUntilVisible(find.text('宣言できること'), 200);
    expect(find.text('セット効果'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('製作は、レシピ書を開いて内容と素材を選び、回数を決めて、確認してから宣言する', (tester) async {
    const bread = '簡単手作りパンのレシピ書';
    final server = _Server()
      ..choices = [
        {
          ..._oneShot('《調理》', area: false),
          'recipe': true,
          'kind': 'recipe',
          'books': [bread, '牧場生活のレシピ書'],
        },
        {..._oneShot('《ポーション》', area: false), 'kind': 'item'},
        _oneShot('《ヒール》', area: false),
      ];
    Map<String, Object?> need(
      String kind,
      String title,
      List<List<String>> c,
    ) => {
      'status': 'need',
      'need': {
        'kind': kind,
        'title': title,
        'choices': [
          for (final x in c) {'value': x[0], 'label': x[1]},
        ],
      },
    };
    server.onDeclare = (body) {
      if (body['recipe'] == null) {
        expect(body['book'], bread);
        return need('recipe', '《$bread》の内容を選択してください。', [
          ['《$bread》丸パン', '丸パン'],
          ['《$bread》黒パン', '黒パン'],
        ]);
      }
      if (body['materials'] == null) {
        return need('material', '使用する素材を選択してください。', [
          ['小麦粉\n飲み水', '飲み水'],
          ['小麦粉\n綺麗な水', '綺麗な水'],
        ]);
      }
      return body['preview'] == true
          ? {
              'status': 'confirm',
              'message': 'ゾルファ：《調理》\nレシピ：丸パン\n消費：小麦粉×1、綺麗な水×1',
            }
          : {
              'status': 'done',
              'log': ['ゾルファ：《丸パン》獲得3'],
            };
    };
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    // 持っているアイテムは「アイテムを宣言」、製作は「レシピを宣言」にレシピ書ごとに並ぶ（もとの《調理》は並べない）
    expect(find.text('使えるスキル：1'), findsOneWidget);
    expect(find.text('使えるアイテム：1'), findsOneWidget);
    expect(find.text('使えるレシピ書：2'), findsOneWidget);
    await _openList(tester, 'アイテムを宣言');
    expect(find.textContaining('使用するアイテムを選択してください'), findsOneWidget);
    expect(find.text('《ポーション》'), findsOneWidget);
    expect(find.text('《ヒール》'), findsNothing);
    await tester.tap(find.text('取消'));
    await _settle(tester, 10);
    expect(find.byType(BottomSheet), findsNothing);
    await _openList(tester, 'レシピを宣言');
    expect(find.text('《調理》'), findsNothing);
    expect(find.text('《牧場生活のレシピ書》'), findsOneWidget);

    await tester.tap(find.text('《$bread》'));
    await _settle(tester, 10);
    // レシピ書を開くと、その内容が並ぶ
    expect(find.text('《調理》\n《$bread》の内容を選択してください。'), findsOneWidget);
    await tester.tap(find.text('丸パン'));
    await _settle(tester, 10);
    // 素材を選ぶあいだも、何を作るのかを出す
    expect(
      find.text('《調理》\nレシピ：《$bread》丸パン\n使用する素材を選択してください。'),
      findsOneWidget,
    );
    await tester.tap(find.text('綺麗な水'));
    await _settle(tester, 10);
    // 採取と同じく、続けて製作する回数は、作るものの確認の窓の中で選ぶ
    expect(find.text('レシピを宣言します：丸パン'), findsOneWidget);
    expect(find.textContaining('消費：小麦粉×1、綺麗な水×1'), findsOneWidget);
    expect(find.textContaining('続けて製作する回数'), findsOneWidget);
    await tester.tap(find.text('2回'));
    await _settle(tester, 10);
    // ここまでは確認の文章を聞いているだけで、まだ宣言していない
    expect(server.declares.every((d) => d['preview'] == true), isTrue);
    expect(find.textContaining('消費：小麦粉×1、綺麗な水×1'), findsOneWidget);
    await tester.tap(find.text('宣言'));
    await _settle(tester, 10);
    final declared = [
      for (final d in server.declares)
        if (d['preview'] != true) d,
    ];
    expect(declared, hasLength(2));
    for (final d in declared) {
      expect(d['label'], '《調理》');
      expect(d['recipe'], '《$bread》丸パン');
      expect(d['materials'], ['小麦粉', '綺麗な水']);
    }
    // 結果はまとめて窓で見せる
    expect(find.textContaining('ゾルファ：《丸パン》獲得3'), findsWidgets);
    expect(server.sent, isEmpty);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('1回で宣言できないもの（レシピなど）は、Bot の案内に答えながら宣言する', (tester) async {
    final server = _Server()
      ..choices = [_oneShot('《ポーション調合》', area: false, stepwise: true)];
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await _openList(tester, 'スキルを宣言');
    await tester.tap(find.text('《ポーション調合》'));
    await _settle(tester, 10);
    expect(server.declares, isEmpty);
    expect(server.sent, ['?dec 《ポーション調合》']);
    await _settle(tester, 60);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('案内に答えながら宣言したとき（レシピなど）も、終わったら結果の窓を出す', (tester) async {
    // 画面を開く前からあった結果（1）は見せない
    final server = _Server()
      ..adventure = _adventure(
        result: {
          'id': '1',
          'log': ['前の結果'],
          'records': <String>[],
        },
      )
      ..choices = [_oneShot('《ポーション調合》', area: false, stepwise: true)];
    server.onCommand = (command) {
      if (command == '?dec 《ポーション調合》') {
        server.adventure = _adventure(
          prompt: {..._declaration, 'text': '《ポーション調合》を宣言します。'},
          result: {
            'id': '1',
            'log': ['前の結果'],
            'records': <String>[],
          },
        );
      }
      if (command == '?y') {
        server.adventure = _adventure(
          result: {
            'id': '2',
            'log': ['ゾルファ：《ポーション》×1獲得'],
            'records': [
              'ゾルファ：薬草を2個消費',
              '?stg 道具 ポーション 1\n【キャラクター】ゾルファ\n✥ページ1\nポーション×0 → 1',
            ],
          },
        );
      }
    };
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.textContaining('前の結果'), findsNothing);

    await _openList(tester, 'スキルを宣言');
    await tester.tap(find.text('《ポーション調合》'));
    await _settle(tester);
    await tester.tap(find.text('宣言'));
    await _settle(tester, 80);
    expect(server.sent, ['?dec 《ポーション調合》', '?y']);
    expect(find.text('処理結果'), findsOneWidget);
    expect(find.textContaining('ゾルファ：薬草を2個消費'), findsOneWidget);
    expect(find.textContaining('ポーション×0 → 1'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await _settle(tester, 10);
    expect(find.byType(BottomSheet), findsNothing);
    // 同じ結果は、読み直しても、もう出さない
    await _settle(tester, 60);
    expect(find.byType(BottomSheet), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('採取で得たアイテムは、記録先のリストを選んでから記録し、続けての採取では同じリストに入れる', (tester) async {
    final server = _Server()..choices = [_oneShot('採取・浜辺の貝殻')];
    server.onDeclare = (body) {
      // 入手したアイテムは、記録待ちになる（サーバーはまだ記録しない）
      server.adventure = _adventure(gains: [_shell]);
      return {
        'status': 'done',
        'log': [
          'ゾルファ：《採取・浜辺の貝殻》1d100(16)*5 => 80 目標60(Success)',
          'ゾルファ：《貝殻》×1獲得',
        ],
        'records': <String>[],
        'resultId': '${server.declares.length}',
      };
    };
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await tester.tap(find.text('浜辺の貝殻'));
    await _settle(tester, 10);
    await tester.tap(find.text('宣言'));
    await _settle(tester, 10);
    expect(server.declares.length, 1);
    // まず、記録先のリストを選ぶ窓を出す（選ぶまでは記録しない）
    expect(find.text('入手の記録'), findsOneWidget);
    expect(find.textContaining('入手：貝殻×1'), findsOneWidget);
    expect(find.text('ハウジング'), findsOneWidget);
    expect(server.gainPosts, isEmpty);
    await tester.tap(find.text('素材'));
    await _settle(tester, 20);
    expect(server.gainPosts.single, {
      'appUserId': 'U1',
      'item': '貝殻',
      'list': '素材',
    });
    // 結果の窓に、判定の成否・入手と、記録した ?stg の表示を出す
    expect(find.text('処理結果'), findsOneWidget);
    expect(find.textContaining('目標60(Success)'), findsOneWidget);
    expect(find.textContaining('?stg 素材 貝殻 1'), findsOneWidget);
    expect(find.textContaining('貝殻×0 → 1'), findsOneWidget);
    // 結果の窓の「続けて採取する」は、確認も記録先も聞かずに宣言し、前に選んだリストへ記録して、また結果を出す
    await tester.tap(find.text('続けて採取する'));
    await _settle(tester, 20);
    expect(server.declares.length, 2);
    expect(find.text('スキルを宣言します'), findsNothing);
    expect(find.text('入手の記録'), findsNothing);
    expect(server.gainPosts.length, 2);
    expect(server.gainPosts.last['list'], '素材');
    expect(find.textContaining('貝殻×1 → 2'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await _settle(tester, 10);
    expect(find.byType(BottomSheet), findsNothing);
    // 画面の「続けて採取する」でも、確認の窓を出さずに宣言する
    await tester.tap(find.text('続けて採取する（浜辺の貝殻）'));
    await _settle(tester, 20);
    expect(server.declares.length, 3);
    expect(find.textContaining('貝殻×2 → 3'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await _settle(tester, 10);
    expect(find.byType(BottomSheet), findsNothing);
    expect(server.sent, isEmpty);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('採取は回数を決めて続けて宣言し、結果はまとめて出す。回数を使い切ったら途中で止める', (tester) async {
    final server = _Server()
      ..choices = [_oneShot('採取・浜辺の貝殻', preview: 'ゾルファ：《浜辺の貝殻》\n【判定】〈知覚〉')]
      ..gatherLeft = 3;
    server.onDeclare = (body) {
      final n = server.declares.length;
      server.gatherLeft = 3 - n;
      // 2回目で回数を使い切る（3回目は宣言できない）
      if (n == 2) {
        server.choices = [];
        server.unavailable = {'採取・浜辺の貝殻': '今日の採取は5回まで行いました。'};
      }
      return {
        'status': 'done',
        'log': ['ゾルファ：浜辺の貝殻 $n回目の判定'],
        'records': ['ゾルファ：記録$n'],
        'resultId': '$n',
      };
    };
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await tester.tap(find.text('浜辺の貝殻'));
    await _settle(tester, 10);
    // まず何の宣言かを、スキルの詳細と同じ囲みで出し、回数はその窓の中で選ぶ。選べるのは今日の残り回数まで
    expect(_card('ゾルファ：《浜辺の貝殻》\n【判定】〈知覚〉'), findsOneWidget);
    expect(find.text('続けて採取する回数（今日の残り3/5回）'), findsOneWidget);
    expect(find.text('3回'), findsOneWidget);
    expect(find.text('4回'), findsNothing);
    await tester.tap(find.text('3回'));
    await _settle(tester, 10);
    // 回数を選んでも、宣言の内容は出したまま
    expect(_card('ゾルファ：《浜辺の貝殻》\n【判定】〈知覚〉'), findsOneWidget);
    expect(server.declares, isEmpty);
    await tester.tap(find.text('宣言'));
    await _settle(tester, 40);
    // 確認は1回だけで続けて宣言し、使い切ったところで止める
    expect(server.declares.length, 2);
    expect(server.sent, isEmpty);
    expect(find.text('処理結果'), findsOneWidget);
    expect(find.textContaining('✥1回目'), findsOneWidget);
    expect(find.textContaining('✥2回目'), findsOneWidget);
    expect(find.textContaining('3回目：今日の採取は5回まで行いました。'), findsOneWidget);
    expect(find.textContaining('ゾルファ：記録1\nゾルファ：記録2'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await _settle(tester, 10);
    expect(find.byType(BottomSheet), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('記録先を「あとで記録する」にした入手は記録待ちに残り、「入手を記録する」から記録できる', (tester) async {
    final server = _Server()..choices = [_oneShot('採取・浜辺の小石')];
    server.onDeclare = (body) {
      server.adventure = _adventure(
        gains: [
          {..._shell, 'item': '小石'},
        ],
      );
      return {
        'status': 'done',
        'log': ['ゾルファ：《小石》×1獲得'],
        'records': <String>[],
        'resultId': '1',
      };
    };
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await tester.tap(find.text('浜辺の小石'));
    await _settle(tester, 10);
    await tester.tap(find.text('宣言'));
    await _settle(tester, 10);
    expect(find.textContaining('入手：小石×1'), findsOneWidget);
    await tester.tap(find.text('あとで記録する'));
    await _settle(tester, 10);
    // 記録していないことを、結果の窓で伝える
    expect(server.gainPosts, isEmpty);
    expect(find.textContaining('✥記録待ち（まだ記録していません）'), findsOneWidget);
    expect(find.textContaining('増減はありません'), findsNothing);
    await tester.tap(find.text('閉じる'));
    await _settle(tester, 10);
    expect(find.byType(BottomSheet), findsNothing);
    // 読み直しでは聞き直さない。画面の下のボタンから、いつでも記録できる
    await _settle(tester, 60);
    expect(find.byType(BottomSheet), findsNothing);
    await tester.tap(find.text('入手を記録する（1種類）'));
    await _settle(tester, 10);
    await tester.tap(find.text('道具'));
    await _settle(tester, 20);
    expect(server.gainPosts.single, {
      'appUserId': 'U1',
      'item': '小石',
      'list': '道具',
    });
    expect(find.textContaining('?stg 道具 小石 1'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await _settle(tester, 10);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.textContaining('入手を記録する'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('戦闘のドロップなど、記録待ちの入手があれば、冒険の画面で記録先を選ぶ窓を出す', (tester) async {
    final server = _Server()
      ..adventure = _adventure(
        gains: [
          {..._shell, 'item': '人肉', 'count': 2},
        ],
      );
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    expect(find.text('入手の記録'), findsOneWidget);
    expect(find.textContaining('入手：人肉×2'), findsOneWidget);
    await tester.tap(find.text('素材'));
    await _settle(tester, 20);
    expect(server.gainPosts.single, {
      'appUserId': 'U1',
      'item': '人肉',
      'list': '素材',
    });
    expect(find.textContaining('✥記録した内容'), findsOneWidget);
    expect(find.textContaining('?stg 素材 人肉 1'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await _settle(tester, 10);
    expect(find.byType(BottomSheet), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('手動で記録済みの入手は、確かめてから記録待ちから外し、データベースを変えていないことを伝える', (tester) async {
    final server = _Server()
      ..adventure = _adventure(
        gains: [
          {..._shell, 'item': '人肉', 'count': 2},
        ],
      );
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await tester.tap(find.text('手動で記録済み'));
    await _settle(tester, 10);
    // まだ外さない。確かめる窓を出す
    expect(server.dismissPosts, isEmpty);
    expect(find.textContaining('データベースには何も書きません'), findsOneWidget);
    await tester.tap(find.text('記録待ちから外す'));
    await _settle(tester, 20);
    expect(server.dismissPosts.single, {'appUserId': 'U1', 'item': '人肉'});
    expect(server.gainPosts, isEmpty);
    expect(find.textContaining('データベースは変更していません'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await _settle(tester, 10);
    expect(find.byType(BottomSheet), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('宣言できることを読めないとき、更新のたびに読み直さず、ボタンで読み直せる', (tester) async {
    final server = _Server()..choicesStatus = 500;
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    // 数秒ごとの更新を何度か行う
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 2));
      await _settle(tester, 3);
    }
    expect(server.choiceReads, 1);
    final note = find.textContaining('読み込めませんでした。右上から読み直せます。\n理由：');
    await tester.scrollUntilVisible(note, 200);
    // 送り終わった位置を画面に反映してから、見出しのボタンを押す
    await tester.pump();

    server.choicesStatus = 200;
    await tester.tap(find.byTooltip('読み直す'));
    await _settle(tester, 5);
    expect(server.choiceReads, 2);
    expect(note, findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('宣言できない理由が届いたら、宣言できることの欄に出す', (tester) async {
    final server = _Server()
      ..choices = []
      ..choicesMessage = '同行者が戦闘中です。';
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    final note = find.text('同行者が戦闘中です。');
    await tester.scrollUntilVisible(note, 200);
    expect(note, findsOneWidget);
    expect(server.sent, isEmpty);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('目星など、目標値や名前を ?s で入れる案内では、窓に入力欄を出して送れる', (tester) async {
    final server = _Server();
    server.onCommand = (command) {
      if (command == '?dec 《ヒール》') {
        server.adventure = _adventure(
          prompt: {
            'text': '<@1>\n>> GMまたはエリア指定の目標値を入力してください。（?s 数値）',
            'kind': 'choice',
            'forMe': true,
            'choices': [],
            'buttons': [],
            'input': 'number',
          },
        );
      }
      if (command == '?s 12') {
        server.adventure = _adventure(
          prompt: {
            'text':
                '<@1>\n>> 対象を選択してください。\n>> 調べる物・場所の名前で指定する場合は ?s 名前 と入力してください。',
            'kind': 'choice',
            'forMe': true,
            'choices': [
              {'value': '1', 'label': 'ゾルファ'},
            ],
            'buttons': [
              {'label': '取消', 'command': '?n', 'style': 'danger'},
            ],
            'input': 'text',
          },
        );
      }
      if (command == '?s 古い祠')
        server.adventure = _adventure(prompt: _declaration);
    };
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await _openList(tester, 'スキルを宣言');
    await tester.tap(find.text('《ヒール》'));
    await _settle(tester);
    expect(find.textContaining('GMまたはエリア指定の目標値を入力してください。'), findsOneWidget);
    // 選択肢もボタンも無い案内でも、入力欄と「取消」が出る（止まらない）。
    expect(find.text('数値を入力'), findsOneWidget);
    expect(find.text('取消'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '12');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await _settle(tester);
    expect(server.sent.last, '?s 12');

    // 調べる物の名前でも指定できる（選択肢と入力欄の両方）。
    expect(find.text('名前で指定するときは、ここに入力'), findsOneWidget);
    expect(find.text('ゾルファ'), findsWidgets);
    await tester.enterText(find.byType(TextField), '古い祠');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await _settle(tester);
    expect(server.sent, ['?dec 《ヒール》', '?s 12', '?s 古い祠']);
    expect(_card('宿泊・酒場宿（50ジルダ）を宣言します。'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Discord で開いた一覧は「なにをしますか？」に出し、「やめる」で取り消しを送る', (tester) async {
    final server = _Server()..adventure = _adventure(prompt: _menu);
    server.onCommand = (command) {
      if (command == '?n') server.adventure = _adventure();
    };
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await tester.tap(find.text('やめる'));
    await _settle(tester);
    expect(server.sent, ['?n']);
    expect(find.text('なにをしますか？'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('ログインしていないときは、ログインの欄を出す', (tester) async {
    final server = _Server()..adventureStatus = 409;
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    expect(find.byType(CharacterLoginForm), findsOneWidget);
    expect(find.text('冒険に出かけましょう'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  /// 戦闘中の戦況（冒険の画面の中で出す戦場）。
  Map<String, Object?> inCombat() => {
    'inCombat': true,
    'started': true,
    'area': 'アルゼーペン近郊',
    'turn': 1,
    'activeTeam': '敵',
    'actors': [
      {'id': 'A', 'name': 'ゾルファ', 'team': '味方', 'mine': true, 'resources': []},
      {'id': 'E', 'name': 'スライム', 'team': '敵', 'isNpc': true, 'resources': []},
    ],
    'events': <Object>[],
    'lastEventSeq': 1,
  };

  testWidgets('エリアを移ると、魔法陣を見せながら入れ替え、宣言の結果の窓は入れ替え終わってから出す', (tester) async {
    final server = _Server();
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    expect(find.text('アルゼーペン'), findsOneWidget);

    final next = _adventure(
      result: {
        'id': 7,
        'title': '移動',
        'log': ['移動しました。'],
        'records': <String>[],
      },
    );
    next['area'] = {
      ...next['area'] as Map<String, Object?>,
      'name': 'アルゼーペン近郊',
    };
    server.adventure = next;
    // 読み直すまで待つ
    for (var i = 0; i < 80 && find.byType(PageEmblem).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    // 中身が消えるまでは前のエリアのまま、窓も出さない
    expect(find.byType(PageEmblem), findsOneWidget);
    expect(find.text('アルゼーペン近郊'), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
    for (var i = 0; i < 60 && find.byType(PageEmblem).evaluate().isNotEmpty; i++) {
      expect(find.byType(BottomSheet), findsNothing);
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(PageEmblem), findsNothing);
    expect(find.text('アルゼーペン近郊'), findsOneWidget);
    await _settle(tester, 20);
    expect(find.byType(BottomSheet), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('戦闘中は、画面を移らずに、冒険の画面の中で戦場を出す', (tester) async {
    final server = _Server()
      ..adventure = _adventure(battle: true)
      ..battle = inCombat();
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    // 町から戦闘へは、花びらを連れた光で包んでから入れ替える
    await _settle(tester, 4);
    expect(find.byType(BattlePage), findsNothing);
    await _settle(tester, 30);

    expect(find.byType(BattlePage), findsOneWidget);
    expect(find.byType(BattleField), findsOneWidget);
    expect(find.text('スライム'), findsOneWidget);
    expect(find.text('宣言できること'), findsNothing);
    expect(server.choiceReads, 0);

    // 戦闘が終わって閉じられたら、冒険の画面に戻って、宣言できることを読み直す
    server
      ..battle = {'inCombat': false, 'actors': <Object>[]}
      ..adventure = _adventure();
    await tester.pump(const Duration(seconds: 3));
    await _settle(tester, 40);
    expect(find.byType(BattlePage), findsNothing);
    expect(server.choiceReads, greaterThan(0));

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('ほかの人が戦闘中でも画面は変わらず宣言でき、始まる前の戦闘には参加できる', (tester) async {
    final server = _Server()..battle = inCombat();
    server.adventure = {
      ..._adventure(),
      'others': [
        {
          'members': ['チルピッピ', 'モモ'],
          'started': true,
          'join': false,
        },
        {
          'members': ['ルル'],
          'started': false,
          'join': true,
        },
      ],
    };
    server.onCommand = (command) {
      if (command == '?add party') server.adventure = _adventure(battle: true);
    };
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester);

    // ほかの人の戦闘の画面にはならず、宣言できることを読んで出す
    expect(find.byType(BattlePage), findsNothing);
    expect(server.battleQueries, isEmpty);
    expect(server.choiceReads, greaterThan(0));
    await _openList(tester, 'スキルを宣言');
    await tester.tap(find.text('《ヒール》'));
    await _settle(tester);
    expect(server.sent, ['?dec 《ヒール》']);

    // ほかの人の戦闘は、名前だけを出す。戦闘を始める前のものにだけ「参加する」を出す
    final join = find.text('参加する');
    await tester.scrollUntilVisible(join, 200);
    await tester.ensureVisible(join);
    await _settle(tester, 5);
    expect(find.text('チルピッピ、モモ'), findsOneWidget);
    expect(find.text('戦闘中'), findsOneWidget);
    expect(join, findsOneWidget);
    await tester.tap(join);
    await _settle(tester, 60);
    expect(server.sent.last, '?add party');
    expect(server.joins.last, 'ルル');

    // 参加したら自分の戦闘になる。冒険の画面の中では、自分が参加している戦闘だけを読む
    expect(find.byType(BattlePage), findsOneWidget);
    expect(server.battleQueries, isNotEmpty);
    expect(server.battleQueries.every((q) => q['adventure'] == 'true'), isTrue);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('自分のパーティーに入っているあいだは、ほかの戦闘に参加するボタンを押せない', (tester) async {
    final server = _Server();
    server.adventure = {
      ..._adventure(),
      'party': {
        'members': ['ゾルファ'],
        'joined': true,
        'locked': '',
      },
      'others': [
        {
          'members': ['ルル'],
          'started': false,
          'join': true,
        },
      ],
    };
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    final join = find.text('参加する');
    await tester.scrollUntilVisible(join, 200);
    await tester.ensureVisible(join);
    await _settle(tester, 5);
    await tester.tap(join, warnIfMissed: false);
    await _settle(tester);
    expect(server.sent, isEmpty);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('自分の操作で戦闘が始まったら、画面を移らずに戦場を出す', (tester) async {
    final server = _Server()..battle = inCombat();
    server.onCommand = (command) {
      if (command == '?dec 《ヒール》') {
        server.adventure = _adventure(battle: true);
      }
    };
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await _openList(tester, 'スキルを宣言');
    await tester.tap(find.text('《ヒール》'));
    await _settle(tester);
    expect(server.sent, ['?dec 《ヒール》']);
    expect(find.byType(BattlePage), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('スライム'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('施設の「宿泊」ボタンで、一覧を出さずにその宿を宣言し、宣言の確認を開く', (tester) async {
    final server = _Server();
    server.onCommand = (command) {
      if (command == '?dec 宿泊・酒場宿（50ジルダ）') {
        server.adventure = _adventure(prompt: _declaration);
      }
    };
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await tester.scrollUntilVisible(find.text('宿泊'), 200);
    await tester.pump();
    await tester.tap(find.text('宿泊'));
    await _settle(tester, 120);
    expect(server.sent, ['?dec 宿泊・酒場宿（50ジルダ）']);
    expect(_card('宿泊・酒場宿（50ジルダ）を宣言します。'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('施設の「クエスト受注」は、受注できるクエストと、できない理由を窓に出す', (tester) async {
    final server = _Server();
    server.adventure = {
      ..._adventure(),
      'area': {
        'name': 'ヘーナの森村',
        'town': true,
        'facilities': [
          {
            'name': '蔓に覆われた家',
            'actions': ['クエスト受注'],
            'details': [
              {'name': 'クエスト受注', 'kind': 'quest', 'text': ''},
            ],
          },
        ],
      },
    };
    const label = 'クエスト受注・蔓に覆われた家・万年ご無沙汰の良依頼';
    server.choices = [_oneShot(label, preview: '【依頼内容】5個の納品')];
    server.unavailable = {'クエスト受注・蔓に覆われた家・別の依頼': 'このクエストは受注中です。'};
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await tester.scrollUntilVisible(find.text('クエスト受注'), 200);
    await tester.pump();
    await tester.tap(find.text('クエスト受注'));
    await _settle(tester, 10);
    final sheet = find.byType(BottomSheet);
    Finder inSheet(String text) =>
        find.descendant(of: sheet, matching: find.text(text));
    expect(inSheet('別の依頼'), findsOneWidget);
    expect(inSheet('このクエストは受注中です。'), findsOneWidget);
    // 受注できないものは押しても進まない
    await tester.tap(inSheet('別の依頼'));
    await _settle(tester, 10);
    expect(inSheet('万年ご無沙汰の良依頼'), findsOneWidget);
    await tester.tap(inSheet('万年ご無沙汰の良依頼'));
    await _settle(tester, 20);
    expect(_card('【依頼内容】5個の納品'), findsOneWidget);
    expect(server.declares, isEmpty);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('クエストの納品のあと、選べる特別報酬の窓を続けて開く。納品できない理由も出す', (tester) async {
    const label = 'クエスト納品・良依頼';
    const reward = 'クエスト報酬・良依頼・《堕落の種》×1獲得';
    final server = _Server()
      ..choices = [
        _oneShot(
          label,
          preview: '【納品するもの】《花霊の残痕》×5',
          service: 'questDeliver',
          quest: '良依頼',
        ),
        // 放棄は活動の画面から行うので、ここには出さない
        _oneShot('クエスト放棄・やめる依頼', service: 'questAbandon', quest: 'やめる依頼'),
      ]
      ..unavailable = {'クエスト納品・別の依頼': '納品するものが足りません。'};
    server.onDeclare = (body) {
      server.choices = body['label'] == label
          ? [
              _oneShot(
                reward,
                preview: '特別報酬を受け取ります',
                service: 'questClaim',
                quest: '良依頼',
              ),
              _oneShot('クエスト報酬・良依頼・何もなし。', service: 'questClaim', quest: '良依頼'),
            ]
          : [];
      return {
        'status': 'done',
        'log': ['${body['label']}'],
        'records': <String>[],
        'resultId': '${server.declares.length}',
      };
    };
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await tester.scrollUntilVisible(find.text('納品するものが足りません。'), 200);
    expect(find.text('別の依頼'), findsOneWidget);
    expect(find.textContaining('やめる依頼', skipOffstage: false), findsNothing);
    expect(find.textContaining('クエスト放棄', skipOffstage: false), findsNothing);
    await tester.ensureVisible(find.text('良依頼'));
    await tester.pump();
    await tester.tap(find.text('良依頼'));
    await _settle(tester, 20);
    expect(_card('【納品するもの】《花霊の残痕》×5'), findsOneWidget);
    await tester.tap(find.text('宣言').last);
    await _settle(tester, 30);
    await tester.tap(find.text('閉じる').last);
    await _settle(tester, 30);
    final sheet = find.byType(BottomSheet);
    expect(
      find.descendant(of: sheet, matching: find.text('良依頼：特別報酬を1つ選択')),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(of: sheet, matching: find.text('《堕落の種》×1獲得')),
    );
    await _settle(tester, 30);
    expect(_card('特別報酬を受け取ります'), findsOneWidget);
    await tester.tap(find.text('宣言').last);
    await _settle(tester, 30);
    expect([for (final d in server.declares) d['label']], [label, reward]);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('町では、所有品から売るものと数を選び、確認してから1回で宣言する', (tester) async {
    final server = _Server()
      ..sale = {
        'label': '販売・所有品',
        'message': '',
        'note': '',
        'maxKinds': 30,
        'goods': [
          {
            'name': 'ダガー',
            'list': '装備',
            'held': 2,
            'equipped': 1,
            'price': 24,
            'unit': 1,
            'factor': 1,
            'max': 1,
            'reason': '',
          },
          {
            'name': 'ラズベリー',
            'list': '素材',
            'held': 8,
            'price': 1,
            'unit': 3,
            'factor': 1,
            'max': 6,
            'reason': '',
          },
          {
            'name': '精霊石',
            'list': '貴重品',
            'held': 1,
            'max': 0,
            'reason': '価値が設定されていません。',
          },
        ],
      }
      ..onDeclare = (body) => body['preview'] == true
          ? {'status': 'confirm', 'message': 'ゾルファ：販売・所有品\n【受け取るジルダ】25ジルダ'}
          : {
              'status': 'done',
              'log': ['ゾルファ：25ジルダ獲得'],
              'records': ['?coin 25'],
              'resultId': '7',
            };
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('sell-button')),
      200,
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('sell-button')));
    await _settle(tester, 20);
    expect(find.text('24ジルダ・所有2・装備中1'), findsOneWidget);
    expect(find.text('3個で1ジルダ・所有8'), findsOneWidget);
    // 売れないものは、開くと理由が分かる
    expect(find.textContaining('価値が設定されていません。'), findsNothing);
    await tester.tap(find.text('売れないもの（1）'));
    await tester.pump();
    expect(find.textContaining('価値が設定されていません。'), findsOneWidget);
    // まとめ売りは3個ずつ増える。装備は、装備中の分を残す
    Finder inTile(String name, Finder what) =>
        find.descendant(of: find.byKey(ValueKey('sale-$name')), matching: what);
    await tester.tap(inTile('ラズベリー', find.byTooltip('増やす')));
    await tester.tap(inTile('ダガー', find.text('全部')));
    await tester.pump();
    expect(inTile('ラズベリー', find.text('3')), findsOneWidget);
    expect(find.textContaining('25ジルダ'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '売る'));
    await _settle(tester, 20);
    expect(find.text('販売します'), findsOneWidget);
    expect(server.declares.single['preview'], true);
    await tester.tap(find.text('売る').last);
    await _settle(tester, 20);
    expect(server.declares.last, {
      'appUserId': server.declares.last['appUserId'],
      'label': '販売・所有品',
      'sales': {'ダガー': 1, 'ラズベリー': 3},
    });
    expect(find.textContaining('25ジルダ獲得'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('クエストの受注は、まとめて受注する数を、宣言の確認の窓の中で選ぶ', (tester) async {
    const label = 'クエスト受注・蔓に覆われた家・良依頼';
    final server = _Server();
    server.adventure = {
      ..._adventure(),
      'area': {
        'name': 'ヘーナの森村',
        'town': true,
        'facilities': [
          {
            'name': '蔓に覆われた家',
            'actions': ['クエスト受注'],
            'details': [
              {'name': 'クエスト受注', 'kind': 'quest', 'text': ''},
            ],
          },
        ],
      },
    };
    server.choices = [
      _oneShot(
        label,
        preview: '【依頼内容】5個の納品',
        service: 'quest',
        quest: '良依頼',
        maxQuantity: 2,
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    await tester.scrollUntilVisible(find.text('クエスト受注'), 200);
    await tester.pump();
    await tester.tap(find.text('クエスト受注'));
    await _settle(tester, 20);
    // 先に数は聞かず、何の宣言かを見せて、今受注できる数（サーバーが返した数）までを窓の中で選ぶ
    expect(_card('【依頼内容】5個の納品'), findsOneWidget);
    expect(find.text('行動を宣言します'), findsOneWidget);
    expect(find.textContaining('受注する数（達成は1個ずつです'), findsOneWidget);
    expect(find.text('1個'), findsOneWidget);
    expect(find.text('3個'), findsNothing);
    await tester.tap(find.text('2個'));
    await _settle(tester, 20);
    expect(_card('【依頼内容】5個の納品'), findsOneWidget);
    expect(server.declares, isEmpty);
    await tester.tap(find.text('宣言').last);
    await _settle(tester, 20);
    expect(server.declares.single['quantity'], 2);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('クエストの納品の窓は、全文を囲みで、持っている数を下に出し、行動の宣言と呼ぶ', (tester) async {
    const full = '【納品クエスト】良依頼\n【依頼内容】《花霊の残痕》×5個の納品。\n「珍しいお客さんだねぇ。」';
    const held = '【今持っている数】《花霊の残痕》×7（所有品・必要な数は5）';
    final server = _Server()
      ..choices = [
        _oneShot('クエスト納品・良依頼', preview: '戦士：クエスト納品・良依頼\n$held', detail: full),
      ];
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    await tester.scrollUntilVisible(find.text('良依頼'), 200);
    await tester.pump();
    await tester.tap(find.text('良依頼'));
    await _settle(tester, 20);
    expect(_card(full), findsOneWidget);
    expect(find.text('戦士：クエスト納品・良依頼\n$held'), findsOneWidget);
    expect(find.text('行動を宣言します'), findsOneWidget);
    expect(find.text('スキルを宣言します'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('納品するものを選ぶあいだも、クエストの全文と持っている数を出す', (tester) async {
    const full = '【納品クエスト】孤児院への寄付\n「ねえ、今日はどんなごはん？」';
    const title = '納品するものを選択してください（1/3個目）。\n【今持っている数】合計3';
    final server = _Server()..choices = [_oneShot('クエスト納品・寄付', recipe: true)];
    server.onDeclare = (body) => body['materials'] == null
        ? {
            'status': 'need',
            'need': {
              'kind': 'material',
              'title': title,
              'choices': [
                {'value': 'パン', 'label': 'パン（☆3・残り2個）'},
                {'value': '粥', 'label': '粥（☆3・残り1個）'},
              ],
              'detail': full,
            },
          }
        : {
            'status': 'confirm',
            'message': '戦士：クエスト納品・寄付\n【納品するもの】《パン》×1',
            'detail': full,
            'once': true,
          };
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    await tester.scrollUntilVisible(find.text('寄付'), 200);
    await tester.pump();
    await tester.tap(find.text('寄付'));
    await _settle(tester, 20);
    expect(_card(full), findsOneWidget);
    expect(find.text('クエスト納品・寄付\n$title'), findsOneWidget);
    await tester.tap(find.text('パン（☆3・残り2個）'));
    await _settle(tester, 20);
    expect(_card(full), findsOneWidget);
    expect(find.textContaining('【納品するもの】《パン》×1'), findsOneWidget);
    expect(find.text('行動を宣言します'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('まだ報酬を受け取れないクエストも、全文を窓で読める', (tester) async {
    const label = 'クエスト達成・スライム退治';
    const reason = 'まだ達成していません。\n《スライム》の撃破 1/2\n報酬を受け取る場所：「村」か「町」';
    final server = _Server()
      ..unavailable = {label: reason, 'クエスト納品・古い依頼': '達成できません。'}
      ..unavailableDetails = {label: '【討伐クエスト】スライム退治'};
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    await tester.scrollUntilVisible(find.text(reason), 200);
    await tester.pump();
    expect(find.text('まだ報酬を受け取れないクエスト'), findsOneWidget);
    expect(find.text('スライム退治'), findsOneWidget);
    // 全文の届いていないものには、ボタンを出さない
    expect(find.text('クエストの全文を見る'), findsOneWidget);
    await tester.ensureVisible(find.text('クエストの全文を見る'));
    await tester.pump();
    await tester.tap(find.text('クエストの全文を見る'));
    await _settle(tester, 20);
    expect(find.text('今は宣言できません'), findsOneWidget);
    expect(_card('【討伐クエスト】スライム退治'), findsOneWidget);
    await tester.tap(find.text('閉じる').last);
    await _settle(tester, 20);
    expect(find.text('今は宣言できません'), findsNothing);
    expect(server.declares, isEmpty);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('施設の「購入」ボタンは、その店の品を窓で選ぶ', (tester) async {
    final server = _Server();
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await tester.scrollUntilVisible(find.text('購入'), 200);
    await tester.pump();
    await tester.tap(find.text('購入'));
    await _settle(tester, 10);
    expect(server.sent, isEmpty);
    final sheet = find.byType(BottomSheet);
    expect(sheet, findsOneWidget);
    expect(
      find.descendant(of: sheet, matching: find.text('市場：購入')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sheet, matching: find.text('ポーション×1')),
      findsOneWidget,
    );
    await tester.tap(find.descendant(of: sheet, matching: find.text('毒消し×1')));
    await _settle(tester);
    expect(server.sent, ['?dec 購入・市場・毒消し×1（15ジルダ）']);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('施設の「交換」は、適用レートと選べない理由を出し、今の数と予定の数を見ながら、窓の中で回数を決めてまとめて交換する', (
    tester,
  ) async {
    const label = '交換・港・ジルダ銅貨×2（《フィファナ霊貨》×3）';
    const reason = 'ジルダが足りません（2ジルダ必要・所持金0ジルダ）。';
    const other = '交換・港・フィファナ霊貨×3（2ジルダ）';
    const rate = {
      'row': '《ジルダ銅貨》×2：《フィファナ霊貨》×3',
      'basis': '【宣言条件】自身の種族が〈魔法生物〉であること\n【自身の種族】エルフ〈魔法生物〉',
    };
    const held = '【今持っている数】\n《フィファナ霊貨》7（所有品）\n【所持金】432ジルダ';
    const first =
        '戦士：交換・港・ジルダ銅貨×2（《フィファナ霊貨》×3）\n【今持っている数 → 予定の数】\n《フィファナ霊貨》7 → 4（所有品）\n【所持金】432ジルダ → 434ジルダ';
    const confirm =
        '戦士：交換・港・ジルダ銅貨×4（《フィファナ霊貨》×6）\n【今持っている数 → 予定の数】\n《フィファナ霊貨》7 → 1（所有品）\n【所持金】432ジルダ → 436ジルダ';
    const short = '所有品の《フィファナ霊貨》が足りません（36枚必要・所有7枚）。';
    final rateText = '【適用レート】\n${rate['row']}\n${rate['basis']}';
    final applied = _card(rateText);
    final server = _Server()
      ..choices = [_oneShot(label, service: 'shop', rate: rate, held: held)]
      ..unavailable = {other: reason}
      ..unavailableRates = {other: rate}
      ..onDeclare = (body) => body['preview'] == true
          ? switch (body['quantity']) {
              null || 1 => {'status': 'confirm', 'message': first},
              2 => {'status': 'confirm', 'message': confirm},
              _ => {'status': 'error', 'message': short},
            }
          : {
              'status': 'done',
              'log': ['4ジルダ獲得'],
            };
    final area = server.adventure['area'] as Map<String, dynamic>;
    area['facilities'] = [
      {
        'name': '港',
        'actions': ['交換'],
        'details': [
          {
            'name': '交換',
            'kind': 'shop',
            'text': '《ジルダ銅貨》×2：《フィファナ霊貨》×3',
            'destinations': <Object?>[],
          },
        ],
      },
    ];
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await tester.scrollUntilVisible(find.text('交換'), 200);
    await tester.pump();
    await tester.tap(find.text('交換'));
    await _settle(tester, 10);
    final sheet = find.byType(BottomSheet);
    Finder inSheet(String text) =>
        find.descendant(of: sheet, matching: find.text(text));
    expect(inSheet('港：交換'), findsOneWidget);
    expect(find.descendant(of: sheet, matching: applied), findsOneWidget);
    expect(inSheet('3 個の《フィファナ霊貨》'), findsOneWidget);
    expect(inSheet('フィファナ霊貨×3'), findsOneWidget);
    expect(inSheet(reason), findsOneWidget);

    await tester.tap(inSheet('ジルダ銅貨×2'));
    await _settle(tester, 10);
    // 先に回数は聞かず、1回分の確認を出す
    expect(find.text('交換します'), findsOneWidget);
    expect(server.declares.single['preview'], isTrue);
    expect(server.declares.single.containsKey('quantity'), isFalse);
    expect(_card(first), findsOneWidget);
    expect(find.text('交換する回数（1〜99）'), findsOneWidget);

    // 続けて押しても、手が止まってから1回だけ数え直す。足りなければ、理由を出して前の回数に戻す
    await tester.tap(find.text('+10'));
    await tester.tap(find.text('+1'));
    await tester.pump();
    expect(find.widgetWithText(TextField, '12'), findsOneWidget);
    // 予定の数が選んだ回数のものになるまで、宣言は押せない
    await tester.tap(find.text('宣言'));
    await _settle(tester, 10);
    expect(server.declares, hasLength(2));
    expect(server.declares.last['quantity'], 12);
    expect(server.declares.last['preview'], isTrue);
    expect(find.text('12回にはできません。$short'), findsOneWidget);
    expect(find.widgetWithText(TextField, '1'), findsOneWidget);
    expect(_card(first), findsOneWidget);

    // 数字の入力でも決められる。今持っている数と予定の数は、選んだ回数でサーバーが数えたものを出す
    await tester.enterText(find.byType(TextField).last, '2');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _settle(tester, 10);
    expect(server.declares, hasLength(3));
    expect(_card(confirm), findsOneWidget);
    expect(find.textContaining('にはできません'), findsNothing);
    await tester.tap(find.text('宣言'));
    await _settle(tester, 10);
    expect(server.declares, hasLength(4));
    expect(server.declares.last['label'], label);
    expect(server.declares.last['quantity'], 2);
    expect(server.declares.last.containsKey('preview'), isFalse);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('進行ロールの前に市場の「購入」を押すと、理由と「進行ロールを宣言する」を出し、手動の入力は勧めない', (
    tester,
  ) async {
    final server = _Server()..choices = [_oneShot('進行・エンカウント')];
    final area = server.adventure['area'] as Map<String, dynamic>;
    area['facilities'] = [
      {
        'name': '市場',
        'actions': ['購入'],
        'details': [
          {
            'name': '購入',
            'text': '【宣言条件】進行ロール達成後\n《トマト》：1ジルダ',
            'destinations': <Object?>[],
          },
        ],
      },
    ];
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await tester.scrollUntilVisible(find.text('購入'), 200);
    await tester.pump();
    await tester.tap(find.text('購入'));
    await _settle(tester, 10);
    expect(find.textContaining('進行ロールを達成すると宣言できます'), findsOneWidget);
    expect(find.text('ログで宣言する'), findsNothing);
    await tester.tap(find.text('進行ロールを宣言する'));
    await _settle(tester, 10);
    await tester.tap(find.text('宣言'));
    await _settle(tester, 10);
    expect(server.declares.single['label'], '進行・エンカウント');
    expect(server.sent, isEmpty);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('進行ロールを達成したら、振れない理由を出し、同じエリアへ移動しなおす宣言ができる', (tester) async {
    const reason = '進行ロールは達成済みです。同じエリアへ移動しなおすまで、もう一度は振れません。';
    final server = _Server()
      ..choices = [_oneShot('移動しなおす・セーム平原')]
      ..unavailable = {'進行・エンカウント': reason};
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    final again = find.text('もう一度探索する（セーム平原へ移動しなおす）');
    await tester.scrollUntilVisible(again, 200);
    await tester.pump();
    expect(find.text('進行ロール'), findsOneWidget);
    expect(find.text(reason), findsOneWidget);
    expect(find.text('エンカウント'), findsNothing);
    await tester.tap(again);
    await _settle(tester, 10);
    await tester.tap(find.text('宣言'));
    await _settle(tester, 10);
    expect(server.declares.single['label'], '移動しなおす・セーム平原');

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('遭遇しなかった進行ロールは、見せ終わるまで、冒険の画面に達成済みと出さない', (tester) async {
    const reason = '進行ロールは達成済みです。同じエリアへ移動しなおすまで、もう一度は振れません。';
    final server = _Server()..choices = [_oneShot('進行・エンカウント')];
    server.onDeclare = (_) {
      server
        ..choices = [_oneShot('移動しなおす・セーム平原')]
        ..unavailable = {'進行・エンカウント': reason}
        ..adventure = {
          ...server.adventure,
          'gains': [
            {'item': '薬草', 'count': 1, 'lists': ['素材']},
          ],
        };
      return {
        'status': 'done',
        'log': <Object>[],
        'run': {
          'area': 'セーム平原', 'from': 0, 'to': 1, 'closing': '進行ロール達成', //
          'records': <Object>[],
          'rolls': [
            {'step': 1, 'die': 10, 'text': '何もなし', 'encounter': false, 'done': true},
          ],
        },
      };
    };
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    await tester.scrollUntilVisible(find.text('エンカウント'), 200);
    await tester.pump();
    await tester.tap(find.text('エンカウント'));
    await _settle(tester, 10);
    await tester.tap(find.text('宣言'));

    // 戦闘の画面に替わるまで、冒険の画面は宣言する前のまま
    var before = 0;
    while (find.byType(BattlePage).evaluate().isEmpty) {
      expect(before++, lessThan(100));
      expect(find.text('エンカウント'), findsOneWidget);
      expect(find.text(reason), findsNothing);
      expect(find.textContaining('入手を記録する'), findsNothing);
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(before, greaterThan(20));

    // 入手は、戦闘の画面の結果に出る。戻ったら、新しい内容になっている
    await _settle(tester, 200);
    await tester.tap(find.text('入手を記録する（記録先を選ぶ）'));
    await _settle(tester, 20);
    await tester.tap(find.text('あとで記録する'));
    await _settle(tester, 20);
    await tester.tap(find.text('冒険に戻る'));
    await _settle(tester, 60);
    expect(find.byType(BattlePage), findsNothing);
    await tester.scrollUntilVisible(find.text(reason), 200);
    expect(find.text('エンカウント'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('共通商店は町の施設に続けて並び、店の「購入」から品を選べる', (tester) async {
    final server = _Server()
      ..adventure = _adventure(commonShop: true)
      ..choices = _choices(
        more: ['購入・共通商店：武器屋・ダガー×1（54ジルダ）', '購入・共通商店：武器屋・木刀×1（54ジルダ）'],
      );
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    // 町の施設と同じ欄に、開くボタンなしで続けて並ぶ。品は宣言できることの欄には出さない
    final shop = find.text('共通商店：武器屋');
    await tester.scrollUntilVisible(shop, 200);
    await tester.pump();
    final card = find.ancestor(of: shop, matching: find.byType(FacilityList));
    expect(
      find.descendant(of: card, matching: find.text('町の施設', skipOffstage: false)),
      findsOneWidget,
    );
    expect(find.textContaining('共通商店を'), findsNothing);
    final smithy = find.descendant(of: card, matching: find.text('鍛冶屋', skipOffstage: false));
    expect(tester.getTopLeft(smithy).dy, lessThan(tester.getTopLeft(shop).dy));
    await tester.scrollUntilVisible(find.text('スキルを宣言'), 200);
    expect(find.text('ダガー×1'), findsNothing);

    // 共通商店の「購入」は、町の市場の「購入」の下にある
    await tester.scrollUntilVisible(shop, -200);
    await tester.pump();
    final buy = find.descendant(of: card, matching: find.text('購入')).last;
    await tester.ensureVisible(buy);
    await tester.pump();
    await tester.tap(buy);
    await _settle(tester, 10);
    final sheet = find.byType(BottomSheet);
    await tester.tap(find.descendant(of: sheet, matching: find.text('木刀×1')));
    await _settle(tester);
    expect(server.sent, ['?dec 購入・共通商店：武器屋・木刀×1（54ジルダ）']);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('宣言の一覧に無い行動は説明を開き、長い名前は折り返す（狭い画面でもはみ出さない）', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = _Server();
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    final repair = find.textContaining('修理・');
    await tester.scrollUntilVisible(repair, 200);
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.tap(repair, warnIfMissed: false);
    await _settle(tester, 10);
    // 宣言は送らず、説明の窓が開く。「ログで宣言する」でログの画面へ移る
    expect(server.sent, isEmpty);
    expect(find.text('この行動の説明は、まだ届いていません。'), findsOneWidget);
    await tester.tap(find.text('ログで宣言する'));
    await _settle(tester, 10);
    expect(find.text('冒険ログ'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('「ログ」でエリアのチャンネルの記録を新しい順に開く', (tester) async {
    final server = _Server()
      ..messages = [
        {
          'user': 'Bot',
          'content': 'ひとつめ',
          'time': '2026-12-12T00:00:01Z',
          'fromApp': false,
        },
        {
          'user': 'Bot',
          'content': '<@1> ふたつめ',
          'time': '2026-12-12T00:00:02Z',
          'fromApp': false,
        },
      ];
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    expect(find.text('#アルゼーペン'), findsOneWidget);
    await tester.tap(find.text('ログ'));
    await _settle(tester, 10);
    expect(find.text('冒険ログ'), findsOneWidget);
    // チャットと同じ吹き出し（顔アイコン・名前・時刻つき）で出し、宛先は外す
    expect(find.byType(ChatMessageRow), findsNWidgets(2));
    final first = tester.getTopLeft(find.text('ふたつめ')).dy;
    final second = tester.getTopLeft(find.text('ひとつめ')).dy;
    expect(first, lessThan(second));

    // 冒険の画面（エリアの絵から）は上半分、ログは下半分に並ぶ。ログを出しても絵は消えない。
    expect(find.byType(AreaHero), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('ふたつめ')).dy,
      greaterThan(tester.getBottomLeft(find.byType(AreaHero)).dy),
    );
    expect(
      tester.getTopLeft(find.byType(AdventureLogPanel)).dy,
      greaterThan(tester.getSize(find.byType(AdventurePage)).height / 2 - 100),
    );

    // 左下の「冒険へ」で、もとの画面に戻る
    await tester.tap(find.text('冒険へ'));
    await _settle(tester, 5);
    expect(find.text('冒険ログ'), findsNothing);
    expect(find.text('ログ'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  // 港に「行き先」がある町。
  Map<String, Object?> portTown() {
    final adventure = _adventure();
    (adventure['area'] as Map<String, dynamic>)['facilities'] = [
      {
        'name': '港',
        'actions': ['行き先'],
        'details': [
          {
            'name': '行き先',
            'text': 'ルケルケ島：8ジルダ',
            'destinations': [
              {'name': 'ルケルケ島', 'fare': '8ジルダ'},
            ],
          },
        ],
      },
    ];
    return adventure;
  }

  testWidgets('行き先を選ぶと、一覧を出さずに移動を宣言する', (tester) async {
    final server = _Server()
      ..adventure = portTown()
      ..choices = _choices(more: ['移動・港・ルケルケ島（8ジルダ）']);
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    // 移動は港の行き先から宣言するので、宣言できることの欄には出さない
    expect(find.textContaining('ルケルケ島', skipOffstage: false), findsNothing);

    final button = find.text('行き先');
    await tester.scrollUntilVisible(button, 200);
    // 開いた窓で移動を宣言できるので、ほかの宣言と同じ見た目にする
    expect(find.byTooltip('行き先を宣言する'), findsOneWidget);
    await tester.tap(button);
    await _settle(tester, 10);
    expect(find.text('ルケルケ島：8ジルダ'), findsOneWidget);
    await tester.tap(find.text('ルケルケ島'));
    await _settle(tester, 60);
    // 料金と条件は Bot が確かめるので、手動の ?set area は送らない
    expect(server.sent, ['?dec 移動・港・ルケルケ島（8ジルダ）']);
    expect(server.posted, isEmpty);
    await _settle(tester, 60);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('行き先の説明が届かなくても、宣言の一覧にある移動を選べる', (tester) async {
    final adventure = _adventure();
    // 古い Bot（説明と行き先を送らない）
    (adventure['area'] as Map<String, dynamic>)['facilities'] = [
      {
        'name': '港',
        'actions': ['行き先'],
      },
    ];
    final server = _Server()
      ..adventure = adventure
      ..choices = _choices(more: ['移動・港・ルケルケ島（8ジルダ）']);
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    final button = find.text('行き先');
    await tester.scrollUntilVisible(button, 200);
    await tester.tap(button);
    await _settle(tester, 10);
    expect(find.text('行き先を選ぶと、移動を宣言します'), findsOneWidget);
    expect(find.text('8ジルダ'), findsOneWidget);
    await tester.tap(find.text('ルケルケ島'));
    await _settle(tester, 60);
    expect(server.sent, ['?dec 移動・港・ルケルケ島（8ジルダ）']);
    expect(server.posted, isEmpty);
    await _settle(tester, 60);

    await tester.pumpWidget(const SizedBox());
  });

  /// 《戦闘不能》のまま戦闘の外にいるキャラクター。[wipe] は全滅ロールを行えるか。
  Map<String, Object?> down({bool wipe = true}) => {
    'state': '戦闘不能',
    'text': 'ゾルファは《戦闘不能》のため、行動できません。',
    'reason': '《戦闘不能》のため、行動できません。',
    'wipe': wipe,
    'cost': wipe ? '【経験値】20 → 17' : '',
  };

  testWidgets('《戦闘不能》のままなら、移動できない本当の理由を出し、全滅ロールで復帰できる', (tester) async {
    final field = portTown();
    (field['area'] as Map<String, Object?>)['town'] = false;
    final server = _Server()
      ..adventure = field
      ..choices = []
      ..unavailable = {'進行・エンカウント': '《戦闘不能》のため、行動できません。'}
      ..fallen = down();
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await tester.scrollUntilVisible(find.text('行き先'), 200);
    await tester.tap(find.text('行き先'));
    await _settle(tester, 10);
    await tester.tap(find.text('ルケルケ島'));
    await _settle(tester, 20);
    expect(find.text('「ルケルケ島」へは今は移動できません。《戦闘不能》のため、行動できません。'), findsOneWidget);
    await _settle(tester, 100);

    final wipe = find.text('全滅ロールを行う');
    await tester.scrollUntilVisible(wipe, -100);
    await tester.tap(wipe);
    await _settle(tester, 20);
    // 支払うものの、今の数と予定の数を見せてから振る
    expect(find.textContaining('【経験値】20 → 17'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await _settle(tester, 20);
    expect(server.wipes, isEmpty);

    await tester.tap(wipe);
    await _settle(tester, 20);
    await tester.tap(find.text('ロールを振る'));
    await _settle(tester, 30);
    expect(server.wipes.single['appUserId'], 'U1');
    expect(find.textContaining('全滅ロール：《救出》'), findsOneWidget);
    expect(find.textContaining('現在位置「アルゼーペン」を登録しました。'), findsOneWidget);
    await tester.tap(find.text('閉じる').last);
    await _settle(tester, 20);
    expect(find.byType(FallenCard, skipOffstage: false), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('動ける仲間がいるときは、全滅ロールのボタンを出さない', (tester) async {
    final server = _Server()..fallen = down(wipe: false);
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    await tester.scrollUntilVisible(find.byType(FallenCard), 200);
    expect(find.text('《戦闘不能》'), findsOneWidget);
    expect(find.byType(BattlePillButton), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('町で《戦闘不能》なら、ロールではなく蘇生を受け、所有品は売れない', (tester) async {
    final server = _Server()..fallen = down();
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    await tester.scrollUntilVisible(find.text('所有品を売る'), 200);
    expect(find.text('行動できないあいだは売れません'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('sell-button')),
        matching: find.byIcon(Icons.chevron_right_rounded),
      ),
      findsNothing,
    );
    await tester.scrollUntilVisible(find.text('蘇生を受ける'), -200);
    // 一番上まで戻す（見出しの裏に隠れないように）
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 600));
    await _settle(tester, 10);
    await tester.tap(find.text('蘇生を受ける'));
    await _settle(tester, 20);
    expect(find.textContaining('1d6'), findsNothing);
    await tester.tap(find.text('蘇生を受ける').last);
    await _settle(tester, 30);
    expect(server.wipes, hasLength(1));
    await tester.tap(find.text('閉じる').last);
    await _settle(tester, 20);

    // 蘇生したら、また売れる
    await tester.scrollUntilVisible(find.text('所有品を売る'), 200);
    expect(find.text('町なら何処でも、価値と同じ値段'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('宣言の一覧に無い行き先（条件を満たしていない）へは移動せず、理由だけ出す', (tester) async {
    final server = _Server()..adventure = portTown();
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    final button = find.text('行き先');
    await tester.scrollUntilVisible(button, 200);
    await tester.tap(button);
    await _settle(tester, 10);
    await tester.tap(find.text('ルケルケ島'));
    await _settle(tester, 60);
    // 宣言できることに移動が無いので、移動しない（手動の ?set area も送らない）
    expect(find.textContaining('「ルケルケ島」へは今は移動できません。'), findsOneWidget);
    expect(find.text('移動する'), findsNothing);
    expect(server.posted, isEmpty);
    expect(server.sent, isEmpty);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('パーティーを結成・参加し、確かめてから離脱できる', (tester) async {
    final server = _Server();
    void setParty(List<String> members, {bool joined = false}) {
      server.adventure = {
        ..._adventure(),
        'party': {'members': members, 'joined': joined, 'locked': ''},
      };
    }

    setParty([]);
    server.onCommand = (command) {
      if (command == '?add party') setParty(['ゾルファ'], joined: true);
      if (command == '?leave party') setParty(['チルピッピ']);
    };
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    // だれもいなければ「結成」
    final form = find.text('パーティーを結成する');
    await tester.scrollUntilVisible(form, 200);
    await tester.ensureVisible(form);
    await _settle(tester, 5);
    await tester.tap(form);
    await _settle(tester, 60);
    expect(server.sent, ['?add party']);
    expect(find.text('ゾルファ（自分）'), findsOneWidget);

    // 入っていれば「離脱」。やめれば送らない
    await tester.tap(find.text('離脱する'));
    await _settle(tester, 10);
    await tester.tap(find.text('やめる'));
    await _settle(tester, 10);
    expect(server.sent, ['?add party']);
    await tester.tap(find.text('離脱する').first);
    await _settle(tester, 10);
    await tester.tap(find.text('離脱する').last);
    await _settle(tester, 60);
    expect(server.sent, ['?add party', '?leave party']);

    // ほかの人のパーティーがあれば「参加」
    expect(find.text('チルピッピ'), findsOneWidget);
    expect(find.text('パーティーに参加する'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('戦闘や探索の途中は、パーティーを変えられない理由を出す', (tester) async {
    final server = _Server()
      ..adventure = {
        ..._adventure(),
        'party': {
          'members': ['ゾルファ'],
          'joined': true,
          'locked': '進行ロールの途中は、パーティーを変えられません。',
        },
      };
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    final leave = find.text('離脱する');
    await tester.scrollUntilVisible(leave, 200);
    expect(find.text('進行ロールの途中は、パーティーを変えられません。'), findsOneWidget);
    await tester.tap(leave, warnIfMissed: false);
    await _settle(tester, 10);
    expect(server.sent, isEmpty);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('左端を右へなぞると、ログが左から滑り出て、ログを左へなぞると閉じる', (tester) async {
    final server = _Server();
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);
    expect(find.text('冒険ログ'), findsNothing);

    await tester.dragFrom(const Offset(4, 300), const Offset(120, 0));
    // 動きの途中では、ログは左にはみ出している（滑り出ている最中）。
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.getTopLeft(find.byType(AdventureLogPanel)).dx, lessThan(0));
    await _settle(tester, 10);
    expect(find.text('冒険ログ'), findsOneWidget);
    expect(find.text('#アルゼーペン に送る（コマンドも可）'), findsOneWidget);
    // 出きったら、画面の余白（左右 12）にそろう。
    expect(tester.getTopLeft(find.byType(AdventureLogPanel)).dx, 12);

    // 左端をもう一度なぞっても、開いたまま。
    await tester.dragFrom(const Offset(4, 300), const Offset(120, 0));
    await _settle(tester, 10);
    expect(find.text('冒険ログ'), findsOneWidget);

    await tester.drag(find.byType(AdventureLogPanel), const Offset(-150, 0));
    await _settle(tester, 10);
    expect(find.text('冒険ログ'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('冒険のログから、エリアのチャンネルへ発言できる', (tester) async {
    final server = _Server();
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    await tester.tap(find.text('ログ'));
    await _settle(tester, 10);
    expect(find.text('#アルゼーペン に送る（コマンドも可）'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'こんにちは');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await _settle(tester, 30);
    expect(server.posted, ['こんにちは']);
    expect(server.sent, isEmpty);
    // 送った発言が記録に出て、入力欄は空になる
    expect(find.text('こんにちは'), findsOneWidget);
    expect(find.textContaining('【Raspberry Garden】'), findsNothing);
    expect(find.text('ゾルファ'), findsWidgets);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('ほかの方の宣言で止まったときは、確かめてから ?dec close で閉じられる', (tester) async {
    final server = _Server()
      ..adventure = _adventure(prompt: {..._declaration, 'forMe': false});
    server.onCommand = (command) {
      if (command == '?dec close') server.adventure = _adventure();
    };
    await tester.pumpWidget(
      MaterialApp(home: AdventurePage(session: server.session())),
    );
    await _settle(tester, 10);

    expect(find.text('ほかの方が宣言しています。終わるまで少しお待ちください。'), findsOneWidget);
    // 自分の冒険を止める「緊急停止」（メニュー）とは別のもの
    expect(find.text('緊急停止'), findsNothing);
    await tester.tap(find.text('この宣言を閉じる'));
    await _settle(tester, 5);
    // やめれば何も送らない
    await tester.tap(find.text('やめる'));
    await _settle(tester, 5);
    expect(server.sent, isEmpty);

    await tester.tap(find.text('この宣言を閉じる'));
    await _settle(tester, 5);
    await tester.tap(find.text('閉じる'));
    await _settle(tester);
    expect(server.sent, ['?dec close']);
    expect(find.text('ほかの方が宣言しています。終わるまで少しお待ちください。'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });
}
