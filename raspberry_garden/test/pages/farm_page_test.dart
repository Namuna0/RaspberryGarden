import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/pages/farm_page.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/adventure/area_parts.dart';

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
  testWidgets('Bot が発表した季節と天候を出し、農地を選んで見る（狭い画面でもはみ出さない）', (tester) async {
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
    // 冒険の画面と同じ、エリアの絵から始まる。時刻は出さない
    expect(find.byType(AreaHero), findsOneWidget);
    expect(find.text('《遅霜》（出目7）\n収穫の発動ロール-5減少。'), findsOneWidget);
    expect(find.textContaining('前回の結果'), findsNothing);
    expect(find.textContaining(':00'), findsNothing);
    expect(find.text('温暖湿潤気候'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('石囲いの放牧小屋'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('借地契約'), findsOneWidget);
    expect(find.text('12ジルダ'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // ほかの農地を選ぶ
    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('farm-豊禾庄')));
    await tester.pumpAndSettle();
    expect(tester.widget<AreaHero>(find.byType(AreaHero)).name, '豊禾庄');
    expect(find.text('なにもなし（出目88）'), findsOneWidget);
    expect(find.text('借地契約'), findsNothing);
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
