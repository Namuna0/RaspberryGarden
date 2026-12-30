import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/models/character_slots.dart';
import 'package:raspberry_garden/pages/character_text_page.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/character/character_login_form.dart';
import 'package:raspberry_garden/widgets/character/character_text_view.dart';

/// 日本語を含む JSON を、UTF-8 の本文として返す（実際の Bot と同じ形）。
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

/// キャラクターの文章の返事（表示したページと、キャラクターが今使っているページ）。
http.Response _text(Object page, {Object? current}) => _json({
  'name': 'ゾルファ',
  'text': '✥ページ$page\n●装備\n鉄剣×1 10/10',
  'page': int.parse('$page'),
  'currentPage': int.parse('${current ?? page}'),
});

String _message(http.Request req) =>
    (jsonDecode(req.body) as Map<String, dynamic>)['message'] as String;

Widget _page(
  AppSession session, {
  String title = '所有品',
  String path = '/api/character/inventory',
  String? pageCommand = '?set stgpage',
  CharacterEditor? editor,
}) => MaterialApp(
  home: CharacterTextPage(
    session: session,
    title: title,
    icon: Icons.inventory_2_rounded,
    active: true,
    sections: [CharacterSection(title, path)],
    pageCommand: pageCommand,
    editor: editor,
  ),
);

/// どの要素も押せるようにして、押されたときの状態（CharacterActions）を覚えておく。
class _Recorder extends CharacterEditor {
  CharacterActions? last;

  @override
  bool canTap(CharacterTap tap) => true;

  @override
  void open(BuildContext context, CharacterActions actions, CharacterTap tap) =>
      last = actions;
}

