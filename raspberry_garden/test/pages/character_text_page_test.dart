import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/pages/character_text_page.dart';
import 'package:raspberry_garden/session/app_session.dart';

/// 日本語を含む JSON を、UTF-8 の本文として返す（実際の Bot と同じ形）。
http.Response _json(Object data, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

AppSession _session(Future<http.Response> Function(http.Request) handler) =>
    AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient(handler),
      ),
      userId: 'U1',
    );

/// キャラクターの文章の返事（「✥ページN」の付いた文章）。
http.Response _text(Object page) =>
    _json({'name': 'ゾルファ', 'text': '✥ページ$page\n●装備\n鉄剣×1 10/10'});

String _message(http.Request req) =>
    (jsonDecode(req.body) as Map<String, dynamic>)['message'] as String;

void main() {
  testWidgets('所有品は、設定を送ったあとも、めくったページを読み直す', (tester) async {
    final pages = <String?>[];
    final posts = <String>[];
    final session = _session((req) async {
      if (req.method == 'POST') {
        posts.add(_message(req));
        return _json({'ok': true});
      }
      // ページを指定しない読み込みには、Bot が覚えているページ（1）を返す。
      pages.add(req.url.queryParameters['page']);
      return _text(req.url.queryParameters['page'] ?? '1');
    });

    late CharacterActions actions;
    await tester.pumpWidget(
      MaterialApp(
        home: CharacterTextPage(
          session: session,
          title: '所有品',
          icon: Icons.inventory_2_rounded,
          active: true,
          pageable: true,
          sections: const [CharacterSection('所有品', '/api/character/inventory')],
          footerBuilder: (context, a) {
            actions = a;
            return const [];
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(pages, [null]);

    await tester.tap(find.byTooltip('次のページ'));
    await tester.pump();
    await tester.pump();
    expect(pages.last, '2');

    // 今のページ（2）でアイテムを更新する。送ったあと、2回読み直す。
    unawaited(actions.send('?stgp ${actions.page} 装備 鉄剣 1'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump();
    expect(posts, ['?stgp 2 装備 鉄剣 1']);

    // そのあと更新しても、めくったページ（2）を読む（Bot が覚えているページには戻らない）。
    await tester.tap(find.byTooltip('更新'));
    await tester.pump();
    await tester.pump();
    expect(pages.last, '2');
    expect(find.text('ページ 2'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('続けてページを変えたとき、前の分の読み直しが、あとで選んだページの表示を戻さない', (tester) async {
    // Bot が覚えている装備のページ。設定を処理するまでは、前のページのまま答える。
    var botPage = 1;
    final posts = <String>[];
    final session = _session((req) async {
      if (req.method == 'POST') {
        posts.add(_message(req));
        return _json({'ok': true});
      }
      return _text(botPage);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: CharacterTextPage(
          session: session,
          title: '装備',
          icon: Icons.shield_rounded,
          active: true,
          sections: const [CharacterSection('装備', '/api/character/equipment')],
          pageCommand: '?set eqppage',
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('ページ 1'), findsOneWidget);

    await tester.tap(find.text('次のページ'));
    await tester.pump();
    botPage = 2;
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(find.text('ページ 2'), findsOneWidget);

    // 送ったあとの案内は下の操作に重なるので、払って消す（画面でも、下へ払うと消せる）。
    tester
        .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
        .removeCurrentSnackBar();
    await tester.pump();

    // 1つ目の読み直しが残っているうちに、もう一度ページを進める（Bot は、まだ 2 と答える）。
    await tester.tap(find.text('次のページ'));
    await tester.pump();
    expect(posts, ['?set eqppage 2', '?set eqppage 3']);
    expect(find.text('ページ 3'), findsOneWidget);

    // 1つ目の分の読み直しが終わっても、あとで選んだ 3 のままにする。
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump();
    expect(find.text('ページ 3'), findsOneWidget);

    // Bot が2つ目を処理したあとは、Bot が答えたページ（3）を出す。
    botPage = 3;
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text('ページ 3'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('読み直している間に画面を閉じても、閉じた画面を更新しない', (tester) async {
    // 入っているあいだは、読み込みの返事を止めておく。
    Completer<http.Response>? gate;
    final session = _session((req) async {
      if (req.method == 'POST') return _json({'ok': true});
      final held = gate;
      return held == null ? _text(1) : held.future;
    });

    late CharacterActions actions;
    await tester.pumpWidget(
      MaterialApp(
        home: CharacterTextPage(
          session: session,
          title: '所有品',
          icon: Icons.inventory_2_rounded,
          active: true,
          pageable: true,
          sections: const [CharacterSection('所有品', '/api/character/inventory')],
          footerBuilder: (context, a) {
            actions = a;
            return const [];
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    final sent = actions.send('?stgp 1 装備 鉄剣 1');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();

    // 2回目の読み直しの返事を待っている間に、画面を閉じる。
    gate = Completer<http.Response>();
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    gate.complete(_text(1));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));

    await sent;
    expect(tester.takeException(), isNull);
  });
}
