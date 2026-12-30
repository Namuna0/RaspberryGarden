import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/main.dart';
import 'package:raspberry_garden/navigation/app_section.dart';
import 'package:raspberry_garden/navigation/app_shell.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/beta_gate.dart';
import 'package:raspberry_garden/widgets/garden_page.dart';
import 'package:raspberry_garden/widgets/keyboard_space.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _screen = Size(412, 800);
const _keyboard = 300.0;

AppSession _session() => AppSession(
  api: ApiClient(
    baseUrl: 'https://example.test',
    apiKey: 'KEY',
    httpClient: MockClient((req) async {
      final body = req.url.path == '/api/discord/messages'
          ? <Object>[]
          : {'loggedIn': true, 'name': 'ルミネギリア'};
      return http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  ),
  userId: 'U1',
);

Widget _app(Widget home, {Key? key}) => MaterialApp(
  key: key,
  builder: (_, child) => LeftoverKeyboard(child: child!),
  home: home,
);

void main() {
  void phone(WidgetTester tester) {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = _screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  void keyboard(WidgetTester tester, double height) =>
      tester.view.viewInsets = FakeViewPadding(bottom: height);

  testWidgets('キーボードが出ても、どのページも背景を画面の下まで描いたままにする', (tester) async {
    phone(tester);
    // ホームは keyboard_focus_test で確かめる
    for (final section in AppSection.values.where(
      (s) => s != AppSection.home,
    )) {
      keyboard(tester, 0);
      await tester.pumpWidget(
        _app(
          AppShell(session: _session(), initial: section),
          key: ValueKey(section),
        ),
      );
      await settle(tester);
      keyboard(tester, _keyboard);
      await settle(tester);
      // 背景の絵は、ページの枠の一番後ろにある
      final wallpaper = find
          .descendant(of: find.byType(GardenPage), matching: find.byType(Image))
          .first;
      expect(
        tester.getRect(wallpaper),
        Offset.zero & _screen,
        reason: section.name,
      );
    }

    keyboard(tester, _keyboard);
    await tester.pumpWidget(_app(const BetaGate(child: SizedBox())));
    await settle(tester);
    expect(
      tester.getRect(
        find
            .descendant(
              of: find.byType(BetaGate),
              matching: find.byType(DecoratedBox),
            )
            .first,
      ),
      Offset.zero & _screen,
    );
    expect(
      tester.getRect(find.byType(TextField)).bottom,
      lessThan(_screen.height - _keyboard),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('お知らせの帯は、キーボードの上に出す', (tester) async {
    phone(tester);
    await tester.pumpWidget(
      _app(AppShell(session: _session(), initial: AppSection.chat)),
    );
    await settle(tester);
    keyboard(tester, _keyboard);
    await settle(tester);
    ScaffoldMessenger.of(
      tester.element(find.byType(GardenPage)),
    ).showSnackBar(const SnackBar(content: Text('お知らせ')));
    await settle(tester);
    expect(
      tester.getRect(find.text('お知らせ')).bottom,
      lessThan(_screen.height - _keyboard),
    );
    keyboard(tester, 0);
    await settle(tester);
    expect(
      tester.getRect(find.text('お知らせ')).bottom,
      greaterThan(_screen.height - 100),
    );
    await tester.pumpWidget(const SizedBox());
  });

  /// 入力欄が、キーボードの分だけ持ち上がっているか。
  bool lifted(WidgetTester tester) =>
      tester.getRect(find.byType(TextField)).bottom <=
      _screen.height - _keyboard;

  Future<void> leave(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> comeBack(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
  }

  testWidgets('キーボードを出したままアプリを離れて戻ると、残った高さを避けない。また文字を入れ始めたら避ける', (
    tester,
  ) async {
    phone(tester);
    await tester.pumpWidget(
      _app(AppShell(session: _session(), initial: AppSection.chat)),
    );
    await settle(tester);
    final field = find.byType(TextField);

    Future<void> type() async {
      await tester.tap(field);
      await tester.pump();
      keyboard(tester, _keyboard);
      await settle(tester);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(lifted(tester), isTrue);
    }

    await type();
    await tester.enterText(field, '書きかけ');

    // 通知を引き下ろしただけなら、そのまま続けられる
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await settle(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(lifted(tester), isTrue);

    // 離れて戻る。端末は、キーボードの高さを伝えたまま（tester.view.viewInsets はそのまま）
    await leave(tester);
    await comeBack(tester);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(lifted(tester), isFalse);
    expect(find.text('書きかけ'), findsOneWidget);

    // もう一度離れて戻っても同じ
    await leave(tester);
    await comeBack(tester);
    expect(lifted(tester), isFalse);

    // 高さが残ったままでも、文字を入れ始めたら欄はキーボードの上に出る
    await type();
    keyboard(tester, 0);
    await settle(tester);
    expect(lifted(tester), isFalse);
    await type();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('PC で最小化しても、入力は外れない', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      phone(tester);
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _app(Material(child: TextField(focusNode: node))),
      );
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(node.hasFocus, isTrue);
      await leave(tester);
      await comeBack(tester);
      expect(node.hasFocus, isTrue);
      await tester.pumpWidget(const SizedBox());
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('アプリの全部の画面（窓も）を、残った高さの対策で包む', (tester) async {
    phone(tester);
    await tester.pumpWidget(RaspberryGardenApp(session: _session()));
    await tester.pump();
    expect(
      find.ancestor(
        of: find.byType(Navigator),
        matching: find.byType(LeftoverKeyboard),
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });
}
