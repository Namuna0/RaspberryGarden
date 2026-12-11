import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/pages/battle_page.dart';
import 'package:raspberry_garden/session/app_session.dart';

http.Response _json(Object data) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, Object?> _status({
  Map<String, Object?>? prompt,
  List<Map<String, Object?>> events = const [],
  int seq = 1,
}) => {
  'inCombat': true,
  'started': true,
  'area': 'テスト平原',
  'turn': 1,
  'activeTeam': '敵',
  'actors': [
    {'id': 'A', 'name': 'ゾルファ', 'team': '味方', 'mine': true, 'resources': []},
    {'id': 'E', 'name': 'スライム', 'team': '敵', 'isNpc': true, 'resources': []},
  ],
  'prompt': prompt,
  'events': events,
  'lastEventSeq': seq,
};

void main() {
  testWidgets('窓が開いているときに敵の演出が来たら、窓を閉じてから演出を出す', (tester) async {
    var status = _status(
      prompt: {
        'text': 'カウンターしますか？',
        'kind': 'choice',
        'forMe': true,
        'buttons': [
          {'label': 'しない', 'command': '?n', 'style': 'secondary'},
        ],
      },
    );
    final session = AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async => _json(status)),
      ),
      userId: 'U1',
    );

    await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('カウンターしますか？'), findsOneWidget);

    // 敵の行動の出来事が届き、案内はまだ自分宛てに残っている
    status = {
      ..._status(
        prompt: status['prompt'] as Map<String, Object?>,
        seq: 2,
        events: [
          {
            'seq': 2,
            'kind': 'skill',
            'actorId': 'E',
            'actor': 'スライム',
            'skill': '体当たり',
            'ok': true,
            'text': '《体当たり》',
          },
        ],
      ),
    };
    // 次の読み直しで演出が届く。演出が見えているあいだは、窓は閉じている
    var played = false;
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('《体当たり》').evaluate().isNotEmpty) {
        played = true;
        expect(find.byType(BottomSheet), findsNothing);
      }
    }
    expect(played, isTrue);

    // 再生が終わったら、自分宛ての案内の窓をもう一度開く（再生の終わりは実際の時計で決まる）
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 2)),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('カウンターしますか？'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });
}
