import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/models/pending_gain.dart';
import 'package:raspberry_garden/pages/battle_page.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/battle/battle_cut_in.dart';
import 'package:raspberry_garden/widgets/battle/battle_field.dart';
import 'package:raspberry_garden/widgets/battle/battle_result_card.dart';
import 'package:raspberry_garden/widgets/battle/battle_start_card.dart';

/// 進行ロール → 遭遇 → 戦闘 → 結果の流れを、窓を出さずに戦闘の画面の中で見せること。
http.Response _json(Object data) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

const _actors = [
  {'id': 'A', 'name': 'ゾルファ', 'team': '味方', 'mine': true, 'resources': []},
  {'id': 'E', 'name': 'スライム', 'team': '敵', 'isNpc': true, 'resources': []},
];

/// 5回の進行ロール。3回目と5回目で遭遇する。
List<Map<String, Object?>> _rolls(int now) => [
  for (final (i, text) in ['何もなし', '《落とし穴》', '《スライム》と遭遇', '何もなし', '《蜂》と遭遇'].indexed)
    {
      'step': i + 1,
      'die': 10 + i,
      'text': text,
      'encounter': text.endsWith('遭遇'),
      'now': i + 1 == now,
      'done': i + 1 < now,
      'notes': i == 1 ? ['ゾルファ：HP-5'] : [],
    },
];

Map<String, Object?> _gathering({int seq = 1}) => {
  'inCombat': true,
  'started': false,
  'isHost': true,
  'joined': true,
  'area': 'テスト平原',
  'progress': '進行：3/5',
  'rolls': _rolls(3),
  'records': ['✦ゾルファさん HP 95/100'],
  'actors': _actors,
  'party': ['ゾルファ'],
  'lastEventSeq': seq,
};

Map<String, Object?> _phase(int seq, String name) => {
  'seq': seq, 'kind': 'phase', 'text': name, 'tags': [name, '味方', '1', 'first'], //
};

Map<String, Object?> _fighting(int now, {int seq = 2, List<Object> events = const []}) => {
  'inCombat': true,
  'started': true,
  'isHost': true,
  'area': 'テスト平原',
  'turn': 1,
  'activeTeam': '味方',
  'phase': 'Action',
  'phaseName': 'メインフェーズ',
  'progress': '進行：$now/5',
  'rolls': _rolls(now),
  'actors': _actors,
  'actionable': ['ゾルファ'],
  'turnHolder': 'A',
  'events': events,
  'lastEventSeq': seq,
};

class _Server {
  _Server(this.status);

  Map<String, Object?> status;
  final List<(String, String)> posts = [];
  Object Function(String path)? answer;

  late final session = AppSession(
    api: ApiClient(
      baseUrl: 'https://example.test',
      apiKey: 'KEY',
      httpClient: MockClient((req) async {
        if (req.method == 'POST') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          posts.add((req.url.path, body['message']?.toString() ?? ''));
          return _json(answer?.call(req.url.path) ?? {'ok': true});
        }
        return _json(status);
      }),
    ),
    userId: 'U1',
  );
}

const _frame = Duration(milliseconds: 50);

BattleCutIn? _cutIn(WidgetTester tester) => tester
    .widgetList<BattleCutInLayer>(find.byType(BattleCutInLayer))
    .firstOrNull
    ?.cutIn;

double _unitsOpacity(WidgetTester tester) {
  final context = tester.element(
    find.descendant(of: find.byType(BattleField), matching: find.text('ゾルファ')).first,
  );
  final fade = context.findAncestorWidgetOfExactType<FittedBox>()!;
  return tester
      .widget<FadeTransition>(
        find.ancestor(of: find.byWidget(fade), matching: find.byType(FadeTransition)).first,
      )
      .opacity
      .value;
}

