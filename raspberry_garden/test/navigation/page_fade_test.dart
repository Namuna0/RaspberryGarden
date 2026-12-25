import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/navigation/app_section.dart';
import 'package:raspberry_garden/navigation/app_shell.dart';
import 'package:raspberry_garden/navigation/page_fade.dart';
import 'package:raspberry_garden/navigation/side_menu.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> open(
    WidgetTester tester,
    AppSection initial, {
    bool still = false,
  }) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: child!,
        ),
        home: AppShell(
          initial: initial,
          session: AppSession(
            api: ApiClient(
              baseUrl: 'https://example.test',
              apiKey: 'KEY',
              httpClient: MockClient(
                (_) async => http.Response.bytes(
                  utf8.encode(jsonEncode({'loggedIn': false})),
                  200,
                ),
              ),
            ),
            userId: 'U1',
          ),
        ),
      ),
    );
    await tester.pump();
  }

  void select(WidgetTester tester, AppSection section) =>
      tester.widget<SideMenu>(find.byType(SideMenu)).onSelect(section);

  /// 今出ているページ。
  AppSection shown(WidgetTester tester) =>
      AppSection.values[tester
          .widget<IndexedStack>(find.byType(IndexedStack).first)
          .index!];

  /// 重ねた背景の絵の濃さ（重ねていなければ null）。
  double? veil(WidgetTester tester) {
    final image = find.descendant(
      of: find.byType(PageFade),
      matching: find.byType(Image),
    );
    return image.evaluate().isEmpty
        ? null
        : tester.widget<Image>(image).opacity!.value;
  }

  testWidgets('ページからページは、背景を重ねてから替え、合計2秒で消える', (tester) async {
    await open(tester, AppSection.rules);
    select(tester, AppSection.housingRecord);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(shown(tester), AppSection.rules);
    expect(veil(tester), closeTo(.5, .05));
    await tester.pump(const Duration(milliseconds: 500));
    expect(shown(tester), AppSection.housingRecord);
    expect(veil(tester), closeTo(1, .01));
    await tester.pump(const Duration(milliseconds: 500));
    expect(veil(tester), closeTo(.5, .05));
    await tester.pump(const Duration(milliseconds: 510));
    expect(veil(tester), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('途中で別のページを選ぶと、最後に選んだページになる', (tester) async {
    await open(tester, AppSection.rules);
    select(tester, AppSection.housingRecord);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    select(tester, AppSection.admin);
    await tester.pump(const Duration(milliseconds: 610));
    expect(shown(tester), AppSection.admin);
    // 消えかけのときは、同じ濃さから重ね直す
    await tester.pump(const Duration(milliseconds: 500));
    final before = veil(tester)!;
    select(tester, AppSection.rules);
    await tester.pump();
    expect(veil(tester), closeTo(before, .05));
    // 替わる前に元のページへ戻すと、替わらずに消える
    select(tester, AppSection.admin);
    await tester.pump();
    await tester.pump(PageFade.duration);
    await tester.pump();
    expect(shown(tester), AppSection.admin);
    expect(veil(tester), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('ホームとの行き来と、キャラクター記録の中の切り替えは、すぐに替わる', (tester) async {
    await open(tester, AppSection.housingRecord);
    for (final section in [
      AppSection.achievement,
      AppSection.home,
      AppSection.rules,
      AppSection.home,
    ]) {
      select(tester, section);
      await tester.pump();
      expect(shown(tester), section);
      expect(veil(tester), isNull);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('動きを減らす設定なら、すぐに替わる', (tester) async {
    await open(tester, AppSection.rules, still: true);
    select(tester, AppSection.housingRecord);
    await tester.pump();
    expect(shown(tester), AppSection.housingRecord);
    expect(veil(tester), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
