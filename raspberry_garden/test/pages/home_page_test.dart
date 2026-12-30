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
import 'package:raspberry_garden/widgets/title/title_scene.dart';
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

/// ログインしているキャラクターの返事。[battle]・[gains]・[failing]（読めない道）を変えられる。
Future<http.Response> Function(http.Request) _loggedIn({
  bool battle = false,
  List<Object> gains = const [],
  String? failing,
  List<String>? requests,
}) => (req) async {
  final path = req.url.path;
  requests?.add('${req.method} $path');
  if (path == failing) return _json({'error': 'だめ'}, 500);
  return switch (path) {
    '/api/character/current' => _json({'loggedIn': true, 'name': 'ゾルファ'}),
    '/api/character/status' => _text('✥ページ1\n●成長\n【レベル】12\n【経験値】30\n'),
    '/api/character/resources' => _text(
      '●リソース\n【HP】50/660【SP】40/66\n【SAN】700/726【MP】43/43\n',
    ),
    '/api/character/inventory' => _text('【所持金】12ジルダ\n《ジルダ銅貨》×12\n'),
    '/api/character/spiritstones' => _json({'name': 'ゾルファ', 'count': 20}),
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
  ),
);

/// 読み終わりと、入口の現れる動きを待つ。
Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1000));
}

