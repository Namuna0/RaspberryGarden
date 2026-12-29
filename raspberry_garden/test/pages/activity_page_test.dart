import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/pages/activity_page.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/character/character_login_form.dart';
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
                {'name': '羊皮紙を集めて', 'count': 3},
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
    await tester.tap(find.text('万年ご無沙汰の良依頼'));
    await tester.pumpAndSettle();
    expect(find.text('【依頼内容】5個の納品'), findsOneWidget);
    expect(find.text('羊皮紙を集めて ×3'), findsOneWidget);
    expect(requests.toSet(), {
      'GET /api/character/current',
      'GET /api/character/appstate',
      'GET /api/character/quests',
    });
    expect(tester.takeException(), isNull);
    semantics.dispose();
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
