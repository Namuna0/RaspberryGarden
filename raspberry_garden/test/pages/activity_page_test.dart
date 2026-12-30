import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/pages/activity_page.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/character/character_login_form.dart';
import 'package:raspberry_garden/widgets/data/data_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object data, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

AppSession _session(Future<http.Response> Function(http.Request) handler) =>
    AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient(handler),
      ),
      userId: 'U1',
    );

const _state =
    '●特殊ステート\n【宿回数】残り2/3\n【クエスト回数】残り3/3\n【採取回数】残り0/5\n【行動不能】12/18 6:00まで\n【最後に訪れた町】ハーセルドル\n';

Widget _page(AppSession session, {bool active = true}) => MaterialApp(
  home: ActivityPage(session: session, active: active),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('スマホの幅でも、回数の名前を「クエス…」と切らず、3つを横に並べる', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _page(
        _session(
          (req) async => switch (req.url.path) {
            '/api/character/current' => _json({
              'loggedIn': true,
              'name': 'ゾルファ',
            }),
            '/api/character/appstate' => _json({
              'name': 'ゾルファ',
              'text': _state,
            }),
            _ => _json({'message': '', 'quests': <Object>[]}),
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    final names = [
      for (final label in ['宿', 'クエスト', '採取'])
        tester.renderObject<RenderParagraph>(find.text(label)),
    ];
    expect(names.map((n) => n.didExceedMaxLines), everyElement(isFalse));
    final tops = [
      for (final label in ['宿', 'クエスト', '採取'])
        tester.getCenter(find.text(label)).dy,
    ];
    expect(tops.every((y) => (y - tops.first).abs() < 4), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('今日の残り回数・行動不能・最後に訪れた町を出す。読むだけ', (tester) async {
    final semantics = tester.ensureSemantics();
    final requests = <String>[];
    await tester.pumpWidget(
      _page(
        _session((req) async {
          requests.add('${req.method} ${req.url.path}');
          return switch (req.url.path) {
            '/api/character/current' => _json({
              'loggedIn': true,
              'name': 'ゾルファ',
            }),
            '/api/character/appstate' => _json({
              'name': 'ゾルファ',
              'text': _state,
            }),
            '/api/character/quests' => _json({
              'message': '',
              'quests': [
                {
                  'name': '万年ご無沙汰の良依頼',
                  'area': 'ヘーナの森村',
                  'facility': '蔓に覆われた家',
                  'acceptedAt': '12/24 18:23',
                  'text': '【依頼内容】5個の納品',
                },
                {'name': '羊皮紙を集めて', 'count': 3, 'note': '数えていません'},
              ],
            }),
            _ => _json({'error': 'none'}, 404),
          };
        }),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('活動'), findsOneWidget);
    expect(find.text('今日の活動'), findsOneWidget);
    for (final label in ['宿', 'クエスト', '採取']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.bySemanticsLabel('宿 残り2回 上限3回'), findsOneWidget);
    expect(find.bySemanticsLabel('採取 残り0回 上限5回'), findsOneWidget);
    expect(find.text('12/18 6:00まで'), findsOneWidget);
    expect(find.text('ハーセルドル'), findsOneWidget);
    expect(find.text('受注中のクエスト'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('万年ご無沙汰の良依頼'), 200);
    expect(find.text('ヘーナの森村・蔓に覆われた家\n受注 12/24 18:23'), findsOneWidget);
    expect(find.text('【依頼内容】5個の納品'), findsNothing);
    await tester.ensureVisible(find.text('万年ご無沙汰の良依頼'));
    expect(find.text('羊皮紙を集めて ×3'), findsOneWidget);
    expect(find.text('数えていません'), findsOneWidget);
    // 押すと、データの文章と同じ飾りで全文を出す
    await tester.tap(find.text('万年ご無沙汰の良依頼'));
    await tester.pumpAndSettle();
    final sheet = tester.widget<DataCard>(find.byType(DataCard));
    expect(sheet.text, '【依頼内容】5個の納品');
    // 放棄の宣言の名前が無ければ、ボタンを出さない
    expect(find.text('放棄する'), findsNothing);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    expect(find.byType(DataCard), findsNothing);
    expect(requests.toSet(), {
      'GET /api/character/current',
      'GET /api/character/appstate',
      'GET /api/character/quests',
    });
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  group('受注中のクエスト', () {
    const label = 'クエスト放棄・チルピッピ退治';
    late List<Map<String, dynamic>> sent;
    late Map<String, Object?> reply;
    late int count;
    late AppSession session;

    setUp(() {
      sent = [];
      count = 2;
      reply = {
        'status': 'done',
        'log': ['ゾルファ：クエスト《チルピッピ退治》を放棄'],
        'records': ['?abandon チルピッピ退治\n8'],
        'resultId': '77',
      };
      session = _session((req) async {
        if (req.url.path == '/api/adventure/declare') {
          sent.add(jsonDecode(req.body) as Map<String, dynamic>);
          if (reply['status'] == 'done') count--;
          return _json(reply);
        }
        return switch (req.url.path) {
          '/api/character/current' => _json({'loggedIn': true, 'name': 'ゾルファ'}),
          '/api/character/quests' => _json({
            'message': '',
            'quests': [
              {
                'name': 'チルピッピ退治',
                'area': 'アルゼーペン',
                'count': count,
                'text': '【討伐クエスト】チルピッピ退治',
                'progress': [
                  {
                    'label': '《チルピッピ》の撃破',
                    'need': 2,
                    'done': [2, 1].take(count).toList(),
                  },
                ],
                'reward': '1個を達成しました。「アルゼーペン」にいるとき、冒険ページで報酬を受け取れます。',
                'ready': true,
                'abandon': label,
              },
              {
                'name': '緑色の薬草狩り',
                'count': 2,
                'progress': [
                  {
                    'label': '納品するもの（所有品）',
                    'need': 3,
                    'done': [5],
                    'held': true,
                    'detail': '《グリーンペゴアナ》×5',
                  },
                ],
                'reward': '納品する場所：「アルゼーペン」',
              },
            ],
          }),
          _ => _json({'name': 'ゾルファ', 'text': _state}),
        };
      });
    });

    Future<void> openQuest(WidgetTester tester) async {
      await tester.pumpWidget(_page(session));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('チルピッピ退治 ×2'), 200);
      await tester.ensureVisible(find.text('チルピッピ退治 ×2'));
      await tester.tap(find.text('チルピッピ退治 ×2'));
      await tester.pumpAndSettle();
    }

    testWidgets('進み具合を、受注した1個ずつ出す。持っている数は先に受注したものから割り当てる', (tester) async {
      final semantics = tester.ensureSemantics();
      tester.view.physicalSize = const Size(400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_page(session));
      await tester.pumpAndSettle();
      expect(find.text('《チルピッピ》の撃破'), findsOneWidget);
      for (final (bar, value) in [
        ('《チルピッピ》の撃破 1個目', '2／2'),
        ('《チルピッピ》の撃破 2個目', '1／2'),
        ('納品するもの（所有品） 1個目', '3／3'),
        ('納品するもの（所有品） 2個目', '2／3'),
      ]) {
        expect(find.bySemanticsLabel('$bar $value'), findsOneWidget);
      }
      expect(find.text('《グリーンペゴアナ》×5'), findsOneWidget);
      // 報酬を受け取れる場所。達成したものには、しるしを付ける
      expect(find.text('納品する場所：「アルゼーペン」'), findsOneWidget);
      expect(find.textContaining('1個を達成しました。「アルゼーペン」に'), findsOneWidget);
      expect(find.byIcon(Icons.redeem_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });

    testWidgets('全文の窓から、確かめて1個放棄する。結果を窓で見せ、冒険の画面ではもう出さない', (tester) async {
      await openQuest(tester);
      await tester.tap(find.text('放棄する'));
      await tester.pumpAndSettle();
      expect(
        find.text('受注中の2個のうち、1個を放棄します。\nこのクエストの進行状況は失われます。'),
        findsOneWidget,
      );
      // やめると、何も送らずに全文の窓へ戻る
      await tester.tap(find.text('やめる'));
      await tester.pumpAndSettle();
      expect(sent, isEmpty);
      expect(find.byType(DataCard), findsOneWidget);

      await tester.tap(find.text('放棄する'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('放棄する').last);
      await tester.pumpAndSettle();
      expect(sent.single['label'], label);
      expect(sent.single['appUserId'], 'U1');
      expect(find.text('クエストの放棄：できました'), findsOneWidget);
      expect(find.text('ゾルファ：クエスト《チルピッピ退治》を放棄'), findsOneWidget);
      expect(find.text('?abandon チルピッピ退治\n8'), findsOneWidget);
      expect(session.seenResultId, '77');
      await tester.tap(find.text('閉じる'));
      await tester.pumpAndSettle();
      // 読み直して、残りの1個だけになる
      expect(find.text('チルピッピ退治'), findsOneWidget);
      expect(find.text('チルピッピ退治 ×2'), findsNothing);
    });

    testWidgets('放棄できなければ、理由を窓で見せる', (tester) async {
      reply = {'status': 'error', 'message': '戦闘中です。バトルの画面で操作してください。'};
      await openQuest(tester);
      await tester.tap(find.text('放棄する'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('放棄する').last);
      await tester.pumpAndSettle();
      expect(find.text('クエストの放棄：できませんでした'), findsOneWidget);
      expect(find.text('戦闘中です。バトルの画面で操作してください。'), findsOneWidget);
      expect(session.seenResultId, isNull);
    });
  });

  testWidgets('受注中のクエストを読めなくても、ほかの活動は出す', (tester) async {
    await tester.pumpWidget(
      _page(
        _session(
          (req) async => switch (req.url.path) {
            '/api/character/current' => _json({
              'loggedIn': true,
              'name': 'ゾルファ',
            }),
            '/api/character/appstate' => _json({
              'name': 'ゾルファ',
              'text': _state,
            }),
            _ => _json({'error': 'none'}, 404),
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('ハーセルドル'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('受注中のクエストを読めませんでした'), 200);
    expect(tester.takeException(), isNull);
  });

  testWidgets('狭い画面でも、はみ出さない', (tester) async {
    tester.view.physicalSize = const Size(320, 560);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _page(
        _session(
          (req) async => req.url.path == '/api/character/current'
              ? _json({'loggedIn': true, 'name': 'ゾルファ'})
              : _json({'name': 'ゾルファ', 'text': _state}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('今日の活動'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ログインしていなければ、ログインの欄を出す', (tester) async {
    final requests = <String>[];
    await tester.pumpWidget(
      _page(
        _session((req) async {
          requests.add('${req.method} ${req.url.path}');
          return _json({'loggedIn': false});
        }),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CharacterLoginForm), findsOneWidget);
    expect(requests, ['GET /api/character/current']);
  });

  testWidgets('読めなければ知らせて、読み直せる。表示に切り替わったら読み直す', (tester) async {
    var fail = true;
    var reads = 0;
    final session = _session((req) async {
      if (req.url.path == '/api/character/current') {
        return _json({'loggedIn': true, 'name': 'ゾルファ'});
      }
      if (req.url.path == '/api/character/appstate') reads++;
      return fail
          ? _json({'error': '読めませんでした'}, 500)
          : _json({'name': 'ゾルファ', 'text': _state});
    });
    await tester.pumpWidget(_page(session));
    await tester.pumpAndSettle();
    expect(find.text('読み直す'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('読み直す'));
    await tester.pumpAndSettle();
    expect(find.text('ハーセルドル'), findsOneWidget);

    await tester.pumpWidget(_page(session, active: false));
    await tester.pumpWidget(_page(session));
    await tester.pumpAndSettle();
    expect(reads, 3);
  });
}
