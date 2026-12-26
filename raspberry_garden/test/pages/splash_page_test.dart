import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/navigation/app_shell.dart';
import 'package:raspberry_garden/pages/splash_page.dart';
import 'package:raspberry_garden/services/title_music.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/title/title_scene.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/title_music_test.dart' show FakePlayer;

class _Routes extends NavigatorObserver {
  int replacements = 0;

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    replacements++;
  }
}

AppSession _session() {
  // β版の合言葉を、もう入れた端末（合言葉を外したあとは、無くてよい）
  SharedPreferences.setMockInitialValues({'beta_gate_password': 'むに'});
  return AppSession(
    api: ApiClient(
      baseUrl: 'https://example.test',
      apiKey: 'test',
      httpClient: MockClient((request) async {
        final body = request.url.path == '/api/discord/messages' ? [] : {};
        return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
      }),
    ),
    userId: 'test',
  );
}

void main() {
  testWidgets('演出の冒頭で連続タップしても、本編には一度だけ遷移する', (tester) async {
    final routes = _Routes();
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [routes],
        home: SplashPage(session: _session()),
      ),
    );
    expect(find.bySemanticsLabel('ラズベリアを始める'), findsOneWidget);
    await tester.tapAt(const Offset(20, 30));
    await tester.tapAt(const Offset(150, 245));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(SplashPage), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 370));
    await tester.pump();
    expect(routes.replacements, 1);
    await tester.pump();
    expect(find.byType(AppShell), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('音を止められていたら、はじめのタップで曲を流し、次のタップで本編へ進む', (tester) async {
    final routes = _Routes();
    final player = FakePlayer(blocked: 1);
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [routes],
        home: SplashPage(
          session: _session(),
          music: () => TitleMusic(player: player),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('♪ TAP FOR MUSIC ♪'), findsOneWidget);
    expect(find.bySemanticsLabel('音楽を流す'), findsOneWidget);

    await tester.tapAt(const Offset(20, 30));
    await tester.pump();
    expect(player.calls, ['play', 'play']);
    expect(find.text('TAP TO START'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(routes.replacements, 0);

    await tester.tapAt(const Offset(20, 30));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 470));
    await tester.pump();
    expect(routes.replacements, 1);
    await tester.pump(TitleMusic.fade);
    expect(player.calls, ['play', 'play', 'dispose']);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('動きを減らす設定では最初から開始案内を出し、縦横のどちらでも画面に収める', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final size in [
      const Size(320, 568),
      const Size(844, 390),
      const Size(768, 1024),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: size, disableAnimations: true),
            child: const TitleScene(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final prompt = find.text('TAP TO START');
      final bounds = tester.getRect(prompt);
      expect((Offset.zero & size).contains(bounds.topLeft), isTrue);
      expect((Offset.zero & size).contains(bounds.bottomRight), isTrue);
      final fade = find.ancestor(of: prompt, matching: find.byType(Opacity));
      expect(tester.widget<Opacity>(fade.first).opacity, 1);
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('タイトルの絵の読み込み中に画面を閉じられる', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: TitleScene()));
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}
