import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/navigation/app_section.dart';
import 'package:raspberry_garden/navigation/app_shell.dart';
import 'package:raspberry_garden/navigation/status_tabs.dart';
import 'package:raspberry_garden/pages/character_text_page.dart';
import 'package:raspberry_garden/pages/home_page.dart';
import 'package:raspberry_garden/pages/placeholder_page.dart';
import 'package:raspberry_garden/pages/skill_learning_page.dart';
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

    await tester.pumpWidget(
      MaterialApp(
        home: AppShell(session: session, initial: AppSection.chat),
      ),
    );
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

  testWidgets('キャラクター記録の画面の中で、ステータス・所有品・装備・記録の画面を選べる。見出しの木苺を押すとホームへ戻る', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final session = AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient(
          (req) async => http.Response.bytes(
            utf8.encode(jsonEncode({'loggedIn': false})),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      ),
      userId: 'U1',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AppShell(session: session, initial: AppSection.housingRecord),
      ),
    );
    await tester.pump();

    // 記録の画面も、キャラクター記録の見出しと切り替えの中にある
    expect(find.byType(StatusTabs), findsOneWidget);
    expect(find.text('ハウジング記録の画面は、これから用意します。'), findsOneWidget);
    for (final section in AppSection.statusGroup) {
      expect(
        find.descendant(
          of: find.byType(StatusTabs),
          matching: find.text(section.tabLabel),
        ),
        findsOneWidget,
      );
    }
    await tester.tap(
      find.descendant(
        of: find.byType(StatusTabs),
        matching: find.text('ハウジング記録'),
      ),
    );
    await tester.pump();
    expect(find.text('ハウジング記録の画面は、これから用意します。'), findsOneWidget);
    expect(find.byType(PlaceholderPage), findsWidgets);

    // ホームの背景を重ねてから、ホームに替わる
    await tester.tap(find.byTooltip('ホーム').first);
    await tester.pump();
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 25));
    }
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.text('ハウジング記録の画面は、これから用意します。'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('スキル習得は、キャラクター記録のステータスから開き、ステータスへ戻れる', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final session = AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient(
          (req) async => http.Response.bytes(
            utf8.encode(
              jsonEncode(switch (req.url.path) {
                '/api/character/current' => {'loggedIn': true, 'name': 'ゾルファ'},
                '/api/character/status' => {'name': 'ゾルファ', 'text': '【レベル】3'},
                _ => {'name': 'ゾルファ', 'determination': 12, 'skills': []},
              }),
            ),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      ),
      userId: 'U1',
    );
    Future<void> settle() async {
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await tester.pumpWidget(
      MaterialApp(
        home: AppShell(session: session, initial: AppSection.status),
      ),
    );
    await settle();
    // 入口は、ステータスの一番下
    expect(
      tester.getTopLeft(find.text('習得するスキル・クラスを選ぶ')).dy,
      greaterThan(tester.getBottomLeft(find.text('βテストスイッチ')).dy),
    );
    await tester.ensureVisible(find.text('習得するスキル・クラスを選ぶ'));
    await tester.pump();
    await tester.tap(find.text('習得するスキル・クラスを選ぶ'));
    await settle();
    expect(find.byType(SkillLearningPage), findsOneWidget);
    expect(find.byType(CharacterTextPage), findsNothing);
    expect(find.text('12'), findsOneWidget);

    await tester.tap(find.byTooltip('ステータスへ戻る'));
    await settle();
    expect(find.byType(CharacterTextPage), findsOneWidget);
    expect(find.byType(SkillLearningPage), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('メニューからログアウトすると、前の画面を残さずホームのログインの欄に戻る', (tester) async {
    SharedPreferences.setMockInitialValues({});
    var loggedIn = true;
    final posts = <String>[];
    final session = AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async {
          if (req.method == 'POST') {
            posts.add(req.url.path);
            loggedIn = false;
          }
          final body = req.url.path == '/api/character/current'
              ? {'loggedIn': loggedIn, 'name': loggedIn ? 'ゾルファ' : null}
              : {'name': 'ゾルファ', 'text': 'レベル'};
          return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
        }),
      ),
      userId: 'U1',
    );
    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> tapLogout() async {
      await tester.tap(find.byTooltip('メニュー').first);
      await settle();
      await tester.ensureVisible(find.text('ログアウト'));
      await settle();
      await tester.tap(find.text('ログアウト'));
      await settle();
    }

    await tester.pumpWidget(
      MaterialApp(
        home: AppShell(session: session, initial: AppSection.status),
      ),
    );
    await settle();
    await tapLogout();
    expect(find.textContaining('「ゾルファ」からログアウトしますか'), findsOneWidget);
    await tester.tap(find.text('ログアウトする'));
    await settle();
    expect(posts, ['/api/character/logout']);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(StatusTabs, skipOffstage: false), findsNothing);
    expect(find.text('ログイン'), findsWidgets);

    // もうログアウトしているときは、そう知らせるだけ
    await tester.pump(const Duration(seconds: 5));
    await settle();
    await tapLogout();
    expect(find.text('ログインしていません。'), findsOneWidget);
    expect(posts, hasLength(1));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
