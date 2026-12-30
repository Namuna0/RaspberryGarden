import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/pages/player_record_page.dart';
import 'package:raspberry_garden/widgets/character/character_login_form.dart';

http.Response _json(Object? data, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Widget _page(http.Response Function(http.Request) respond) => MaterialApp(
  home: PlayerRecordPage(
    session: AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async => respond(req)),
      ),
      userId: 'U1',
    ),
  ),
);

Map<String, Object> _record(List<(String, String)> slots) => {
  'name': 'Lack Black',
  'character': 'ルミネギリア',
  'slots': [
    for (final (character, ticket) in slots)
      {'character': character, 'ticket': ticket},
  ],
  'items': [
    {'name': '七色の精霊', 'count': 1},
  ],
};

void main() {
  testWidgets('ユーザー名を決めると、今のキャラクターが入った記録になる', (tester) async {
    Object? sent;
    await tester.pumpWidget(
      _page((req) {
        if (req.method == 'GET') {
          return _json({'name': '', 'character': 'ルミネギリア'});
        }
        sent = jsonDecode(req.body);
        return _json(_record([('ルミネギリア', ''), ('', ''), ('', '')]));
      }),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('player-name')),
      ' Lack Black ',
    );
    await tester.tap(find.text('この名前に決める'));
    await tester.pumpAndSettle();
    expect(sent, {'appUserId': 'U1', 'name': 'Lack Black'});
    expect(find.text('ユーザー名を「Lack Black」に決めました。'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    for (final text in [
      'Lack Black',
      'キャラクター1',
      'ルミネギリア',
      'ログイン中',
      'キャラクター3',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('（空き）'), findsNWidgets(2));
    expect(find.text('七色の精霊×1'), findsOneWidget);
  });

  testWidgets('キャラクターの追加：パスワードが要ると言われたら、欄を出す', (tester) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bodies = <Map<String, dynamic>>[];
    const ticket = 'キャラクター枠拡張チケット';
    await tester.pumpWidget(
      _page((req) {
        if (req.method == 'GET') {
          return _json(
            _record([('A', ''), ('B', ''), ('C', ''), ('', ticket)]),
          );
        }
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        bodies.add(body);
        return body['password'] == null
            ? _json({
                'message': 'パスワードを入力してください。',
                'passwordRequired': true,
              }, 422)
            : _json(
                _record([('A', ''), ('B', ''), ('C', ''), ('ユリアン', ticket)]),
              );
      }),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('player-character')),
      'ユリアン',
    );
    await tester.tap(find.text('登録する'));
    await tester.pumpAndSettle();
    expect(find.text('パスワードを入力してください。'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('player-character-password')),
      'himitsu1',
    );
    await tester.tap(find.text('登録する'));
    await tester.pumpAndSettle();
    expect(bodies.map((b) => b['password']), [null, 'himitsu1']);
    expect(find.text('「ユリアン」を登録しました。'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    expect(find.text('キャラクター4/$ticket'), findsOneWidget);
    expect(find.text('ユリアン'), findsOneWidget);
    // 空きが無くなったら、追加の欄は出さない
    expect(find.text('登録する'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('変えられる名前は、プレイヤー名だけ', (tester) async {
    final sent = <Object?>[];
    var record = _record([('ルミネギリア', ''), ('ユリアン', ''), ('', '')]);
    await tester.pumpWidget(
      _page((req) {
        if (req.method == 'GET') return _json(record);
        expect(req.url.path, '/api/player/rename');
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        sent.add(body);
        if (body['name'] == 'ほかの人') {
          return _json({'message': '「ほかの人」というユーザー名はもう使われています。'}, 422);
        }
        record = {...record, 'name': body['name'] as String};
        return _json(record);
      }),
    );
    await tester.pumpAndSettle();
    // キャラクターの枠には、名前を変える鉛筆を出さない
    expect(find.byIcon(Icons.edit_rounded), findsOneWidget);

    Future<void> press(String button) async {
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
    }

    Future<void> rename(String next) async {
      await tester.tap(find.byTooltip('プレイヤー名を変える'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('rename-name')), next);
      await tester.pump();
      await press('変える');
    }

    // 今と同じ・空の名前は送らない
    for (final bad in ['Lack Black', ' ']) {
      await rename(bad);
      expect(find.text('プレイヤー名を変える'), findsOneWidget, reason: bad);
      await press('やめる');
    }
    expect(sent, isEmpty);

    await rename(' White Lack ');
    expect(
      find.text('プレイヤー名を「Lack Black」から「White Lack」に変えました。'),
      findsOneWidget,
    );
    await press('閉じる');
    expect(find.text('White Lack'), findsOneWidget);

    // 断られたら理由を見せて、名前はそのまま
    await rename('ほかの人');
    expect(find.text('「ほかの人」というユーザー名はもう使われています。'), findsOneWidget);
    await press('閉じる');
    expect(find.text('White Lack'), findsOneWidget);
    expect(sent, [
      {'appUserId': 'U1', 'name': 'White Lack'},
      {'appUserId': 'U1', 'name': 'ほかの人'},
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('登録してあるキャラクターは、確かめてから解除できる。最後の1人は解除できない', (tester) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sent = <Object?>[];
    var slots = [('ルミネギリア', ''), ('ユリアン', ''), ('ヴィーチェ', '')];
    await tester.pumpWidget(
      _page((req) {
        if (req.method == 'GET') return _json(_record(slots));
        expect(req.url.path, '/api/player/character/remove');
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        sent.add(body);
        slots = [
          for (final (name, ticket) in slots)
            (name == body['character'] ? '' : name, ticket),
        ];
        return _json(_record(slots));
      }),
    );
    await tester.pumpAndSettle();
    expect(find.text('解除'), findsNWidgets(3));
    // 空きが無いあいだは、登録の欄を出さない
    expect(find.text('登録する'), findsNothing);

    Future<void> press(String button) async {
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
    }

    Future<void> release(String name) async {
      await tester.tap(find.byTooltip('「$name」の登録を解除する'));
      await tester.pumpAndSettle();
    }

    // やめれば何も送らない
    await release('ユリアン');
    expect(find.textContaining('キャラクターのデータは消えません'), findsOneWidget);
    expect(find.textContaining('今ログインしているキャラクターです'), findsNothing);
    await press('やめる');
    expect(sent, isEmpty);

    await release('ユリアン');
    await press('解除する');
    expect(find.text('登録の解除：できました'), findsOneWidget);
    expect(find.text('「ユリアン」の登録を解除しました。'), findsOneWidget);
    await press('閉じる');
    expect(find.text('ユリアン'), findsNothing);
    expect(find.text('（空き）'), findsOneWidget);
    expect(find.text('登録する'), findsOneWidget);

    // ログイン中のキャラクターは、記録が出なくなることも知らせる
    await release('ルミネギリア');
    expect(find.textContaining('今ログインしているキャラクターです'), findsOneWidget);
    await press('やめる');

    await release('ヴィーチェ');
    await press('解除する');
    await press('閉じる');
    // 最後の1人
    expect(find.textContaining('登録が1人だけのあいだは、解除できません'), findsOneWidget);
    await release('ルミネギリア');
    expect(find.text('解除する'), findsNothing);
    expect(sent, [
      {'appUserId': 'U1', 'character': 'ユリアン'},
      {'appUserId': 'U1', 'character': 'ヴィーチェ'},
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('未ログインなら、ログインの入力を出す', (tester) async {
    await tester.pumpWidget(
      _page((_) => _json({'message': 'ログインしてください。'}, 409)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CharacterLoginCard), findsOneWidget);
  });
}
