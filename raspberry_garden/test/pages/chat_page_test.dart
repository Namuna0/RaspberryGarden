import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/pages/chat_page.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/character/character_login_form.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 日本語を含む JSON を、UTF-8 の本文として返す（実際の Bot と同じ形）。
http.Response _json(Object data, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// 発言の送信（POST）にだけ send の返事を返し、読み取りには空の一覧と部屋の名前を返す。
AppSession _session(
  http.Response Function(http.Request) send,
  List<http.Request> posts,
) => AppSession(
  api: ApiClient(
    baseUrl: 'https://example.test',
    apiKey: 'KEY',
    httpClient: MockClient((req) async {
      if (req.method == 'POST') {
        posts.add(req);
        return send(req);
      }
      if (req.url.path == '/api/discord/channel') return _json({'name': 'ホール'});
      return _json([]);
    }),
  ),
  userId: 'U1',
);

String _inputText(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).controller!.text;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('送れたときは、入力欄を空にする', (tester) async {
    final posts = <http.Request>[];
    await tester.pumpWidget(
      MaterialApp(
        home: ChatPage(session: _session((_) => _json({'ok': true}), posts)),
      ),
    );
    await tester.pump();

    await tester.enterText(find.byType(TextField), ' こんにちは ');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(jsonDecode(posts.single.body), {
      'message': 'こんにちは',
      'appUserId': 'U1',
    });
    expect(_inputText(tester), '');
    expect(find.textContaining('送信に失敗しました'), findsNothing);
  });

  testWidgets('送れなかったときは、理由を出して、打った文章を入力欄に戻す', (tester) async {
    final posts = <http.Request>[];
    await tester.pumpWidget(
      MaterialApp(
        home: ChatPage(
          session: _session(
            (_) => _json({'message': 'メッセージが長すぎます（1980文字まで）。'}, 400),
            posts,
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'こんにちは');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(posts, hasLength(1));
    expect(find.text('送信に失敗しました: メッセージが長すぎます（1980文字まで）。'), findsOneWidget);
    expect(_inputText(tester), 'こんにちは');
  });

  testWidgets('読めないときは、ほかの画面と同じく「接続できません」を出し、再読み込みで消える', (tester) async {
    var fail = true;
    final session = AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async {
          if (fail) throw http.ClientException('つながらない');
          if (req.url.path == '/api/discord/channel') return _json({'name': 'ホール'});
          return _json([]);
        }),
      ),
      userId: 'U1',
    );
    await tester.pumpWidget(MaterialApp(home: ChatPage(session: session)));
    await tester.pump();
    await tester.pump();
    await tester.pump();

    expect(find.text('サーバーに接続できませんでした。通信の状態を確かめてください。'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_off_rounded), findsOneWidget);

    fail = false;
    await tester.tap(find.text('再読み込み'));
    await tester.pump();
    await tester.pump();
    expect(find.byIcon(Icons.cloud_off_rounded), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('一覧のダイスの書き方は、入力欄の今の位置に書き足す', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: ChatPage(session: _session((_) => _json({}), []))),
    );
    await tester.pump();
    await tester.enterText(find.byType(TextField), '?r 1d100*');
    await tester.tap(find.text('コマンド'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '[vitB]');
    await tester.pump();
    await tester.tap(find.text('生命ボーナス'));
    await tester.pumpAndSettle();
    expect(_inputText(tester), '?r 1d100*[生命B]');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('発言の場所を「今いるエリア」にすると、エリアのチャンネルを読み、そこに発言する。選んだ場所は覚える', (tester) async {
    final gets = <String>[];
    final posts = <http.Request>[];
    final session = AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async {
          if (req.method == 'POST') {
            posts.add(req);
            return _json({'ok': true});
          }
          gets.add(req.url.path);
          return switch (req.url.path) {
            '/api/discord/channel' => _json({'name': 'ホール'}),
            '/api/adventure/log' => _json({
              'channel': '王都の広場',
              'messages': [
                {'user': '【Raspberry Garden】ゾルファ', 'content': '広場に着いた', 'time': '2026-12-10T09:00:00Z', 'fromApp': true, 'mine': true},
              ],
            }),
            _ => _json([]),
          };
        }),
      ),
      userId: 'U1',
    );
    await tester.pumpWidget(MaterialApp(home: ChatPage(session: session)));
    await tester.pump();
    await tester.pump();
    expect(find.text('ホール'), findsOneWidget);
    expect(gets, isNot(contains('/api/adventure/log')));

    await tester.tap(find.text('今いるエリア'));
    await tester.pump();
    await tester.pump();
    expect(find.text('王都の広場'), findsOneWidget);
    expect(find.text('広場に着いた'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'こんにちは');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(posts.single.url.path, '/api/adventure/send');
    expect(jsonDecode(posts.single.body), {'message': 'こんにちは', 'appUserId': 'U1'});

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('chat_target'), 'area');

    // Bot の部屋に戻すと、Bot の部屋に発言する
    await tester.tap(find.text('Botの部屋'));
    await tester.pump();
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'ただいま');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(posts.last.url.path, '/api/discord/send');
    expect(find.text('ホール'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('今いるエリアで、ログインしていなければログインの欄を出し、ログインしたらエリアの発言を読む', (tester) async {
    SharedPreferences.setMockInitialValues({'chat_target': 'area'});
    var loggedIn = false;
    final logins = <Map<String, dynamic>>[];
    final session = AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async {
          switch (req.url.path) {
            case '/api/character/login':
              logins.add(jsonDecode(req.body) as Map<String, dynamic>);
              loggedIn = true;
              return _json({'name': 'ゾルファ'});
            case '/api/adventure/log':
              return loggedIn
                  ? _json({
                      'channel': 'アルゼーペン',
                      'messages': [
                        {'user': 'リアラ', 'content': 'いらっしゃい', 'time': '2026-12-12T00:00:00Z'},
                      ],
                    })
                  : _json({'message': 'ログインしてください。'}, 409);
            case '/api/discord/channel':
              return _json({'name': 'ホール'});
          }
          return _json([]);
        }),
      ),
      userId: 'U1',
    );
    await tester.pumpWidget(MaterialApp(home: ChatPage(session: session)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.textContaining('キャラクターにログインしてください'), findsOneWidget);
    expect(find.text('接続できません'), findsNothing);

    await tester.enterText(
      find.descendant(of: find.byType(CharacterLoginForm), matching: find.byType(TextField)),
      'ゾルファ',
    );
    await tester.tap(find.text('ログイン'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(logins.single, {'appUserId': 'U1', 'name': 'ゾルファ'});
    expect(find.byType(CharacterLoginForm), findsNothing);
    expect(find.text('いらっしゃい'), findsOneWidget);
    expect(find.text('アルゼーペン'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });
}
