import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/widgets/battle/battle_cut_in.dart';
import 'package:raspberry_garden/widgets/battle/battle_dice.dart';
import 'package:raspberry_garden/widgets/battle/battle_field.dart';
import 'package:raspberry_garden/widgets/battle/battle_injury_card.dart';
import 'package:raspberry_garden/widgets/battle/battle_prompt_sheet.dart';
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

  testWidgets('戦闘の結果で、ドロップの記録先を選んで記録し、記録した内容は結果の中に出す', (tester) async {
    Map<String, Object?> status = {
      ..._status(),
      'resultPhase': true,
      'result': {
        'headline': 'エネミーを全て撃破しました。',
        'loot': [
          {'name': '人肉', 'count': 2},
        ],
        'records': <String>[],
      },
      'gains': [
        {
          'item': '人肉',
          'count': 2,
          'lists': ['装備', '貴重品', 'レシピ', '道具', '素材', '農業', 'ハウジング'],
        },
      ],
    };
    final posts = <Map<String, dynamic>>[];
    final session = AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async {
          if (req.url.path != '/api/character/gain') return _json(status);
          posts.add(jsonDecode(req.body) as Map<String, dynamic>);
          status = {...status, 'gains': <Map<String, Object?>>[]};
          return _json({
            'ok': true,
            'message': '',
            'record': '?stg 素材 人肉 2\n【キャラクター】ゾルファ\n✥ページ1\n人肉×0 → 2',
            'gains': <Map<String, Object?>>[],
          });
        }),
      ),
      userId: 'U1',
    );
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    // 選ぶまでは記録しない
    expect(find.text('リザルトフェーズ'), findsWidgets);
    expect(find.text('《人肉》×2'), findsOneWidget);
    expect(posts, isEmpty);
    await tester.tap(find.text('入手を記録する（記録先を選ぶ）'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.textContaining('入手：人肉×2'), findsOneWidget);
    await tester.tap(find.text('素材'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(posts.single, {'appUserId': 'U1', 'item': '人肉', 'list': '素材'});
    // 記録した内容は、窓ではなく結果の囲みの中に出す
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('記録した内容'), findsOneWidget);
    expect(find.textContaining('人肉×0 → 2'), findsOneWidget);
    expect(find.text('入手を記録する（記録先を選ぶ）'), findsNothing);
    expect(find.text('戦闘を終える'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('戦闘の結果で閉じると、確かめずに閉じて、戻した記録を戦場の中で見せる', (tester) async {
    Map<String, Object?> status = {
      ..._status(),
      'resultPhase': true,
      'result': {'headline': 'エネミーを全て撃破しました。', 'loot': <Object>[], 'records': <String>[]},
    };
    final closes = <Map<String, dynamic>>[];
    final session = AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async {
          if (req.url.path != '/api/battle/close') return _json(status);
          closes.add(jsonDecode(req.body) as Map<String, dynamic>);
          status = {'inCombat': false, 'actors': <Object>[]};
          return _json({
            'message': 'このチャンネルの戦闘管理を終了しました。\n'
                '✥試しの戦闘のため、HP・SP・SAN・MP と状態を戦闘前の値に戻しました\n'
                '?hp 18\n【キャラクター】ゾルファ',
          });
        }),
      ),
      userId: 'U1',
    );
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    // 窓は出さず、結果の中のボタンでそのまま閉じる
    expect(find.byType(BottomSheet), findsNothing);
    await tester.tap(find.text('戦闘を終える'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(closes.single, {'appUserId': 'U1'});
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.textContaining('戦闘前の値に戻しました'), findsOneWidget);
    expect(find.textContaining('戦闘管理を終了'), findsNothing);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.textContaining('戦闘前の値に戻しました'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  for (final mine in [true, false]) {
    testWidgets('味方が全滅したら、結果の窓は「終了」ではなく全滅ロールにする（${mine ? '自分' : 'ほかの人'}宛ての案内）', (tester) async {
      Map<String, Object?> status = {
        ..._status(prompt: {
          'text': '>> 戦闘を終了してください。',
          'kind': 'other',
          'forMe': mine,
          'buttons': [
            {'label': '終了', 'command': '?battle close', 'style': 'danger'},
          ],
          'choices': <Object>[],
        }),
        'resultPhase': true,
        'result': {'headline': '味方が全滅しました。', 'wiped': true, 'loot': <Object>[], 'records': <String>[]},
      };
      final wipes = <Map<String, dynamic>>[];
      final session = AppSession(
        api: ApiClient(
          baseUrl: 'https://example.test',
          apiKey: 'KEY',
          httpClient: MockClient((req) async {
            if (req.url.path != '/api/battle/wipe') return _json(status);
            wipes.add(jsonDecode(req.body) as Map<String, dynamic>);
            status = {'inCombat': false, 'actors': <Object>[]};
            return _json({'ok': true, 'headline': '1d6(3) => 3', 'records': ['?exp -3'], 'failure': null, 'message': ''});
          }),
        ),
        userId: 'U1',
      );
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      // 窓は出さず、下のボタンで行う（ほかの人宛ての案内でも行える）
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('終了'), findsNothing);
      await tester.tap(find.text('全滅ロールを行う'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await tester.tap(find.text('振る'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(wipes, hasLength(1));
      expect(find.textContaining('1d6(3) => 3'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('開始アニメを順に出し、押しても飛ばさず、見せ終えるまで結果も案内も出さない', (tester) async {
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

    Map<String, Object?> phase(int seq, String name, String team) => {
      'seq': seq,
      'kind': 'phase',
      'text': name,
      'tags': [name, team, '1', 'first'],
    };
    status = {
      ..._status(
        seq: 5,
        prompt: {
          'text': '使用するスキルを選択してください。',
          'forMe': true,
          'buttons': [
            {'label': '行動終了', 'command': '?end', 'style': 'danger'},
          ],
        },
        events: [
          phase(2, 'Encounter', '味方'),
          phase(3, 'BeforeInitiative', '味方'),
          {
            'seq': 4, 'kind': 'initiative', 'ok': true, 'text': '', 'roll': 40, 'target': 20, //
            'tags': ['80:40:A', '40:20:E'],
          },
          phase(5, 'Start', '味方'),
        ],
      ),
    };
    String shown() {
      final layers = tester.widgetList<BattleCutInLayer>(find.byType(BattleCutInLayer));
      return layers.isEmpty ? '' : layers.single.cutIn.title;
    }

    for (var i = 0; i < 60 && shown().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final seen = [shown()];
    // 演出のあいだ、キャラクターの並びは動かない
    List<Offset> places() => [
      for (final name in ['ゾルファ', 'スライム'])
        tester.getCenter(
          find.descendant(of: find.byType(BattleField), matching: find.text(name)).first,
        ),
    ];
    final first = places();
    var diced = false;
    // 何度押しても、今のアニメのまま
    for (var i = 0; i < 4; i++) {
      await tester.tapAt(tester.getCenter(find.byType(BattleCutInLayer)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(shown(), '戦闘開始');
    }
    // 見せ終えるまで、窓は出さない
    for (var i = 0; i < 600 && shown().isNotEmpty; i++) {
      if (shown() != seen.last) seen.add(shown());
      expect(places(), first);
      diced = diced || find.byType(BattleRollDice).evaluate().isNotEmpty;
      // 宣言のボタンを押しても、見せ終えるまでは開かない
      if (i % 20 == 0) await tester.tap(find.text('スキル・アイテムを宣言'), warnIfMissed: false);
      expect(find.byType(BottomSheet), findsNothing);
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(seen, ['戦闘開始', 'エンカウントフェーズ', 'スタンバイフェーズ', '行動順ロール', 'メインフェーズ']);
    expect(diced, isTrue);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(shown(), '');
    expect(places(), first);
    expect(find.text('使用するスキルを選択してください。'), findsOneWidget);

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
    //（ゲージの数字は、少しかけて変わる）
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('61 目標値40'), findsOneWidget);
    expect(find.text('HP 80/100'), findsOneWidget);
    expect(find.text('+30'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
  });

  group('重症ロールの結果', () {
    const effect = '永続的に、毎ターン開始時に[ACT]を3ポイント失います。';
    Map<String, Object?> injury(
      int seq, {
      String actorId = 'A',
      String actor = 'ゾルファ',
      String state = '腕部骨折',
      String text = effect,
      int? face = 3,
    }) => {
      'seq': seq,
      'kind': 'injury',
      'actorId': actorId,
      'actor': actor,
      'skill': state,
      'ok': state.isEmpty,
      'text': text,
      'roll': face,
    };

    AppSession sessionOf(Map<String, Object?> Function() status) => AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async => _json(status())),
      ),
      userId: 'U1',
    );

    testWidgets('ダメージを見せてから窓で出し、閉じるまで残して、案内は閉じてから出す', (tester) async {
      var status = _status();
      final session = sessionOf(() => status);
      await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      status = _status(
        seq: 4,
        prompt: {
          'text': '次はどうしますか？',
          'kind': 'choice',
          'forMe': true,
          'buttons': [
            {'label': 'しない', 'command': '?n', 'style': 'secondary'},
          ],
        },
        events: [
          {
            'seq': 2,
            'kind': 'skill',
            'actorId': 'E',
            'actor': 'スライム',
            'skill': '体当たり',
            'ok': true,
            'text': '《体当たり》',
            'roll': 57,
            'target': 30,
          },
          {
            'seq': 3,
            'kind': 'hit',
            'actorId': 'A',
            'actor': 'ゾルファ',
            'text': '物理',
            'amount': 120,
          },
          injury(4),
        ],
      );
      // ダメージの数字が出るまでは、窓を出さない
      for (var i = 0; i < 60 && find.byType(BattleRollingDamage).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byType(BattleInjuryCard), findsNothing);
      }
      expect(find.byType(BattleRollingDamage), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1300));
      expect(find.byType(BattleInjuryCard), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1100));
      expect(find.text('《腕部骨折》'), findsOneWidget);
      expect(find.text(effect), findsOneWidget);

      // 時間がたっても残り、案内の窓で隠さない
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 3000)),
      );
      await tester.pump(const Duration(seconds: 10));
      expect(find.byType(BattleInjuryCard), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);

      await tester.tap(find.text('閉じる'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.byType(BattleInjuryCard), findsNothing);
      // 止めていた演出の残りを見せ終えてから、案内を出す
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 3000)),
      );
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('次はどうしますか？'), findsOneWidget);

      // 同じ結果は、もう一度は出さない
      await tester.pump(const Duration(seconds: 4));
      expect(find.byType(BattleInjuryCard), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('戦闘の始まりに振られた結果は、後の攻撃より先に出す', (tester) async {
      var status = _status();
      final session = sessionOf(() => status);
      await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      status = _status(
        seq: 5,
        events: [
          injury(2),
          {'seq': 4, 'kind': 'skill', 'actorId': 'E', 'actor': 'スライム', 'skill': '体当たり', 'ok': true, 'text': '《体当たり》', 'roll': 57, 'target': 30},
          {'seq': 5, 'kind': 'hit', 'actorId': 'A', 'actor': 'ゾルファ', 'text': '物理', 'amount': 120},
        ],
      );
      for (var i = 0; i < 160 && find.byType(BattleInjuryCard).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byType(BattleRollingDamage), findsNothing);
      }
      expect(find.byType(BattleInjuryCard), findsOneWidget);
      // 閉じるまで、攻撃は始まらない
      await tester.pump(const Duration(seconds: 5));
      expect(find.byType(BattleRollingDamage), findsNothing);
      await tester.tap(find.text('閉じる'));
      for (var i = 0; i < 160 && find.byType(BattleRollingDamage).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byType(BattleRollingDamage), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('窓を読んでいるあいだは、後に続く戦闘終了のアニメを待たせる', (tester) async {
      var status = _status();
      final session = sessionOf(() => status);
      await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      status = {
        ..._status(
          seq: 5,
          events: [
            {'seq': 2, 'kind': 'skill', 'actorId': 'E', 'actor': 'スライム', 'skill': '体当たり', 'ok': true, 'text': '《体当たり》', 'roll': 57, 'target': 30},
            {'seq': 3, 'kind': 'hit', 'actorId': 'A', 'actor': 'ゾルファ', 'text': '物理', 'amount': 120},
            injury(4),
            {'seq': 5, 'kind': 'phase', 'actorId': '', 'text': 'リザルトフェーズに移行しました', 'tags': ['Result', '敗北', '1', '']},
          ],
        ),
        'resultPhase': true,
        'result': {'headline': '味方が全滅しました。', 'wiped': true, 'loot': <Object>[], 'records': <String>[]},
      };
      final ending = find.byWidgetPredicate(
        (w) => w is BattleCutInLayer && w.cutIn.kind == BattleCutInKind.ending,
      );
      for (var i = 0; i < 100 && find.byType(BattleInjuryCard).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(ending, findsNothing);
      }
      expect(find.byType(BattleInjuryCard), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      expect(ending, findsNothing);

      await tester.tap(find.text('閉じる'));
      for (var i = 0; i < 160 && ending.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(ending, findsOneWidget);
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('途中から開いたときは自分の分だけを出し、閉じたら別の画面で開いても出さない', (tester) async {
      final status = _status(
        seq: 5,
        events: [
          injury(3, state: '', text: '何も起こりません。', face: 6),
          injury(5, actorId: 'B', actor: 'ほかの人', state: '失明'),
        ],
      );
      final session = sessionOf(() => status);
      await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1100));
      expect(find.byType(BattleInjuryCard), findsOneWidget);
      expect(find.text('何も起こりません。'), findsOneWidget);
      expect(find.text('ほかの人'), findsNothing);
      await tester.tap(find.text('閉じる'));
      await tester.pump();
      expect(find.byType(BattleInjuryCard), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
      await tester.pump(const Duration(seconds: 3));
      expect(find.byType(BattleInjuryCard), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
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

  group('宣言（手元で選んで1回で宣言する）', () {
    Map<String, Object?> myTurn({Map<String, Object?>? prompt}) => {
      ..._status(prompt: prompt),
      'activeTeam': '味方',
      'actionable': ['ゾルファ'],
    };

    AppSession sessionFor(
      Map<String, Object?> Function() status,
      List<Map<String, dynamic>> declares,
      List<String> commands, {
      Map<String, Object?> Function(Map<String, dynamic>)? onDeclare,
    }) => AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async {
          if (req.url.path == '/api/battle/declare') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            declares.add(body);
            if (onDeclare == null) return http.Response('', 404);
            return _json(onDeclare(body));
          }
          if (req.url.path == '/api/battle/command') {
            commands.add((jsonDecode(req.body) as Map<String, dynamic>)['message'] as String);
            return _json({'ok': true});
          }
          return _json(status());
        }),
      ),
      userId: 'U1',
    );

    Finder inSheet(String text) => find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text(text),
    );

    Map<String, Object?> attack(Map<String, dynamic> body) {
      if (body['skill'] == null) {
        return {
          'status': 'need',
          'actor': 'ゾルファ',
          'need': {
            'kind': 'skill',
            'title': '使用するスキルを選択してください。',
            'choices': [
              {'value': '斬撃', 'label': '斬撃'},
            ],
            'decline': '行動終了',
            'unavailable': [
              {'label': '頭突き', 'reason': '自動で処理できない内容：無視して攻撃する。'},
            ],
          },
        };
      }
      if (body['targets'] == null) {
        return {
          'status': 'need',
          'actor': 'ゾルファ',
          'need': {
            'kind': 'target',
            'title': '対象を選択してください。',
            'choices': [
              {'value': '2', 'label': 'スライム'},
            ],
            'detail': '斬撃の説明',
          },
        };
      }
      if (body['confirm'] != true) {
        return {'status': 'confirm', 'actor': 'ゾルファ', 'skill': '斬撃', 'preview': '✥処理予定\n対象：スライム'};
      }
      return {'status': 'done', 'actor': 'ゾルファ', 'skill': '斬撃'};
    }

    testWidgets('進行ロールの途中の戦闘の結果では、次へ進む（?y）で残りの進行に進む', (tester) async {
      final commands = <String>[];
      final session = sessionFor(
        () => {
          ..._status(),
          'resultPhase': true,
          'continues': true,
          'result': {'headline': 'エネミーを全て撃破しました。', 'loot': <Object>[], 'records': <String>[]},
        },
        [],
        commands,
      );
      await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      // 結果は画面に出ているので、窓は出さない。進行ロールは連続で行うので、途中では終われない
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('探索を終了'), findsNothing);
      expect(find.text('閉じる'), findsNothing);
      await tester.tap(find.text('次へ進む'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(commands, ['?y']);
      await tester.pump(const Duration(seconds: 3));

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('戦闘の画面に緊急停止は出さず、進行ロールが残っていないときだけ戦闘を終えられる', (tester) async {
      final closes = <Map<String, dynamic>>[];
      var status = <String, Object?>{..._status(), 'canSurrender': true};
      final session = AppSession(
        api: ApiClient(
          baseUrl: 'https://example.test',
          apiKey: 'KEY',
          httpClient: MockClient((req) async {
            if (req.url.path == '/api/battle/close') {
              closes.add(jsonDecode(req.body) as Map<String, dynamic>);
              return _json({'message': 'このチャンネルの戦闘管理を終了しました。'});
            }
            return _json(status);
          }),
        ),
        userId: 'U1',
      );
      await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      // 戦闘の途中：下の欄に、降参はあるが緊急停止は無い（打ち切るのは、メニューの緊急停止だけ）
      expect(find.text('降参'), findsOneWidget);
      expect(find.text('緊急停止'), findsNothing);

      status = {
        ..._status(),
        'resultPhase': true,
        'continues': true,
        'result': {'headline': 'エネミーを全て撃破しました。', 'loot': <Object>[], 'records': <String>[]},
      };
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('次へ進む'), findsOneWidget);
      expect(find.text('戦闘を終える'), findsNothing);
      expect(find.text('緊急停止'), findsNothing);

      status = {...status, 'continues': false};
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await tester.tap(find.text('戦闘を終える'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(closes, [
        {'appUserId': 'U1'},
      ]);
      // 閉じたことだけなら、何も出さない
      expect(find.textContaining('戦闘管理を終了'), findsNothing);
      expect(find.byType(BottomSheet), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('隠れているあいだに自分宛ての案内が届いても、窓は開かず、表示に戻ってから開く', (tester) async {
      final late = Completer<void>();
      var reads = 0;
      final session = AppSession(
        api: ApiClient(
          baseUrl: 'https://example.test',
          apiKey: 'KEY',
          httpClient: MockClient((req) async {
            // 2回目の返事は、画面が隠れてから届く
            if (++reads == 2) await late.future;
            return _json(
              _status(
                prompt: reads < 2
                    ? null
                    : {
                        'text': 'カウンターしますか？',
                        'kind': 'choice',
                        'forMe': true,
                        'buttons': [
                          {'label': 'しない', 'command': '?n', 'style': 'secondary'},
                        ],
                      },
              ),
            );
          }),
        ),
        userId: 'U1',
      );
      Widget page({required bool active}) => MaterialApp(
        home: BattlePage(session: session, active: active),
      );
      await tester.pumpWidget(page(active: true));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      for (var i = 0; i < 100 && reads < 2; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(reads, 2);
      await tester.pumpWidget(page(active: false));
      late.complete();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.byType(BottomSheet), findsNothing);

      await tester.pumpWidget(page(active: true));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(inSheet('カウンターしますか？'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('冒険の戦闘のログは現在地のエリアのチャンネルを読み書きし、バトルの画面の戦闘はチャットの部屋を読む', (tester) async {
      Future<List<String>> openLog({required bool embedded, bool areaLog = false}) async {
        final paths = <String>[];
        final session = AppSession(
          api: ApiClient(
            baseUrl: 'https://example.test',
            apiKey: 'KEY',
            httpClient: MockClient((req) async {
              if (req.url.path == '/api/battle/status') return _json({..._status(), 'areaLog': areaLog});
              paths.add(req.url.path);
              final message = {'user': 'Bot', 'content': '進行ロール', 'time': '2027-01-01T10:00:00Z'};
              return switch (req.url.path) {
                '/api/adventure/log' => _json({
                  'channel': 'ミルアンデの花檻',
                  'messages': [message],
                }),
                '/api/discord/messages' => _json([message]),
                _ => _json({'ok': true}),
              };
            }),
          ),
          userId: 'U1',
        );
        await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: BattlePage(session: session, embedded: embedded)));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));
        paths.clear();
        await tester.tap(find.text('ログ'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));
        expect(find.text('戦闘ログ（記録）'), findsOneWidget);
        expect(find.text('進行ロール'), findsOneWidget);
        final area = embedded || areaLog;
        expect(find.text('#ミルアンデの花檻'), area ? findsOneWidget : findsNothing);
        await tester.enterText(find.byType(TextField), 'こんにちは');
        await tester.testTextInput.receiveAction(TextInputAction.send);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));
        await tester.pumpWidget(const SizedBox());
        return paths;
      }

      const adventure = ['/api/adventure/log', '/api/adventure/send', '/api/adventure/log'];
      expect(await openLog(embedded: true), adventure);
      expect(await openLog(embedded: false, areaLog: true), adventure);
      expect(await openLog(embedded: false), ['/api/discord/messages', '/api/discord/send', '/api/discord/messages']);
    });

    testWidgets('戦闘開始を断られたら理由を窓で見せ、参加済みの人には「参加」を出さない', (tester) async {
      const reason = 'ペット《黒猫》の定義がありません。';
      final commands = <String>[];
      final waiting = <String, Object?>{
        'inCombat': true,
        'started': false,
        'isHost': true,
        'joined': true,
        'area': 'ミルアンデの花檻',
        'enemies': ['フラワースプライト'],
        'party': ['ゾルファ'],
        'lastEventSeq': 1,
      };
      final session = AppSession(
        api: ApiClient(
          baseUrl: 'https://example.test',
          apiKey: 'KEY',
          httpClient: MockClient((req) async {
            if (req.url.path == '/api/battle/command') {
              commands.add((jsonDecode(req.body) as Map<String, dynamic>)['message'] as String);
              return _json({'ok': false, 'refusal': reason});
            }
            return _json(waiting);
          }),
        ),
        userId: 'U1',
      );
      await tester.pumpWidget(MaterialApp(home: BattlePage(session: session, embedded: true)));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      // 同じ意味のボタンは並べない。戦場の中の「戦闘開始」だけで始められる
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('参加'), findsNothing);
      expect(find.text('戦闘開始'), findsOneWidget);
      await tester.tap(find.text('戦闘開始'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(commands, ['?battle start']);
      expect(find.textContaining(reason), findsOneWidget);

      // 閉じたら、もう一度「戦闘開始」を押せる
      await tester.tap(inSheet('閉じる'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.textContaining(reason), findsNothing);
      expect(find.text('戦闘開始'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('降参は代表者だけに出て、確かめてから送り、全滅ロールまでの結果を戦場の中で見せる', (tester) async {
      final sent = <Map<String, dynamic>>[];
      var status = <String, Object?>{..._status(), 'canSurrender': false};
      final session = AppSession(
        api: ApiClient(
          baseUrl: 'https://example.test',
          apiKey: 'KEY',
          httpClient: MockClient((req) async {
            if (req.url.path == '/api/battle/surrender') {
              sent.add(jsonDecode(req.body) as Map<String, dynamic>);
              status = {'inCombat': false};
              return _json({
                'ok': true,
                'message': '',
                'members': ['ゾルファ：HP 80→0、《戦闘不能》状態になりました。'],
                'wipe': {'ok': true, 'headline': '1d6(4) => 4', 'records': ['?exp -3'], 'failure': null, 'message': ''},
              });
            }
            return _json(status);
          }),
        ),
        userId: 'U1',
      );
      await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('降参'), findsNothing);

      status = {...status, 'canSurrender': true};
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await tester.tap(find.text('降参').last);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.textContaining('全員HP0になり、永続的に《戦闘不能》'), findsOneWidget);
      expect(find.textContaining('続けて全滅ロールを行い'), findsOneWidget);
      await tester.tap(find.text('続ける'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(sent, isEmpty);

      await tester.tap(find.text('降参').last);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await tester.tap(find.text('降参する'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(sent.single['appUserId'], 'U1');
      expect(find.textContaining('ゾルファ：HP 80→0、《戦闘不能》状態になりました。'), findsOneWidget);
      expect(find.textContaining('1d6(4) => 4'), findsOneWidget);
      expect(find.textContaining('?exp -3'), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      await tester.tap(find.text('閉じる'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('降参'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('ターンの開始時にACTが変わったら、理由を知らせて、詳細にも出す', (tester) async {
      final base = _status();
      final actors = [
        for (final a in base['actors']! as List)
          {...a as Map<String, Object?>, if (a['mine'] == true) ...{'act': 16, 'actNote': '《猪突猛進》+6'}},
      ];
      final mine = actors.firstWhere((a) => a['mine'] == true);
      var status = <String, Object?>{...base, 'actors': actors, 'events': <Object>[], 'lastEventSeq': 1};
      final session = AppSession(
        api: ApiClient(baseUrl: 'https://example.test', apiKey: 'KEY', httpClient: MockClient((_) async => _json(status))),
        userId: 'U1',
      );
      await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      status = {
        ...status,
        'events': [{'seq': 2, 'kind': 'act', 'actorId': mine['id'], 'actor': mine['name'], 'skill': '', 'ok': null, 'text': '${mine['name']}：《猪突猛進》+6でACT 10→16'}],
        'lastEventSeq': 2,
      };
      var seen = false;
      for (var i = 0; i < 90 && !seen; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        seen = find.textContaining('《猪突猛進》+6でACT 10→16').evaluate().isNotEmpty;
      }
      expect(seen, isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('進行の途中の戦闘でドロップがあれば、先に記録先を選んでから、次の進行に進む', (tester) async {
      final commands = <String>[];
      final posts = <Map<String, dynamic>>[];
      Map<String, Object?> status = {
        ..._status(),
        'resultPhase': true,
        'continues': true,
        'result': {
          'headline': 'エネミーを全て撃破しました。',
          'loot': [
            {'name': '人肉', 'count': 2},
          ],
          'records': <String>[],
        },
        'gains': [
          {
            'item': '人肉',
            'count': 2,
            'lists': ['装備', '素材'],
          },
        ],
      };
      final session = AppSession(
        api: ApiClient(
          baseUrl: 'https://example.test',
          apiKey: 'KEY',
          httpClient: MockClient((req) async {
            if (req.url.path == '/api/battle/command') {
              commands.add((jsonDecode(req.body) as Map<String, dynamic>)['message'] as String);
              return _json({'ok': true});
            }
            if (req.url.path == '/api/character/gain') {
              posts.add(jsonDecode(req.body) as Map<String, dynamic>);
              status = {...status, 'gains': <Map<String, Object?>>[]};
              return _json({
                'ok': true,
                'message': '',
                'record': '?stg 素材 人肉 2\n人肉×0 → 2',
                'gains': <Map<String, Object?>>[],
              });
            }
            return _json(status);
          }),
        ),
        userId: 'U1',
      );
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.byType(BottomSheet), findsNothing);
      // 記録先を選ぶまでは、次へ進むを出さない
      expect(find.text('次へ進む'), findsNothing);
      await tester.tap(find.text('入手を記録する（記録先を選ぶ）'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(commands, isEmpty);
      expect(find.textContaining('入手：人肉×2'), findsOneWidget);
      await tester.tap(inSheet('素材'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(posts.single['list'], '素材');
      // 記録した内容と「次へ進む」を結果の中で見せ、押したら進む
      expect(find.textContaining('人肉×0 → 2'), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      expect(commands, isEmpty);
      await tester.tap(find.text('次へ進む'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(commands, ['?y']);
      await tester.pump(const Duration(seconds: 3));

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('参加済みなら、始まる前の操作に参加のボタンを出さない', (tester) async {
      final commands = <String>[];
      final session = sessionFor(
        () => {..._status(), 'started': false, 'isHost': true, 'phase': ''},
        [],
        commands,
      );
      await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('参加'), findsNothing);
      expect(find.text('戦闘開始'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('エンカウントフェーズで案内が無くても、下の宣言のボタンから効果の選択と辞退ができる', (tester) async {
      final declares = <Map<String, dynamic>>[];
      final commands = <String>[];
      // 辞退を送ったら、Bot の状態が進む（次の人の番になる）
      Map<String, Object?> encounter() => {
        ..._status(),
        'activeTeam': '味方',
        'phase': 'Encounter',
        'phaseName': commands.isEmpty ? 'エンカウントフェーズ' : 'エンカウントフェーズ（次の人）',
      };
      final session = sessionFor(
        encounter,
        declares,
        commands,
        onDeclare: (_) => {
          'status': 'need',
          'actor': 'ゾルファ',
          'need': {
            'kind': 'skill',
            'title': '使用するスキルを選択してください。',
            'choices': <Object>[],
            'decline': '辞退',
          },
        },
      );
      await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      // 効果の一覧で辞退すると、案内が届いていなくても Bot に辞退（?n）を送る
      await tester.tap(find.text('スキル・アイテムを宣言'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(declares, hasLength(1));
      await tester.tap(inSheet('辞退'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(commands, ['?n']);
      // 読み直して状態が進んだら、処理中が終わる
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 100));
      // 返事待ちの時間を過ぎるまで進めて、残りのタイマーを終わらせる
      await tester.pump(const Duration(seconds: 3));

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('スキルと対象を手元で選び、取消は送らず、宣言は1回で送る', (tester) async {
      final declares = <Map<String, dynamic>>[];
      final commands = <String>[];
      final session = sessionFor(() => myTurn(), declares, commands, onDeclare: attack);

      await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));

      Future<void> chooseUntilConfirm() async {
        // スキルの一覧・対象・実行の確認は、Bot の案内と同じ操作の窓・同じ文面で出す
        expect(find.textContaining('使用するスキルを選択してください。'), findsOneWidget);
        expect(inSheet('行動終了'), findsOneWidget);
        // 自動の戦闘で使えないスキルは、名前と理由を出す（対象を選ぶ窓には出さない）
        expect(inSheet('頭突き'), findsOneWidget);
        expect(inSheet('自動で処理できない内容：無視して攻撃する。'), findsOneWidget);
        await tester.tap(inSheet('斬撃'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));
        expect(find.text('斬撃の説明'), findsOneWidget);
        expect(inSheet('頭突き'), findsNothing);
        expect(find.textContaining('対象を選択してください。'), findsOneWidget);
        await tester.tap(inSheet('スライム'));
        await tester.pumpAndSettle(const Duration(milliseconds: 100));
        expect(find.textContaining('実行しますか？'), findsOneWidget);
        expect(find.textContaining('対象：スライム'), findsOneWidget);
      }

      // 下の宣言のボタンで、スキルの一覧がそのまま開く
      await tester.tap(find.text('スキル・アイテムを宣言'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await chooseUntilConfirm();
      // 確認で取消：スキルの一覧に戻るだけで、サーバーには何も送らない（聞いただけで、宣言していない）
      await tester.tap(inSheet('取消'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.byType(BattlePromptSheet), findsOneWidget);
      expect(declares.where((d) => d['confirm'] == true), isEmpty);
      expect(commands, isEmpty);

      await chooseUntilConfirm();
      await tester.tap(inSheet('実行処理').last);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      final confirmed = declares.where((d) => d['confirm'] == true).toList();
      expect(confirmed, hasLength(1));
      expect(confirmed.single['skill'], '斬撃');
      expect(confirmed.single['targets'], ['2']);
      // ?dec・?s・?y・?n は送らない
      expect(commands, isEmpty);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('スキルの一覧の案内で選んだスキルも、手元で選んで宣言する', (tester) async {
      final declares = <Map<String, dynamic>>[];
      final commands = <String>[];
      final prompt = {
        'text': 'ゾルファ\n>> 使用するスキルを選択してください。',
        'kind': 'skills',
        'forMe': true,
        'choices': [
          {'value': '1', 'label': '斬撃'},
        ],
        'buttons': [
          {'label': '辞退', 'command': '?n', 'style': 'Danger'},
        ],
      };
      final session = sessionFor(() => myTurn(prompt: prompt), declares, commands, onDeclare: attack);

      await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await tester.tap(find.text('斬撃'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(declares.first['skill'], '斬撃');
      await tester.tap(inSheet('スライム'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await tester.tap(inSheet('実行処理').last);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(declares.where((d) => d['confirm'] == true), hasLength(1));
      expect(commands, isEmpty);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('ターン取得のボタンは送らず、そのキャラクターの宣言を手元で選ぶ', (tester) async {
      final declares = <Map<String, dynamic>>[];
      final commands = <String>[];
      final prompt = {
        'text': 'ターン取得',
        'kind': 'choice',
        'forMe': true,
        'buttons': [
          {'label': 'ゾルファ', 'command': '?battle turn ゾルファ', 'style': 'Primary'},
          {'label': '行動終了', 'command': '?n', 'style': 'Danger'},
        ],
      };
      final session = sessionFor(() => myTurn(prompt: prompt), declares, commands, onDeclare: attack);

      await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await tester.tap(inSheet('ゾルファ'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(declares.single['actor'], 'ゾルファ');
      await tester.tap(inSheet('斬撃'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await tester.tap(inSheet('スライム'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await tester.tap(inSheet('実行処理').last);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(declares.last['confirm'], isTrue);
      expect(declares.last['actor'], 'ゾルファ');
      // ターン取得（?battle turn）は送らない。ターンは宣言のときにサーバーが取る
      expect(commands, isEmpty);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('同じ対象を重ねて選ぶスキルは、押した回数だけ対象を送る', (tester) async {
      final declares = <Map<String, dynamic>>[];
      final commands = <String>[];
      final session = sessionFor(() => myTurn(), declares, commands, onDeclare: (body) {
        if (body['targets'] == null) {
          return {
            'status': 'need',
            'actor': 'ゾルファ',
            'need': {
              'kind': 'target',
              'title': '対象を選択してください。',
              'choices': [
                {'value': '2', 'label': 'スライム'},
              ],
              'max': 3,
              'repeat': true,
            },
          };
        }
        if (body['confirm'] != true) {
          return {'status': 'confirm', 'actor': 'ゾルファ', 'skill': '狐火', 'preview': '処理予定'};
        }
        return {'status': 'done'};
      });

      await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await tester.tap(find.text('スキル・アイテムを宣言'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      // 同じ対象を重ねて選ぶときは、Bot の案内と同じく番号を入力する
      expect(inSheet('1：スライム'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '1 1');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await tester.tap(inSheet('実行処理').last);
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(declares.last['targets'], ['2', '2']);
      expect(declares.last['confirm'], isTrue);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('ボタンの操作は、返事が来たらすぐ読み直して次の案内を出す', (tester) async {
      final commands = <String>[];
      var answered = false;
      final first = {
        'text': '発動ロールをやり直しますか？',
        'kind': 'choice',
        'forMe': true,
        'buttons': [
          {'label': 'やり直さない', 'command': '?battle noreroll', 'style': 'Secondary'},
        ],
      };
      final next = {
        'text': '威力ロールを振り直しますか？',
        'kind': 'choice',
        'forMe': true,
        'buttons': [
          {'label': '振り直さない', 'command': '?battle nopowerreroll', 'style': 'Secondary'},
        ],
      };
      final session = sessionFor(
        () => myTurn(prompt: answered ? next : first),
        [],
        commands,
        onDeclare: attack,
      );
      await tester.pumpWidget(MaterialApp(home: BattlePage(session: session)));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('発動ロールをやり直しますか？'), findsOneWidget);
      // 送ったら、処理し終えた状態（次の案内）になる
      answered = true;
      await tester.tap(find.text('やり直さない'));
      // 待ち時間（0.25秒・1.5秒）を置かずに、次の案内が出る
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(commands, ['?battle noreroll']);
      expect(find.text('威力ロールを振り直しますか？'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });
  });
}
