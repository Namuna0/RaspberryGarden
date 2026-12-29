import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/pages/skill_learning_page.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/battle/battle_controls.dart';
import 'package:raspberry_garden/widgets/character/character_login_form.dart';
import 'package:raspberry_garden/widgets/character/skill_learning_parts.dart';

Map<String, Object> _skill(
  String name,
  String group,
  int cost, {
  int? baseCost,
  bool byClass = false,
  List<(String, bool)> conditions = const [],
  List<String> notes = const [],
}) => {
  'name': name,
  'group': group,
  'categories': [group, '攻撃'],
  'cost': cost,
  'baseCost': baseCost ?? cost,
  'byClass': byClass,
  'conditions': [
    for (final (text, met) in conditions) {'text': text, 'met': met},
  ],
  'notes': notes,
};

http.Response _json(Object? data, {int status = 200}) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Widget _page(http.Response Function(http.Request) respond) => MaterialApp(
  home: SkillLearningPage(
    session: AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async => respond(req)),
      ),
      userId: 'U1',
    ),
  ),
);

void main() {
  final slash = _skill(
    'アックスマスタリー',
    'ウォーリアスキル',
    30,
    baseCost: 90,
    byClass: true,
    notes: ['クラス《ウォーリア》で30'],
  );
  final skills = [
    _skill('隠れる', 'シーフスキル', 90),
    _skill('サイレントステップ', 'シーフスキル', 90, conditions: [('《隠れる》の習得', false)]),
    slash,
    _skill('エルフ語', '語学スキル', 0, baseCost: 90, notes: ['バースプレイスで決意の消費なし']),
  ];
  Map<String, Object> list(List<Map<String, Object>> skills, int det) => {
    'name': 'ゾルファ',
    'determination': det,
    'learned': 3,
    'skills': skills,
  };

  /// 窓の「習得する」が押せるか。
  bool ready(WidgetTester tester) =>
      tester
          .widget<BattlePillButton>(
            find.widgetWithText(BattlePillButton, '習得する'),
          )
          .onTap !=
      null;

  /// 分類の札（名前は、語尾の「スキル」を省いて出る）。
  Finder tile(String name) => find.widgetWithText(SkillGroupTile, name);

  testWidgets('確かめてから習得し、結果を窓で見せて、一覧と決意を読み直す', (tester) async {
    var learned = false;
    Object? sent;
    await tester.pumpWidget(
      _page((req) {
        if (req.url.path.startsWith('/api/database/')) {
          return _json({'id': 'アックスマスタリー', 'text': '《アックスマスタリー》\n〈斧〉'});
        }
        expect(req.url.path, '/api/character/skills');
        if (req.method == 'POST') {
          sent = jsonDecode(utf8.decode(req.bodyBytes));
          learned = true;
          return _json({
            'ok': true,
            'message': '《アックスマスタリー》を習得しました。\n決意 80 → 50（30消費）',
            'record': '✥実行したコマンド\n?add sta 習得スキル アックスマスタリー\n?det -30',
          });
        }
        return _json(
          learned ? list([...skills]..remove(slash), 50) : list(skills, 80),
        );
      }),
    );
    await tester.pumpAndSettle();

    // 習得しているクラスの札が先に並び、習得できる数が見える
    expect(
      tester.getTopLeft(tile('ウォーリア')).dy,
      lessThan(tester.getTopLeft(tile('シーフ')).dy),
    );
    // ほかの札は2列に並ぶ
    expect(tester.getTopLeft(tile('シーフ')).dy, tester.getTopLeft(tile('語学')).dy);
    expect(find.text('習得できる 1 / 1'), findsNWidgets(2));
    expect(find.text('全 2'), findsOneWidget);
    expect(find.text('80'), findsOneWidget);

    await tester.tap(tile('ウォーリア'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('アックスマスタリー'));
    await tester.pumpAndSettle();
    // 窓で、決意がどうなるか・理由・説明を見てから、一番下のボタンで習得する
    expect(find.text('ゾルファの決意 80 → 50（30消費）'), findsOneWidget);
    expect(find.text('クラス《ウォーリア》で30'), findsOneWidget);
    expect(find.text('消費した決意は戻りません。'), findsOneWidget);
    expect(sent, isNull);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    expect(sent, isNull);
    await tester.tap(find.text('アックスマスタリー'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('習得する'));
    await tester.pumpAndSettle();
    expect(sent, {'appUserId': 'U1', 'skill': 'アックスマスタリー', 'cost': 30});
    expect(find.textContaining('《アックスマスタリー》を習得しました。'), findsOneWidget);
    expect(find.textContaining('?det -30'), findsOneWidget);

    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    expect(tile('ウォーリア'), findsNothing);
    expect(find.text('50'), findsOneWidget);
  });

  testWidgets('決意や条件が足りないスキルは、足りないものを見せて押せない', (tester) async {
    await tester.pumpWidget(_page((_) => _json(list(skills, 80))));
    await tester.pumpAndSettle();
    await tester.tap(tile('シーフ'));
    await tester.pumpAndSettle();
    expect(find.text('あと10'), findsNWidgets(2));
    expect(find.text('× 《隠れる》の習得'), findsOneWidget);
    await tester.tap(find.text('サイレントステップ'));
    await tester.pumpAndSettle();
    expect(find.text('ゾルファの決意 80（90必要・あと10足りません）'), findsOneWidget);
    expect(find.text('× 《隠れる》の習得'), findsNWidgets(2));
    expect(ready(tester), isFalse);
  });

  testWidgets('同じ段の札は、1つだけ開く', (tester) async {
    await tester.pumpWidget(_page((_) => _json(list(skills, 80))));
    await tester.pumpAndSettle();
    await tester.tap(tile('ウォーリア'));
    await tester.tap(tile('シーフ'));
    await tester.pumpAndSettle();
    expect(find.text('隠れる'), findsOneWidget);
    await tester.tap(tile('語学'));
    await tester.pumpAndSettle();
    expect(find.text('隠れる'), findsNothing);
    expect(find.text('エルフ語'), findsOneWidget);
    // ほかの段は、開いたまま
    expect(find.text('アックスマスタリー'), findsOneWidget);
    await tester.tap(tile('語学'));
    await tester.pumpAndSettle();
    expect(find.text('エルフ語'), findsNothing);
  });

  testWidgets('名前や分類で探せて、今習得できるものだけにも絞れる', (tester) async {
    await tester.pumpWidget(_page((_) => _json(list(skills, 80))));
    await tester.pumpAndSettle();

    // 探しているあいだは、札を押さなくても中が見える。「×」が出ても、上の欄の高さは変わらない
    final height = tester.getSize(find.byType(TextField)).height;
    await tester.enterText(find.byType(TextField), 'シーフ 隠れ');
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(TextField)).height, height);
    expect(find.text('シーフスキル（1）'), findsOneWidget);
    expect(find.byType(SkillGroupTile), findsNothing);
    expect(find.textContaining('隠れる'), findsOneWidget);
    expect(find.textContaining('アックスマスタリー'), findsNothing);
    await tester.enterText(find.byType(TextField), 'ありません');
    await tester.pumpAndSettle();
    expect(find.text('「ありません」に当てはまるスキルはありません。'), findsOneWidget);
    await tester.tap(find.byTooltip('検索をやめる'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('今習得できる 2'));
    await tester.pumpAndSettle();
    expect(tile('シーフ'), findsNothing);
    await tester.tap(tile('語学'));
    await tester.pumpAndSettle();
    expect(find.text('消費なし'), findsOneWidget);
    await tester.tap(find.text('エルフ語'));
    await tester.pumpAndSettle();
    expect(find.text('ゾルファの決意は消費しません'), findsOneWidget);
    expect(find.text('消費した決意は戻りません。'), findsNothing);
    expect(ready(tester), isTrue);
  });

  testWidgets('スキルを押すと説明を見られる', (tester) async {
    await tester.pumpWidget(
      _page(
        (req) => req.url.path.startsWith('/api/database/')
            ? _json({
                'id': 'エルフ語',
                'text': '《エルフ語》\n〈語学スキル〉\n【パッシブ効果】\n・エルフ語を読み書きできる。',
              })
            : _json(list(skills, 80)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(tile('語学'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('エルフ語'));
    await tester.pumpAndSettle();
    expect(find.textContaining('エルフ語を読み書きできる。'), findsOneWidget);
  });

  testWidgets('未ログインならログインの入力を出し、読めないときは読み直せる', (tester) async {
    var status = 409;
    await tester.pumpWidget(
      _page(
        (_) => status == 200
            ? _json(list(skills, 80))
            : _json({
                'message': status == 409 ? 'ログインしてください。' : '読めませんでした。',
              }, status: status),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CharacterLoginCard), findsOneWidget);

    status = 500;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _page(
        (_) => status == 200
            ? _json(list(skills, 80))
            : _json({'message': '読めませんでした。'}, status: status),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('読めませんでした。'), findsOneWidget);
    status = 200;
    await tester.tap(find.text('読み直す'));
    await tester.pumpAndSettle();
    expect(tile('ウォーリア'), findsOneWidget);
  });
}
