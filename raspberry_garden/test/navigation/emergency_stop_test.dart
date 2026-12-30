import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/navigation/app_section.dart';
import 'package:raspberry_garden/navigation/app_shell.dart';
import 'package:raspberry_garden/pages/adventure_page.dart';
import 'package:raspberry_garden/pages/battle_page.dart';
import 'package:raspberry_garden/pages/chat_page.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 緊急停止の返事は [reply] で決める。ほかは、町にいて何も起きていない返事をする。
class _Server {
  _Server(this.reply);

  Future<http.Response> Function() reply;
  final stops = <Map<String, dynamic>>[];
  final reads = <String>[];

  static http.Response json(Object body, [int status = 200]) =>
      http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  late final session = AppSession(
    api: ApiClient(
      baseUrl: 'https://example.test',
      apiKey: 'KEY',
      httpClient: MockClient((req) async {
        if (req.url.path == '/api/adventure/stop') {
          stops.add(jsonDecode(req.body) as Map<String, dynamic>);
          return reply();
        }
        reads.add(req.url.path);
        return json(switch (req.url.path) {
          '/api/discord/messages' => [],
          '/api/adventure' => {
            'name': 'ゾルファ',
            'area': {'name': 'アルゼーペン', 'kind': '町'},
          },
          _ => <String, Object?>{},
        });
      }),
    ),
    userId: 'U1',
  );

  int readsOf(String path) => reads.where((r) => r == path).length;
}

