import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/navigation/app_section.dart';
import 'package:raspberry_garden/navigation/app_shell.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('アプリが裏に回ったら読み直しを止め、前に戻ったらすぐ読み直す', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final paths = <String>[];
    final session = AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async {
          paths.add(req.url.path);
          final body = req.url.path == '/api/discord/messages' ? [] : {};
          return http.Response.bytes(
            utf8.encode(jsonEncode(body)),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      ),
      userId: 'U1',
    );
    int chatReads() => paths.where((p) => p == '/api/discord/messages').length;
    int battleReads() => paths.where((p) => p.startsWith('/api/battle')).length;

    await tester.pumpWidget(MaterialApp(home: AppShell(session: session, initial: AppSection.chat)));
    await tester.pump(const Duration(seconds: 3));
    // チャットを出している。戦闘の画面は隠れているので読まない
    final shown = chatReads();
    expect(shown, greaterThanOrEqualTo(2));
    expect(battleReads(), 0);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    final paused = chatReads();
    await tester.pump(const Duration(seconds: 30));
    expect(chatReads(), paused);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(chatReads(), paused + 1);
    expect(battleReads(), 0);

    await tester.pumpWidget(const SizedBox());
  });
}
