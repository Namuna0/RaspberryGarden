import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/pages/database_page.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/data/data_card.dart';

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

bool _isSuggest(http.Request req) => req.url.path == '/api/database/suggest';

void main() {
  testWidgets('続けて選んだとき、あとから届いた前の返事は出さない', (tester) async {
    // 先に選んだ名前の返事は、試験の中で好きなときに返す。
    final slow = Completer<http.Response>();
    final session = _session((req) async {
      if (_isSuggest(req)) return _json(['スラッシュ', 'ヒール']);
      if (req.url.pathSegments.last == 'スラッシュ') return slow.future;
      return _json({'text': 'ヒールの文章'});
    });

    await tester.pumpWidget(MaterialApp(home: DatabasePage(session: session)));
    await tester.enterText(find.byType(TextField), 'ス');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    await tester.tap(find.text('スラッシュ'));
    await tester.pump();
    await tester.tap(find.text('ヒール'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.widget<DataCard>(find.byType(DataCard)).text, 'ヒールの文章');

    // 前の返事があとから届いても、今出している文章は変えない（読み込み中にも戻さない）。
    slow.complete(_json({'text': 'スラッシュの文章'}));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.widget<DataCard>(find.byType(DataCard)).text, 'ヒールの文章');
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('前の返事が先に届いても、あとで選んだ方を読んでいるあいだは読み込み中のままにする', (tester) async {
    final first = Completer<http.Response>();
    final second = Completer<http.Response>();
    final session = _session((req) async {
      if (_isSuggest(req)) return _json(['スラッシュ', 'ヒール']);
      return req.url.pathSegments.last == 'スラッシュ'
          ? first.future
          : second.future;
    });

    await tester.pumpWidget(MaterialApp(home: DatabasePage(session: session)));
    await tester.enterText(find.byType(TextField), 'ス');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    await tester.tap(find.text('スラッシュ'));
    await tester.pump();
    await tester.tap(find.text('ヒール'));
    await tester.pump();

    first.complete(_json({'text': 'スラッシュの文章'}));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(DataCard), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    second.complete(_json({'text': 'ヒールの文章'}));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.widget<DataCard>(find.byType(DataCard)).text, 'ヒールの文章');
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('入力を消したら、待っていた候補は取りに行かない', (tester) async {
    final requests = <http.Request>[];
    final session = _session((req) async {
      requests.add(req);
      return _json(['スラッシュ']);
    });

    await tester.pumpWidget(MaterialApp(home: DatabasePage(session: session)));
    await tester.enterText(find.byType(TextField), 'ス');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), '');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(requests, isEmpty);
    expect(find.text('スラッシュ'), findsNothing);
  });

  testWidgets('見つからない名前は、見つからなかったことを出す', (tester) async {
    final session = _session(
      (req) async => _json({'message': 'not found'}, 404),
    );

    await tester.pumpWidget(MaterialApp(home: DatabasePage(session: session)));
    await tester.enterText(find.byType(TextField), 'ない名前');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(
      tester.widget<DataCard>(find.byType(DataCard)).text,
      '「ない名前」は見つかりませんでした',
    );
  });
}
