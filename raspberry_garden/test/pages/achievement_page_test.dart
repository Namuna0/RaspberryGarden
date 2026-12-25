import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/pages/achievement_page.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/character/character_login_form.dart';

Map<String, Object> _item(
  String section,
  String text,
  int amount,
  String state, [
  String note = '',
]) => {
  'id': text,
  'section': section,
  'text': text,
  'reward': '精霊石',
  'amount': amount,
  'state': state,
  'note': note,
};

http.Response _json(Object? data, {int status = 200}) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Widget _page(http.Response Function(http.Request) respond) => MaterialApp(
  home: AchievementPage(
    title: 'キャラクター記録',
    icon: Icons.person_rounded,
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
  testWidgets('達成したものを押すと報酬を受け取り、結果を窓で見せて読み直す', (tester) async {
    var claimed = false;
    Object? sent;
    await tester.pumpWidget(
      _page((req) {
        if (req.url.path == '/api/achievements/claim') {
          sent = jsonDecode(utf8.decode(req.bodyBytes));
          claimed = true;
          return _json({
            'ok': true,
            'message': '',
            'record': '?stg 貴重品 精霊石 3\n精霊石×0 → 3',
          });
        }
        return _json({
          'name': 'ゾルファ',
          'message': '',
          'achievements': [
            _item(
              '成長',
              '初めてキャラクターがレベル3になった',
              3,
              claimed ? 'claimed' : 'ready',
              claimed ? 'ゾルファが受け取りました' : '',
            ),
            _item('戦闘', '初めて全滅した', 1, 'locked'),
            _item('コンテンツ', '初めてGMを行った', 1, 'locked', '確かめられない条件です'),
          ],
        });
      }),
    );
    await tester.pumpAndSettle();
    expect(find.text('達成 1/3'), findsOneWidget);
    // 分類は閉じていて、押すと開く
    expect(find.text('初めて全滅した'), findsNothing);
    await tester.tap(find.text('❖ 戦闘'));
    await tester.pumpAndSettle();
    expect(find.text('初めて全滅した'), findsOneWidget);
    expect(find.text('未達成'), findsOneWidget);

    await tester.tap(find.text('受け取る'));
    await tester.pumpAndSettle();
    expect(sent, {'appUserId': 'U1', 'id': '初めてキャラクターがレベル3になった'});
    expect(find.text('ゾルファが精霊石×3を獲得しました。'), findsOneWidget);
    expect(find.textContaining('精霊石×0 → 3'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();

    expect(find.text('受け取る'), findsNothing);
    await tester.tap(find.text('❖ 成長'));
    await tester.pumpAndSettle();
    expect(find.text('受取済み'), findsOneWidget);
    expect(find.text('ゾルファが受け取りました'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('受け取れなかったら、理由を窓で見せる', (tester) async {
    await tester.pumpWidget(
      _page(
        (req) => req.method == 'POST'
            ? _json({'ok': false, 'message': 'もう報酬を受け取っています。', 'record': ''})
            : _json({
                'name': 'ゾルファ',
                'achievements': [_item('戦闘', '初めて全滅した', 1, 'ready')],
              }),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('受け取る'));
    await tester.pumpAndSettle();
    expect(find.text('精霊石×1の受け取り：できませんでした'), findsOneWidget);
    expect(find.text('もう報酬を受け取っています。'), findsOneWidget);
  });

  testWidgets('表が無いときは案内を出し、未ログインならログインの入力を出す', (tester) async {
    await tester.pumpWidget(
      _page(
        (_) =>
            _json({'name': 'ゾルファ', 'message': '表がありません', 'achievements': []}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('表がありません'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _page((_) => _json({'message': 'ログインしてください。'}, status: 409)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CharacterLoginCard), findsOneWidget);
  });
}
