import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/navigation/app_section.dart';
import 'package:raspberry_garden/navigation/app_shell.dart';
import 'package:raspberry_garden/pages/chat_page.dart';
import 'package:raspberry_garden/pages/home_page.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/home/home_parts.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

http.Response _text(String text) => _json({'name': 'ゾルファ', 'text': text});

/// ログインしているキャラクターの返事。[battle]・[gains]・[failing]（読めない文章の道）を変えられる。
Future<http.Response> Function(http.Request) _loggedIn({
  bool battle = false,
  List<Object> gains = const [],
  String? failing,
  List<String>? paths,
}) => (req) async {
  final path = req.url.path;
  paths?.add(path);
  if (path == failing) return _json({'error': 'だめ'}, 500);
  return switch (path) {
    '/api/character/current' => _json({'loggedIn': true, 'name': 'ゾルファ'}),
    '/api/character/status' => _text('✥ページ1\n●成長\n【レベル】12\n【経験値】30\n'),
    '/api/character/resources' => _text(
      '●リソース\n【HP】50/660【SP】40/66\n【SAN】700/726【MP】43/43\n',
    ),
    '/api/character/inventory' => _text('【所持金】12ジルダ\n《ジルダ銅貨》×12\n'),
    '/api/character/appstate' => _text(
      '●特殊ステート\n【宿回数】残り2/3\n【クエスト回数】残り3/3\n【採取回数】残り4/5\n【行動不能】なし\n',
    ),
    '/api/adventure' => _json({
      'name': 'ゾルファ',
      'area': {'name': 'ハーセルドル'},
      'battle': battle,
      'gains': gains,
    }),
    _ => _json({}),
  };
};