void main() {
  testWidgets('ログイン中：名前・レベル・リソース・現在地・精霊石・所持金・今日の残りを出す。書き換えは送らない', (
    tester,
  ) async {
    final requests = <String>[];
    await tester.pumpWidget(_page(_session(_loggedIn(requests: requests))));
    await _settle(tester);

    expect(find.text('ゾルファ'), findsOneWidget);
    expect(find.text('Lv 12'), findsOneWidget);
    for (final gauge in ['50/660', '40/66', '700/726', '43/43']) {
      expect(find.text(gauge), findsOneWidget);
    }
    expect(find.text('ハーセルドル'), findsOneWidget);
    expect(find.byTooltip('精霊石'), findsOneWidget);
    expect(
      find.descendant(of: find.byTooltip('精霊石'), matching: find.text('20')),
      findsOneWidget,
    );
    expect(find.text('12ジルダ'), findsOneWidget);
    // 「きょうの残り」の見出しは出さない
    expect(find.text('きょうの残り'), findsNothing);
    // 今日の活動の残り回数（宿・クエスト・採取）を、入口の輪より上に出す
    for (final left in ['2/3', '3/3', '4/5']) {
      expect(find.text(left), findsOneWidget);
    }
    expect(find.text('行動不能'), findsNothing);
    expect(
      tester.getBottomLeft(find.text('2/3')).dy,
      lessThan(tester.getTopLeft(find.byType(HomeIconRing)).dy),
    );
    // ウタレアとひとことは出さない。ログインの欄も出さない
    expect(find.text('ウタレア'), findsNothing);
    expect(find.byType(HomeLoginCard), findsNothing);
    // 読むだけ（GET だけ）
    expect(requests.toSet(), {
      'GET /api/character/current',
      'GET /api/character/status',
      'GET /api/character/resources',
      'GET /api/character/inventory',
      'GET /api/character/spiritstones',
      'GET /api/character/appstate',
      'GET /api/adventure',
    });
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('まん中に、タイトルより薄い魔法陣と、輪に並べた各画面の入口を出す', (tester) async {
    await tester.pumpWidget(_page(_session(_loggedIn())));
    await _settle(tester);

    // 魔法陣はタイトルと同じ絵で、タイトル（0.42）より薄い
    final emblem = find.byWidgetPredicate(
      (w) =>
          w is Image &&
          w.image is AssetImage &&
          (w.image as AssetImage).assetName == TitleScene.emblem,
    );
    expect(emblem, findsOneWidget);
    final opacity = tester.widget<Opacity>(
      find.ancestor(of: emblem, matching: find.byType(Opacity)).first,
    );
    expect(opacity.opacity, closeTo(HomeIconRing.emblemOpacity, 1e-9));
    expect(HomeIconRing.emblemOpacity, lessThan(.42));

    // バトル・エリア情報・ルール・キャラクター作成（とホーム・管理者）は、輪に置かない
    expect(HomeIconRing.sections, [
      AppSection.adventure,
      AppSection.farm,
      AppSection.areaMap,
      AppSection.chat,
      AppSection.search,
      AppSection.status,
      AppSection.activity,
    ]);
    // 記録の画面（農地記録など）はステータスの画面から選ぶので、ホームには出さない
    for (final hidden in [
      'バトル',
      'ルール',
      'キャラクター作成',
      '所有品',
      '装備',
      '農地記録',
      'ハウジング記録',
      'アチーブメント',
    ]) {
      expect(find.text(hidden), findsNothing);
    }
    // 魔法陣は、入口の輪より大きい
    expect(HomeIconRing.emblemScale, greaterThan(HomeIconRing.ringScale));
    final ring = tester.getRect(find.byType(HomeIconRing));
    final centers = [
      for (final s in HomeIconRing.sections)
        tester.getCenter(
          find
              .descendant(
                of: find.widgetWithText(HomeMedal, s.label),
                matching: find.byType(CustomPaint),
              )
              .first,
        ),
    ];
    expect(centers, hasLength(7));
    // 入口は、魔法陣の中心から同じ距離（円）に並ぶ（浮き沈みの分だけ、わずかにずれる）
    final middle = tester.getCenter(emblem);
    final distances = [for (final c in centers) (c - middle).distance];
    for (final d in distances) {
      expect(d, closeTo(distances.first, 12));
      expect(d, greaterThan(ring.shortestSide * .2));
    }
    // 重ならない（となりの入口と、宝石1つ分より離れている）
    final medal = tester.getSize(find.byType(HomeMedal).first).width - 18;
    for (var i = 0; i < centers.length; i++) {
      expect(
        (centers[i] - centers[(i + 1) % centers.length]).distance,
        greaterThan(medal),
      );
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('入口を押すと、その画面を開く', (tester) async {
    final opened = <AppSection>[];
    var menu = 0;
    await tester.pumpWidget(
      _page(_session(_loggedIn()), opened: opened, onOpenMenu: () => menu++),
    );
    await _settle(tester);

    for (final section in HomeIconRing.sections) {
      await tester.tap(find.widgetWithText(HomeMedal, section.label));
    }
    // 上のプレイヤーの札・現在地・精霊石・所持金
    await tester.tap(find.text('ゾルファ'));
    await tester.tap(find.text('ハーセルドル'));
    await tester.tap(find.byTooltip('精霊石'));
    await tester.tap(find.text('12ジルダ'));
    await tester.tap(find.byTooltip('メニュー'));
    await tester.pump(const Duration(milliseconds: 200));
    // 今日の活動の回数を押すと、活動の画面
    await tester.tap(find.text('2/3'));
    expect(opened, [
      ...HomeIconRing.sections,
      AppSection.status,
      AppSection.areaMap,
      AppSection.inventory,
      AppSection.inventory,
      AppSection.activity,
    ]);
    expect(menu, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('ログインしていない：ログインの欄を出す。ログインすると、キャラクターの様子に変わる', (tester) async {
    final requests = <String>[];
    final opened = <AppSection>[];
    var loggedIn = false;
    final handler = _loggedIn(requests: requests);
    await tester.pumpWidget(
      _page(
        _session((req) async {
          if (req.url.path == '/api/character/login') {
            requests.add('${req.method} ${req.url.path}');
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            expect(body, {'appUserId': 'U1', 'name': 'ゾルファ'});
            loggedIn = true;
            return _json({'loggedIn': true, 'name': 'ゾルファ'});
          }
          if (!loggedIn) {
            requests.add('${req.method} ${req.url.path}');
            return _json({'loggedIn': false});
          }
          return handler(req);
        }),
        opened: opened,
      ),
    );
    await _settle(tester);

    expect(find.text('ゲスト'), findsOneWidget);
    expect(find.byType(HomeLoginCard), findsOneWidget);
    expect(find.byTooltip('精霊石'), findsNothing);
    expect(find.text('きょうの残り'), findsNothing);
    // ログインしていないあいだは、キャラクターの文章を読まない
    expect(requests, ['GET /api/character/current']);
    // ログインするまで、入口は出さない
    expect(find.byType(HomeMedal), findsNothing);
    // キャラクター作成の入口はホームに置かない（メニューから開く）
    expect(find.text('キャラクター作成'), findsNothing);
    final ringBefore = tester.getRect(find.byType(HomeIconRing));

    await tester.enterText(find.byType(TextField), 'ゾルファ');
    await tester.tap(
      find
          .descendant(
            of: find.byType(HomeLoginCard),
            matching: find.text('ログイン'),
          )
          .last,
    );
    await tester.pump();
    await tester.pump();
    // ログインすると、入口が上の「冒険」の場所から時計回りに回って広がる
    final ringCenter = tester.getCenter(find.byType(HomeIconRing));
    Offset at(String label) => tester.getCenter(
      find
          .descendant(
            of: find.widgetWithText(HomeMedal, label),
            matching: find.byType(CustomPaint),
          )
          .first,
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(HomeMedal), findsNWidgets(7));
    // 広がりはじめ：最後の「活動」も、まだ輪の右上（冒険から少し回ったところ）にいる
    expect(at('活動').dx, greaterThan(ringCenter.dx));
    expect(at('活動').dy, lessThan(ringCenter.dy));
    await tester.pump(HomePage.unfoldDuration);
    // 広がり終えると、「活動」は輪の左上の自分の場所に着く
    expect(at('活動').dx, lessThan(ringCenter.dx));
    expect(at('活動').dy, lessThan(ringCenter.dy));
    await _settle(tester);

    expect(
      requests.where((r) => r == 'POST /api/character/login'),
      hasLength(1),
    );
    expect(find.byType(HomeLoginCard), findsNothing);
    expect(find.text('ゾルファ'), findsOneWidget);
    expect(find.text('Lv 12'), findsOneWidget);
    // ログインの前後で、輪と魔法陣の位置は変わらない（札の数が変わってもずれない）
    expect(tester.getRect(find.byType(HomeIconRing)), ringBefore);
    expect(
      find.descendant(of: find.byTooltip('精霊石'), matching: find.text('20')),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('1つが読めなくても、ほかは出す。精霊石が読めなければ「-」。戦闘の途中・記録待ちは「冒険」の印で知らせる', (
    tester,
  ) async {
    await tester.pumpWidget(
      _page(
        _session(
          _loggedIn(
            battle: true,
            gains: [
              {'item': '薬草', 'count': 2},
            ],
            failing: '/api/character/spiritstones',
          ),
        ),
      ),
    );
    await _settle(tester);

    expect(find.text('ゾルファ'), findsOneWidget);
    expect(find.text('50/660'), findsOneWidget);
    expect(find.text('12ジルダ'), findsOneWidget);
    expect(
      find.descendant(of: find.byTooltip('精霊石'), matching: find.text('-')),
      findsOneWidget,
    );
    // バトルの入口は無いので、戦闘の途中も「冒険」の印で知らせる
    expect(tester.widget<HomeIconRing>(find.byType(HomeIconRing)).badges, {
      AppSection.adventure,
    });
    expect(
      tester.widget<HomeMedal>(find.widgetWithText(HomeMedal, '冒険')).badge,
      isTrue,
    );
    expect(
      tester.widget<HomeMedal>(find.widgetWithText(HomeMedal, 'チャット')).badge,
      isFalse,
    );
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

  testWidgets('小さい画面・横長の画面・動きを減らす設定でも、はみ出さない（ログイン中も、ログインの欄を出しているときも）', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final guest in [false, true]) {
      for (final size in [
        const Size(320, 480),
        const Size(844, 390),
        const Size(768, 1024),
        const Size(390, 844),
      ]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: size,
              disableAnimations: size.width > 800,
            ),
            child: _page(
              _session(
                guest ? (req) async => _json({'loggedIn': false}) : _loggedIn(),
              ),
            ),
          ),
        );
        await _settle(tester);
        expect(tester.takeException(), isNull, reason: '$size guest=$guest');
        expect(find.text(guest ? 'ゲスト' : 'ゾルファ'), findsOneWidget);
        expect(find.byType(HomeMedal), findsNWidgets(guest ? 0 : 7));
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('隠れているあいだは読まず、表示になったら読み直す', (tester) async {
    final requests = <String>[];
    final session = _session(_loggedIn(requests: requests));
    await tester.pumpWidget(_page(session, active: false));
    await _settle(tester);
    expect(requests, isEmpty);
    // 隠れているあいだは描き直しを続けない
    expect(tester.binding.hasScheduledFrame, isFalse);

    await tester.pumpWidget(_page(session));
    await _settle(tester);
    expect(
      requests.where((p) => p == 'GET /api/character/current'),
      hasLength(1),
    );
    await tester.pumpWidget(_page(session, active: false));
    await tester.pumpWidget(_page(session));
    await _settle(tester);
    expect(
      requests.where((p) => p == 'GET /api/character/current'),
      hasLength(2),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('アプリを開くと最初はホーム。入口からチャットへは、ホームの背景を残したまま切り替わる', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final handler = _loggedIn();
    final session = _session(
      (req) async =>
          req.url.path == '/api/discord/messages' ? _json([]) : handler(req),
    );
    await tester.pumpWidget(MaterialApp(home: AppShell(session: session)));
    await _settle(tester);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(ChatPage), findsNothing);
    // メニューなどから開いたホームでは、登場の演出は流さない
    expect(tester.widget<HomePage>(find.byType(HomePage)).intro, isFalse);

    await tester.tap(find.widgetWithText(HomeMedal, 'チャット'));
    await tester.pump();
    // 背景と魔法陣はそのままに、札と入口が消えてから替わる
    expect(find.byType(ChatPage), findsNothing);
    expect(find.byType(HomeEmblem), findsOneWidget);
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 25));
    }
    expect(find.byType(ChatPage), findsOneWidget);
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 25));
    }
    expect(find.byType(FadeTransition).hitTestable(), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('タイトルから来たときだけ、登場の演出を流す（魔法陣がゆっくり回りながら現れ、入口が時計回りに広がる）', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final session = _session(_loggedIn());
    await tester.pumpWidget(
      MaterialApp(home: AppShell(session: session, intro: true)),
    );
    await tester.pump();
    expect(tester.widget<HomePage>(find.byType(HomePage)).intro, isTrue);

    double emblemOpacity() => tester
        .widget<Opacity>(
          find
              .ancestor(
                of: find.byWidgetPredicate(
                  (w) =>
                      w is Image &&
                      w.image is AssetImage &&
                      (w.image as AssetImage).assetName == TitleScene.emblem,
                ),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;

    // はじめ：魔法陣は透明なところから、ゆっくり現れる。入口はまだ出さない
    expect(emblemOpacity(), lessThan(.01));
    await tester.pump(const Duration(milliseconds: 950));
    expect(emblemOpacity(), greaterThan(0));
    expect(emblemOpacity(), lessThan(HomeIconRing.emblemOpacity));
    expect(find.byType(HomeMedal), findsNothing);
    // 魔法陣が現れたあと、入口が時計回りに広がる
    await tester.pump(HomePage.introDuration * .6);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(HomeMedal), findsNWidgets(7));
    // 演出を終えると、魔法陣はいつもの薄さに落ち着き、入口はすべて見える
    await tester.pump(HomePage.introDuration);
    await tester.pump(HomePage.unfoldDuration);
    expect(emblemOpacity(), closeTo(HomeIconRing.emblemOpacity, 1e-9));
    expect(
      find.ancestor(of: find.byType(HomeMedal), matching: find.byType(Opacity)),
      findsNothing,
    );
    expect(find.text('ゾルファ'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('入口は、広がり終わる前でも、離れて見えたら押せる（重なっているあいだは押せない）', (tester) async {
    final unfold = AnimationController(
      vsync: tester,
      duration: HomePage.unfoldDuration,
    );
    final clock = ValueNotifier<double>(0);
    addTearDown(unfold.dispose);
    addTearDown(clock.dispose);
    final opened = <AppSection>[];
    await tester.pumpWidget(
      MaterialApp(
        home: HomeIconRing(clock: clock, onOpen: opened.add, unfold: unfold),
      ),
    );
    Finder medal(AppSection s) =>
        find.byWidgetPredicate((w) => w is HomeMedal && w.section == s);

    unfold.value = .3;
    await tester.pump();
    await tester.tap(medal(AppSection.adventure), warnIfMissed: false);
    await tester.pump();
    expect(opened, isEmpty);

    // 広がりきる少し前に押し、広がり終わってから指を離しても、開く
    unfold.value = .9;
    await tester.pump();
    final finger = await tester.startGesture(
      tester.getCenter(medal(AppSection.activity)),
    );
    unfold.value = 1;
    await tester.pump(const Duration(milliseconds: 100));
    await finger.up();
    await tester.pump();
    expect(opened, [AppSection.activity]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('動きを減らす設定では、タイトルから来ても演出を流さない', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: AppShell(session: _session(_loggedIn()), intro: true),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(HomeMedal), findsNWidgets(7));
    expect(
      find.ancestor(of: find.byType(HomeMedal), matching: find.byType(Opacity)),
      findsNothing,
    );
    await tester.pumpWidget(const SizedBox());
  });
}
