import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/pages/admin_page.dart';
import 'package:raspberry_garden/session/app_session.dart';

http.Response _json(Object data, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  testWidgets('パスワードで開き、名前の確認と最後の確認のあとでキャラクターを削除し、結果を見せる', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final posts = <Map<String, dynamic>>[];
    final session = AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          posts.add({'path': req.url.path, ...body});
          if (body['password'] != 'pw') {
            return _json({'message': '管理者パスワードが違います。'}, 403);
          }
          return switch (req.url.path) {
            '/api/admin/tables' => _json({'tables': []}),
            '/api/admin/characters' => _json({
              'characters': [
                {'name': '勇者', 'loggedIn': false},
              ],
            }),
            '/api/admin/character/delete' => _json({
              'name': '勇者',
              'removed': [
                {'table': 'character_status', 'rows': 1},
              ],
            }),
            _ => _json({}, 404),
          };
        }),
      ),
      userId: 'U1',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AdminPage(session: session)),
      ),
    );

    // 間違ったパスワードは断られ、理由が出る
    await tester.enterText(find.byType(TextField), 'bad');
    await tester.tap(find.text('開く'));
    await tester.pumpAndSettle();
    expect(find.text('管理者パスワードが違います。'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'pw');
    await tester.tap(find.text('開く'));
    await tester.pumpAndSettle();
    expect(find.text('勇者'), findsOneWidget);

    await tester.tap(find.text('削除'));
    await tester.pumpAndSettle();
    // 名前が一致するまで「次へ」は押せない
    final next = find.widgetWithText(TextButton, '次へ');
    expect(tester.widget<TextButton>(next).onPressed, isNull);
    await tester.enterText(find.byType(TextField).last, '勇者');
    await tester.pump();
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text('本当に削除しますか？'), findsOneWidget);
    expect(
      posts.where((p) => p['path'] == '/api/admin/character/delete'),
      isEmpty,
    );
    await tester.tap(find.text('削除する'));
    await tester.pumpAndSettle();

    final deleted = posts.singleWhere(
      (p) => p['path'] == '/api/admin/character/delete',
    );
    expect((deleted['name'], deleted['confirm']), ('勇者', '勇者'));
    expect(find.text('《勇者》を削除しました'), findsOneWidget);
    expect(find.text('character_status：1行'), findsOneWidget);
  });
}
