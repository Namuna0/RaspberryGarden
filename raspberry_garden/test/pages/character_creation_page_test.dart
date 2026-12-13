import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/pages/character_creation_page.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/creation/creation_parts.dart';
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
            return _json({'loggedIn': true, 'name': body['name']});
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

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('基本・種族・能力値を選び、作りかけを保存する', (tester) async {
    final server = _Server();
    await _open(tester, server);

    await tester.enterText(find.byType(TextField).first, 'ミナ');
    await tester.tap(find.text('女性'));
    await _settle(tester);

    // ライフパスは窓から選ぶ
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
    expect(find.textContaining('習得条件のある（通常は選べない）ライフパス'), findsOneWidget);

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

    // 種族
    await _next(tester);
    await tester.tap(find.text('種族を選ぶ'));
    await _settle(tester);
    expect(find.byType(RacePickerSheet), findsOneWidget);
    await tester.tap(find.text('北方人'));
    await _settle(tester);
    expect(find.text('人間　生命+10% 筋力+10%'), findsOneWidget);
    await tester.tap(find.text('ハイランダー'));
    await _settle(tester);

    // 能力値：生命の基礎を入れると、合計が出る（(60-5)×1.1 = 60）
    await _next(tester);
    expect(find.text('!rr 10 40+2d20'), findsOneWidget);
    final vitCell = find.descendant(
      of: find.byType(NumberCell).first,
      matching: find.byType(TextField),
    );
    await tester.enterText(vitCell, '60');
    await _settle(tester);
    expect(find.text('(60+0+-5+0+0)×1.1'), findsOneWidget);
    expect(find.text('60'), findsWidgets);

    // 種族%の欄に切り替えると、種族の倍率が入っている
    await tester.tap(find.text('種族%'));
    await _settle(tester);
    expect(
      find.descendant(
        of: find.byType(NumberCell).first,
        matching: find.text('110'),
      ),
      findsOneWidget,
    );

    // 作りかけは端末に保存される
    final prefs = await SharedPreferences.getInstance();
    final saved =
        jsonDecode(prefs.getString('character_creation_draft')!)
            as Map<String, dynamic>;
    expect(saved['name'], 'ミナ');
    expect(saved['gender'], '女性');
    expect(saved['race'], '北方人');
    expect(saved['lifePaths'], ['お淑やか']);
    expect(saved['birthPlace'], 'マーゼランド王国');
    expect(saved['raceSkills'], ['ハイランダー']);
    expect((saved['abilityBase'] as Map)['vit'], 60);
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
    await tester.tap(find.text('ナイト').last);
    await _settle(tester);
    await tester.tap(find.text('スラッシュ'));
    await _settle(tester);
    expect(find.text('1/7'), findsOneWidget);
    expect(find.text('1/3'), findsOneWidget); // 設定クラスの合計ランク

    // ナイトをやめると、設定クラスとスキルからも外れる
    await tester.tap(find.text('ナイト').first);
    await _settle(tester);
    expect(find.text('《ナイト》のスキル'), findsNothing);
    expect(find.text('0/7'), findsOneWidget);
  });

  testWidgets('確認で登録すると、Bot に作成を送り、作りかけを消す', (tester) async {
    final data = creationTestData();
    SharedPreferences.setMockInitialValues({
      'character_creation_draft': jsonEncode(tonyDraft(data).toJson()),
    });
    final server = _Server();
    String? created;
    await _open(tester, server, onCreated: (name) => created = name);

    expect(find.text('冒険者トニー'), findsOneWidget); // 作りかけの続き
    await tester.tap(find.text('確認'));
    await _settle(tester);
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

    await tester.tap(find.text('このキャラクターを登録する'));
    await _settle(tester);
    expect(server.created.single['name'], '冒険者トニー');
    expect(server.created.single['appUserId'], 'U1');
    expect(server.created.single['classes'], ['一般', 'ナイト', 'ソルジャー']);
    expect(server.created.single['exp'], 30);
    expect(server.created.single['det'], 30);
    expect(server.created.single['resourceAdds'], {'MP': 10});
    expect(find.text('《冒険者トニー》を登録しました'), findsOneWidget);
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
    await tester.tap(find.text('このキャラクターを登録する'));
    await _settle(tester);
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
    expect(server.created, isEmpty);
  });
}
