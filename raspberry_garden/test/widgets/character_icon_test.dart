import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/character/character_icon.dart';

http.Response _json(Object? data, {int status = 200}) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  test('顔アイコンの URL は https で、空白が無く、長すぎないもの（空はアイコン無し）', () {
    expect(isCharacterIconUrl(''), isTrue);
    expect(isCharacterIconUrl('https://example.com/a.png'), isTrue);
    expect(isCharacterIconUrl('http://example.com/a.png'), isFalse);
    expect(isCharacterIconUrl('https://example.com/a b.png'), isFalse);
    expect(isCharacterIconUrl('https://${'a' * 500}.com'), isFalse);
  });

  testWidgets('顔アイコンの欄から URL を入れて保存し、消すこともできる', (tester) async {
    final posted = <Map<String, dynamic>>[];
    String? icon;
    final session = AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async {
          switch (req.url.path) {
            case '/api/character/current':
              return _json({'loggedIn': true, 'name': 'ゾルファ', 'iconUrl': icon});
            case '/api/character/icon':
              final body = jsonDecode(req.body) as Map<String, dynamic>;
              posted.add(body);
              final url = body['url'] as String;
              icon = url.isEmpty ? null : url;
              return _json({'name': 'ゾルファ', 'iconUrl': icon});
          }
          return _json(null, status: 404);
        }),
      ),
      userId: 'U1',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CharacterIconCard(session: session)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('まだ設定していません'), findsOneWidget);
    // 画像が無いときは名前の頭文字
    expect(find.text('ゾ'), findsOneWidget);

    await tester.tap(find.text('アイコンを変える'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'http://example.com/a.png');
    await tester.pump();
    // https でなければ保存できない
    expect(find.textContaining('https:// で始まる画像の URL（'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextField), 'https://example.com/a.png');
    await tester.pump();
    await tester.tap(find.text('保存する'));
    await tester.pumpAndSettle();
    expect(posted, [
      {'appUserId': 'U1', 'url': 'https://example.com/a.png'},
    ]);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('チャットやバトルで使われます'), findsOneWidget);

    await tester.tap(find.text('アイコンを変える'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('アイコンを消す'));
    await tester.pumpAndSettle();
    expect(posted.last, {'appUserId': 'U1', 'url': ''});
    expect(find.text('まだ設定していません'), findsOneWidget);
  });
}