Widget _page(
  AppSession session, {
  List<AppSection>? opened,
  VoidCallback? onOpenMenu,
  bool active = true,
}) => MaterialApp(
  home: HomePage(
    session: session,
    active: active,
    onOpen: (s) => opened?.add(s),
    onOpenMenu: onOpenMenu,
    clock: () => DateTime(2026, 12, 21, 12),
  ),
);

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets('ログイン中：名前・レベル・リソース・所持金・現在地・今日の残りを出す。書き換えは送らない', (tester) async {
    final paths = <String>[];
    await tester.pumpWidget(_page(_session(_loggedIn(paths: paths))));
    await _settle(tester);

    expect(find.text('ゾルファ'), findsOneWidget);
    expect(find.text('Lv 12'), findsOneWidget);
    for (final gauge in ['50/660', '40/66', '700/726', '43/43']) {
      expect(find.text(gauge), findsOneWidget);
    }
    expect(find.text('12ジルダ'), findsOneWidget);
    expect(find.text('ハーセルドル'), findsOneWidget);
    expect(find.text('きょうの残り'), findsOneWidget);
    for (final left in ['2/3', '3/3', '4/5']) {
      expect(find.text(left), findsOneWidget);
    }
    expect(find.text('行動不能'), findsNothing);
    expect(find.text('ウタレア'), findsOneWidget);
    expect(find.text('こんにちは、ゾルファ。庭の木苺が色づいてきましたよ。'), findsOneWidget);
    // 読むだけ（GET だけ）
    expect(paths.toSet(), {
      '/api/character/current',
      '/api/character/status',
      '/api/character/resources',
      '/api/character/inventory',
      '/api/character/appstate',
      '/api/adventure',
    });
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('入口を押すと、その画面を開く。吹き出しを押すと次のひとこと', (tester) async {
    final opened = <AppSection>[];
    var menu = 0;
    await tester.pumpWidget(
      _page(_session(_loggedIn()), opened: opened, onOpenMenu: () => menu++),
    );
    await _settle(tester);

    for (final section in [
      AppSection.adventure,
      AppSection.equipment,
      AppSection.inventory,
      AppSection.battle,
      AppSection.chat,
      AppSection.search,
      AppSection.rules,
    ]) {
      await tester.tap(find.text(section.label));
    }
    // 下の「ステータス」と、上のプレイヤーの札
    await tester.tap(find.text('ステータス'));
    await tester.tap(find.text('ゾルファ'));
    // 現在地の札と、右の「エリア情報」
    await tester.tap(find.text('ハーセルドル'));
    await tester.tap(find.text('エリア情報'));
    await tester.tap(find.text('12ジルダ'));
    await tester.tap(find.byTooltip('メニュー'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(opened, [
      AppSection.adventure,
      AppSection.equipment,
      AppSection.inventory,
      AppSection.battle,
      AppSection.chat,
      AppSection.search,
      AppSection.rules,
      AppSection.status,
      AppSection.status,
      AppSection.areaMap,
      AppSection.areaMap,
      AppSection.inventory,
    ]);
    expect(menu, 1);

    await tester.tap(find.text('こんにちは、ゾルファ。庭の木苺が色づいてきましたよ。'));
    await _settle(tester);
    // HP が3割以下なので、あいさつの次は傷のひとこと
    expect(find.text('傷が深いようです。宿でゆっくり休みましょう。'), findsOneWidget);
    expect(find.text('こんにちは、ゾルファ。庭の木苺が色づいてきましたよ。'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('ログインしていない：ゲストの札とキャラクター作成を出し、文章は読まない', (tester) async {
    final paths = <String>[];
    final opened = <AppSection>[];
    await tester.pumpWidget(
      _page(
        _session((req) async {
          paths.add(req.url.path);
          return _json({'loggedIn': false});
        }),
        opened: opened,
      ),
    );
    await _settle(tester);

    expect(find.text('ゲスト'), findsOneWidget);
    expect(find.text('タップしてログイン'), findsOneWidget);
    expect(find.text('きょうの残り'), findsNothing);
    expect(paths, ['/api/character/current']);
    await tester.tap(find.text('タップしてログイン'));
    await tester.tap(find.text('キャラクター作成'));
    expect(opened, [AppSection.status, AppSection.creation]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('文章の1つが読めなくても、ほかは出す。戦闘の途中・記録待ちは印とひとことで知らせる', (tester) async {
    await tester.pumpWidget(
      _page(
        _session(
          _loggedIn(
            battle: true,
            gains: [
              {'item': '薬草', 'count': 2},
            ],
            failing: '/api/character/inventory',
          ),
        ),
      ),
    );
    await _settle(tester);

    expect(find.text('ゾルファ'), findsOneWidget);
    expect(find.text('50/660'), findsOneWidget);
    expect(find.textContaining('ジルダ'), findsNothing);
    final dock = tester.widget<HomeDock>(find.byType(HomeDock));
    expect(dock.battleBadge, isTrue);
    expect(dock.adventureBadge, isTrue);
    await tester.tap(find.text('ウタレア'));
    await _settle(tester);
    expect(find.text('戦いの途中のようです。バトルから続きをどうぞ。'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('読めなかったら読み直しの札を出し、押すと読み直す', (tester) async {
    var fail = true;
    final handler = _loggedIn();
    await tester.pumpWidget(
      _page(
        _session(
          (req) async => fail ? _json({'error': 'だめ'}, 500) : handler(req),
        ),
      ),
    );
    await _settle(tester);
    expect(find.text('読み込めませんでした（押して読み直す）'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('読み込めませんでした（押して読み直す）'));
    await _settle(tester);
    expect(find.text('読み込めませんでした（押して読み直す）'), findsNothing);
    expect(find.text('ゾルファ'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('小さい画面・横長の画面・動きを減らす設定でも、はみ出さない', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final size in [
      const Size(320, 480),
      const Size(844, 390),
      const Size(768, 1024),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: size, disableAnimations: size.width > 800),
          child: _page(_session(_loggedIn())),
        ),
      );
      await _settle(tester);
      expect(tester.takeException(), isNull, reason: '$size');
      expect(find.text('ゾルファ'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('隠れているあいだは読まず、表示になったら読み直す', (tester) async {
    final paths = <String>[];
    final session = _session(_loggedIn(paths: paths));
    await tester.pumpWidget(_page(session, active: false));
    await _settle(tester);
    expect(paths, isEmpty);
    // 隠れているあいだは描き直しを続けない
    expect(tester.binding.hasScheduledFrame, isFalse);

    await tester.pumpWidget(_page(session));
    await _settle(tester);
    expect(paths.where((p) => p == '/api/character/current'), hasLength(1));
    await tester.pumpWidget(_page(session, active: false));
    await tester.pumpWidget(_page(session));
    await _settle(tester);
    expect(paths.where((p) => p == '/api/character/current'), hasLength(2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('アプリを開くと最初はホーム。入口からチャットへ移れる', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final session = _session(
      (req) async => _json(req.url.path == '/api/discord/messages' ? [] : {}),
    );
    await tester.pumpWidget(MaterialApp(home: AppShell(session: session)));
    await _settle(tester);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(ChatPage), findsNothing);

    await tester.tap(find.text('チャット'));
    await _settle(tester);
    expect(find.byType(ChatPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
