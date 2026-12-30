import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/navigation/app_section.dart';
import 'package:raspberry_garden/navigation/app_shell.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/adventure/adventure_log_panel.dart';
import 'package:raspberry_garden/widgets/adventure/log_slide_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 冒険と農地のログ。文字を入れている間だけ、ログを本文の所まで広げる。
/// キーボードの高さは、アプリの土台（AppShell）が使ってしまうと画面に届かないので、土台ごと動かして確かめる。
void main() {
  /// 送信の返事を、[reply] が終わるまで待たせる。
  AppSession session({Future<void>? reply}) => AppSession(
    api: ApiClient(
      baseUrl: 'https://example.test',
      apiKey: 'KEY',
      httpClient: MockClient((req) async {
        if (req.method == 'POST') await reply;
        final path = req.url.path;
        final Object body = switch (path) {
          '/api/adventure' => {
            'loggedIn': true,
            'name': 'ルミネギリア',
            'channel': 'アルゼーペン',
            'area': {
              'name': 'アルゼーペン',
              'town': true,
              'facilities': [
                for (var i = 0; i < 9; i++)
                  {
                    'name': '施設$i',
                    'actions': ['購入'],
                  },
              ],
            },
          },
          '/api/farm' => {
            'current': true,
            'farms': [
              {'region': 'マーゼランド王国', 'name': 'ロロギナ農場', 'hasLog': true},
            ],
          },
          '/api/adventure/log' || '/api/farm/log' => {
            'channel': 'エリア',
            'messages': [
              for (var i = 0; i < 9; i++)
                {
                  'user': 'Bot',
                  'content': '記録 $i',
                  'time': '2026-12-30T08:00:00Z',
                },
            ],
          },
          _ => {'loggedIn': true, 'name': 'ルミネギリア'},
        };
        return http.Response.bytes(
          utf8.encode(jsonEncode(body)),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    ),
    userId: 'U1',
  );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  void screen(WidgetTester tester, Size size) {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> keyboard(WidgetTester tester, double height) async {
    tester.view.viewInsets = FakeViewPadding(bottom: height);
    await settle(tester);
  }

  /// [section] の画面を開き、ログを出す。
  Future<void> openLog(
    WidgetTester tester,
    AppSection section, {
    Future<void>? reply,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        home: AppShell(
          session: session(reply: reply),
          initial: section,
        ),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('ログ'));
    await settle(tester);
  }

  final log = find.byType(AdventureLogPanel);
  final field = find.byType(TextField);

  for (final (section, name, back) in [
    (AppSection.adventure, 'adventure', '冒険へ'),
    (AppSection.farm, 'farm', '農地へ'),
  ]) {
    testWidgets('${section.label}：ログに文字を入れている間だけ、ログを本文の所まで広げる', (tester) async {
      screen(tester, const Size(412, 860));
      await openLog(tester, section);
      double bodyHeight() =>
          tester.getSize(find.byKey(ValueKey('$name-body'))).height;
      final half = tester.getRect(log);
      final full = half.height + bodyHeight();
      expect(bodyHeight(), greaterThan(250));

      // 欄に入力が当たっただけ（PC など、画面のキーボードが出ない端末）では、広げない
      await tester.tap(field);
      await settle(tester);
      expect(tester.getRect(log), half);

      // キーボードが出たら、ログだけにする。もとの下半分より上から始まり、本文は見えない
      await keyboard(tester, 300);
      expect(bodyHeight(), 0);
      expect(tester.getSize(log).height, closeTo(full - 300, 1));
      expect(tester.getRect(field).bottom, lessThan(860 - 300));
      expect(find.text(back).hitTestable(), findsOneWidget);
      expect(tester.testTextInput.isVisible, isTrue);

      // キーボードだけ閉じたら（端末の戻るボタン）、本文が上半分に戻る。打った文字は残る
      await tester.enterText(field, '書きかけ');
      await keyboard(tester, 0);
      expect(tester.getRect(log), half);
      expect(find.text('書きかけ'), findsOneWidget);

      // 広げたまま本文へ戻っても、本文がいっぱいに出て、入力は終わる
      await keyboard(tester, 300);
      expect(bodyHeight(), 0);
      await tester.tap(find.text(back));
      await settle(tester);
      expect(bodyHeight(), greaterThanOrEqualTo(full - 300));
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('小さい画面や横向きでは、文字を入れている間、下のボタンもしまう', (tester) async {
    for (final (size, height) in [
      (const Size(360, 640), 280.0),
      (const Size(740, 360), 190.0),
    ]) {
      screen(tester, size);
      tester.view.viewInsets = FakeViewPadding.zero;
      await openLog(tester, AppSection.adventure);
      await tester.tap(field);
      await keyboard(tester, height);
      expect(find.text('冒険へ'), findsNothing, reason: '$size');
      // 欄は、キーボードのすぐ上。枠からはみ出したら、例外で落ちる
      expect(
        tester.getRect(field).bottom,
        inInclusiveRange(size.height - height - 30, size.height - height),
        reason: '$size',
      );
      await keyboard(tester, 0);
      expect(find.text('冒険へ').hitTestable(), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('送っても、キーボードを閉じず、ログの高さも変えない（続けて打てる）', (tester) async {
    // ブラウザと PC では、欄の外を押すと入力が外れる。送るボタンは、欄の一部として扱う
    for (final platform in [TargetPlatform.android, TargetPlatform.windows]) {
      debugDefaultTargetPlatformOverride = platform;
      try {
        for (final byKey in [true, false]) {
          screen(tester, const Size(412, 860));
          tester.view.viewInsets = FakeViewPadding.zero;
          final reply = Completer<void>();
          await openLog(tester, AppSection.adventure, reply: reply.future);
          await tester.tap(field);
          await keyboard(tester, 300);
          final wide = tester.getRect(log);
          await tester.enterText(field, '?show res');
          if (byKey) {
            await tester.testTextInput.receiveAction(TextInputAction.send);
          } else {
            // 押している間に、入力が外れない
            final press = await tester.press(find.byTooltip('送信'));
            await tester.pump(const Duration(milliseconds: 100));
            expect(tester.testTextInput.isVisible, isTrue);
            await press.up();
          }

          Future<void> steady() async {
            for (var i = 0; i < 12; i++) {
              await tester.pump(const Duration(milliseconds: 50));
              expect(tester.testTextInput.isVisible, isTrue);
              expect(tester.getRect(log), wide);
            }
          }

          await steady(); // 返事を待っている間
          reply.complete();
          await steady(); // 返事のあと
          expect(tester.widget<TextField>(field).controller!.text, isEmpty);
          await settle(tester);
        }
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('本文の欄に文字を入れている間は、ログを広げない。広げて戻っても、本文を読んでいた位置は変わらない', (
    tester,
  ) async {
    screen(tester, const Size(412, 860));
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: LogSlidePage(
          name: 'test',
          logMode: true,
          onLogMode: (_) {},
          header: const SizedBox(height: 60),
          body: Material(
            child: ListView(
              controller: scroll,
              children: [
                const TextField(key: ValueKey('本文の欄')),
                for (var i = 0; i < 40; i++) ListTile(title: Text('本文 $i')),
              ],
            ),
          ),
          log: const Material(child: TextField(key: ValueKey('ログの欄'))),
        ),
      ),
    );
    final body = find.byKey(const ValueKey('test-body'));

    await tester.tap(find.byKey(const ValueKey('本文の欄')));
    await keyboard(tester, 300);
    expect(tester.getSize(body).height, greaterThan(100));
    expect(tester.testTextInput.isVisible, isTrue);
    await keyboard(tester, 0);

    scroll.jumpTo(700);
    await tester.tap(find.byKey(const ValueKey('ログの欄')));
    await keyboard(tester, 300);
    expect(tester.getSize(body).height, 0);
    await keyboard(tester, 0);
    expect(tester.getSize(body).height, greaterThan(300));
    expect(scroll.offset, 700);
    await tester.pumpWidget(const SizedBox());
  });
}
