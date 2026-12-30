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

import '../models/character_status_edit_test.dart' show statusSample;

const _resources =
    '✥ページ1\n●リソース\n【HP】50/660【SP】40/66\n【SAN】700/726【MP】43/43\n【倍率】1.0\n●状態\n';

http.Response _json(Object data) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// 成長点の返事（レベル3：獲得36・割り振り済み10、生命の成長は上限20まで）。
Map<String, Object> _growth({int vit = 10, int remaining = 26}) => {
  'level': 3,
  'startingLevel': 1,
  'earned': 36,
  'spent': 36 - remaining,
  'remaining': remaining,
  'perAbilityLimit': 20,
  'perLevelUpLimit': 10,
  'abilities': [
    {'code': 'vit', 'label': '生命', 'growth': vit},
    {'code': 'pow', 'label': '精神', 'growth': 0},
  ],
};

/// 成長点の読み書きを受けるサーバー。割り振りの本文を [posts] に入れる。
AppSession _session(List<Map<String, dynamic>> posts) => AppSession(
  api: ApiClient(
    baseUrl: 'https://example.test',
    apiKey: 'KEY',
    httpClient: MockClient((req) async {
      if (req.method == 'POST' && req.url.path == '/api/character/growth') {
        posts.add(jsonDecode(req.body) as Map<String, dynamic>);
        return _json({
          'ok': true,
          'message': '',
          'record': '?set vit 60 12 0 0 0 1.1\nステータスを更新しました',
          'growth': _growth(vit: 12, remaining: 24),
        });
      }
      return _json(_growth());
    }),
  ),
  userId: 'U1',
);

