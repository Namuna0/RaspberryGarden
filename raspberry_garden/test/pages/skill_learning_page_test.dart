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
  String kind = 'そのほか',
  int rank = 0,
  String className = '',
  int? baseCost,
  List<(String, bool)> conditions = const [],
  List<String> notes = const [],
}) => {
  'name': name,
  'kind': kind,
  'rank': rank,
  'className': className,
  'group': group,
  'categories': [group, '攻撃'],
  'cost': cost,
  'baseCost': baseCost ?? cost,
  'conditions': [
    for (final (text, met) in conditions) {'text': text, 'met': met},
  ],
  'notes': notes,
};

Map<String, Object> _class(
  String name,
  String kind,
  int rank, {
  int cost = 90,
  bool learned = false,
  List<(String, bool)> conditions = const [],
  List<String> items = const [],
}) => {
  'name': name,
  'kind': kind,
  'rank': rank,
  'learned': learned,
  'cost': cost,
  'baseCost': cost,
  'items': items,
  'conditions': [
    for (final (text, met) in conditions) {'text': text, 'met': met},
  ],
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
  const thief = (kind: '射手', rank: 1, className: 'シーフ');
  final slash = _skill(
    'アックスマスタリー',
    'ウォーリアスキル',
    30,
    kind: '戦士',
    rank: 1,
    className: 'ウォーリア',
    baseCost: 90,
    notes: ['クラス《ウォーリア》で30'],
  );
  final skills = [
    _skill(
      'エルフ語',
      '語学スキル',
      0,
      kind: '一般',
      rank: 1,
      className: '語学',
      baseCost: 90,
      notes: ['バースプレイスで決意の消費なし'],
    ),
    _skill('受け流し', '戦士共通スキル', 90, kind: '戦士'),
    slash,
    _skill(
      '隠れる',
      'シーフスキル',
      90,
      kind: thief.kind,
      rank: thief.rank,
      className: thief.className,
    ),
    _skill(
      'サイレントステップ',
      'シーフスキル',
      90,
      kind: thief.kind,
      rank: thief.rank,
      className: thief.className,
      conditions: [('《隠れる》の習得', false)],
    ),
    _skill('号令', 'コマンダースキル', 90),
  ];
  final classes = [
    _class('一般', '一般', 1, cost: 0, learned: true),
    _class('冒険者', '一般', 1, items: ['冒険者ギルドの証明書']),
    _class('語学', '一般', 1),
    _class('ウォーリア', '戦士', 1, learned: true),
    _class('ナイト', '戦士', 1),
    _class('サムライ', '戦士', 2, cost: 270, conditions: [('称号《武士道》の習得', false)]),
    _class('シーフ', '射手', 1),
  ];
  Map<String, Object> list(
    int det, {
    List<Map<String, Object>>? skill,
    List<Map<String, Object>>? klass,
  }) => {
    'name': 'ゾルファ',
    'determination': det,
    'kinds': ['一般', '戦士', '射手', 'そのほか'],
    'classes': klass ?? classes,
    'skills': skill ?? skills,
  };

  /// 窓の「習得する」が押せるか。
  bool ready(WidgetTester tester) =>
      tester
          .widget<BattlePillButton>(
            find.widgetWithText(BattlePillButton, '習得する'),
          )
          .onTap !=
      null;

  Finder header(String name) => find.widgetWithText(LearnSectionHeader, name);
  Finder kind(String name) => find.descendant(
    of: find.byType(LearnKindTabs),
    matching: find.text(name),
  );
  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  testWidgets('大分類の札で切り替え、クラスはランクの順に縦に並ぶ', (tester) async {
    await tester.pumpWidget(_page((_) => _json(list(100))));
    await tester.pumpAndSettle();
    // 札は、届いた順。最初のものが開いている
    final tabs = ['一般', '戦士', '射手', 'そのほか'];
    for (var i = 1; i < tabs.length; i++) {
      expect(
        tester.getTopLeft(kind(tabs[i])).dx,
        greaterThan(tester.getTopLeft(kind(tabs[i - 1])).dx),
      );
    }
    expect(header('冒険者'), findsOneWidget);
    expect(header('ナイト'), findsNothing);

    await tap(tester, kind('戦士'));
    double top(Finder f) => tester.getTopLeft(f).dy;
    final order = [
      header('戦士共通スキル'),
      find.text('ランク1'),
      header('ウォーリア'),
      header('ナイト'),
      find.text('ランク2'),
      header('サムライ'),
    ];
    for (var i = 1; i < order.length; i++) {
      expect(top(order[i]), greaterThan(top(order[i - 1])));
    }
    expect(
      find.descendant(of: header('ウォーリア'), matching: find.text('習得済み')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: header('ナイト'), matching: find.text('決意 90')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: header('ナイト'), matching: find.text('残りのスキルなし')),
      findsOneWidget,
    );
    // クラスの表に無いスキルは「そのほか」
    await tap(tester, kind('そのほか'));
    expect(header('コマンダースキル'), findsOneWidget);
  });

  testWidgets('スキルを確かめてから習得し、結果を窓で見せて、一覧と決意を読み直す', (tester) async {
    var learned = false;
    Object? sent;
    await tester.pumpWidget(
      _page((req) {
        if (req.url.path.startsWith('/api/database/')) {
          expect(req.url.queryParameters['kind'], 'skill');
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
          learned ? list(50, skill: [...skills]..remove(slash)) : list(80),
        );
      }),
    );
    await tester.pumpAndSettle();
    expect(find.text('80'), findsOneWidget);
    await tap(tester, kind('戦士'));
    await tap(tester, header('ウォーリア'));
    await tap(tester, find.text('アックスマスタリー'));
    // 窓で、決意がどうなるか・理由・説明を見てから、一番下のボタンで習得する
    expect(find.text('ゾルファの決意 80 → 50（30消費）'), findsOneWidget);
    expect(find.text('クラス《ウォーリア》で30'), findsOneWidget);
    expect(find.text('消費した決意は戻りません。'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    expect(sent, isNull);
    await tap(tester, find.text('アックスマスタリー'));
    await tester.tap(find.text('習得する'));
    await tester.pumpAndSettle();
    expect(sent, {'appUserId': 'U1', 'skill': 'アックスマスタリー', 'cost': 30});
    expect(find.textContaining('《アックスマスタリー》を習得しました。'), findsOneWidget);
    expect(find.textContaining('?det -30'), findsOneWidget);

    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    // 選んでいた札と、開いていたクラスは、そのまま
    expect(find.text('アックスマスタリー'), findsNothing);
    expect(find.text('クラス《ウォーリア》の説明'), findsOneWidget);
    expect(find.text('50'), findsOneWidget);
  });

  testWidgets('クラスも、確かめてから習得する', (tester) async {
    Object? sent;
    await tester.pumpWidget(
      _page((req) {
        if (req.url.path.startsWith('/api/database/')) {
          expect(req.url.queryParameters['kind'], 'class');
          return _json({'id': '冒険者', 'text': '《冒険者》\n〈一般クラス〉'});
        }
        if (req.method == 'POST') {
          sent = jsonDecode(utf8.decode(req.bodyBytes));
          return _json({
            'ok': true,
            'message': 'クラス《冒険者》を習得しました。',
            'record': '',
          });
        }
        return _json(list(100));
      }),
    );
    await tester.pumpAndSettle();
    await tap(tester, header('冒険者'));
    await tap(tester, find.text('クラス《冒険者》を習得'));
    expect(find.text('ゾルファの決意 100 → 10（90消費）'), findsOneWidget);
    expect(find.text('習得すると《冒険者ギルドの証明書》を取得します。'), findsOneWidget);
    await tester.tap(find.text('習得する'));
    await tester.pumpAndSettle();
    expect(sent, {'appUserId': 'U1', 'class': '冒険者', 'cost': 90});
    expect(find.text('クラスの習得：できました'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();

    // 習得済みのクラスは、説明だけを見られる
    await tap(tester, header('一般'));
    await tap(tester, find.text('クラス《一般》の説明'));
    expect(find.text('習得済みのクラスです'), findsOneWidget);
    expect(ready(tester), isFalse);
  });

  testWidgets('決意や条件が足りないものは、足りないものを見せて押せない', (tester) async {
    await tester.pumpWidget(_page((_) => _json(list(80))));
    await tester.pumpAndSettle();
    await tap(tester, kind('射手'));
    await tap(tester, header('シーフ'));
    // クラスの行・その中のクラスの習得・スキル2つ
    expect(find.text('あと10'), findsNWidgets(4));
    expect(find.text('× 《隠れる》の習得'), findsOneWidget);
    await tap(tester, find.text('サイレントステップ'));
    expect(find.text('ゾルファの決意 80（90必要・あと10足りません）'), findsOneWidget);
    expect(find.text('× 《隠れる》の習得'), findsNWidgets(2));
    expect(ready(tester), isFalse);
  });

  testWidgets('名前やクラスで大分類をまたいで探せて、今習得できるものだけにも絞れる', (tester) async {
    await tester.pumpWidget(_page((_) => _json(list(80))));
    await tester.pumpAndSettle();

    // 探しているあいだは、開かなくても中が見える。「×」が出ても、上の欄の高さは変わらない
    final height = tester.getSize(find.byType(TextField)).height;
    await tester.enterText(find.byType(TextField), 'シーフ 隠れ');
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(TextField)).height, height);
    expect(find.text('射手・ランク1・シーフ'), findsOneWidget);
    expect(find.byType(LearnKindTabs), findsNothing);
    expect(find.byType(LearnEntryRow), findsOneWidget);
    // クラスも探せる
    await tester.enterText(find.byType(TextField), 'サムライ');
    await tester.pumpAndSettle();
    expect(find.text('クラス《サムライ》を習得'), findsOneWidget);
    expect(find.text('× 称号《武士道》の習得'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'ありません');
    await tester.pumpAndSettle();
    expect(find.text('「ありません」に当てはまるスキル・クラスはありません。'), findsOneWidget);
    await tester.tap(find.byTooltip('検索をやめる'));
    await tester.pumpAndSettle();

    // 習得済みのクラスは数えない
    expect(find.text('すべて 11'), findsOneWidget);
    await tester.tap(find.text('今習得できる 2'));
    await tester.pumpAndSettle();
    expect(header('冒険者'), findsNothing);
    await tap(tester, header('語学'));
    // クラスは決意が足りないので、スキルだけが出る
    expect(find.text('クラス《語学》を習得'), findsNothing);
    await tap(tester, find.text('エルフ語'));
    expect(find.text('ゾルファの決意は消費しません'), findsOneWidget);
    expect(find.text('消費した決意は戻りません。'), findsNothing);
    expect(ready(tester), isTrue);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    await tap(tester, kind('射手'));
    expect(find.text('「射手」に、今習得できるスキル・クラスはありません。'), findsOneWidget);
  });

  testWidgets('未ログインならログインの入力を出し、読めないときは読み直せる', (tester) async {
    var status = 409;
    Widget page() => _page(
      (_) => status == 200
          ? _json(list(80))
          : _json({
              'message': status == 409 ? 'ログインしてください。' : '読めませんでした。',
            }, status: status),
    );
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    expect(find.byType(CharacterLoginCard), findsOneWidget);

    status = 500;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    expect(find.text('読めませんでした。'), findsOneWidget);
    status = 200;
    await tester.tap(find.text('読み直す'));
    await tester.pumpAndSettle();
    expect(header('冒険者'), findsOneWidget);
  });
}
