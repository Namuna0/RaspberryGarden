import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/models/character_creation.dart';
import 'package:raspberry_garden/pages/character_creation_page.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/creation/creation_pickers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/character_creation_test.dart';

http.Response _json(Object? data, {int status = 200}) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// creation-data は creationTestData と同じ内容を返す。
final _dataJson = {
  // 初期所有品の記録先に選べるリストと、所持金にも入れられる硬貨
  'storageLists': ['装備', '貴重品', 'レシピ', '道具', '素材', '農業', 'ハウジング'],
  'coins': {'ジルダ銅貨': 1, 'ジルダ銀貨': 12, 'ジルダ金貨': 144, 'ジルダ聖銀貨': 1728},
  'startArea': 'アルゼーペン',
  // ルールの初期所有品（サーバーが返す）
  'startingItems': [
    {'name': 'ジルダ金貨', 'count': 3},
    {'name': '精霊石', 'count': 20},
    {'name': '封じられた精霊石', 'count': 30},
  ],
  'races': [
    {
      'name': '北方人',
      'kinds': ['人間'],
      'ability': {'生命': 10, '筋力': 10},
      'element': <String, int>{},
      'skills': ['ハイランダー', '不屈の胆力'],
      'traits': <String>[],
      'traitChoices': 0,
      'prohibited': <String>[],
      'restricted': false,
    },
  ],
  'commons': <Object>[],
  'classes': [
    {
      'name': '一般',
      'kind': '一般クラス',
      'rank': 0,
      'stats': <String, int>{},
      'skills': ['応急手当'],
    },
    {
      'name': 'ナイト',
      'kind': '戦士クラス',
      'rank': 1,
      'stats': {
        '生命': 16,
        '精神': 13,
        '筋力': 13,
        '知力': 6,
        '魔力': 6,
        '器用': 11,
        '敏捷': 8,
        '感知': 6,
        '魅力': 11,
        '幸運': 9,
      },
      'skills': ['スラッシュ', 'ブロッキング'],
    },
    {
      'name': 'ソルジャー',
      'kind': '戦士クラス',
      'rank': 1,
      'stats': {
        '生命': 13,
        '精神': 11,
        '筋力': 13,
        '知力': 6,
        '魔力': 9,
        '器用': 16,
        '敏捷': 11,
        '感知': 8,
        '魅力': 6,
        '幸運': 6,
      },
      'skills': ['スラッシュ', 'ガードブレイク'],
    },
    {'name': 'パラディン', 'kind': '戦士クラス', 'rank': 2, 'skills': <String>[]},
    {
      'name': '冒険者',
      'kind': '一般クラス',
      'rank': 1,
      'skills': ['ゆびきり'],
      'groups': ['冒険者共通スキル'],
      'items': [
        {'name': '冒険者ギルドの証明書-ブロンズ-', 'count': 1},
      ],
    },
  ],
  'skillGroups': [
    {
      'name': '冒険者共通スキル',
      'kind': '一般クラス',
      'skills': ['野営'],
    },
  ],
  'lifePaths': [
    {'name': '勤勉', 'group': '性格', 'ability': <String, int>{}},
    {
      'name': 'お淑やか',
      'group': '性格',
      'ability': {'生命': -5, '精神': 5, '魅力': 5, '敏捷': -5, '幸運': 5},
      'restricted': true,
      'effects': ['MP最大値+10'],
      'applied': {
        'resourceAdds': {'MP': 10},
      },
    },
  ],
  'birthPlaces': [
    {
      'name': 'マーゼランド王国',
      'conditions': '',
      'effects': ['経験値と決意を30獲得する。'],
      'restricted': false,
      'applied': {'exp': 30, 'det': 30},
    },
    {
      'name': 'サンザルデ連邦',
      'effects': ['経験値を30獲得する。', '《南ロリア語》を決意消費無しで習得しても良い。'],
      'applied': {
        'exp': 30,
        'freeSkills': ['南ロリア語'],
      },
    },
    {
      'name': '天界',
      'conditions': '自身の種族が《天使》であること',
      'effects': ['〈神聖術〉の習得に必要な消費決意が-6される。'],
      'restricted': true,
    },
  ],
};

class _Server {
  final List<Map<String, dynamic>> created = [];
  final List<Map<String, dynamic>> icons = [];
  bool exists = false;