/// ステータスとリソースの文章を表示し、押した要素を StatusEditor の窓に渡す画面。
Widget _host(
  List<String> sent, {
  String status = statusSample,
  List<Map<String, dynamic>>? posts,
  List<String>? reloads,
}) {
  final actions = CharacterActions(
    busy: false,
    page: 1,
    texts: {
      statusPath: CharacterText(name: '戦士テスト', text: status),
      '/api/character/resources': CharacterText(
        name: '戦士テスト',
        text: _resources,
      ),
    },
    send: (command) async => sent.add(command),
    reload: () async => reloads?.add('reload'),
  );
  final editor = StatusEditor(_session(posts ?? []));
  return MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => SingleChildScrollView(
          child: Column(
            children: [
              for (final text in [status, _resources])
                CharacterTextView(
                  text: text,
                  canTap: editor.canTap,
                  onTap: (tap) => editor.open(context, actions, tap),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 一覧の名前・見出しの札。
Finder _card(String text) =>
    find.ancestor(of: find.text(text), matching: find.byType(InkWell)).first;

/// 【ラベル】の札（「生命  66(…)」の形で出る）。
Finder _label(String label) => find
    .ancestor(
      of: find.textContaining(RegExp('^$label  '), findRichText: true),
      matching: find.byType(InkWell),
    )
    .first;

/// 能力値の見出し（成長点の割り振りを開くボタン）。
Finder _abilityHeading() => find
    .ancestor(
      of: find.textContaining('能力値', findRichText: true),
      matching: find.byType(InkWell),
    )
    .first;

Future<void> _open(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _submit(WidgetTester tester, String label) async {
  final button = find.widgetWithText(BattlePillButton, label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('基本の欄を押すと、?set sta でまとめて設定する', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_host(sent));
    await _open(tester, _label('種族'));
    expect(find.text('基本'), findsWidgets);
    // 名前の欄（変えない値）はそのまま、ライフパス2を変える
    await tester.enterText(find.widgetWithText(TextField, '予言の子'), '勤勉');
    await tester.pump();
    await _submit(tester, 'この値にする');
    expect(sent, ['?set sta エルフ 女性 ブルジョワ 勤勉 マーゼランド王国']);
  });

  testWidgets('ライフパスは空けてもよく、ほかの基本の欄は空けられない', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_host(sent));
    await _open(tester, _label('種族'));
    BattlePillButton button() => tester.widget<BattlePillButton>(
      find.widgetWithText(BattlePillButton, 'この値にする'),
    );
    await tester.enterText(find.widgetWithText(TextField, '女性'), '');
    await tester.pump();
    expect(find.text('空白の無い名前を入れてください'), findsOneWidget);
    expect(button().onTap, isNull);
    await tester.enterText(find.byType(TextField).at(1), '男性');
    await tester.enterText(find.widgetWithText(TextField, '予言の子'), '');
    await tester.pump();
    expect(find.text('空白の無い名前を入れてください'), findsNothing);
    await _submit(tester, 'この値にする');
    expect(sent, ['?set sta エルフ 男性 ブルジョワ  マーゼランド王国']);
  });

  testWidgets('能力値の見出しを押すと成長点の割り振りを開き、確かめてから送り、結果を窓で出す（内訳の入力は無い）', (tester) async {
    final sent = <String>[];
    final posts = <Map<String, dynamic>>[];
    final reloads = <String>[];
    await tester.pumpWidget(_host(sent, posts: posts, reloads: reloads));
    await _open(tester, _abilityHeading());
    expect(find.text('成長点の割り振り'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.textContaining('残りの成長点 26'), findsOneWidget);

    // 割り振るまでは送れない
    expect(
      tester.widget<BattlePillButton>(find.widgetWithText(BattlePillButton, '割り振る')).onTap,
      isNull,
    );
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('生命に1割り振る'));
      await tester.pump();
    }
    expect(find.text('成長 10 → 12'), findsOneWidget);
    expect(find.textContaining('残りの成長点 24'), findsOneWidget);
    await _submit(tester, '2 点を割り振る');

    // 振り戻せないことを確かめてから送る
    expect(find.textContaining('振り戻せません'), findsWidgets);
    await tester.tap(find.widgetWithText(TextButton, '割り振る'));
    await tester.pumpAndSettle();
    expect(posts, [
      {
        'appUserId': 'U1',
        'points': {'vit': 2},
      },
    ]);
    // チャットのコマンドは送らない（サーバーが既存の ?set vit で行う）。結果は窓で出す
    expect(sent, isEmpty);
    expect(find.text('成長点の割り振り：できました'), findsOneWidget);
    expect(find.textContaining('?set vit 60 12 0 0 0 1.1'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    expect(reloads, ['reload']);
  });

  testWidgets('1つの能力値の上限と残りの成長点より多くは割り振れない', (tester) async {
    await tester.pumpWidget(_host([]));
    await _open(tester, _abilityHeading());
    // 生命の成長は10・上限20なので、10まで
    for (var i = 0; i < 12; i++) {
      await tester.tap(find.byTooltip('生命に1割り振る'));
      await tester.pump();
    }
    expect(find.text('成長 10 → 20'), findsOneWidget);
    // 割り振る前なら、その場で減らせる
    await tester.tap(find.byTooltip('生命の割り振りを1減らす'));
    await tester.pump();
    expect(find.text('成長 10 → 19'), findsOneWidget);
  });

  testWidgets('属性値・リソース（最大値・今の値）と各能力値の行は押せない（能力値は見出しで割り振る）', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_host(sent));
    for (final label in ['火属性', 'MP最大値', 'HP最大値', 'HP', 'MP', '生命', '精神']) {
      expect(
        find.ancestor(
          of: find.textContaining(RegExp('^$label  '), findRichText: true),
          matching: find.byType(InkWell),
        ),
        findsNothing,
        reason: label,
      );
    }
    expect(sent, isEmpty);
  });

  testWidgets('レベル・経験値・決意は、新しい値との差を送る', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_host(sent));
    await _open(tester, _label('経験値'));
    await tester.enterText(find.byType(TextField), '25');
    await tester.pump();
    await _submit(tester, '25 にする');

    await _open(tester, _label('レベル'));
    await tester.tap(find.widgetWithText(BattlePillButton, '＋'));
    await tester.pump();
    await _submit(tester, '2 にする');
    expect(sent, ['?exp -5', '?level 1']);
  });

  testWidgets('習得スキルなどは、見出しで足し、名前で外す', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_host(sent));
    await _open(tester, _card('習得スキル'));
    expect(find.text('習得スキルに足す'), findsOneWidget);
    // 今ある名前は足せない
    await tester.enterText(find.byType(TextField), 'パリィ');
    await tester.pump();
    await _submit(tester, '足す');
    expect(sent, isEmpty);
    await tester.enterText(find.byType(TextField), 'ガード');
    await tester.pump();
    await _submit(tester, '足す');

    await _open(tester, _card('習得特性'));
    await tester.enterText(find.byType(TextField), '剛腕');
    await tester.pump();
    await _submit(tester, '足す');

    await _open(tester, _card('女神ウタレアの加護'));
    expect(find.text('習得称号：女神ウタレアの加護'), findsOneWidget);
    await _submit(tester, '外す');
    expect(sent, [
      '?add sta 習得スキル ガード',
      '?add sta 習得特性 剛腕',
      '?remove sta 習得称号 女神ウタレアの加護',
    ]);
  });

  testWidgets('ディスティニースパイクは、見出しで足し、名前で個数を変える', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_host(sent));
    await _open(tester, _card('ディスティニースパイク'));
    await tester.enterText(find.byType(TextField), '一般');
    await tester.pump();
    await _submit(tester, '足す');

    await _open(tester, _card('スラッシュ3rd'));
    expect(find.text('ディスティニースパイク：スラッシュ'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '0');
    await tester.pump();
    await _submit(tester, '0 にする');
    expect(sent, ['?sta ディスティニースパイク 一般 1', '?sta ディスティニースパイク スラッシュ -2']);
  });

  testWidgets('特殊ステートは表示だけで、押して変えられない', (tester) async {
    final sent = <String>[];
    const daily =
        '$statusSample●特殊ステート\n【宿回数】残り2/3\n【クエスト回数】残り3/3\n【採取回数】残り5/5\n【行動不能】12/18 6:00まで\n【最後に訪れた町】ハーセルドルフ\n';
    await tester.pumpWidget(_host(sent, status: daily));
    for (final label in ['宿回数', 'クエスト回数', '採取回数', '行動不能', '最後に訪れた町']) {
      expect(
        find.textContaining(RegExp('^$label  '), findRichText: true),
        findsOneWidget,
        reason: label,
      );
      expect(
        find.ancestor(
          of: find.textContaining(RegExp('^$label  '), findRichText: true),
          matching: find.byType(InkWell),
        ),
        findsNothing,
        reason: label,
      );
    }
    expect(sent, isEmpty);
  });

  testWidgets('βテストスイッチが OFF なら、基本・成長・習得の一覧・ディスティニースパイクは押せない', (tester) async {
    BetaTestSwitch.enabled.value = false;
    addTearDown(() => BetaTestSwitch.enabled.value = true);
    final sent = <String>[];
    await tester.pumpWidget(_host(sent));
    for (final label in ['種族', '性別', 'レベル', '経験値', '決意']) {
      expect(
        find.ancestor(
          of: find.textContaining(RegExp('^$label  '), findRichText: true),
          matching: find.byType(InkWell),
        ),
        findsNothing,
        reason: label,
      );
    }
    for (final text in ['女神ウタレアの加護', '突撃', '一般', 'スラッシュ3rd', '習得スキル', 'ディスティニースパイク']) {
      final shown = find.textContaining(text, findRichText: true);
      expect(shown, findsWidgets, reason: text);
      expect(
        find.ancestor(of: shown, matching: find.byType(InkWell)),
        findsNothing,
        reason: text,
      );
    }
    // 能力値（成長点の割り振り）と設定クラスは、OFF でも変えられる
    await _open(tester, _abilityHeading());
    expect(find.text('成長点の割り振り'), findsOneWidget);
    expect(sent, isEmpty);
  });
}
