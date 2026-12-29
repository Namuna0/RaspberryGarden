import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/navigation/app_section.dart';
import 'package:raspberry_garden/navigation/app_shell.dart';
import 'package:raspberry_garden/navigation/page_fade.dart';
import 'package:raspberry_garden/navigation/side_menu.dart';
import 'package:raspberry_garden/pages/home_page.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/theme/app_theme.dart';
import 'package:raspberry_garden/widgets/home/home_backdrop.dart';
import 'package:raspberry_garden/widgets/home/home_parts.dart';
import 'package:raspberry_garden/widgets/page_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> open(
    WidgetTester tester,
    AppSection initial, {
    bool still = false,
    Future<void> Function()? wait,
    Future<http.Response> Function(http.Request req)? reply,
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
              httpClient: MockClient((req) async {
                if (reply != null) return reply(req);
                await wait?.call();
                return http.Response.bytes(
                  utf8.encode(jsonEncode({'message': 'ログインしてください。'})),
                  409,
                );
              }),
            ),
            userId: 'U1',
          ),
        ),
      ),
    );
    await tester.pump();
  }

  /// 25ミリ秒ずつコマを進める。
  Future<void> run(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 25) {
      await tester.pump(const Duration(milliseconds: 25));
    }
  }

  /// 今出ているページに渡されている、重ねる絵。
  PageVeil pageVeil(WidgetTester tester) =>
      tester.widget<PageFade>(find.byType(PageFade)).veil;

  /// 重ねた魔法陣。
  final faded = find.descendant(
    of: find.byType(PageFade),
    matching: find.byType(HomeEmblem),
  );

  /// 重ねた魔法陣の濃さ。
  double emblem(WidgetTester tester) =>
      tester
          .widget<FadeTransition>(
            find.ancestor(
              of: faded,
              matching: find.descendant(
                of: find.byType(PageFade),
                matching: find.byType(FadeTransition),
              ),
            ),
          )
          .opacity
          .value *
      tester
          .widget<Opacity>(
            find.descendant(of: faded, matching: find.byType(Opacity)),
          )
          .opacity;

  /// 描かれている魔法陣の傾き（ラジアン）。
  double tilt(WidgetTester tester, Finder emblem) {
    final art = tester.renderObject(
      find.descendant(
        of: emblem,
        matching: find.byType(Image, skipOffstage: false),
        skipOffstage: false,
      ),
    );
    final m = art.getTransformTo(tester.renderObject(emblem)).storage;
    return math.atan2(m[1], m[0]);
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
        : tester.widget<Image>(image.first).opacity!.value;
  }

  testWidgets('ページからページは、0.5秒で重ね、読み込みが終わってから0.5秒で開く', (tester) async {
    final reply = Completer<void>();
    await open(tester, AppSection.rules, wait: () => reply.future);
    select(tester, AppSection.playerRecord);
    await tester.pump();
    await run(tester, 250);
    expect(shown(tester), AppSection.rules);
    expect(veil(tester), closeTo(.5, .05));
    await run(tester, 275);
    expect(shown(tester), AppSection.playerRecord);
    // 返事が来るまでは、背景のまま待つ
    await run(tester, 3000);
    expect(veil(tester), 1);
    // 待つあいだは、くるくるではなく、ホームと同じ絵の魔法陣を出す
    expect(emblem(tester), closeTo(HomeIconRing.emblemOpacity, .001));
    expect(
      find.descendant(
        of: find.byType(PageFade),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsNothing,
    );
    reply.complete();
    await run(tester, 75);
    expect(veil(tester), 1);
    // 魔法陣も、一緒に透けていく
    await run(tester, 300);
    expect(veil(tester), inExclusiveRange(.2, .8));
    expect(
      emblem(tester),
      closeTo(veil(tester)! * HomeIconRing.emblemOpacity, .001),
    );
    await run(tester, 325);
    expect(veil(tester), isNull);
    expect(find.text('ログイン'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('切り替えのあいだも、見出しのバーは隠さずに残す（替わるときは、すぐ替わる）', (tester) async {
    await open(tester, AppSection.housingRecord);
    final oldHeader = find.widgetWithText(PageHeader, 'キャラクター記録');
    final body = find.text('ハウジング記録の画面は、これから用意します。');
    expect(oldHeader.hitTestable(), findsOneWidget);
    expect(body.hitTestable(), findsOneWidget);

    select(tester, AppSection.rules);
    await tester.pump();
    await run(tester, 250);
    // 重ねているあいだ：中身は絵の下で押せないが、見出しは絵の上にあって押せる
    expect(veil(tester), inExclusiveRange(.2, .8));
    expect(body.hitTestable(), findsNothing);
    expect(oldHeader.hitTestable(), findsOneWidget);
    expect(find.byTooltip('メニュー').hitTestable(), findsOneWidget);

    // 絵だけになったら、見出しはすぐ新しいページのものに替わる
    await run(tester, 275);
    expect(veil(tester), greaterThan(.9));
    expect(oldHeader, findsNothing);
    expect(
      find.widgetWithText(PageHeader, 'ルール').hitTestable(),
      findsOneWidget,
    );
    await run(tester, 800);
    expect(veil(tester), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('重ねた絵は、濃さが変わるたびに実際に描き直される', (tester) async {
    final veil = PageVeil(tester, onCovered: () {});
    const key = ValueKey('shot');
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Colors.black),
              RepaintBoundary(child: PageFade(veil: veil)),
            ],
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => precacheImage(
        AssetImage(AppColors.wallpaper),
        tester.element(find.byType(PageFade)),
      ),
    );

    /// 描かれた画面の明るさ（黒い下地に、明るい背景の絵が濃く重なるほど大きい）。
    Future<int> brightness() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(key),
      );
      final bytes = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: .05);
        final data = await image.toByteData();
        image.dispose();
        return data!;
      });
      var sum = 0;
      for (var i = 0; i < bytes!.lengthInBytes; i += 4) {
        sum += bytes.getUint8(i);
      }
      return sum;
    }

    final dark = await brightness();
    veil.cover();
    await tester.pump();
    var last = dark;
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      final now = await brightness();
      expect(now, greaterThan(last), reason: '重ねる $i');
      last = now;
    }
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pump(const Duration(milliseconds: 80));
    expect(veil.covered, isTrue);
    last = await brightness();
    expect(last, greaterThan(dark * 2 + 1000));

    veil.uncover();
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      final now = await brightness();
      expect(now, lessThan(last), reason: '透かす $i');
      last = now;
    }
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pump(const Duration(milliseconds: 80));
    expect(await brightness(), dark);

    await tester.pumpWidget(const SizedBox());
    veil.dispose();
  });

  testWidgets('コマが飛んでも、一度に進まない', (tester) async {
    await open(tester, AppSection.rules);
    select(tester, AppSection.housingRecord);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 25));
    final before = veil(tester)!;
    await tester.pump(const Duration(seconds: 1));
    expect(veil(tester)! - before, inExclusiveRange(0, .2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('数秒ごとの読み直しは、返事が遅くても待たない', (tester) async {
    await open(
      tester,
      AppSection.rules,
      wait: () => Future<void>.delayed(const Duration(milliseconds: 1950)),
    );
    select(tester, AppSection.adventure);
    await tester.pump();
    await run(tester, 4000);
    expect(shown(tester), AppSection.adventure);
    expect(veil(tester), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('返事が来ないときは、20秒で読み込み中のまま開く', (tester) async {
    final reply = Completer<void>();
    await open(tester, AppSection.rules, wait: () => reply.future);
    select(tester, AppSection.playerRecord);
    await tester.pump();
    await run(tester, 19500);
    expect(veil(tester), 1);
    await run(tester, 2500);
    expect(veil(tester), isNull);
    reply.complete();
    await tester.pumpWidget(const SizedBox());
  });

  /// ログイン中の、ごく小さな返事（宛先 → 中身）。
  Object body(String path, {String text = 'レベル 1'}) => switch (path) {
    '/api/character/current' => {'loggedIn': true, 'name': 'ゾルファ'},
    '/api/adventure' => {
      'name': 'ゾルファ',
      'area': {'name': 'アルゼーペン', 'town': true},
      'battle': false,
      'channel': 'アルゼーペン',
      'areaChannel': true,
    },
    '/api/adventure/choices' => {'choices': <Object>[]},
    '/api/discord/messages' => <Object>[],
    _ => {'name': 'ゾルファ', 'text': text},
  };
  http.Response json(Object data) =>
      http.Response.bytes(utf8.encode(jsonEncode(data)), 200);

  testWidgets('絵を重ね始めたときに読み始め、同じものは二度読まない', (tester) async {
    for (final section in AppSection.menu) {
      final sent = <String>[];
      await open(
        tester,
        section == AppSection.rules ? AppSection.search : AppSection.rules,
        reply: (req) async {
          sent.add(req.url.path);
          return json(body(req.url.path));
        },
      );
      expect(sent, isEmpty, reason: section.label);
      select(tester, section);
      await tester.pump();
      final early = [...sent];
      await run(tester, 900);
      expect(shown(tester), section);
      expect(
        sent.toSet().length,
        sent.length,
        reason: '${section.label} $sent',
      );
      // チャットは、開いてから場所が決まる。ほかは、開いてから読むものを全部、先に読み始める
      if (section != AppSection.chat) {
        expect(early.toSet(), sent.toSet(), reason: section.label);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('前に読み終えたページは、返事を待たずに前の内容で開き、届いたら替える', (tester) async {
    var text = '一回目の内容';
    Completer<void>? wait;
    await open(
      tester,
      AppSection.rules,
      reply: (req) async {
        final now = text;
        await wait?.future;
        if (req.url.path == '/api/character/login') {
          return json({'name': 'ルル'});
        }
        return json(body(req.url.path, text: now));
      },
    );
    Future<void> go(AppSection section, int ms) async {
      select(tester, section);
      await tester.pump();
      await run(tester, ms);
    }

    await go(AppSection.status, 1300);
    expect(veil(tester), isNull);
    expect(find.textContaining('一回目の内容'), findsOneWidget);
    await go(AppSection.rules, 1300);
    expect(shown(tester), AppSection.rules);

    // 返事が来なくても、0.5秒＋0.15秒＋0.5秒で前の内容が見える
    text = '二回目の内容';
    wait = Completer<void>();
    await go(AppSection.status, 1250);
    expect(shown(tester), AppSection.status);
    expect(veil(tester), isNull);
    expect(find.textContaining('一回目の内容'), findsOneWidget);
    wait.complete();
    await run(tester, 100);
    expect(find.textContaining('一回目の内容'), findsNothing);
    expect(find.textContaining('二回目の内容'), findsOneWidget);
    wait = null;
    await go(AppSection.rules, 1300);

    // キャラクターが替わったあとは、前のキャラクターの内容を見せずに待つ
    final session = tester.widget<AppShell>(find.byType(AppShell)).session;
    await session.character.login(appUserId: 'U1', name: 'ルル');
    text = 'ルルの内容';
    wait = Completer<void>();
    await go(AppSection.status, 3000);
    expect(veil(tester), 1);
    wait.complete();
    await run(tester, 700);
    expect(veil(tester), isNull);
    expect(find.textContaining('ルルの内容'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('前に読めなかったページは、読み終えるまで待つ', (tester) async {
    Completer<void>? wait;
    await open(tester, AppSection.rules, wait: () async => wait?.future);
    select(tester, AppSection.playerRecord);
    await tester.pump();
    await run(tester, 1300);
    expect(veil(tester), isNull);
    select(tester, AppSection.rules);
    await tester.pump();
    await run(tester, 1300);
    wait = Completer<void>();
    select(tester, AppSection.playerRecord);
    await tester.pump();
    await run(tester, 3000);
    expect(veil(tester), 1);
    wait.complete();
    await run(tester, 700);
    expect(veil(tester), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('途中で別のページを選ぶと最後のページに、元のページに戻すと替わらない', (tester) async {
    await open(tester, AppSection.rules);
    select(tester, AppSection.housingRecord);
    await tester.pump();
    await run(tester, 200);
    select(tester, AppSection.admin);
    await run(tester, 325);
    expect(shown(tester), AppSection.admin);
    // 読み込みを待つあいだに選び直しても、そのページになる
    select(tester, AppSection.housingRecord);
    await tester.pump();
    expect(shown(tester), AppSection.housingRecord);
    await run(tester, 1200);
    expect(veil(tester), isNull);

    select(tester, AppSection.rules);
    await tester.pump();
    await run(tester, 200);
    select(tester, AppSection.housingRecord);
    await tester.pump();
    await run(tester, 500);
    expect(shown(tester), AppSection.housingRecord);
    expect(veil(tester), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('キャラクター記録の中の切り替えは、すぐに替わる', (tester) async {
    await open(tester, AppSection.housingRecord);
    for (final section in [AppSection.achievement, AppSection.status]) {
      select(tester, section);
      await tester.pump();
      expect(shown(tester), section);
      expect(veil(tester), isNull);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('ホームとの行き来では、ホームの背景を重ねる（背景と魔法陣は、ホームと同じまま）', (tester) async {
    await open(tester, AppSection.home);
    await run(tester, 300);
    final plate = find.byType(HomePlayerPlate);
    expect(plate.hitTestable(), findsOneWidget);
    final emblem = tester.getRect(find.byType(HomeEmblem));

    // ホームから：背景と魔法陣はそのままに、札と入口だけが消えていく
    select(tester, AppSection.rules);
    await tester.pump();
    await run(tester, 250);
    expect(shown(tester), AppSection.home);
    expect(pageVeil(tester).home, isTrue);
    expect(pageVeil(tester).homeFront.value, inExclusiveRange(.2, .8));
    expect(plate.hitTestable(), findsNothing);
    expect(find.byType(HomeBackdropReplica), findsNothing);
    expect(tester.getRect(find.byType(HomeEmblem)), emblem);

    // 替わったら：ページの中身の上に、ホームと同じ背景と魔法陣を重ねる。見出しは隠さない
    await run(tester, 275);
    expect(shown(tester), AppSection.rules);
    expect(find.byType(HomeBackdropReplica), findsOneWidget);
    expect(
      tester.getRect(
        find.descendant(
          of: find.byType(HomeBackdropReplica),
          matching: find.byType(HomeEmblem),
        ),
      ),
      emblem,
    );
    expect(
      find.widgetWithText(PageHeader, 'ルール').hitTestable(),
      findsOneWidget,
    );
    // ページの背景の絵がまだ読めていなければ、その分（5秒まで）待ってから開く
    await run(tester, 6000);
    expect(find.byType(HomeBackdropReplica), findsNothing);

    // ホームへ：ページの中身の上にホームの背景を重ね、替わったら札と入口が現れる
    select(tester, AppSection.home);
    await tester.pump();
    await run(tester, 250);
    expect(shown(tester), AppSection.rules);
    expect(find.byType(HomeBackdropReplica), findsOneWidget);
    await run(tester, 275);
    expect(shown(tester), AppSection.home);
    expect(pageVeil(tester).homeFront.value, lessThan(.1));
    await run(tester, 1000);
    expect(pageVeil(tester).homeFront.value, 1);
    expect(plate.hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('ページからページで重ねる魔法陣は、ホームの魔法陣と同じ場所・同じ大きさ', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 850);
    addTearDown(tester.view.reset);
    await open(tester, AppSection.home);
    await run(tester, 300);

    final home = tester.getRect(find.byType(HomeEmblem));
    select(tester, AppSection.rules);
    await run(tester, 7000);

    select(tester, AppSection.housingRecord);
    await tester.pump();
    await run(tester, 300);
    expect(pageVeil(tester).home, isFalse);
    expect(tester.getRect(faded), home);
    // 画面のまん中ではなく、ホームの輪の場所（少し下）
    expect(home.center.dy, greaterThan(850 / 2 + 20));

    // 途中で画面の大きさが変わっても、ホームの場所に付いていく
    tester.view.physicalSize = const Size(700, 1000);
    await tester.pump();
    final wide = tester.getRect(faded);
    expect(wide, isNot(home));
    await run(tester, 7000);
    select(tester, AppSection.home);
    await run(tester, 2000);
    expect(shown(tester), AppSection.home);
    expect(tester.getRect(find.byType(HomeEmblem)), wide);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('魔法陣の傾きは、ホームでも、ページの切り替えでも、いつも同じ', (tester) async {
    await open(tester, AppSection.home);
    // ホームでしばらく回す
    await run(tester, 10000);
    final onHome = find.byType(HomeEmblem);
    final left = tilt(tester, onHome);
    expect(left, closeTo(.2, .02));

    // ホームからページへ：替わる前も後も、続きから回り続ける
    select(tester, AppSection.rules);
    var last = left;
    void turning(Finder emblem) {
      final now = tilt(tester, emblem);
      expect(now - last, inInclusiveRange(0, .001));
      last = now;
    }

    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 25));
      turning(shown(tester) == AppSection.home ? onHome : faded);
    }
    expect(shown(tester), AppSection.rules);
    expect(last, greaterThan(left + .015));

    // 絵が消えたら、時計は止まる（描き直さない）
    await run(tester, 7000);
    expect(faded, findsNothing);
    final hidden = find.byType(HomeEmblem, skipOffstage: false);
    last = tilt(tester, hidden);
    await run(tester, 3000);
    expect(tilt(tester, hidden), last);

    // ページからページへ：ホームの傾きの続きから回る（隠れているホームとも同じ）
    select(tester, AppSection.housingRecord);
    await tester.pump();
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 25));
      turning(faded);
    }
    expect(pageVeil(tester).home, isFalse);
    expect(shown(tester), AppSection.housingRecord);
    expect(
      tilt(
        tester,
        find.descendant(
          of: find.byType(HomePage, skipOffstage: false),
          matching: hidden,
          skipOffstage: false,
        ),
      ),
      last,
    );
    await run(tester, 7000);
    last = tilt(tester, hidden);

    // ホームへ戻っても、続きから
    select(tester, AppSection.home);
    await tester.pump();
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 25));
      turning(shown(tester) == AppSection.home ? onHome : faded);
    }
    expect(shown(tester), AppSection.home);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('壁紙の円と見分けられるように、魔法陣の後ろだけを白くし、魔法陣と一緒に濃さを変える', (tester) async {
    addTearDown(() => AppSkins.current.value = AppSkin.raspberry);
    final glow = find.byWidgetPredicate(
      (w) => w is DecoratedBox && w.decoration == PageFade.glow,
    );
    await open(tester, AppSection.rules);
    await run(tester, 300);
    select(tester, AppSection.housingRecord);
    await tester.pump();
    await run(tester, 250);
    expect(glow, findsOneWidget);
    final fade = tester.widget<FadeTransition>(
      find.ancestor(of: glow, matching: find.byType(FadeTransition)).first,
    );
    expect(fade.opacity.value, veil(tester));
    expect(fade.opacity.value, closeTo(.5, .05));
    // 魔法陣と同じ場所で、魔法陣より後ろ
    expect(tester.getRect(glow), tester.getRect(faded));
    final layers = tester.widget<Stack>(
      find.ancestor(of: faded, matching: find.byType(Stack)).first,
    );
    expect(layers.children.last, isA<HomeEmblem>());
    await tester.pumpWidget(const SizedBox());

    // 壁紙に円の無いスキンでは、白くしない
    AppSkins.current.value = AppSkin.noir;
    await open(tester, AppSection.rules);
    await run(tester, 300);
    select(tester, AppSection.housingRecord);
    await tester.pump();
    await run(tester, 250);
    expect(veil(tester), closeTo(.5, .05));
    expect(glow, findsNothing);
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