void main() {
  testWidgets('遭遇する前の進行を1回ずつ見せてから、戦場の中に始めるボタンを出す', (tester) async {
    final server = _Server(_gathering());
    await tester.pumpWidget(MaterialApp(home: BattlePage(session: server.session, embedded: true)));
    await tester.pump(_frame);
    expect(_cutIn(tester)?.kind, BattleCutInKind.progress);
    expect(find.text('進行：3/5'), findsNothing);

    // 1回目「何もなかった」→ 2回目「落とし穴」と起きたこと → 3回目「遭遇」の順。エネミーは、見せ終えるまで出さない
    final seen = <String>[];
    for (var i = 0; i < 400 && _cutIn(tester) != null; i++) {
      for (final text in ['進行 1/5', '何もなかった', '進行 2/5', '《落とし穴》', 'ゾルファ：HP-5', '進行 3/5', 'エネミーと遭遇！']) {
        if (find.text(text).evaluate().isNotEmpty && !seen.contains(text)) seen.add(text);
      }
      expect(_unitsOpacity(tester), lessThan(.02));
      await tester.pump(_frame);
    }
    expect(seen.where((s) => s.startsWith('進行')), ['進行 1/5', '進行 2/5', '進行 3/5']);
    expect(seen, containsAll(['何もなかった', '《落とし穴》', 'ゾルファ：HP-5', 'エネミーと遭遇！']));
    await tester.pumpAndSettle(_frame);
    expect(_unitsOpacity(tester), 1);
    expect(find.textContaining('HP 95/100'), findsOneWidget);

    // 下の欄は宣言だけに使う。始めるボタンは戦場の中に1つだけ
    expect(find.text('行動宣言'), findsOneWidget);
    expect(find.text('戦闘開始'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(BattleField), matching: find.text('戦闘開始')),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('始めても、キャラクターは消えず、場所も変わらない', (tester) async {
    final server = _Server(_gathering());
    server.session.seenProgress = (table: 'テスト平原|10,11,12,13,14', step: 3, more: true);
    await tester.pumpWidget(MaterialApp(home: BattlePage(session: server.session, embedded: true)));
    await tester.pumpAndSettle(_frame);
    server.answer = (_) {
      server.status = _fighting(3, seq: 4, events: [_phase(3, 'Encounter'), _phase(4, 'Start')]);
      return {'ok': true};
    };
    await tester.tap(find.text('戦闘開始'));

    // ボタンと進行ロールの帯が消えても、並びは動かさない（横は、今の番の印が名前に付くと動く）
    List<Offset> places() => [
      for (final name in ['スライム', 'ゾルファ'])
        tester.getCenter(find.descendant(of: find.byType(BattleField), matching: find.text(name)).first),
    ];
    final at = places();
    final kinds = <BattleCutInKind?>{};
    for (var i = 0; i < 700; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      kinds.add(_cutIn(tester)?.kind);
      final next = places();
      for (var n = 0; n < 2; n++) {
        expect(next[n].dy, closeTo(at[n].dy, .01), reason: '$i コマ目');
      }
      expect(_unitsOpacity(tester), 1, reason: '$i コマ目');
    }
    expect(kinds, contains(BattleCutInKind.opening));
    expect(find.byType(BattleRollStrip), findsNothing);
    expect(server.posts.first, ('/api/battle/command', '?battle start'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('宣言できるようになるたびに、行動宣言の窓を自動で開く（閉じたら、同じ番のあいだは開き直さない）', (tester) async {
    Map<String, Object?> turn(bool mine, int seq) => {
      ..._fighting(3, seq: seq),
      'actionable': mine ? ['ゾルファ'] : [],
      if (mine)
        'prompt': {
          'text': '現在使用できるスキルはありません。', 'kind': 'skills', 'forMe': true, //
          'buttons': [{'label': '行動終了', 'command': '?n', 'style': 'Danger'}],
        },
    };
    final server = _Server(turn(true, 1));
    server.session.seenProgress = (table: 'テスト平原|10,11,12,13,14', step: 3, more: true);
    await tester.pumpWidget(MaterialApp(home: BattlePage(session: server.session, embedded: true)));
    Future<void> wait() async {
      for (var i = 0; i < 120; i++) {
        await tester.pump(_frame);
      }
    }

    // 宣言できるものが無くても、窓を出して「行動終了」を待つ
    await wait();
    expect(find.text('行動終了'), findsOneWidget);
    Navigator.of(tester.element(find.text('行動終了'))).pop();
    await wait();
    expect(find.text('行動終了'), findsNothing);

    // 相手の番のあと、前と同じ内容の案内でも、もう一度開く
    server.status = turn(false, 2);
    await wait();
    server.status = turn(true, 3);
    await wait();
    expect(find.text('行動終了'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('次の戦闘までの進行も、戦闘開始の前に1回ずつ見せる', (tester) async {
    final server = _Server(_fighting(3));
    server.session.seenProgress = (table: 'テスト平原|10,11,12,13,14', step: 3, more: true);
    await tester.pumpWidget(MaterialApp(home: BattlePage(session: server.session, embedded: true)));
    await tester.pump(_frame);
    expect(_cutIn(tester), isNull);

    server.status = _fighting(5, seq: 9, events: [
      {'seq': 7, 'kind': 'progress', 'text': 'テスト平原：進行4/5 1d100(13) 何もなし'},
      _phase(8, 'Encounter'),
      _phase(9, 'Start'),
    ]);
    final kinds = <BattleCutInKind>[];
    final steps = <String>{};
    for (var i = 0; i < 400; i++) {
      await tester.pump(_frame);
      if (_cutIn(tester)?.kind case final kind? when kinds.isEmpty || kinds.last != kind) kinds.add(kind);
      for (var n = 1; n <= 5; n++) {
        if (find.text('進行 $n/5').evaluate().isNotEmpty) steps.add('$n');
      }
    }
    expect(kinds.take(2), [BattleCutInKind.progress, BattleCutInKind.opening]);
    expect(steps, {'4', '5'});
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('次の戦闘を待つあいだに戦闘中でない返事が混ざっても、進行ロールを1回目から見せ直さない', (tester) async {
    final server = _Server(_fighting(3));
    await tester.pumpWidget(MaterialApp(home: BattlePage(session: server.session)));
    await tester.pump(_frame);
    Future<Set<String>> watch(int frames) async {
      final steps = <String>{};
      for (var i = 0; i < frames; i++) {
        await tester.pump(_frame);
        for (var n = 1; n <= 5; n++) {
          if (find.text('進行 $n/5').evaluate().isNotEmpty) steps.add('$n');
        }
      }
      return steps;
    }

    server.status = {'inCombat': false, 'lastEventSeq': 1};
    expect(await watch(60), isEmpty);
    server.status = _fighting(5, seq: 9, events: [_phase(8, 'Encounter'), _phase(9, 'Start')]);
    expect(await watch(400), {'4', '5'});

    // 最後の遭遇まで見せたあとなら、次の進行ロールのために忘れる
    server.status = {'inCombat': false, 'lastEventSeq': 9};
    await watch(60);
    expect(server.session.seenProgress, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('遭遇しなければ、何もなかったことを1回ずつ見せ、記録も画面の中に出す', (tester) async {
    final server = _Server({'inCombat': false, 'lastEventSeq': 1});
    var closed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: BattlePage(
          session: server.session,
          embedded: true,
          onFinished: () => closed++,
          runGains: const [PendingGain(item: '薬草', count: 1, lists: ['素材'])],
          run: BattleRun.fromJson({
            'area': 'テスト平原', 'from': 0, 'to': 2, 'closing': '進行ロール達成', //
            'records': ['✦ゾルファさん HP 95/100'],
            'rolls': _rolls(2).take(2).toList(),
          }),
        ),
      ),
    );
    await tester.pump(_frame);
    expect(_cutIn(tester)?.kind, BattleCutInKind.progress);
    expect(find.text('進行ロール達成'), findsNothing);
    await tester.pumpAndSettle(_frame);

    expect(_cutIn(tester), isNull);
    expect(find.text('進行ロール達成'), findsOneWidget);
    expect(find.text('エネミーとは遭遇しませんでした。'), findsOneWidget);
    expect(find.textContaining('1回目　1d100(10)　何もなかった'), findsOneWidget);
    expect(find.textContaining('HP 95/100'), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);

    // 入手があれば、先に記録先を選んでもらう。「あとで記録する」なら、そのまま戻れる
    expect(find.text('冒険に戻る'), findsNothing);
    await tester.ensureVisible(find.text('入手を記録する（記録先を選ぶ）'));
    await tester.tap(find.text('入手を記録する（記録先を選ぶ）'));
    await tester.pumpAndSettle(_frame);
    await tester.tap(find.text('あとで記録する'));
    await tester.pumpAndSettle(_frame);
    await tester.ensureVisible(find.text('冒険に戻る'));
    await tester.tap(find.text('冒険に戻る'));
    expect(closed, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('残りの進行で遭遇しなければ、同じように見せてから冒険に戻る', (tester) async {
    final server = _Server({
      'inCombat': false, 'finished': true, 'lastRun': '文', 'lastEventSeq': 3, //
      'run': {'area': 'テスト平原', 'from': 3, 'to': 4, 'closing': '進行ロール達成', 'records': [], 'rolls': _rolls(4).take(4).toList()},
    });
    server.answer = (_) {
      server.status = {'inCombat': false, 'lastEventSeq': 3};
      return {'ok': true};
    };
    var closed = 0;
    await tester.pumpWidget(
      MaterialApp(home: BattlePage(session: server.session, embedded: true, onFinished: () => closed++)),
    );
    await tester.pump(_frame);
    await tester.pumpAndSettle(_frame);
    expect(find.textContaining('4回目'), findsOneWidget);
    expect(find.textContaining('3回目'), findsNothing);
    expect(find.text('残りの進行では、エネミーと遭遇しませんでした。'), findsOneWidget);
    await tester.ensureVisible(find.text('冒険に戻る'));
    await tester.tap(find.text('冒険に戻る'));
    // 冒険の画面へ切り替わるまでは、待ちの表示が回り続ける
    for (var i = 0; i < 20; i++) {
      await tester.pump(_frame);
    }
    expect(server.posts.single.$2, '?battle close');
    expect(closed, 1);
    // 消えていくあいだは、最後に見ていた画面のまま（急に空の画面にしない）
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('残りの進行では、エネミーと遭遇しませんでした。'), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('次の操作は結果の囲みの中だけに出し、下の欄の宣言は押せない', (tester) async {
    final server = _Server({
      ..._fighting(3), 'resultPhase': true, 'continues': true, //
      'result': {'headline': '勝利', 'loot': [], 'records': ['?coin 5']},
      'prompt': {'text': '次へ', 'forMe': true, 'buttons': [{'label': '次へ進む', 'command': '?y', 'style': 'Primary'}]},
    });
    await tester.pumpWidget(MaterialApp(home: BattlePage(session: server.session, embedded: true)));
    await tester.pumpAndSettle(_frame);
    expect(find.text('次へ進む'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(BattleResultCard), matching: find.text('次へ進む')),
      findsOneWidget,
    );
    await tester.tap(find.text('行動宣言'), warnIfMissed: false);
    await tester.pumpAndSettle(_frame);
    expect(find.byType(BottomSheet), findsNothing);
    expect(server.posts, isEmpty);
    await tester.tap(find.text('次へ進む'));
    await tester.pumpAndSettle(_frame);
    expect(server.posts.single.$2, '?y');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('止まっているあいだだけ、処理を再開を出す', (tester) async {
    final server = _Server({..._fighting(3), 'actionable': <String>[], 'activeTeam': '敵'});
    await tester.pumpWidget(MaterialApp(home: BattlePage(session: server.session, embedded: true)));
    await tester.pump(_frame);
    expect(find.text('処理を再開'), findsNothing);
    await tester.pump(const Duration(seconds: 9));
    expect(find.text('処理を再開'), findsOneWidget);
    await tester.tap(find.text('処理を再開'));
    await tester.pump(_frame);
    expect(server.posts.single.$2, '?battle status');
    server.status = _fighting(3);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(_frame);
    expect(find.text('処理を再開'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