Future<void> _settle(WidgetTester tester, [int steps = 12]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// メニューを開いて「緊急停止」を押す。
Future<void> _press(WidgetTester tester) async {
  await tester.tap(find.byTooltip('メニュー').first);
  await _settle(tester);
  await tester.tap(find.text('緊急停止'));
  await _settle(tester);
}

Future<void> _open(
  WidgetTester tester,
  _Server server,
  AppSection section,
) async {
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(
    MaterialApp(
      home: AppShell(session: server.session, initial: section),
    ),
  );
  await _settle(tester);
}

State _state(WidgetTester tester, Type page) =>
    tester.state(find.byType(page, skipOffstage: false));

void main() {
  testWidgets('緊急停止は、メニューを開くとすぐに見える。画面が低いときは、一覧と一緒に送って押せる', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = _Server(() async => _Server.json({}));
    for (final size in const [Size(390, 844), Size(360, 640), Size(740, 360)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(const SizedBox());
      await _open(tester, server, AppSection.chat);
      await tester.tap(find.byTooltip('メニュー').first);
      await _settle(tester);
      final button = find.text('緊急停止');
      if (size.height < 480) {
        expect(button.hitTestable(), findsNothing);
        await tester.ensureVisible(button);
        await _settle(tester);
      }
      expect(button.hitTestable(), findsOneWidget, reason: '$size');
      await tester.tap(button);
      await _settle(tester);
      // 押すと、メニューは閉じて、確かめる窓だけになる
      expect(find.text('緊急停止しますか？'), findsOneWidget);
      expect(find.text('ログアウト'), findsNothing);
      expect(tester.takeException(), isNull);
    }
    expect(server.stops, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('メニューの緊急停止は、確かめてから送り、打ち切ったものを見せて、冒険の画面を作り直す', (tester) async {
    final answer = Completer<http.Response>();
    final server = _Server(() => answer.future);
    await _open(tester, server, AppSection.adventure);
    final before = _state(tester, AdventurePage);

    // やめれば、何も送らず、画面もそのまま
    await _press(tester);
    expect(find.text('緊急停止しますか？'), findsOneWidget);
    expect(find.textContaining('途中の進行ロール（最後の戦闘を止めたときも'), findsOneWidget);
    expect(find.textContaining('所持品、所持金、現在地'), findsOneWidget);
    // 画面に出ているほかの方の戦闘を終わらせるのは、バトルの画面で押したときだけ
    expect(find.textContaining('この画面に出ている戦闘'), findsNothing);
    await tester.tap(find.text('やめる'));
    await _settle(tester);
    expect(server.stops, isEmpty);
    expect(_state(tester, AdventurePage), same(before));

    await _press(tester);
    // 窓を出しているあいだは、後ろの冒険の画面は読み直さない
    final reads = server.readsOf('/api/adventure');
    await _settle(tester, 100);
    expect(server.readsOf('/api/adventure'), reads);
    await tester.tap(find.text('停止する'));
    await _settle(tester);
    expect(server.stops, [
      {'appUserId': 'U1', 'battle': false},
    ]);
    // 返事を待つあいだは閉じられず、もう一度押すこともできない
    expect(find.text('停止しています…'), findsOneWidget);
    expect(find.byType(TextButton).hitTestable(), findsNothing);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.text('停止しています…'), findsOneWidget);

    answer.complete(
      _Server.json({
        'done': ['戦闘（アルゼーペン近郊）を途中で終わらせました。', '途中まで振った進行ロールを取り消しました。'],
        'problems': <String>[],
      }),
    );
    await _settle(tester);
    expect(find.text('緊急停止しました'), findsOneWidget);
    expect(find.text('戦闘（アルゼーペン近郊）を途中で終わらせました。'), findsOneWidget);
    expect(find.text('途中まで振った進行ロールを取り消しました。'), findsOneWidget);
    expect(find.text('確かめてください'), findsNothing);
    await tester.tap(find.text('閉じる'));
    await _settle(tester);

    // アプリの中で止まっていた操作も残らないように作り直して、読み直す
    expect(_state(tester, AdventurePage), isNot(same(before)));
    expect(server.readsOf('/api/adventure'), greaterThan(reads));
    expect(find.text('アルゼーペン'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('バトルの画面で押すと、画面に出ている戦闘も止めることを伝え、行えなかったことを目立たせる', (tester) async {
    final server = _Server(
      () async => _Server.json({
        'done': <String>[],
        'problems': ['止まっている処理があったため、待たずに終わらせました。'],
      }),
    );
    await _open(tester, server, AppSection.battle);
    final before = _state(tester, BattlePage);
    await _press(tester);
    expect(find.textContaining('この画面に出ている戦闘'), findsOneWidget);
    await tester.tap(find.text('停止する'));
    await _settle(tester);
    expect(server.stops, [
      {'appUserId': 'U1', 'battle': true},
    ]);
    expect(find.text('確かめてください'), findsOneWidget);
    expect(
      tester.widget<Text>(find.textContaining('止まっている処理があったため')).style?.color,
      AppColors.danger,
    );
    // 戻るボタンで閉じても、画面は作り直す
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.text('緊急停止しました'), findsNothing);
    expect(_state(tester, BattlePage), isNot(same(before)));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('止められなければ理由を見せて、もう一度送れる。途中のものが無ければ、そう知らせる', (tester) async {
    final server = _Server(
      () async => _Server.json({'message': 'ログインしてください。'}, 409),
    );
    await _open(tester, server, AppSection.chat);
    final before = _state(tester, ChatPage);
    await _press(tester);
    await tester.tap(find.text('停止する'));
    await _settle(tester);
    expect(find.text('緊急停止できませんでした'), findsOneWidget);
    expect(find.text('ログインしてください。'), findsOneWidget);
    expect(find.text('緊急停止しました'), findsNothing);

    server.reply = () async =>
        _Server.json({'done': <String>[], 'problems': <String>[]});
    await tester.tap(find.text('もう一度'));
    await _settle(tester);
    expect(find.text('緊急停止できませんでした'), findsNothing);
    expect(find.text('途中のものは、ありませんでした。'), findsOneWidget);
    expect(server.stops, hasLength(2));
    await tester.tap(find.text('閉じる'));
    await _settle(tester);
    // ほかの画面は、そのまま（書きかけの文字なども残る）
    expect(_state(tester, ChatPage), same(before));
    await tester.pumpWidget(const SizedBox());
  });
}
