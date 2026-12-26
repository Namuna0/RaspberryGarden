import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/navigation/app_section.dart';
import 'package:raspberry_garden/navigation/app_shell.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/home/home_backdrop.dart';
import 'package:raspberry_garden/widgets/home/home_parts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 入力欄を触ってキーボードが出ると、使える高さが減る。そのときに画面の並べ方が変わって欄が作り直されると、
/// 入力が外れてキーボードがすぐ閉じてしまう（Android のブラウザで起きた）。どの画面の欄でも起きないことを確かめる。
void main() {
  AppSession sessionOf({required bool loggedIn}) => AppSession(
    api: ApiClient(
      baseUrl: 'https://example.test',
      apiKey: 'KEY',
      httpClient: MockClient((req) async {
        final body = req.url.path == '/api/discord/messages'
            ? <Object>[]
            : {'loggedIn': loggedIn, 'name': loggedIn ? 'ルミネギリア' : ''};
        return http.Response.bytes(
          utf8.encode(jsonEncode(body)),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    ),
    userId: 'U1',
  );

  for (final (phone, size) in [
    ('縦長の電話', const Size(412, 760)),
    ('小さな電話', const Size(360, 640)),
  ]) {
    for (final loggedIn in [false, true]) {
      testWidgets(
        '$phoneで${loggedIn ? 'ログイン中' : '未ログイン'}のとき、キーボードが出ても入力が外れない',
        (tester) async {
          SharedPreferences.setMockInitialValues({});
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final checked = <AppSection>[];
          final lost = <String>[];

          for (final section in AppSection.values) {
            await tester.pumpWidget(
              MaterialApp(
                key: ValueKey(section),
                home: AppShell(
                  session: sessionOf(loggedIn: loggedIn),
                  initial: section,
                ),
              ),
            );
            await tester.pump(const Duration(seconds: 1));
            final fields = find.byType(TextField).hitTestable();
            final count = fields.evaluate().length;
            for (var i = 0; i < count; i++) {
              await tester.tap(fields.at(i));
              await tester.pump(const Duration(milliseconds: 200));
              final typing = tester.testTextInput.isVisible;
              if (!typing) continue;
              // 触った欄（この部品が残っているあいだだけ、入力を続けられる）
              final state = tester.state<EditableTextState>(
                find.descendant(
                  of: fields.at(i),
                  matching: find.byType(EditableText),
                ),
              );
              for (final up in [60, 120, 180, 240, 300, 340]) {
                tester.view.viewInsets = FakeViewPadding(bottom: up.toDouble());
                await tester.pump(const Duration(milliseconds: 20));
              }
              await tester.pump(const Duration(seconds: 1));
              if (!state.mounted ||
                  !state.widget.focusNode.hasFocus ||
                  !tester.testTextInput.isVisible) {
                lost.add('${section.name}の${i + 1}つ目');
              }
              checked.add(section);
              FocusManager.instance.primaryFocus?.unfocus();
              tester.view.viewInsets = FakeViewPadding.zero;
              await tester.pump(const Duration(seconds: 1));
            }
          }
          // 入力欄を1つも調べていない、ということが無いように
          expect(
            checked,
            containsAll([
              if (!loggedIn) AppSection.home,
              AppSection.chat,
              AppSection.battle,
            ]),
          );
          expect(lost, isEmpty);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }

  testWidgets('ホームでキーボードが出ても、背景は動かず、ログインの欄は隠れない', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final (size, keyboard) in [
      (const Size(412, 760), 340.0),
      (const Size(740, 360), 190.0),
    ]) {
      tester.view.physicalSize = size;
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(size),
          home: AppShell(session: sessionOf(loggedIn: false)),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      final backdrop = tester.getRect(find.byType(HomeBackdrop));
      final ring = tester.getSize(find.byType(HomeIconRing));

      final field = find.byType(TextField);
      await tester.tap(field);
      await tester.pump(const Duration(milliseconds: 200));
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.testTextInput.isVisible, isTrue, reason: '$size');
      expect(tester.getRect(find.byType(HomeBackdrop)), backdrop);
      expect(tester.getSize(find.byType(HomeIconRing)), ring);
      expect(
        tester.getRect(field).bottom,
        lessThanOrEqualTo(size.height - keyboard),
        reason: '$size',
      );
    }
    await tester.pumpWidget(const SizedBox());
  });
}