  AppSession session() => AppSession(
    api: ApiClient(
      baseUrl: 'https://example.test',
      apiKey: 'KEY',
      httpClient: MockClient((req) async {
        switch (req.url.path) {
          case '/api/character/creation-data':
            return _json(_dataJson);
          case '/api/character/create':
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            if (exists) {
              return _json({
                'message': '「${body['name']}」というキャラクターはもういます。',
              }, status: 409);
            }
            created.add(body);
            return _json({
              'loggedIn': true,
              'name': body['name'],
              'records': ['✥実行したコマンド\n✓ ?login 冒険者トニー', '【所持金】0→432'],
            });
          case '/api/character/icon':
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            icons.add(body);
            return _json({'name': '冒険者トニー', 'iconUrl': body['url']});
          default:
            if (req.url.path.startsWith('/api/database/')) {
              return _json({
                'text':
                    '《${Uri.decodeComponent(req.url.pathSegments.last)}》\n【説明】テスト',
              });
            }
            return _json(null, status: 404);
        }
      }),
    ),
    userId: 'U1',
  );
}

Future<void> _settle(WidgetTester tester, [int steps = 20]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _open(
  WidgetTester tester,
  _Server server, {
  ValueChanged<String>? onCreated,
}) async {
  tester.view.physicalSize = const Size(420, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: CharacterCreationPage(
        session: server.session(),
        onCreated: onCreated,
      ),
    ),
  );
  await _settle(tester);
}

/// 一覧の下のほうにあるものは、見えるところまで送ってから押す。
Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await _settle(tester, 5);
  await tester.tap(finder);
  await _settle(tester);
}

Future<void> _next(WidgetTester tester) async {
  await tester.tap(find.textContaining('次へ'));
  await _settle(tester);
}

