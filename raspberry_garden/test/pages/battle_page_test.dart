import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/widgets/battle/battle_dice.dart';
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

  testWidgets('敵が続けて行動したときは、行動ごとに順に演出を出す', (tester) async {
    var status = _status();
    final session = AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async => _json(status)),
      ),
      userId: 'U1',
    );
    await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
    await tester.pump(const Duration(milliseconds: 100));

    status = _status(
      seq: 5,
      events: [
        {
          'seq': 2,
          'kind': 'skill',
          'actorId': 'E',
          'actor': 'スライム',
          'ok': true,
          'text': '《噛みつき》',
          'roll': 57.8,
          'target': 30,
        },
        {
          'seq': 3,
          'kind': 'hit',
          'actorId': 'A',
          'actor': 'ゾルファ',
          'text': '物理',
          'amount': 30.6,
        },
        {
          'seq': 4,
          'kind': 'skill',
          'actorId': 'E',
          'actor': 'スライム',
          'ok': true,
          'text': '《体当たり》',
          'roll': 80,
          'target': 30,
        },
        {
          'seq': 5,
          'kind': 'hit',
          'actorId': 'A',
          'actor': 'ゾルファ',
          'text': '物理',
          'amount': 12,
        },
      ],
    );
    // 次の読み直しまで進め、1つ目の行動が出たところで止める
    var first = false;
    for (var i = 0; i < 50 && !first; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      first = find.text('《噛みつき》').evaluate().isNotEmpty;
    }
    expect(first, isTrue);
    expect(find.text('《体当たり》'), findsNothing);

    // ダメージは、サイコロが止まるまで出さない
    expect(find.byType(BattleRollingDamage), findsNothing);
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('57 目標値30'), findsOneWidget); // 小数点以下は切り捨て
    expect(find.byType(BattleRollingDamage), findsNothing);

    // サイコロが止まった後に、受けたダメージが転がって決まる
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('-30'), findsWidgets);

    // 間を空けて、2つ目の行動を出す（1つ目の行動から、行動の間だけ遅れる）
    expect(find.text('《体当たり》'), findsNothing);
    var second = false;
    for (var i = 0; i < 40 && !second; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      second = find.text('《体当たり》').evaluate().isNotEmpty;
    }
    expect(second, isTrue);
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('80 目標値30'), findsOneWidget);
    expect(find.text('-12'), findsWidgets);

    // 後にカウンターを選ばないときは、演出が終われば達成値も消す
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('《体当たり》'), findsNothing);
    expect(find.text('80 目標値30'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('カウンターを選んでいる間は、相手の達成値を残す', (tester) async {
    var status = _status();
    final session = AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async => _json(status)),
      ),
      userId: 'U1',
    );
    await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
    await tester.pump(const Duration(milliseconds: 100));

    status = {
      ..._status(
        seq: 2,
        events: [
          {
            'seq': 2,
            'kind': 'roll',
            'actorId': 'E',
            'actor': 'スライム',
            'ok': true,
            'text': '《噛みつき》',
            'roll': 49,
            'target': 30,
          },
        ],
      ),
      'counterRoot': 'E',
    };
    var shown = false;
    for (var i = 0; i < 60 && !shown; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      shown = find.text('49 目標値30').evaluate().isNotEmpty;
    }
    expect(shown, isTrue);
    // 演出（スキル名）が消えても、カウンターを選んでいる間は達成値を残す
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('《噛みつき》'), findsNothing);
    expect(find.text('49 目標値30'), findsOneWidget);

    // 覚えていた達成値と Bot の今の値が違えば、今の値を出す（前の行動のロールを残さない）
    status = {
      ..._status(seq: 2),
      'counterRoot': 'E',
      'counterRoll': {'roll': 63, 'target': 20, 'ok': true},
    };
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('49 目標値30'), findsNothing);
    expect(find.text('63 目標値20'), findsOneWidget);

    // カウンターの受付が終わったら消す
    status = {..._status(seq: 2), 'counterRoot': ''};
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('49 目標値30'), findsNothing);
    expect(find.text('63 目標値20'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('サイコロが止まるまでは、回復の数字も HP の変化も出さない', (tester) async {
    Map<String, Object?> withHp(int hp, {int seq = 1, List<Map<String, Object?>> events = const []}) => {
      ..._status(seq: seq, events: events),
      'actors': [
        {
          'id': 'A',
          'name': 'ゾルファ',
          'team': '味方',
          'mine': true,
          'resources': [
            {'name': 'HP', 'value': hp, 'max': 100},
          ],
        },
        {'id': 'E', 'name': 'スライム', 'team': '敵', 'isNpc': true, 'resources': []},
      ],
    };
    var status = withHp(50);
    final session = AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async => _json(status)),
      ),
      userId: 'U1',
    );
    await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('HP 50/100'), findsOneWidget);

    status = withHp(
      80,
      seq: 2,
      events: [
        {
          'seq': 2,
          'kind': 'skill',
          'actorId': 'A',
          'actor': 'ゾルファ',
          'ok': true,
          'text': '《ヒール》成功',
          'roll': 61,
          'target': 40,
        },
      ],
    );
    var rolling = false;
    for (var i = 0; i < 60 && !rolling; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      rolling = find.byType(BattleRollDice).evaluate().isNotEmpty;
    }
    expect(rolling, isTrue);
    // サイコロが転がっている間は、前の HP のまま。回復の数字も出さない
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('HP 50/100'), findsOneWidget);
    expect(find.text('+30'), findsNothing);

    // サイコロが止まってから、回復の数字と HP の変化を見せる
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('61 目標値40'), findsOneWidget);
    expect(find.text('HP 80/100'), findsOneWidget);
    expect(find.text('+30'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('隠れている間は戦況を読み直さず、表示に戻ったらすぐ読む', (tester) async {
    var requests = 0;
    final session = AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async {
          requests++;
          return _json(_status());
        }),
      ),
      userId: 'U1',
    );
    Widget page(bool active) => MaterialApp(
      home: BattlePage(session: session, active: active),
    );

    await tester.pumpWidget(page(false));
    await tester.pump(const Duration(seconds: 10));
    expect(requests, 0);

    await tester.pumpWidget(page(true));
    await tester.pump();
    expect(requests, 1);
    await tester.pump(const Duration(seconds: 2));
    expect(requests, 2);

    await tester.pumpWidget(page(false));
    await tester.pump(const Duration(seconds: 10));
    expect(requests, 2);

    await tester.pumpWidget(const SizedBox());
  });
}
