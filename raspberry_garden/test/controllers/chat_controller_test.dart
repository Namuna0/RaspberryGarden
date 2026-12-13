import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/api/chat_api.dart';
import 'package:raspberry_garden/controllers/chat_controller.dart';

/// 日本語を含む JSON を、UTF-8 の本文として返す（実際の Bot と同じ形）。
http.Response _json(Object data) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _message(String content) => {
  'user': 'GM',
  'content': content,
  'time': '2026-12-10T09:00:00Z',
};

ChatController _controller(
  Future<http.Response> Function(http.Request) handler,
) => ChatController(
  chat: ChatApi(
    ApiClient(
      baseUrl: 'https://example.test',
      apiKey: 'KEY',
      httpClient: MockClient(handler),
    ),
  ),
  userId: 'U1',
);

void main() {
  test('発言を読むとき、この端末の利用者 ID を伝える（自分の発言の印をもらうため）', () async {
    final urls = <Uri>[];
    final chat = _controller((req) async {
      urls.add(req.url);
      return _json([_message('やあ')]);
    });
    addTearDown(chat.dispose);

    await chat.refreshMessages();

    expect(urls.single.path, '/api/discord/messages');
    expect(urls.single.queryParameters['me'], 'U1');
    expect(chat.messages.single.content, 'やあ');
  });

  test('読み直しの途中で頼まれた読み直しは重ねず、終わったあとに一度だけ行う', () async {
    final gates = <Completer<http.Response>>[];
    final chat = _controller((req) {
      final gate = Completer<http.Response>();
      gates.add(gate);
      return gate.future;
    });
    addTearDown(chat.dispose);
    var notified = 0;
    chat.addListener(() => notified++);

    final first = chat.refreshMessages();
    await pumpEventQueue();
    // 途中で2回頼んでも、要求は増えない
    unawaited(chat.refreshMessages());
    unawaited(chat.refreshMessages());
    await pumpEventQueue();
    expect(gates, hasLength(1));

    // 最初の返事が届いたら、もう一度だけ読み直す
    gates[0].complete(_json([_message('古い')]));
    await pumpEventQueue();
    expect(gates, hasLength(2));

    gates[1].complete(_json([_message('新しい')]));
    await first;

    expect(chat.messages.single.content, '新しい');
    expect(notified, 2);
  });

  test('読み直しに失敗しても、次の読み直しは行える', () async {
    var fail = true;
    final chat = _controller((req) async {
      if (fail) return http.Response('error', 500);
      return _json([_message('戻った')]);
    });
    addTearDown(chat.dispose);

    await chat.refreshMessages();
    expect(chat.messages, isEmpty);

    fail = false;
    await chat.refreshMessages();
    expect(chat.messages.single.content, '戻った');
  });

  testWidgets('読んでいる間に閉じられたら、返事が届いても知らせず、読み直しの時計も動かさない', (tester) async {
    final gate = Completer<http.Response>();
    final chat = _controller((req) {
      if (req.url.path == '/api/discord/channel') {
        return Future.value(_json({'name': 'ホール'}));
      }
      return gate.future;
    });
    var notified = 0;
    chat.addListener(() => notified++);

    final initialized = chat.initialize();
    await tester.pump();
    expect(chat.channelName, 'ホール');
    final before = notified;

    chat.dispose();
    gate.complete(_json([_message('遅れて届いた')]));
    await tester.pump();
    await initialized;

    expect(notified, before);
    // 読み直しの時計が動いたままなら、テストの終わりの確認（残っている時計が無いこと）で失敗する。
  });

  test('読めないときは知らせを持ち、読めたら消す', () async {
    var fail = true;
    final chat = _controller((req) async {
      if (fail) throw http.ClientException('つながらない');
      return _json([_message('やあ')]);
    });
    addTearDown(chat.dispose);
    var notified = 0;
    chat.addListener(() => notified++);

    await chat.refreshMessages();
    expect(chat.error, 'サーバーに接続できませんでした。通信の状態を確かめてください。');
    expect(notified, 1);

    // 同じ失敗が続いても、何度も知らせない
    await chat.refreshMessages();
    expect(notified, 1);

    fail = false;
    await chat.refreshMessages();
    expect(chat.error, isNull);
    expect(chat.messages.single.content, 'やあ');
    expect(notified, 2);
  });

  testWidgets('隠れている間は読み直さず、表示に戻ったらすぐ読み直す', (tester) async {
    var requests = 0;
    final chat = _controller((req) async {
      if (req.url.path == '/api/discord/messages') requests++;
      return req.url.path == '/api/discord/channel'
          ? _json({'name': 'ホール'})
          : _json([]);
    });
    await chat.initialize();
    expect(requests, 1);

    await tester.pump(const Duration(seconds: 3));
    expect(requests, 2);

    chat.active = false;
    await tester.pump(const Duration(seconds: 10));
    expect(requests, 2);

    chat.active = true;
    await tester.pump();
    expect(requests, 3);

    chat.dispose();
  });
}
