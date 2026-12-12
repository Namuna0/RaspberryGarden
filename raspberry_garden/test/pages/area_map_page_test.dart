import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/pages/area_map_page.dart';
import 'package:raspberry_garden/session/app_session.dart';

http.Response _json(Object? data, {int status = 200}) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

class _Server {
  bool canEdit = false;
  final List<Map<String, dynamic>> saved = [];

  Map<String, Object?> get map => {
    'groups': [
      {
        'name': 'アルゼーペン',
        'country': 'マーゼランド王国',
        'characters': ['アリア', 'ゾルファ'],
        'x': 0.3,
        'y': 0.5,
      },
      {
        'name': '王都マーセリード',
        'country': 'マーゼランド王国',
        'characters': <String>[],
        'x': null,
        'y': null,
      },
      {
        'name': 'ベルドレナーク港',
        'country': 'シャナルヴァーナ神権帝国',
        'characters': ['ミナ'],
        'x': null,
        'y': null,
      },
    ],
    'me': 'ゾルファ',
    'myGroup': 'アルゼーペン',
    'canEdit': canEdit,
  };

  AppSession session() => AppSession(
    api: ApiClient(
      baseUrl: 'https://example.test',
      apiKey: 'KEY',
      httpClient: MockClient((req) async {
        switch (req.url.path) {
          case '/api/areas/map':
            return _json(map);
          case '/api/areas/map/point':
            saved.add(jsonDecode(req.body) as Map<String, dynamic>);
            return _json({'ok': true});
          default:
            return _json(null, status: 404);
        }
      }),
    ),
    userId: 'U1',
  );
}

Future<void> _settle(WidgetTester tester, [int steps = 20]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _open(WidgetTester tester, _Server server) async {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(home: AreaMapPage(session: server.session())),
  );
  await _settle(tester);
}

void main() {
  testWidgets('地図に、誰かがいるエリアのピンを人数つきで出し、押すとキャラクターを出す', (tester) async {
    final server = _Server();
    await _open(tester, server);

    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.byType(AreaPin), findsOneWidget);
    expect(find.text('アルゼーペン'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('一覧（3人）'), findsOneWidget);
    // ピンを動かせない人には、配置の操作を出さない
    expect(find.text('ピンを配置'), findsNothing);

    await tester.tap(find.byType(AreaPin));
    await _settle(tester);
    expect(find.byType(AreaGroupSheet), findsOneWidget);
    expect(find.text('マーゼランド王国'), findsOneWidget);
    expect(find.text('アリア'), findsOneWidget);
    expect(find.text('ゾルファ'), findsOneWidget);
    expect(find.text('ピンを動かす'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('一覧は国ごとに、誰かがいるエリアとキャラクターを出す', (tester) async {
    final server = _Server();
    await _open(tester, server);

    await tester.tap(find.text('一覧（3人）'));
    await _settle(tester);
    final sheet = find.byType(AreaListSheet);
    expect(sheet, findsOneWidget);
    Finder inSheet(String text) =>
        find.descendant(of: sheet, matching: find.text(text));
    expect(inSheet('マーゼランド王国'), findsOneWidget);
    expect(inSheet('シャナルヴァーナ神権帝国'), findsOneWidget);
    expect(inSheet('アリア、ゾルファ'), findsOneWidget);
    expect(inSheet('ミナ'), findsOneWidget);
    // 誰もいないエリアは「全エリア」のときだけ
    expect(inSheet('王都マーセリード'), findsNothing);
    await tester.tap(find.descendant(of: sheet, matching: find.byType(Switch)));
    await _settle(tester, 5);
    expect(inSheet('王都マーセリード'), findsOneWidget);

    // ピンの無いエリアを選ぶと、まだ置かれていないことを知らせる
    await tester.tap(inSheet('ベルドレナーク港'));
    await _settle(tester);
    expect(find.text('「ベルドレナーク港」のピンは、まだ地図に置かれていません。'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('ピンを配置：エリアを選んで地図をタップすると、その位置を割合で保存する', (tester) async {
    final server = _Server()..canEdit = true;
    await _open(tester, server);

    await tester.tap(find.text('ピンを配置'));
    await _settle(tester, 5);
    expect(find.text('配置を終える'), findsOneWidget);
    await tester.tap(find.text('エリアを選ぶ'));
    await _settle(tester);
    // 配置中の一覧は、誰もいないエリアも出す
    final sheet = find.byType(AreaListSheet);
    await tester.tap(
      find.descendant(of: sheet, matching: find.text('王都マーセリード')),
    );
    await _settle(tester);
    expect(find.text('「王都マーセリード」を置く場所を、地図でタップしてください。'), findsOneWidget);

    await tester.tapAt(tester.getCenter(find.byType(InteractiveViewer)));
    await _settle(tester);
    expect(server.saved, hasLength(1));
    final point = server.saved.single;
    expect(point['name'], '王都マーセリード');
    expect(point['appUserId'], 'U1');
    expect(point['x'], inInclusiveRange(0.0, 1.0));
    expect(point['y'], inInclusiveRange(0.0, 1.0));

    // 置いたピンは「外す」で消せる
    await tester.tap(find.text('アルゼーペン'));
    await _settle(tester);
    await tester.tap(find.text('外す'));
    await _settle(tester);
    expect(server.saved.last, {
      'appUserId': 'U1',
      'name': 'アルゼーペン',
      'x': null,
      'y': null,
    });

    await tester.pumpWidget(const SizedBox());
  });
}
