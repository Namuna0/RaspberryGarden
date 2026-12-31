import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/adventure_api.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/api/chat_api.dart';
import 'package:raspberry_garden/models/discord_message.dart';
import 'package:raspberry_garden/widgets/battle/battle_log_sheet.dart';
import 'package:raspberry_garden/widgets/chat/chat_message_list.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Align(alignment: Alignment.bottomCenter, child: child),
  ),
);

/// チャットの部屋の記録を読み書きする戦闘ログ。
BattleLogSheet _sheet(
  ChatApi chat, [
  List<DiscordMessage> messages = const [],
]) => BattleLogSheet(
  log: AdventureLog(channel: '', messages: messages),
  load: () async => AdventureLog(
    channel: '',
    messages: await chat.fetchMessages(me: 'U1'),
  ),
  send: (message) => chat.send(message: message, appUserId: 'U1'),
);

http.Response _json(Object body) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json'},
);

void main() {
  testWidgets('戦闘ログの入力欄は、チャットと同じ経路で送り、記録を読み直して出す', (tester) async {
    final requests = <http.Request>[];
    final messages = <Map<String, dynamic>>[
      {'user': 'Bot', 'content': '戦闘が始まりました。', 'time': '2026-01-01T10:00:00Z'},
    ];
    final chat = ChatApi(
      ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async {
          requests.add(req);
          if (req.method == 'POST') {
            // 送った発言は、次の読み直しで記録に出る。
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            messages.add({
              'user': 'アプリ',
              'content': body['message'],
              'time': '2026-01-01T10:01:00Z',
            });
            return _json({'ok': true});
          }
          return _json(messages);
        }),
      ),
    );

    await tester.pumpWidget(
      _host(_sheet(chat, [DiscordMessage.fromJson(messages.first)])),
    );

    await tester.enterText(find.byType(TextField), ' ?s 1 ');
    await tester.tap(find.byIcon(Icons.north_east_rounded));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final post = requests.firstWhere((r) => r.method == 'POST');
    expect(post.url.path, '/api/discord/send');
    expect(jsonDecode(post.body), {'message': '?s 1', 'appUserId': 'U1'});
    expect(requests.where((r) => r.method == 'GET'), isNotEmpty);

    expect(find.text('2件'), findsOneWidget);
    // チャットと同じ吹き出しで出す
    expect(find.byType(ChatMessageRow), findsNWidgets(2));
    expect(find.text('?s 1'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      '',
    );
  });

  testWidgets('送れなかったときは入力を残し、送信できなかったことを出す', (tester) async {
    final chat = ChatApi(
      ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async => http.Response('error', 500)),
      ),
    );

    await tester.pumpWidget(_host(_sheet(chat)));

    await tester.enterText(find.byType(TextField), '?s 1');
    await tester.tap(find.byIcon(Icons.north_east_rounded));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('送信できませんでした: 通信に失敗しました（500）'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      '?s 1',
    );
  });

  testWidgets('送れたあとの読み直しだけ失敗したときは、送れていることを出して、入力は空にする', (tester) async {
    final posts = <http.Request>[];
    final chat = ChatApi(
      ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async {
          if (req.method == 'POST') {
            posts.add(req);
            return _json({'ok': true});
          }
          return http.Response('error', 500);
        }),
      ),
    );

    await tester.pumpWidget(_host(_sheet(chat)));

    await tester.enterText(find.byType(TextField), '?s 1');
    await tester.tap(find.byIcon(Icons.north_east_rounded));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(posts, hasLength(1));
    expect(find.text('送りましたが、記録を読み直せませんでした'), findsOneWidget);
    expect(find.textContaining('送信できませんでした'), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      '',
    );
  });
}