/// 登録のボタンを押し、パスワードを決める窓で入力して登録する。
Future<void> _registerWithPassword(WidgetTester tester) async {
  await tester.tap(find.text('このキャラクターを登録する'));
  await _settle(tester);
  // 確認が違えば登録しない
  await tester.enterText(
    find.byKey(const ValueKey('create-password')),
    'himitsu1',
  );
  await tester.enterText(
    find.byKey(const ValueKey('create-password-again')),
    'himitsu2',
  );
  await tester.tap(find.text('この内容で登録する'));
  await _settle(tester);
  expect(find.text('確認のパスワードが違います。'), findsOneWidget);
  await tester.enterText(
    find.byKey(const ValueKey('create-password-again')),
    'himitsu1',
  );
  await tester.tap(find.text('この内容で登録する'));
  await _settle(tester);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('能力値・属性値をダイスで決め、ライフパス・出身地・種族・名前を選び、作りかけを保存する', (tester) async {
    final server = _Server();
    await _open(tester, server);
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic> saved() =>
        jsonDecode(prefs.getString('character_creation_draft')!)
            as Map<String, dynamic>;
    Future<void> waitSave() => tester.pump(const Duration(milliseconds: 500));

    // ①能力値・属性値：最初の段階。値は手では入れられず、ダイスで決める
    expect(find.text('能力値'), findsWidgets);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('ダイスを振る'), findsWidgets);
    // 上の一覧（リソースと能力値）は、どの段階でも出ている
    expect(find.text('HP'), findsOneWidget);
    expect(find.text('幸運'), findsWidgets);

    await tester.tap(find.text('ダイスを振る').first);
    await _settle(tester);
    // 振れるのは1回だけ（ボタンは消える）
    expect(find.text('ダイスを振りました（40+2d20 を10回）'), findsOneWidget);
    await waitSave();
    final rolled = Map<String, dynamic>.from(saved()['abilityBase'] as Map);
    expect(rolled.keys, hasLength(10));
    for (final v in rolled.values) {
      expect(v, inInclusiveRange(42, 80));
    }

    // 2つ押すと入れ替わる（生命と幸運）
    await tester.tap(find.byKey(const ValueKey('base-vit')));
    await _settle(tester, 5);
    await _tapVisible(tester, find.byKey(const ValueKey('base-luk')));
    await waitSave();
    final swapped = saved()['abilityBase'] as Map;
    expect(swapped['vit'], rolled['luk']);
    expect(swapped['luk'], rolled['vit']);

    await tester.scrollUntilVisible(
      find.text('ダイスを振る'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await _tapVisible(tester, find.text('ダイスを振る'));
    await waitSave();
    expect(find.text('ダイスを振りました（1d100 を6回）'), findsOneWidget);
    final elements = saved()['elementBase'] as Map;
    expect(elements['fire'], inInclusiveRange(1, 100));
    expect(elements['light'], 0);
    expect(find.text('ダイスを振る'), findsNothing);

    // ②ライフパスは窓から選ぶ
    await _next(tester);
    expect(find.text('HP'), findsOneWidget);
    await tester.tap(find.text('ライフパスを選ぶ'));
    await _settle(tester);
    expect(find.byType(LifePathPickerSheet), findsOneWidget);
    expect(find.text('条件あり'), findsOneWidget);
    await tester.tap(find.text('お淑やか'));
    await tester.pump();
    await tester.tap(find.text('決める'));
    await _settle(tester);
    expect(find.text('お淑やか'), findsOneWidget);
    expect(find.text('生命-5 精神+5 魅力+5 敏捷-5 幸運+5\nMP最大値+10'), findsOneWidget);
    expect(find.textContaining('習得条件のあるライフパス'), findsOneWidget);

    // バースプレイスも窓から選ぶ（条件のあるものは分けて並ぶ）。選ぶと効果が出る
    await _tapVisible(tester, find.text('バースプレイスを選ぶ'));
    await _settle(tester);
    expect(find.byType(BirthPlacePickerSheet), findsOneWidget);
    expect(find.text('条件のある出身地'), findsOneWidget);
    await tester.tap(find.text('マーゼランド王国'));
    await _settle(tester);
    expect(find.byType(BirthPlacePickerSheet), findsNothing);
    expect(find.text('経験値と決意を30獲得する。'), findsOneWidget);
    expect(find.text('バースプレイスを選び直す'), findsOneWidget);

    // ③種族：選ぶと倍率が自動で入る
    await _next(tester);
    await tester.tap(find.text('種族を選ぶ'));
    await _settle(tester);
    expect(find.byType(RacePickerSheet), findsOneWidget);
    await tester.tap(find.text('北方人'));
    await _settle(tester);
    expect(find.text('人間　生命+10% 筋力+10%'), findsOneWidget);
    await tester.tap(find.text('ハイランダー'));
    await _settle(tester);

    // 能力値の段階に戻ると、ライフパスと種族が入っている（生命：(基礎+0-5+0+0)×1.1）
    await tester.tap(find.text('能力値').first);
    await _settle(tester);
    final vit = swapped['vit'] as int;
    expect(find.text('($vit+0+-5+0+0)×1.1'), findsOneWidget);
    expect(find.text('${(vit - 5) * 110 ~/ 100}'), findsWidgets);

    // 名前と性別は最後の確認で決める
    await tester.tap(find.text('確認'));
    await _settle(tester);
    await tester.enterText(find.byType(TextField).first, 'ミナ');
    await tester.tap(find.text('女性'));
    await _settle(tester);
    await waitSave();

    final draft = saved();
    expect(draft['name'], 'ミナ');
    expect(draft['gender'], '女性');
    expect(draft['race'], '北方人');
    expect(draft['lifePaths'], ['お淑やか']);
    expect(draft['birthPlace'], 'マーゼランド王国');
    expect(draft['raceSkills'], ['ハイランダー']);
  });

  testWidgets('通常選択不可の種族とライフパスは灰色で押せない。前に選んだものは外せる', (tester) async {
    final chosen = <String>[];
    List<String>? done;
    Future<void> show(Widget sheet) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: sheet)));
      await tester.pumpAndSettle();
    }

    await show(
      RacePickerSheet(
        races: const [
          CreationRace(name: 'エルフ', restricted: true),
          CreationRace(name: '古代神', restricted: true, unselectable: true),
        ],
        selected: null,
        onChoose: (r) => chosen.add(r.name),
        onDetail: (n) => chosen.add('詳しく $n'),
      ),
    );
    expect(find.text('通常選択不可'), findsOneWidget);
    expect(find.text('条件あり'), findsOneWidget);
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
    await tester.tap(find.text('古代神'));
    await tester.tap(find.text('エルフ'));
    await tester.tap(find.byTooltip('《古代神》を詳しく見る'));
    expect(chosen, ['エルフ', '詳しく 古代神']);

    await show(
      LifePathPickerSheet(
        lifePaths: const [
          CreationLifePath(name: '勤勉'),
          CreationLifePath(name: '王家', restricted: true, unselectable: true),
          CreationLifePath(name: '聖女', restricted: true, unselectable: true),
        ],
        selected: const ['聖女'],
        onDone: (l) => done = [...l],
        onDetail: (_) {},
      ),
    );
    await tester.tap(find.text('王家'));
    await tester.tap(find.text('聖女'));
    await tester.tap(find.text('勤勉'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('聖女'));
    await tester.tap(find.text('決める'));
    expect(done, ['勤勉']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('クラス：一般とランク1のクラスを2つまで、設定クラスとスキルを選ぶ', (tester) async {
    final server = _Server();
    await _open(tester, server);
    await tester.tap(find.text('クラス'));
    await _settle(tester);

    await tester.tap(find.text('ナイト'));
    await _settle(tester);
    // 習得したナイトが設定クラスとスキルにも出る
    expect(find.text('ナイト'), findsNWidgets(2));
    expect(find.text('《ナイト》のスキル'), findsOneWidget);
    await _tapVisible(tester, find.text('ナイト').last);
    await _tapVisible(tester, find.text('スラッシュ'));
    expect(find.text('1/7'), findsOneWidget);
    expect(find.text('クラス 1/3'), findsOneWidget); // 設定クラスの数
    expect(find.text('ランク 1/3'), findsOneWidget); // 設定クラスの合計ランク

    // ナイトをやめると、設定クラスとスキルからも外れる
    await _tapVisible(tester, find.text('ナイト').first);
    expect(find.text('《ナイト》のスキル'), findsNothing);
    expect(find.text('0/7'), findsOneWidget);

    // ランク2のクラスは出さない。一般クラスの冒険者は選べ、共通スキルは別の欄に出る
    expect(find.text('パラディン'), findsNothing);
    await _tapVisible(tester, find.text('冒険者'));
    expect(find.text('《冒険者》のスキル'), findsOneWidget);
    expect(find.text('〈冒険者共通スキル〉'), findsOneWidget);
    expect(find.text('野営'), findsOneWidget);

    // 初期所有品は確認に出す（冒険者の証明書も）
    await tester.tap(find.text('確認'));
    await _settle(tester);
    await tester.scrollUntilVisible(
      find.text('冒険者ギルドの証明書-ブロンズ-×1'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('初期所有品'), findsOneWidget);
    expect(find.text('所持金：432ジルダ'), findsOneWidget);
    expect(find.text('現在位置：アルゼーペン'), findsOneWidget);
    expect(find.text('ジルダ金貨×3'), findsOneWidget);
    expect(find.text('封じられた精霊石×30'), findsOneWidget);
    // ジルダ金貨は所持金、精霊石・封じられた精霊石・冒険者ギルドの証明書は貴重品に、選ばなくても入る
    expect(find.text('所持金 に入ります（自動）'), findsOneWidget);
    expect(find.text('貴重品 に入ります（自動）'), findsNWidgets(3));
    expect(find.text('入れるリストを選んでください'), findsNothing);
  });

  testWidgets('確認で登録すると、Bot に作成を送り、作りかけを消す', (tester) async {
    final data = creationTestData();
    SharedPreferences.setMockInitialValues({
      'character_creation_draft': jsonEncode(
        (tonyDraft(data)..iconUrl = 'https://example.com/tony.png').toJson(),
      ),
    });
    final server = _Server();
    String? created;
    await _open(tester, server, onCreated: (name) => created = name);

    await tester.tap(find.text('確認'));
    await _settle(tester);
    expect(find.text('冒険者トニー'), findsOneWidget); // 作りかけの続き（名前は確認の段階）
    // 顔アイコンも確認の段階で入れられる（作りかけに残る）
    expect(find.text('https://example.com/tony.png'), findsOneWidget);
    expect(find.textContaining('【種族】'), findsNothing); // 見出しと値に分けて出す
    // 作成のときの効果：自動で反映するものと、そのほかの効果
    await tester.scrollUntilVisible(
      find.text('合計：経験値30・決意30'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('《お淑やか》MP最大値+10'), findsOneWidget);
    expect(find.text('《マーゼランド王国》経験値と決意+30'), findsOneWidget);
    expect(find.text('・経験値と決意を30獲得する。'), findsOneWidget);
    // ステータスの文（下のほう）
    await tester.scrollUntilVisible(
      find.textContaining('冒険者トニー', findRichText: true),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await _settle(tester);

    await _registerWithPassword(tester);
    expect(server.created.single['name'], '冒険者トニー');
    // パスワードは登録のときに決めて送る（作りかけには残さない）
    expect(server.created.single['password'], 'himitsu1');
    expect(server.created.single['appUserId'], 'U1');
    expect(server.created.single['classes'], ['一般', 'ナイト', 'ソルジャー']);
    expect(server.created.single['exp'], 30);
    expect(server.created.single['det'], 30);
    expect(server.created.single['resourceAdds'], {'MP': 10});
    // 装備の画面の最大値・初期所有品の記録先・顔アイコンも一緒に送る（Bot が ?set res・?coin・?stg・?set icon で登録する）
    expect(server.created.single['resourceMax'], isA<Map<String, dynamic>>());
    expect(server.created.single['items'], [
      {'name': 'ジルダ金貨', 'count': 3, 'list': '所持金'},
      {'name': '精霊石', 'count': 20, 'list': '貴重品'},
      {'name': '封じられた精霊石', 'count': 30, 'list': '貴重品'},
    ]);
    expect(server.created.single['iconUrl'], 'https://example.com/tony.png');
    expect(server.icons, isEmpty);
    // 結果の窓には、実行したコマンドの詳細を出さない
    expect(find.text('「冒険者トニー」を登録しました'), findsOneWidget);
    expect(
      find.textContaining('?login 冒険者トニー', findRichText: true),
      findsNothing,
    );
    expect(find.text('コピー'), findsNothing);
    await tester.tap(find.text('とじる'));
    await _settle(tester);
    expect(created, '冒険者トニー');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('character_creation_draft'), isNull);
  });

  testWidgets('出身地の言語は、ふだんは習得し、押すと外せる', (tester) async {
    final data = creationTestData();
    SharedPreferences.setMockInitialValues({
      'character_creation_draft': jsonEncode(
        (tonyDraft(data)..birthPlace = 'サンザルデ連邦').toJson(),
      ),
    });
    await _open(tester, _Server());
    await tester.tap(find.text('ライフパス'));
    await _settle(tester);
    final chip = find.text('《南ロリア語》');
    await tester.scrollUntilVisible(
      chip,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('経験値を30獲得する。\n《南ロリア語》を決意消費無しで習得しても良い。'), findsOneWidget);
    await _tapVisible(tester, chip);
    await tester.pump(const Duration(milliseconds: 500)); // 保存を待つ
    final prefs = await SharedPreferences.getInstance();
    final saved =
        jsonDecode(prefs.getString('character_creation_draft')!)
            as Map<String, dynamic>;
    expect(saved['declinedFreeSkills'], ['南ロリア語']);
  });

  testWidgets('同じ名前がもういるときは、Bot の理由を出して作りかけを残す', (tester) async {
    final data = creationTestData();
    SharedPreferences.setMockInitialValues({
      'character_creation_draft': jsonEncode(tonyDraft(data).toJson()),
    });
    final server = _Server()..exists = true;
    await _open(tester, server);
    await tester.tap(find.text('確認'));
    await _settle(tester);
    await _registerWithPassword(tester);
    expect(find.text('登録できませんでした: 「冒険者トニー」というキャラクターはもういます。'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('character_creation_draft'), isNotNull);
  });

  testWidgets('名前が無いと登録のボタンは押せない', (tester) async {
    final server = _Server();
    await _open(tester, server);
    await tester.tap(find.text('確認'));
    await _settle(tester);
    expect(find.text('種族を選んでください'), findsOneWidget);
    await tester.tap(find.text('このキャラクターを登録する'));
    await _settle(tester);
    // 押せないので、パスワードの窓も出ない
    expect(find.text('パスワードを決める'), findsNothing);
    expect(server.created, isEmpty);
  });
}
