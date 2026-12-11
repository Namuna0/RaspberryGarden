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

/// キャラクターの文章の返事（表示したページと、キャラクターが今使っているページ）。
http.Response _text(Object page, {Object? current}) => _json({
  'name': 'ゾルファ',
  'text': '✥ページ$page\n●装備\n鉄剣×1 10/10',
  'page': int.parse('$page'),
  'currentPage': int.parse('${current ?? page}'),
});

String _message(http.Request req) =>
    (jsonDecode(req.body) as Map<String, dynamic>)['message'] as String;

Widget _page(
  AppSession session, {
  String title = '所有品',
  String path = '/api/character/inventory',
  String? pageCommand = '?set stgpage',
  List<Widget> Function(BuildContext, CharacterActions)? footerBuilder,
}) => MaterialApp(
  home: CharacterTextPage(
    session: session,
    title: title,
    icon: Icons.inventory_2_rounded,
    active: true,
    sections: [CharacterSection(title, path)],
    pageCommand: pageCommand,
    footerBuilder: footerBuilder,
  ),
);

void main() {
  for (final (title, path, command) in [
    ('所有品', '/api/character/inventory', '?set stgpage'),
    ('装備', '/api/character/equipment', '?set eqppage'),
  ]) {
    testWidgets('$title：ページをめくって見て、「このページに切り替え」で今のページにする', (tester) async {
      // Bot が覚えている、キャラクターの今のページ。
      var botPage = 1;
      final pages = <String?>[];
      final posts = <String>[];
      final session = _session((req) async {
        if (req.method == 'POST') {
          posts.add(_message(req));
          botPage = int.parse(_message(req).split(' ').last);
          return _json({'ok': true});
        }
        pages.add(req.url.queryParameters['page']);
        return _text(
          req.url.queryParameters['page'] ?? botPage,
          current: botPage,
        );
      });

      late CharacterActions actions;
      await tester.pumpWidget(
        _page(
          session,
          title: title,
          path: path,
          pageCommand: command,
          footerBuilder: (context, a) {
            actions = a;
            return const [];
          },
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(pages, [null]);
      expect(find.text('ページ 1'), findsOneWidget);
      // 今のページを見ているあいだは、切り替えは押せない。
      expect(find.text('今のページ'), findsOneWidget);
      expect(find.text('このページに切り替え'), findsNothing);
      expect(actions.onCurrentPage, isTrue);
      // 前のページ・次のページを送るボタン（下の操作）は無い。
      expect(find.text('前のページ'), findsNothing);
      expect(find.text('次のページ'), findsNothing);

      // 次のページを見る（見るだけ。設定は送らない）。
      await tester.tap(find.byTooltip('次のページ'));
      await tester.pump();
      await tester.pump();
      expect(pages.last, '2');
      expect(posts, isEmpty);
      expect(find.text('ページ 2'), findsOneWidget);
      expect(actions.onCurrentPage, isFalse);

      // このページに切り替える。
      await tester.tap(find.text('このページに切り替え'));
      await tester.pump();
      expect(posts, ['$command 2']);
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      expect(find.text('ページ 2'), findsOneWidget);
      expect(find.text('今のページ'), findsOneWidget);
      expect(actions.onCurrentPage, isTrue);

      // 更新しても、めくったページ（2）を読む。
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('更新'));
      await tester.pump();
      await tester.pump();
      expect(pages.last, '2');
    });
  }

  testWidgets('所有品と装備は、下の操作が同じ並び（画面の操作｜このページに切り替え）', (tester) async {
    final session = _session((req) async => _text(1));
    for (final label in ['アイテムを更新', '着脱']) {
      await tester.pumpWidget(
        _page(
          session,
          footerBuilder: (context, a) => [
            ElevatedButton(onPressed: () {}, child: Text(label)),
          ],
        ),
      );
      await tester.pump();
      await tester.pump();
      final action = tester.getCenter(find.text(label));
      final switcher = tester.getCenter(find.text('今のページ'));
      expect(action.dy, switcher.dy);
      expect(action.dx, lessThan(switcher.dx));
    }
  });

  testWidgets('未ログインなら、画面の中でログインして、そのまま読み込む', (tester) async {
    var loggedIn = false;
    final logins = <String>[];
    final session = _session((req) async {
      if (req.url.path == '/api/character/login') {
        final name =
            (jsonDecode(req.body) as Map<String, dynamic>)['name'] as String;
        logins.add(name);
        loggedIn = true;
        return _json({'loggedIn': true, 'name': name});
      }
      return loggedIn ? _text(1) : _json({'message': 'ログインしてください。'}, 409);
    });

    await tester.pumpWidget(_page(session));
    await tester.pump();
    await tester.pump();
    // ログインの入力が出る。ページの操作は出ない・押せない。
    expect(find.text('キャラクター名'), findsOneWidget);
    expect(find.byTooltip('次のページ'), findsNothing);

    await tester.enterText(find.byType(TextField), 'ゾルファ');
    await tester.tap(find.widgetWithText(InkWell, 'ログイン').last);
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(logins, ['ゾルファ']);
    expect(find.text('キャラクター名'), findsNothing);
    expect(find.text('ゾルファ'), findsOneWidget);
    expect(find.text('ページ 1'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('名前を押すと、キャラクターを切り替える窓が開き、切り替えると今のページから読み直す', (tester) async {
    var name = 'ゾルファ';
    final pages = <String?>[];
    final session = _session((req) async {
      if (req.url.path == '/api/character/login') {
        name = (jsonDecode(req.body) as Map<String, dynamic>)['name'] as String;
        return _json({'loggedIn': true, 'name': name});
      }
      pages.add(req.url.queryParameters['page']);
      return _json({
        'name': name,
        'text': '✥ページ1',
        'page': 1,
        'currentPage': 1,
      });
    });

    await tester.pumpWidget(_page(session));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byTooltip('次のページ'));
    await tester.pump();
    await tester.pump();
    expect(pages.last, '2');

    await tester.tap(find.text('ゾルファ'));
    await tester.pumpAndSettle();
    expect(find.text('キャラクターを切り替え'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'ミルフィ');
    await tester.tap(find.widgetWithText(InkWell, 'ログイン'));
    await tester.pumpAndSettle();

    expect(find.text('キャラクターを切り替え'), findsNothing);
    expect(find.text('ミルフィ'), findsOneWidget);
    // めくったページは外して、新しいキャラクターの今のページを読む。
    expect(pages.last, isNull);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('ログインに失敗したら、理由を出して、入力はそのまま残す', (tester) async {
    final session = _session((req) async {
      if (req.url.path == '/api/character/login') {
        return _json({'message': 'キャラクター「ナナシ」が見つかりません。'}, 404);
      }
      return _json({'message': 'ログインしてください。'}, 409);
    });

    await tester.pumpWidget(
      _page(
        session,
        title: 'ステータス',
        path: '/api/character/status',
        pageCommand: null,
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'ナナシ');
    await tester.tap(find.widgetWithText(InkWell, 'ログイン').last);
    await tester.pump();
    await tester.pump();

    expect(find.text('キャラクター「ナナシ」が見つかりません。'), findsOneWidget);
    expect(find.text('ナナシ'), findsOneWidget);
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
      _page(
        session,
        footerBuilder: (context, a) {
          actions = a;
          return const [];
        },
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
