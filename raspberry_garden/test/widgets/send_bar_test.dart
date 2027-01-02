import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/adventure_api.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/api/chat_api.dart';
import 'package:raspberry_garden/pages/chat_page.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/adventure/adventure_log_panel.dart';
import 'package:raspberry_garden/widgets/battle/battle_log_sheet.dart';

/// 発言の返事を、テストが決めるまで待たせるサーバー。
class _Server {
  /// 届いた発言と、その返事（true で成功）。
  final posts = <(String, Completer<bool>)>[];

  List<String> get texts => [for (final (text, _) in posts) text];

  void reply(int index, {bool ok = true}) => posts[index].$2.complete(ok);

  late final api = ApiClient(
    baseUrl: 'https://example.test',
    apiKey: 'KEY',
    httpClient: MockClient((req) async {
      http.Response json(Object body, [int status = 200]) =>
          http.Response.bytes(
            utf8.encode(jsonEncode(body)),
            status,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
      if (req.method == 'POST') {
        final message = (jsonDecode(req.body) as Map)['message'] as String;
        final done = Completer<bool>();
        posts.add((message, done));
        return await done.future
            ? json({'ok': true})
            : json({'message': '届きませんでした。'}, 502);
      }
      return switch (req.url.path) {
        '/api/discord/channel' => json({'name': '部屋'}),
        '/api/adventure/log' => json({'channel': '部屋', 'messages': <Object>[]}),
        _ => json(<Object>[]),
      };
    }),
  );
}

/// 発言やコマンドを送れる所。どこも同じ送る欄（SendBar）を使う。
final _places = <String, Widget Function(ApiClient)>{
  'チャット': (api) => ChatPage(
    session: AppSession(api: api, userId: 'U1'),
  ),
  '冒険と農地のログ': (api) => Scaffold(
    body: AdventureLogPanel(
      load: (_) => AdventureApi(api).log(me: 'U1'),
      send: (text) => AdventureApi(api).send(message: text, appUserId: 'U1'),
    ),
  ),
  '戦闘ログ': (api) => Scaffold(
    body: BattleLogSheet(
      log: const AdventureLog(channel: '', messages: []),
      load: () async => AdventureLog(
        channel: '',
        messages: await ChatApi(api).fetchMessages(me: 'U1'),
      ),
      send: (text) => ChatApi(api).send(message: text, appUserId: 'U1'),
    ),
  ),
};

void main() {
  final field = find.byType(TextField);

  String typed(WidgetTester tester) =>
      tester.widget<TextField>(field).controller!.text;

  Future<void> open(WidgetTester tester, Widget page) async {
    await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: page));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(field);
    await tester.pump();
  }

  /// 少しずつ進めて、そのあいだキーボードが一度も閉じないことを確かめる。
  Future<void> steady(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.testTextInput.isVisible, isTrue);
    }
  }

  /// 開いているキーボードで打つ（欄を押し直さない）。
  void type(WidgetTester tester, String text) =>
      tester.testTextInput.enterText(text);

  Future<void> sendByKey(WidgetTester tester) async {
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await steady(tester);
  }

  /// 押してから離すまでの間も、入力は外れない。
  Future<void> sendByButton(WidgetTester tester) async {
    final press = await tester.press(find.byTooltip('送信'));
    await steady(tester);
    await press.up();
    await steady(tester);
  }

  for (final MapEntry(key: place, value: page) in _places.entries) {
    testWidgets('$place：送ってもキーボードを閉じず、続けて打った文章も、打った順に届く', (tester) async {
      // ブラウザと PC では、欄の外を押すと入力が外れる
      for (final platform in [TargetPlatform.android, TargetPlatform.windows]) {
        debugDefaultTargetPlatformOverride = platform;
        try {
          for (final send in [sendByKey, sendByButton]) {
            final server = _Server();
            await open(tester, page(server.api));

            type(tester, ' 一つ目 ');
            await send(tester);
            expect(typed(tester), isEmpty);

            // 返事を待っている間に、次を送り、その次を打ちかける
            type(tester, '二つ目');
            await send(tester);
            type(tester, '書きかけ');
            await steady(tester);
            expect(server.texts, ['一つ目']);

            server.reply(0);
            await steady(tester);
            expect(server.texts, ['一つ目', '二つ目']);
            server.reply(1);
            await steady(tester);
            expect(typed(tester), '書きかけ');

            // 空のまま続けて押しても、閉じない（何も送らない）
            type(tester, '');
            await send(tester);
            expect(server.texts, hasLength(2));

            await tester.pumpWidget(const SizedBox());
            await tester.pump(const Duration(seconds: 2));
          }
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      }
    });

    testWidgets('$place：送れなかった文章は欄に戻す（次の文章を打っていたら、そちらを残す）。次の発言は送る', (
      tester,
    ) async {
      final server = _Server();
      await open(tester, page(server.api));

      type(tester, '一つ目');
      await sendByKey(tester);
      type(tester, '二つ目');
      await sendByKey(tester);
      server.reply(0, ok: false);
      await steady(tester);
      expect(find.textContaining('届きませんでした。'), findsOneWidget);
      expect(typed(tester), '一つ目');
      expect(server.texts, ['一つ目', '二つ目']);

      type(tester, '書きかけ');
      server.reply(1, ok: false);
      await steady(tester);
      expect(typed(tester), '書きかけ');

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  }

  testWidgets('返事が来る前に閉じても、押した発言はすべて届く', (tester) async {
    for (final page in _places.values) {
      final server = _Server();
      await open(tester, page(server.api));
      type(tester, '一つ目');
      await sendByKey(tester);
      type(tester, '二つ目');
      await sendByKey(tester);
      await tester.pumpWidget(const SizedBox());
      server.reply(0, ok: false);
      await tester.pump(const Duration(milliseconds: 50));
      expect(server.texts, ['一つ目', '二つ目']);
      server.reply(1);
      await tester.pump(const Duration(seconds: 2));
    }
  });
}
