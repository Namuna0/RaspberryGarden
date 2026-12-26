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

  testWidgets('鉛筆から、キャラクター名とプレイヤー名を変えられる', (tester) async {
    final sent = <Object?>[];
    var record = _record([('ルミネギリア', ''), ('ユリアン', ''), ('', '')]);
    await tester.pumpWidget(
      _page((req) {
        if (req.method == 'GET') return _json(record);
        expect(req.url.path, '/api/player/rename');
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        sent.add(body);
        if (body['name'] == 'ルミネ') {
          return _json({'message': '「ルミネ」というキャラクターはもういます。'}, 422);
        }
        record = body['character'] == null
            ? {...record, 'name': body['name'] as String}
            : _record([('ルミネギリア', ''), ('ユリア', ''), ('', '')]);
        return _json(record);
      }),
    );
    await tester.pumpAndSettle();
    // 空きの枠には出さない（プレイヤー名と、キャラクター2人）
    expect(find.byIcon(Icons.edit_rounded), findsNWidgets(3));

    Future<void> rename(String now, String next) async {
      await tester.tap(find.byTooltip('「$now」の名前を変える'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('rename-name')), next);
      await tester.pump();
      await tester.tap(find.text('変える'));
      await tester.pumpAndSettle();
    }

    Future<void> close(String button) async {
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
    }

    // 今と同じ・空・空白入りのキャラクター名は送らない
    for (final bad in ['ユリアン', ' ', 'ユリ アン']) {
      await rename('ユリアン', bad);
      expect(find.text('キャラクター名を変える'), findsOneWidget, reason: bad);
      await close('やめる');
    }
    expect(sent, isEmpty);

    await rename('ユリアン', ' ユリア ');
    expect(find.text('「ユリアン」の名前を「ユリア」に変えました。'), findsOneWidget);
    await close('閉じる');
    expect(find.text('ユリア'), findsOneWidget);
    expect(find.text('ユリアン'), findsNothing);

    await rename('Lack Black', 'White Lack');
    expect(find.text('プレイヤー名の変更：できました'), findsOneWidget);
    await close('閉じる');
    expect(find.text('White Lack'), findsOneWidget);

    // 断られたら理由を見せて、名前はそのまま
    await rename('ルミネギリア', 'ルミネ');
    expect(find.text('「ルミネ」というキャラクターはもういます。'), findsOneWidget);
    await close('閉じる');
    expect(find.text('ルミネギリア'), findsOneWidget);

    expect(sent, [
      {'appUserId': 'U1', 'name': 'ユリア', 'character': 'ユリアン'},
      {'appUserId': 'U1', 'name': 'White Lack'},
      {'appUserId': 'U1', 'name': 'ルミネ', 'character': 'ルミネギリア'},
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
