import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/pages/farm_page.dart';
import 'package:raspberry_garden/session/app_session.dart';

const _farm = {
  'region': 'マーゼランド王国',
  'name': 'ロロギナ農場',
  'categories': ['農地エリア', '温暖湿潤気候'],
  'leases': [
    {'name': '簡素な掘立小屋', 'condition': '12ジルダ'},
    {'name': '石囲いの放牧小屋', 'condition': ''},
  ],
  'areaEffect': '《みかん, 蜂蜜》の収穫の際、発動ロールが+15される。',
  'flavor': '温暖な気候に恵まれた田園地帯。',
  'season': '春',
  'roll': 7,
  'weather': '遅霜',
  'effect': '収穫の発動ロール-5減少。',
};

Widget _page(Object? Function() body, {int status = 200}) => MaterialApp(
  home: FarmPage(
    session: AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async {
          expect('${req.method} ${req.url.path}', 'GET /api/farm');
          return http.Response.bytes(
            utf8.encode(jsonEncode(body())),
            status,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      ),
      userId: 'U1',
    ),
  ),
);

void main() {
  testWidgets('Bot が発表した季節と天候を出し、開くと借地契約・エリア効果を出す（狭い画面でもはみ出さない）', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _page(
        () => {
          'announcedAt': '2026-12-22T21:00:00Z',
          'current': true,
          'hasAreaData': true,
          'farms': [
            _farm,
            {'region': '灵莱', 'name': '豊禾庄', 'season': '春', 'roll': 88},
          ],
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('春'), findsNWidgets(2));
    expect(find.textContaining('《遅霜》　出目 7\n収穫の発動ロール-5減少。'), findsOneWidget);
    expect(find.textContaining('なにもなし　出目 88'), findsOneWidget);
    expect(find.textContaining('前回の結果'), findsNothing);
    expect(find.text('借地契約'), findsNothing);

    await tester.tap(find.text('ロロギナ農場'));
    await tester.pumpAndSettle();
    expect(find.text('・《簡素な掘立小屋》：12ジルダ\n・《石囲いの放牧小屋》'), findsOneWidget);
    expect(find.text('エリア効果'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('今日の発表がまだのとき・一度も無いとき・説明が無いときは、そう書く', (tester) async {
    await tester.pumpWidget(
      _page(
        () => {
          'announcedAt': '2026-12-20T21:00:00Z',
          'current': false,
          'hasAreaData': false,
          'farms': [_farm],
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('今日の発表はまだです'), findsOneWidget);
    expect(find.textContaining('まだ登録されていません'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_page(() => {'announcedAt': null, 'farms': []}));
    await tester.pumpAndSettle();
    expect(find.text('季節ロールの発表は、まだありません'), findsOneWidget);
  });

  testWidgets('読めなかったときは、読み直しを出す', (tester) async {
    await tester.pumpWidget(_page(() => {'message': 'だめ'}, status: 500));
    await tester.pumpAndSettle();
    expect(find.text('読み直す'), findsOneWidget);
  });
}
