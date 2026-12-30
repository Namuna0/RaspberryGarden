import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/pages/farm_page.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/adventure/adventure_log_panel.dart';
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
          if (req.url.path == '/api/farm/mine') {
            return http.Response.bytes(utf8.encode('{"message":""}'), 409);
          }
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
  testWidgets('農地のスレッドのログを下半分に出し、発言する。スレッドの無い農地では出さない', (tester) async {
    final requests = <String>[];
    Map<String, Object?>? posted;
    await tester.pumpWidget(
      MaterialApp(
        home: FarmPage(
          session: AppSession(
            api: ApiClient(
              baseUrl: 'https://example.test',
              apiKey: 'KEY',
              httpClient: MockClient((req) async {
                requests.add('${req.url.path} ${req.url.queryParameters}');
                if (req.method == 'POST') {
                  posted = jsonDecode(req.body) as Map<String, Object?>;
                }
                return http.Response.bytes(
                  utf8.encode(
                    jsonEncode(switch (req.url.path) {
                      '/api/farm' => {
                        'announcedAt': '2026-12-22T21:00:00Z',
                        'current': true,
                        'farms': [
                          {..._farm, 'hasLog': true},
                          {'region': 'サンザルデ連邦', 'name': 'バレスニギア地方'},
                        ],
                      },
                      '/api/farm/log' => {
                        'channel': 'ロロギナ農場',
                        'messages': [
                          {
                            'user': 'ゾルファ',
                            'content': '種をまく',
                            'time': '2026-12-23T00:00:00Z',
                          },
                        ],
                      },
                      _ => {'ok': true},
                    }),
                  ),
                  200,
                  headers: {'content-type': 'application/json; charset=utf-8'},
                );
              }),
            ),
            userId: 'U1',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // 開くまでは、ログを読まない
    expect(requests.where((r) => r.contains('/log')), isEmpty);

    await tester.tap(find.text('ログ'));
    await tester.pumpAndSettle();
    expect(find.text('農地ログ'), findsOneWidget);
    expect(find.text('種をまく'), findsOneWidget);
    expect(requests, contains('/api/farm/log {me: U1, farm: ロロギナ農場}'));
    // 上半分に、エリアの絵が残る
    expect(
      tester.getTopLeft(find.byType(AdventureLogPanel)).dy,
      greaterThan(tester.getBottomLeft(find.byType(AreaHero)).dy),
    );

    await tester.enterText(find.byType(TextField), 'こんにちは');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(posted, {'message': 'こんにちは', 'appUserId': 'U1', 'farm': 'ロロギナ農場'});

    await tester.tap(find.text('農地へ'));
    await tester.pumpAndSettle();
    expect(find.text('農地ログ'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('farm-バレスニギア地方')));
    await tester.pumpAndSettle();
    expect(find.text('ログ'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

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

  testWidgets('条件を満たす納屋だけ契約でき、確かめてから送って結果を窓で見せる', (tester) async {
    Map<String, Object?>? posted;
    var barn = '';
    await tester.pumpWidget(
      MaterialApp(
        home: FarmPage(
          session: AppSession(
            api: ApiClient(
              baseUrl: 'https://example.test',
              apiKey: 'KEY',
              httpClient: MockClient((req) async {
                if (req.url.path == '/api/farm/lease') {
                  posted = jsonDecode(req.body) as Map<String, Object?>;
                  barn = '簡素な掘立小屋';
                }
                return http.Response.bytes(
                  utf8.encode(
                    jsonEncode(switch (req.url.path) {
                      '/api/farm' => {
                        'announcedAt': null,
                        'farms': [_farm],
                      },
                      '/api/farm/mine' => {
                        'name': 'ゾルファ',
                        'message': '',
                        'farms': [
                          {
                            'record': {'name': 'ロロギナ農場', 'barn': barn},
                            'leases': [
                              {
                                'name': '簡素な掘立小屋',
                                'refusal': barn.isEmpty ? '' : '契約中です。',
                              },
                              {
                                'name': '石囲いの放牧小屋',
                                'refusal': '契約の条件が登録されていないため、契約できません。',
                              },
                            ],
                          },
                        ],
                      },
                      _ => {'ok': true, 'message': '', 'record': '?coin -12'},
                    }),
                  ),
                  200,
                );
              }),
            ),
            userId: 'U1',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('自分の農地'), 200, scrollable: list);
    expect(find.text('まだ記録がありません'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('条件が登録されていない'),
      200,
      scrollable: list,
    );
    expect(find.text('契約する'), findsOneWidget);
    await tester.tap(find.text('契約する'));
    await tester.pumpAndSettle();
    expect(find.textContaining('条件：12ジルダ'), findsOneWidget);
    expect(posted, isNull);
    await tester.tap(find.text('契約する').last);
    await tester.pumpAndSettle();
    expect(posted, {'appUserId': 'U1', 'farm': 'ロロギナ農場', 'barn': '簡素な掘立小屋'});
    expect(find.text('借地契約：できました'), findsOneWidget);
    expect(find.text('?coin -12'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    expect(find.text('契約中です。'), findsOneWidget);
    expect(find.text('契約する'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('作業は条件を見せ、数と使う食べ物を選んで送り、結果を窓で見せて読み直す', (tester) async {
    tester.view.physicalSize = const Size(320, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final posted = <Map<String, Object?>>[];
    await tester.pumpWidget(
      MaterialApp(
        home: FarmPage(
          session: AppSession(
            api: ApiClient(
              baseUrl: 'https://example.test',
              apiKey: 'KEY',
              httpClient: MockClient((req) async {
                if (req.method == 'POST') {
                  expect(req.url.path, '/api/farm/work');
                  posted.add(jsonDecode(req.body) as Map<String, Object?>);
                }
                return http.Response.bytes(
                  utf8.encode(
                    jsonEncode(switch (req.url.path) {
                      '/api/farm' => {
                        'announcedAt': null,
                        'farms': [_farm],
                      },
                      '/api/farm/mine' => {
                        'farms': [
                          {
                            'record': {'name': 'ロロギナ農場', 'barn': '赤い屋根の納屋'},
                            'works': posted.isNotEmpty
                                ? []
                                : [
                                    {
                                      'action': '収穫',
                                      'item': 'にんじんの種',
                                      'notes': '植え付け 2026-12-23',
                                      'held': 2,
                                      'refusal': 'あと1日（1季節）育つのを待つ必要があります。',
                                      'detail': '【宣言条件】植え付けから1季節以上経過している事',
                                    },
                                    {
                                      'action': '繋養',
                                      'item': '豚',
                                      'held': 3,
                                      'owned': true,
                                      'max': 2,
                                      'detail': '【消費リソース】〈食べ物〉×2, 《飲み水》×1',
                                      'feedCategory': '食べ物',
                                      'feedCount': 2,
                                      'feeds': [
                                        {'name': 'にんにく', 'count': 3},
                                        {'name': '小麦', 'count': 8},
                                      ],
                                    },
                                  ],
                          },
                        ],
                      },
                      _ => {'ok': true, 'record': '●ロロギナ農場：《豚》×2　繋養'},
                    }),
                  ),
                  200,
                );
              }),
            ),
            userId: 'U1',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('農地にあるもの'), findsOneWidget);
    expect(find.text('にんじんの種×2'), findsOneWidget);
    expect(find.text('豚×3'), findsOneWidget);

    // 今できない作業は、理由だけを見せる
    await tester.ensureVisible(find.text('収穫'));
    await tester.tap(find.text('収穫'));
    await tester.pumpAndSettle();
    expect(find.textContaining('あと1日'), findsOneWidget);
    expect(find.text('収穫を行う'), findsNothing);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('繋養'));
    await tester.tap(find.text('繋養'));
    await tester.pumpAndSettle();
    // 使うものを選ぶまでは送れない。数を増やすと、足りないものは選べなくなる
    await tester.tap(find.text('繋養を行う'));
    await tester.tap(find.text('にんにく×3'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('増やす'));
    await tester.pumpAndSettle();
    expect(find.text('2／2'), findsOneWidget);
    expect(find.text('にんにく×3'), findsNothing);
    await tester.tap(find.text('繋養を行う'));
    await tester.pumpAndSettle();
    expect(posted, isEmpty);
    await tester.tap(find.text('小麦×8'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('繋養を行う'));
    await tester.pumpAndSettle();
    expect(posted, [
      {
        'appUserId': 'U1',
        'farm': 'ロロギナ農場',
        'action': '繋養',
        'item': '豚',
        'notes': '',
        'count': 2,
        'feed': '小麦',
        'reroll': '',
      },
    ]);
    expect(find.text('繋養：できました'), findsOneWidget);
    expect(find.text('●ロロギナ農場：《豚》×2　繋養'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    expect(find.text('農地の作業'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