void main() {
  for (final (title, path, command) in [
    ('所有品', '/api/character/inventory', '?set stgpage'),
    ('装備', '/api/character/equipment', '?set eqppage'),
  ]) {
    testWidgets('$title：ページをめくって見て、「このページに切り替え」で今のページにする', (tester) async {
      // Bot が覚えている、キャラクターの今のページ。
      var botPage = 1;
      final pages = <String?>[];
      final posts = <String>[];
      final session = _session((req) async {
        if (req.method == 'POST') {
          posts.add(_message(req));
          botPage = int.parse(_message(req).split(' ').last);
          return _json({'ok': true});
        }
        pages.add(req.url.queryParameters['page']);
        return _text(
          req.url.queryParameters['page'] ?? botPage,
          current: botPage,
        );
      });

      final recorder = _Recorder();
      // 所有品の要素を押して、そのときの状態を読む。
      Future<CharacterActions> actions() async {
        recorder.last = null;
        await tester.tap(find.text('鉄剣×1 10/10'));
        await tester.pump();
        return recorder.last!;
      }

      await tester.pumpWidget(
        _page(
          session,
          title: title,
          path: path,
          pageCommand: command,
          editor: recorder,
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(pages, [null]);
      expect(find.text('ページ 1'), findsOneWidget);
      // 今のページを見ているあいだは、切り替えは押せない。
      expect(find.text('今のページ'), findsOneWidget);
      expect(find.text('このページに切り替え'), findsNothing);
      expect((await actions()).onCurrentPage, isTrue);
      // 前のページ・次のページを送るボタン（下の操作）は無い。
      expect(find.text('前のページ'), findsNothing);
      expect(find.text('次のページ'), findsNothing);

      // 次のページを見る（見るだけ。設定は送らない）。
      await tester.tap(find.byTooltip('次のページ'));
      await tester.pump();
      await tester.pump();
      expect(pages.last, '2');
      expect(posts, isEmpty);
      expect(find.text('ページ 2'), findsOneWidget);
      expect((await actions()).onCurrentPage, isFalse);

      // このページに切り替える。
      await tester.tap(find.text('このページに切り替え'));
      await tester.pump();
      expect(posts, ['$command 2']);
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      expect(find.text('ページ 2'), findsOneWidget);
      expect(find.text('今のページ'), findsOneWidget);
      expect((await actions()).onCurrentPage, isTrue);

      // 更新しても、めくったページ（2）を読む。
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('更新'));
      await tester.pump();
      await tester.pump();
      expect(pages.last, '2');
    });
  }

  testWidgets('装備の画面は、Bot が答えた防御点を「装備」の見出しの横に出す（答えが無ければ出さない）', (tester) async {
    final session = _session(
      (req) async => _json({
        'name': 'ゾルファ',
        'text': '✥ページ1\n●装備\n【胴体】《傷だらけの鎧》',
        'page': 1,
        'currentPage': 1,
        'defense': 30,
      }),
    );
    await tester.pumpWidget(
      _page(
        session,
        title: '装備',
        path: '/api/character/equipment',
        pageCommand: '?set eqppage',
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('防御点 30'), findsOneWidget);
    // 防御点は見出しの横だけで、Bot の文章には足さない
    final view = tester.widget<CharacterTextView>(
      find.byType(CharacterTextView),
    );
    expect(view.text.contains('防御点'), isFalse);

    final plain = _session((req) async => _text(1));
    await tester.pumpWidget(_page(plain));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('防御点'), findsNothing);
  });

  testWidgets('装備の画面は、装備スキルの数と装備できる数を「装備スキル」の見出しの横に出す（超えていれば知らせる色）', (
    tester,
  ) async {
    final session = _session(
      (req) async => _json({
        'name': 'ゾルファ',
        'text': '✥ページ1\n●装備\n【胴体】《傷だらけの鎧》\n●装備スキル\n斬撃, ヒール, ガード',
        'page': 1,
        'currentPage': 1,
        'skillLimit': 12,
      }),
    );
    await tester.pumpWidget(
      _page(
        session,
        title: '装備',
        path: '/api/character/equipment',
        pageCommand: '?set eqppage',
      ),
    );
    await tester.pump();
    await tester.pump();
    final badge = find.byType(SkillLimitBadge);
    expect(
      find.descendant(of: badge, matching: find.text('3/12')),
      findsOneWidget,
    );
    expect(
      tester.getCenter(badge).dy,
      closeTo(tester.getCenter(find.text('装備スキル')).dy, 2),
    );

    final plain = _session((req) async => _text(1));
    await tester.pumpWidget(_page(plain));
    await tester.pump();
    await tester.pump();
    expect(find.byType(SkillLimitBadge), findsNothing);
  });

  testWidgets('所持品の枠も同じ札で「所持品」の見出しの横に出し、狭い画面でもはみ出さない', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final session = _session(
      (req) async => _json({
        'name': 'ゾルファ',
        'text': '✥ページ1\n●装備\n【胴体】鎧\n●装備スキル\n斬撃\n●所持品\n薬草×3\n●メモ',
        'page': 1,
        'currentPage': 1,
        'defense': 1234.5,
        'skillLimit': 12,
        'carry': {
          'slots': [
            for (final size in ['小', '中', '大', '特大'])
              {'size': size, 'used': size == '中' ? 13 : 10, 'limit': 12},
          ],
          'unknown': 2,
        },
      }),
    );
    await tester.pumpWidget(
      _page(
        session,
        title: '装備',
        path: '/api/character/equipment',
        pageCommand: '?set eqppage',
      ),
    );
    await tester.pump();
    await tester.pump();
    final badge = tester.getRect(find.byType(CarryUsageBadge));
    final heading = tester.getRect(find.text('所持品'));
    expect(badge.center.dy, closeTo(heading.center.dy, 2));
    expect(badge.left, greaterThan(heading.right));
    // 右の端は、ほかの札とそろう
    final right = tester.getRect(find.byType(SkillLimitBadge)).right;
    expect(badge.right, closeTo(right, 1));
    expect(
      tester.getCenter(find.byType(DefenseBadge)).dy,
      lessThan(tester.getCenter(find.byType(SkillLimitBadge)).dy),
    );
    expect(tester.takeException(), isNull);
  });

  test('装備スキルの数は、名前として読めるものだけ数える', () {
    expect(equippedSkillCount('●装備スキル\n斬撃, ヒール\n●所持品\n薬草×1'), 2);
    expect(equippedSkillCount('●装備スキル\nなし'), 0);
    expect(equippedSkillCount('●装備\n【胴体】'), 0);
  });

  testWidgets('下の操作は「このページに切り替え」だけで、ほかのボタンは無い', (tester) async {
    final session = _session((req) async => _text(1));
    await tester.pumpWidget(_page(session, editor: _Recorder()));
    await tester.pump();
    await tester.pump();
    expect(find.text('今のページ'), findsOneWidget);
    for (final label in ['アイテムを更新', '着脱', '称号を追加']) {
      expect(find.text(label), findsNothing);
    }
  });

  testWidgets('読み書きの最中は、要素を押しても窓を開かない', (tester) async {
    final gate = Completer<http.Response>();
    var first = true;
    final session = _session((req) async {
      if (first) {
        first = false;
        return _text(1);
      }
      return gate.future;
    });
    final recorder = _Recorder();
    await tester.pumpWidget(_page(session, editor: recorder));
    await tester.pump();
    await tester.pump();
    // 更新して、読み込みの返事を待っているあいだに押す。
    await tester.tap(find.byTooltip('更新'));
    await tester.pump();
    await tester.tap(find.text('鉄剣×1 10/10'));
    await tester.pump();
    expect(recorder.last, isNull);
    gate.complete(_text(1));
    await tester.pump();
    await tester.tap(find.text('鉄剣×1 10/10'));
    await tester.pump();
    expect(recorder.last, isNotNull);
  });

  testWidgets('未ログインなら、画面の中でログインして、そのまま読み込む', (tester) async {
    var loggedIn = false;
    final logins = <String>[];
    final session = _session((req) async {
      if (req.url.path == '/api/character/login') {
        final name =
            (jsonDecode(req.body) as Map<String, dynamic>)['name'] as String;
        logins.add(name);
        loggedIn = true;
        return _json({'loggedIn': true, 'name': name});
      }
      return loggedIn ? _text(1) : _json({'message': 'ログインしてください。'}, 409);
    });

    await tester.pumpWidget(_page(session));
    await tester.pump();
    await tester.pump();
    // ログインの入力が出る。ページの操作は出ない・押せない。
    expect(find.text('キャラクター名'), findsOneWidget);
    expect(find.byTooltip('次のページ'), findsNothing);

    await tester.enterText(find.byType(TextField), 'ゾルファ');
    await tester.tap(find.widgetWithText(InkWell, 'ログイン').last);
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(logins, ['ゾルファ']);
    expect(find.text('キャラクター名'), findsNothing);
    expect(find.text('ゾルファ'), findsOneWidget);
    expect(find.text('ページ 1'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('パスワードのあるキャラクターは、パスワードの欄が出て、入力するとログインできる', (tester) async {
    var loggedIn = false;
    final bodies = <Map<String, dynamic>>[];
    final session = _session((req) async {
      if (req.url.path == '/api/character/login') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        bodies.add(body);
        if (body['password'] == null) {
          return _json({
            'passwordRequired': true,
            'message': 'パスワードを入力してください。',
          }, 401);
        }
        if (body['password'] != 'himitsu1') {
          return _json({
            'passwordRequired': true,
            'message': 'パスワードが違います。',
          }, 401);
        }
        loggedIn = true;
        return _json({'loggedIn': true, 'name': body['name']});
      }
      return loggedIn ? _text(1) : _json({'message': 'ログインしてください。'}, 409);
    });

    await tester.pumpWidget(_page(session));
    await tester.pump();
    await tester.pump();
    // はじめはパスワードの欄は出ない
    expect(find.byKey(const ValueKey('login-password')), findsNothing);

    await tester.enterText(find.byType(TextField), 'ミナ');
    await tester.tap(find.widgetWithText(InkWell, 'ログイン').last);
    await tester.pump();
    await tester.pump();
    expect(find.text('パスワードを入力してください。'), findsOneWidget);
    expect(find.byKey(const ValueKey('login-password')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('login-password')),
      'chigau',
    );
    await tester.tap(find.widgetWithText(InkWell, 'ログイン').last);
    await tester.pump();
    await tester.pump();
    expect(find.text('パスワードが違います。'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('login-password')),
      'himitsu1',
    );
    await tester.tap(find.widgetWithText(InkWell, 'ログイン').last);
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(bodies.map((b) => b['password']), [null, 'chigau', 'himitsu1']);
    expect(find.text('キャラクター名'), findsNothing);
    expect(find.text('ページ 1'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('パスワードの設定：今のパスワードがあればそれも入れて、結果を窓に出す', (tester) async {
    final posts = <Map<String, dynamic>>[];
    final session = _session((req) async {
      if (req.url.path == '/api/character/password') {
        if (req.method == 'GET') {
          return _json({'name': 'ゾルファ', 'hasPassword': true});
        }
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        posts.add(body);
        return body['current'] == 'himitsu1'
            ? _json({'name': 'ゾルファ', 'hasPassword': true})
            : _json({'message': '今のパスワードが違います。'}, 422);
      }
      return _json({'message': 'x'}, 404);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CharacterPasswordDialog(session: session, name: 'ゾルファ'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('password-current')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('password-current')),
      'chigau',
    );
    await tester.enterText(
      find.byKey(const ValueKey('password-new')),
      'atarashii',
    );
    await tester.enterText(
      find.byKey(const ValueKey('password-again')),
      'atarashii',
    );
    await tester.tap(find.text('設定する'));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('今のパスワードが違います。'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('password-current')),
      'himitsu1',
    );
    await tester.tap(find.text('設定する'));
    await tester.pump();
    await tester.pump();
    expect(find.text('パスワードを設定しました'), findsOneWidget);
    expect(posts.last, {
      'appUserId': 'U1',
      'new': 'atarashii',
      'current': 'himitsu1',
    });
  });

  testWidgets('名前を押すと、キャラクターを切り替える窓が開き、切り替えると今のページから読み直す', (tester) async {
    var name = 'ゾルファ';
    final pages = <String?>[];
    final session = _session((req) async {
      if (req.url.path == '/api/character/login') {
        name = (jsonDecode(req.body) as Map<String, dynamic>)['name'] as String;
        return _json({'loggedIn': true, 'name': name});
      }
      pages.add(req.url.queryParameters['page']);
      return _json({
        'name': name,
        'text': '✥ページ1',
        'page': 1,
        'currentPage': 1,
      });
    });

    await tester.pumpWidget(_page(session));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byTooltip('次のページ'));
    await tester.pump();
    await tester.pump();
    expect(pages.last, '2');

    await tester.tap(find.text('ゾルファ'));
    await tester.pumpAndSettle();
    expect(find.text('キャラクターを切り替え'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'ミルフィ');
    await tester.tap(find.widgetWithText(InkWell, 'ログイン'));
    await tester.pumpAndSettle();

    expect(find.text('キャラクターを切り替え'), findsNothing);
    expect(find.text('ミルフィ'), findsOneWidget);
    // めくったページは外して、新しいキャラクターの今のページを読む。
    expect(pages.last, isNull);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('名前の窓からログアウトでき、ログインの欄に戻る（できなければ理由を出す）', (tester) async {
    var loggedIn = true;
    var fail = true;
    final posts = <String>[];
    final session = _session((req) async {
      if (req.method == 'POST') {
        posts.add('${req.url.path} ${req.body}');
        if (fail) return _json({'message': 'だめ'}, 500);
        loggedIn = false;
        return _json({'loggedIn': false, 'name': 'ゾルファ'});
      }
      return loggedIn
          ? _json({'name': 'ゾルファ', 'text': '✥ページ1', 'page': 1})
          : _json({'message': 'ログインしてください。'}, 409);
    });
    await tester.pumpWidget(_page(session));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ゾルファ'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ログアウト'));
    await tester.pumpAndSettle();
    expect(find.textContaining('記録は消えません'), findsOneWidget);
    await tester.tap(find.text('やめる'));
    await tester.pumpAndSettle();
    expect(posts, isEmpty);

    await tester.tap(find.text('ログアウト'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ログアウトする'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ログアウトできませんでした'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();

    fail = false;
    await tester.tap(find.text('ログアウト'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ログアウトする'));
    await tester.pumpAndSettle();
    expect(posts.last, '/api/character/logout {"appUserId":"U1"}');
    expect(find.text('キャラクターを切り替え'), findsNothing);
    expect(find.text('ゾルファ'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('ログインに失敗したら、理由を出して、入力はそのまま残す', (tester) async {
    final session = _session((req) async {
      if (req.url.path == '/api/character/login') {
        return _json({'message': 'キャラクター「ナナシ」が見つかりません。'}, 404);
      }
      return _json({'message': 'ログインしてください。'}, 409);
    });

    await tester.pumpWidget(
      _page(
        session,
        title: 'ステータス',
        path: '/api/character/status',
        pageCommand: null,
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'ナナシ');
    await tester.tap(find.widgetWithText(InkWell, 'ログイン').last);
    await tester.pump();
    await tester.pump();

    expect(find.text('キャラクター「ナナシ」が見つかりません。'), findsOneWidget);
    expect(find.text('ナナシ'), findsOneWidget);
  });

  testWidgets('読み直している間に画面を閉じても、閉じた画面を更新しない', (tester) async {
    // 入っているあいだは、読み込みの返事を止めておく。
    Completer<http.Response>? gate;
    final session = _session((req) async {
      if (req.method == 'POST') return _json({'ok': true});
      final held = gate;
      return held == null ? _text(1) : held.future;
    });

    final recorder = _Recorder();
    await tester.pumpWidget(_page(session, editor: recorder));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('鉄剣×1 10/10'));
    await tester.pump();
    final actions = recorder.last!;

    // 設定のあとの読み直しの返事を待っている間に、画面を閉じる。
    gate = Completer<http.Response>();
    final sent = actions.send('?stgp 1 装備 鉄剣 1');
    await tester.pump();
    await tester.pump();
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    gate.complete(_text(1));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));

    await sent;
    expect(tester.takeException(), isNull);
  });

  testWidgets('読めるまで、名前の所に「ログイン」と出さず、下のボタンも入れ替わらない', (tester) async {
    final gate = Completer<http.Response>();
    await tester.pumpWidget(_page(_session((_) => gate.future)));
    await tester.pump();
    expect(find.text('ログイン'), findsNothing);
    expect(find.text('今のページ'), findsOneWidget);
    expect(find.text('このページに切り替え'), findsNothing);

    gate.complete(_text(1));
    await tester.pump();
    await tester.pump();
    expect(find.text('ゾルファ'), findsWidgets);
    expect(find.text('ログイン'), findsNothing);
    expect(find.text('今のページ'), findsOneWidget);
  });

  testWidgets('1行に並んだ項目は、くっつかずに列をそろえて並べる', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CharacterTextView(
            text: '●能力値B\n【甲】5【乙】5\n【丙】12【丁】5\n●基本\n【名前】ゾルファ',
          ),
        ),
      ),
    );
    Rect at(String text) =>
        tester.getRect(find.text(text, findRichText: true).first);
    expect(at('乙  5').left - at('甲  5').right, greaterThanOrEqualTo(12));
    expect(at('丁  5').left, at('乙  5').left);
    // 見出し・並んだ項目・1つだけの項目の左端は同じ
    expect(at('甲  5').left, at('能力値B').left);
    expect(at('名前  ゾルファ').left, at('能力値B').left);
    expect(tester.takeException(), isNull);
  });
}
